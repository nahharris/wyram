//! GPU resources for distant tiles.
use std::cell::RefCell;
use std::collections::HashMap;
use std::num::NonZeroU32;
use std::ops::Range;

use glam::{Mat4, Vec3};
use wyram_core::worldgen::TILE_CELLS;

use super::coverage::Coverage;
use super::ground::{self, Heights};
#[cfg(diagnostics)]
use super::loose;
use super::mesh::TileMesh;
use super::packed::{self, Record};
#[cfg(diagnostics)]
use super::place::ring;
use super::place::{SIDE, TileKey};
use super::top::{self, Tops};
use crate::facing::{self, Groups};
use crate::frustum::{Frustum, distance_squared, nearest_first};
use crate::light;
use crate::pages::{Kind, Pages};
use crate::rooms::Place;
#[cfg(test)]
use crate::world::Vertex;

/// Where the graphics card finds the faces of a tile.
enum Faces {
    /// The tile and then its faces, as in `packed.rs`.
    Packed(Place),
    #[cfg(diagnostics)]
    Loose(crate::gpu::Buffer),
}

struct Buffers {
    faces: Faces,
    groups: Groups,
    solid: u32,
    liquid: u32,
    low: [f32; 3],
    high: [f32; 3],
}

impl Buffers {
    /// Draws some of the quads with the pipeline that is set.
    fn draw(
        &self,
        pass: &mut crate::gpu::RenderPass<'_>,
        #[cfg_attr(not(diagnostics), expect(unused_variables))] key: &TileKey,
        quads: Range<u32>,
        (pages, bound): (&Pages, &mut Option<usize>),
    ) {
        match &self.faces {
            Faces::Packed(place) => {
                pages.bind(pass, place, bound);
                let tile = place.start();
                let first = tile + packed::FIRST + quads.start;
                // The instance names the record of the tile.
                let indices = 0..quads.len() as u32 * 6;
                pass.draw_indexed(indices, first as i32 * 4, tile..tile + 1);
            }
            #[cfg(diagnostics)]
            Faces::Loose(vertices) => {
                pass.set_vertex_buffer(0, vertices.slice(..));
                let ring = u32::from(ring(key[0]));
                pass.draw_indexed(quads.start * 6..quads.end * 6, 0, ring..ring + 1);
            }
        }
    }

    #[cfg(diagnostics)]
    fn bytes(&self) -> usize {
        let quads = (self.solid + self.liquid) as usize;
        match self.faces {
            Faces::Packed(_) => (quads + packed::FIRST as usize) * size_of::<Record>(),
            Faces::Loose(_) => quads * size_of::<loose::Quad>(),
        }
    }
}

pub struct Renderer {
    /// Where the faces of tiles are.
    pub pages: Pages,
    /// Whether tiles keep whole corners instead, to compare the two.
    #[cfg(diagnostics)]
    pub loose: bool,
    /// Whether to leave out faces that point away from the eye.
    #[cfg(diagnostics)]
    pub facing: bool,
    #[cfg(diagnostics)]
    loose_pipelines: [crate::gpu::RenderPipeline; 2],
    solid: crate::gpu::RenderPipeline,
    liquid: crate::gpu::RenderPipeline,
    view: crate::gpu::Buffer,
    group: crate::gpu::BindGroup,
    /// Two triangles per quad, shared by all tiles.
    indices: crate::quads::Indices,
    tiles: HashMap<TileKey, Buffers>,
    /// The boxes of tiles that came, changed or went, for whoever keeps shadows of the land.
    changed: Vec<[[f32; 3]; 2]>,
    #[cfg(diagnostics)]
    pub bytes: usize,
    /// Draw calls and quads of the last picture.
    #[cfg(diagnostics)]
    pub drawn: std::cell::Cell<[usize; 2]>,
}

/// What distant terrain shares with the light: textures that tell where chunks are drawn and
/// how high the ground is. They stay the same when the engine announces another world.
pub struct Shared {
    pub layout: wgpu::BindGroupLayout,
    /// Tiles or chunks with their faces, for group `FACES`.
    pub faces: wgpu::BindGroupLayout,
    /// The ring that owns each column.
    owners: crate::gpu::Texture,
    /// The marks of loaded chunks, four times 32 for each column.
    marks: crate::gpu::Texture,
    heights: crate::gpu::Texture,
    /// The highest ground in each tile of `heights`.
    tops: RefCell<Tops>,
}

/// Buffers for the records of tiles or chunks.
pub fn records(label: &'static str, layout: &wgpu::BindGroupLayout) -> Kind {
    Kind {
        label,
        unit: size_of::<Record>() as u32,
        // 8 MiB. The faces of the usual view fill one for chunks, and two or three for tiles.
        size: NonZeroU32::new(1 << 19).unwrap(),
        group: Some((FACES, layout.clone())),
    }
}

/// The group of the faces in every pipeline that draws tiles or chunks. See `faces.wgsl`.
const FACES: u32 = 3;

/// Tiles along each side of the texture of heights.
const TILES: i32 = ground::SIDE / TILE_CELLS;
const _: () = assert!((TILES * TILES) as usize == top::SLOTS);

impl Shared {
    pub fn new(device: &crate::gpu::Device) -> Self {
        let texture = |label, side: i32, format| {
            device.create_texture(&wgpu::TextureDescriptor {
                label: Some(label),
                size: wgpu::Extent3d {
                    width: side as u32,
                    height: side as u32,
                    depth_or_array_layers: 1,
                },
                mip_level_count: 1,
                sample_count: 1,
                dimension: wgpu::TextureDimension::D2,
                format,
                usage: wgpu::TextureUsages::TEXTURE_BINDING | wgpu::TextureUsages::COPY_DST,
                view_formats: &[],
            })
        };
        Self {
            layout: layout(device),
            faces: device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
                label: Some("Packed faces layout"),
                entries: &[wgpu::BindGroupLayoutEntry {
                    binding: 0,
                    visibility: wgpu::ShaderStages::VERTEX,
                    ty: wgpu::BindingType::Buffer {
                        ty: wgpu::BufferBindingType::Storage { read_only: true },
                        has_dynamic_offset: false,
                        min_binding_size: wgpu::BufferSize::new(size_of::<Record>() as u64),
                    },
                    count: None,
                }],
            }),
            owners: texture("Distant owners", SIDE, wgpu::TextureFormat::R8Uint),
            marks: texture("Drawn chunks", SIDE, wgpu::TextureFormat::Rgba32Uint),
            heights: texture(
                "Heights of the ground",
                ground::SIDE,
                wgpu::TextureFormat::Rgba16Sint,
            ),
            tops: RefCell::default(),
        }
    }

    /// What `underground.wgsl` reads: marks, then heights.
    pub fn underground(&self) -> [crate::gpu::TextureView; 2] {
        [&self.marks, &self.heights].map(|t| t.create_view(&Default::default()))
    }

    /// Writes the heights of one tile to its place.
    pub fn write_heights(&self, queue: &crate::gpu::Queue, [x, y]: [i32; 2], heights: &[Heights]) {
        debug_assert_eq!(heights.len(), (TILE_CELLS * TILE_CELLS) as usize);
        let slot = y / TILE_CELLS * TILES + x / TILE_CELLS;
        self.tops.borrow_mut().write(slot as usize, heights);
        write(&self.heights, queue, [x, y], TILE_CELLS, heights);
    }

    /// Forgets the heights of one tile.
    pub fn clear_heights(&self, queue: &crate::gpu::Queue, place: [i32; 2]) {
        let unknown = [ground::UNKNOWN; (TILE_CELLS * TILE_CELLS) as usize];
        self.write_heights(queue, place, &unknown);
    }

    /// No height that `underground.wgsl` reads is above this.
    pub fn highest_ground(&self) -> i16 {
        self.tops.borrow().highest()
    }
}

/// Writes rows of `width` texels.
fn write<T: bytemuck::Pod>(
    texture: &crate::gpu::Texture,
    queue: &crate::gpu::Queue,
    [x, y]: [i32; 2],
    width: i32,
    texels: &[T],
) {
    queue.write_texture(
        wgpu::TexelCopyTextureInfo {
            origin: wgpu::Origin3d {
                x: x as u32,
                y: y as u32,
                z: 0,
            },
            ..texture.as_image_copy()
        },
        bytemuck::cast_slice(texels),
        wgpu::TexelCopyBufferLayout {
            offset: 0,
            bytes_per_row: Some(width as u32 * size_of::<T>() as u32),
            rows_per_image: None,
        },
        wgpu::Extent3d {
            width: width as u32,
            height: (texels.len() / width as usize) as u32,
            depth_or_array_layers: 1,
        },
    );
}

/// The view of distant terrain, then what `coverage.wgsl` reads.
fn layout(device: &crate::gpu::Device) -> wgpu::BindGroupLayout {
    let column = |binding| wgpu::BindGroupLayoutEntry {
        binding,
        visibility: wgpu::ShaderStages::FRAGMENT,
        ty: wgpu::BindingType::Texture {
            sample_type: wgpu::TextureSampleType::Uint,
            view_dimension: wgpu::TextureViewDimension::D2,
            multisampled: false,
        },
        count: None,
    };
    device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
        label: Some("Distant layout"),
        entries: &[
            wgpu::BindGroupLayoutEntry {
                binding: 0,
                visibility: wgpu::ShaderStages::VERTEX_FRAGMENT,
                ty: wgpu::BindingType::Buffer {
                    ty: wgpu::BufferBindingType::Uniform,
                    has_dynamic_offset: false,
                    min_binding_size: wgpu::BufferSize::new(96),
                },
                count: None,
            },
            column(1),
            column(2),
        ],
    })
}

impl Renderer {
    /// Draws need the paint and the light with those layouts in groups 1 and 2.
    pub fn new(
        device: &crate::gpu::Device,
        format: wgpu::TextureFormat,
        shared: &Shared,
        paint: &wgpu::BindGroupLayout,
        light: &wgpu::BindGroupLayout,
    ) -> Self {
        let layout = &shared.layout;
        let view = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("Distant view"),
            size: 96,
            usage: wgpu::BufferUsages::UNIFORM | wgpu::BufferUsages::COPY_DST,
            mapped_at_creation: false,
        });
        let [owners, marks] =
            [&shared.owners, &shared.marks].map(|t| t.create_view(&Default::default()));
        let group = device.create_bind_group(&wgpu::BindGroupDescriptor {
            label: Some("Distant"),
            layout,
            entries: &[
                wgpu::BindGroupEntry {
                    binding: 0,
                    resource: view.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 1,
                    resource: wgpu::BindingResource::TextureView(&owners),
                },
                wgpu::BindGroupEntry {
                    binding: 2,
                    resource: wgpu::BindingResource::TextureView(&marks),
                },
            ],
        });
        let groups = [Some(layout), Some(paint), Some(light), Some(&shared.faces)];
        let source = [super::COVERAGE, include_str!("far.wgsl"), super::LOOSE].concat();
        let shader = light::shader(device, "Distant shader", &source);
        let pipeline = |liquid: bool, entry, groups: &[_], buffers: &[_]| {
            let layout = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
                label: Some("Distant pipeline layout"),
                bind_group_layouts: groups,
                immediate_size: 0,
            });
            device.create_render_pipeline(&wgpu::RenderPipelineDescriptor {
                label: Some("Distant pipeline"),
                layout: Some(&layout),
                vertex: wgpu::VertexState {
                    module: &shader,
                    entry_point: Some(entry),
                    compilation_options: Default::default(),
                    buffers,
                },
                fragment: Some(wgpu::FragmentState {
                    module: &shader,
                    entry_point: Some(if liquid { "fs_liquid" } else { "fs_solid" }),
                    compilation_options: Default::default(),
                    targets: &[Some(wgpu::ColorTargetState {
                        format,
                        blend: liquid.then_some(wgpu::BlendState::ALPHA_BLENDING),
                        write_mask: wgpu::ColorWrites::ALL,
                    })],
                }),
                primitive: wgpu::PrimitiveState {
                    cull_mode: (!liquid).then_some(wgpu::Face::Back),
                    ..Default::default()
                },
                depth_stencil: Some(wgpu::DepthStencilState {
                    format: wgpu::TextureFormat::Depth32Float,
                    // Fog needs to know where the surface of the water is.
                    depth_write_enabled: Some(true),
                    depth_compare: Some(crate::DEPTH_COMPARE),
                    stencil: Default::default(),
                    bias: Default::default(),
                }),
                multisample: Default::default(),
                multiview_mask: None,
                cache: None,
            })
        };
        Self {
            pages: Pages::new(records("Distant tiles", &shared.faces)),
            #[cfg(diagnostics)]
            loose: loose::wanted(),
            #[cfg(diagnostics)]
            facing: facing::wanted(),
            #[cfg(diagnostics)]
            loose_pipelines: [false, true].map(|liquid| {
                let corners = Some(loose::TileVertex::layout());
                pipeline(liquid, "vs_loose", &groups[..3], &[corners])
            }),
            solid: pipeline(false, "vs_main", &groups, &[]),
            liquid: pipeline(true, "vs_main", &groups, &[]),
            view,
            group,
            indices: crate::quads::Indices::default(),
            tiles: HashMap::new(),
            changed: Vec::new(),
            #[cfg(diagnostics)]
            bytes: 0,
            #[cfg(diagnostics)]
            drawn: Default::default(),
        }
    }

    pub fn insert(
        &mut self,
        device: &crate::gpu::Device,
        queue: &crate::gpu::Queue,
        key: TileKey,
        mesh: &TileMesh,
    ) {
        // An old tile keeps its room until the new one has its own.
        let old = self.take(&key);
        self.add(device, queue, key, mesh);
        if let Some(Faces::Packed(place)) = old {
            self.pages.give(place);
        }
    }

    fn add(
        &mut self,
        device: &crate::gpu::Device,
        queue: &crate::gpu::Queue,
        key: TileKey,
        mesh: &TileMesh,
    ) {
        let quads = mesh.solid.len() + mesh.liquid.len();
        if quads == 0 {
            return;
        }
        #[cfg(diagnostics)]
        let buffer = |parts: [&[u8]; 2]| {
            let buffer = device.create_buffer(&wgpu::BufferDescriptor {
                label: Some("Distant tile"),
                size: parts.iter().map(|part| part.len() as u64).sum(),
                usage: wgpu::BufferUsages::VERTEX | wgpu::BufferUsages::COPY_DST,
                mapped_at_creation: false,
            });
            let mut at = 0;
            for part in parts {
                queue.write_buffer(&buffer, at, part);
                at += part.len() as u64;
            }
            buffer
        };
        let mut packed = || {
            let [solid, liquid] =
                [&mesh.solid, &mesh.liquid].map(|part| bytemuck::cast_slice(part));
            let tile = bytemuck::bytes_of(&mesh.tile);
            Faces::Packed(self.pages.put(device, queue, &[tile, solid, liquid]))
        };
        #[cfg(diagnostics)]
        let faces = if self.loose {
            let corners = [&mesh.solid, &mesh.liquid].map(|part| {
                part.iter()
                    .map(|face| loose::quad(mesh.tile, *face))
                    .collect()
            });
            let [solid, liquid]: [Vec<loose::Quad>; 2] = corners;
            let [solid, liquid] = [&solid, &liquid].map(|part| bytemuck::cast_slice(part));
            Faces::Loose(buffer([solid, liquid]))
        } else {
            packed()
        };
        #[cfg(not(diagnostics))]
        let faces = packed();
        self.indices
            .reserve(device, queue, quads as u32, "Distant quad indices");
        let width = (key[0] * wyram_core::worldgen::TILE_CELLS) as f32;
        let corner = |offset: f32, y: f32| {
            [
                (key[1] as f32 + offset) * width,
                y,
                (key[2] as f32 + offset) * width,
            ]
        };
        let (low, high) = (corner(0.0, mesh.low), corner(1.0, mesh.high));
        self.changed.push([low, high]);
        let tile = Buffers {
            faces,
            groups: mesh.groups,
            solid: mesh.solid.len() as u32,
            liquid: mesh.liquid.len() as u32,
            low,
            high,
        };
        #[cfg(diagnostics)]
        {
            self.bytes += tile.bytes();
        }
        self.tiles.insert(key, tile);
    }

    pub fn remove(&mut self, key: &TileKey) {
        if let Some(Faces::Packed(place)) = self.take(key) {
            self.pages.give(place);
        }
    }

    /// Forgets a tile, but not yet the room of its faces.
    fn take(&mut self, key: &TileKey) -> Option<Faces> {
        let tile = self.tiles.remove(key)?;
        #[cfg(diagnostics)]
        {
            self.bytes -= tile.bytes();
        }
        self.changed.push([tile.low, tile.high]);
        Some(tile.faces)
    }

    #[cfg(diagnostics)]
    pub fn len(&self) -> usize {
        self.tiles.len()
    }

    /// The boxes in which tiles cast other shadows than at the last call.
    pub fn take_changed(&mut self) -> Vec<[[f32; 3]; 2]> {
        std::mem::take(&mut self.changed)
    }

    /// Fog starts and ends at the two given distances.
    pub fn prepare(
        &self,
        queue: &crate::gpu::Queue,
        shared: &Shared,
        coverage: &mut Coverage,
        matrix: Mat4,
        eye: Vec3,
        [start, end]: [f32; 2],
    ) {
        let mut view = [0.0; 24];
        view[..16].copy_from_slice(&matrix.to_cols_array());
        view[16..20].copy_from_slice(&eye.extend(start).to_array());
        view[20..24].copy_from_slice(&[end, 0.0, 0.0, 0.0]);
        queue.write_buffer(&self.view, 0, bytemuck::cast_slice(&view));
        let changes = coverage.take_changes();
        for rows in &changes {
            let (owners, marks) = coverage.rows(rows.clone());
            let place = [0, rows.start as i32];
            write(&shared.owners, queue, place, SIDE, owners);
            write(&shared.marks, queue, place, SIDE, marks);
        }
    }

    #[cfg(all(test, diagnostics))]
    pub fn reorder(&mut self, order: &std::hash::RandomState) {
        crate::whole_pictures::times::reorder(&mut self.tiles, order);
    }

    /// Draws the solid or the clear part of tiles that `reach` keeps.
    pub fn cast(
        &self,
        pass: &mut crate::gpu::RenderPass<'_>,
        reach: &light::Reach,
        coverage: &Coverage,
    ) {
        if self.tiles.is_empty() {
            return;
        }
        pass.set_bind_group(0, &self.group, &[]);
        self.indices.bind(pass);
        let quads = |tile: &Buffers| {
            if reach.clear {
                tile.solid..tile.solid + tile.liquid
            } else {
                0..tile.solid
            }
        };
        let shown = self.tiles.iter();
        let shown = shown.filter(|(key, tile)| !quads(tile).is_empty() && coverage.shows(key));
        let shown = shown.map(|(key, tile)| ([tile.low, tile.high], (key, tile)));
        let mut bound = None;
        for (key, tile) in reach.nearest_first(shown) {
            tile.draw(pass, key, quads(tile), (&self.pages, &mut bound));
        }
    }

    /// Draws the tiles in sight, those nearest to the eye first.
    pub fn draw(
        &self,
        pass: &mut crate::gpu::RenderPass<'_>,
        (frustum, eye): (&Frustum, Vec3),
        coverage: &Coverage,
    ) {
        if self.tiles.is_empty() {
            return;
        }
        let visible = self
            .tiles
            .iter()
            .filter(|(key, tile)| {
                coverage.shows(key) && frustum.intersects_box(tile.low, tile.high)
            })
            .map(|(key, tile)| (distance_squared(eye, tile.low, tile.high), (key, tile)))
            .collect();
        let visible = nearest_first(visible);
        pass.set_bind_group(0, &self.group, &[]);
        self.indices.bind(pass);
        #[cfg(diagnostics)]
        let mut drawn = [0; 2];
        let mut bound = None;
        let pipelines = [&self.solid, &self.liquid];
        #[cfg(diagnostics)]
        let pipelines = if self.loose {
            self.loose_pipelines.each_ref()
        } else {
            pipelines
        };
        for (pipeline, liquid) in pipelines.into_iter().zip([false, true]) {
            pass.set_pipeline(pipeline);
            for (key, tile) in &visible {
                let runs = if liquid {
                    facing::all(tile.solid..tile.solid + tile.liquid)
                } else {
                    tile.groups.runs(eye.into())
                };
                #[cfg(diagnostics)]
                let runs = if self.facing || liquid {
                    runs
                } else {
                    facing::all(0..tile.solid)
                };
                for quads in runs.into_iter().filter(|quads| !quads.is_empty()) {
                    #[cfg(diagnostics)]
                    {
                        drawn[0] += 1;
                        drawn[1] += quads.len();
                    }
                    tile.draw(pass, key, quads, (&self.pages, &mut bound));
                }
            }
        }
        #[cfg(diagnostics)]
        self.drawn.set(drawn);
    }
}

#[cfg(test)]
#[path = "height_tests.rs"]
mod height_tests;
#[cfg(test)]
#[path = "draw_tests.rs"]
mod tests;
#[cfg(test)]
#[path = "underground_tests.rs"]
mod underground_tests;
