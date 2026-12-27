//! GPU resources for distant tiles.
use std::cell::RefCell;
use std::collections::HashMap;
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
use crate::frustum::{Frustum, distance_squared, nearest_first};
use crate::light;
#[cfg(test)]
use crate::world::Vertex;

/// Where the graphics card finds the faces of a tile.
enum Faces {
    /// The tile and then its faces, as in `packed.rs`.
    Packed(crate::gpu::BindGroup),
    #[cfg(diagnostics)]
    Loose(crate::gpu::Buffer),
}

struct Buffers {
    faces: Faces,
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
        backwards: Option<&crate::quads::Indices>,
    ) {
        let indices = |quads: Range<u32>| match backwards {
            Some(indices) => indices.backwards(quads),
            None => quads.start * 6..quads.end * 6,
        };
        match &self.faces {
            Faces::Packed(group) => {
                let [start, end] = [quads.start, quads.end].map(|quad| packed::FIRST + quad);
                pass.set_bind_group(FACES, group, &[]);
                // The instance names the record of the tile.
                pass.draw_indexed(indices(start..end), 0, 0..1);
            }
            #[cfg(diagnostics)]
            Faces::Loose(vertices) => {
                pass.set_vertex_buffer(0, vertices.slice(..));
                let ring = u32::from(ring(key[0]));
                pass.draw_indexed(indices(quads), 0, ring..ring + 1);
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

/// Which faces of tiles a draw is for, and how they meet the depth that is there.
#[derive(Clone, Copy, PartialEq)]
pub enum Part {
    /// Only the depth of solid faces.
    Depth,
    /// Solid faces where their depth is the one that is there already.
    Matching,
    /// Solid faces where nothing nearer is, as before the depth came first.
    #[cfg(any(test, diagnostics))]
    Solid,
    Liquid,
}

struct Pipelines {
    depth: crate::gpu::RenderPipeline,
    matching: crate::gpu::RenderPipeline,
    #[cfg(any(test, diagnostics))]
    solid: crate::gpu::RenderPipeline,
    liquid: crate::gpu::RenderPipeline,
}

impl Pipelines {
    fn new(pipeline: impl Fn(Part) -> crate::gpu::RenderPipeline) -> Self {
        Self {
            depth: pipeline(Part::Depth),
            matching: pipeline(Part::Matching),
            #[cfg(any(test, diagnostics))]
            solid: pipeline(Part::Solid),
            liquid: pipeline(Part::Liquid),
        }
    }

    fn of(&self, part: Part) -> &crate::gpu::RenderPipeline {
        match part {
            Part::Depth => &self.depth,
            Part::Matching => &self.matching,
            #[cfg(any(test, diagnostics))]
            Part::Solid => &self.solid,
            Part::Liquid => &self.liquid,
        }
    }
}

/// The tiles in sight of the eye, the nearest first.
pub struct Seen<'a>(Vec<(&'a TileKey, &'a Buffers)>);

pub struct Renderer {
    /// How to bind the faces of one tile.
    faces: wgpu::BindGroupLayout,
    /// Whether tiles keep whole corners instead, to compare the two.
    #[cfg(diagnostics)]
    pub loose: bool,
    #[cfg(diagnostics)]
    loose_pipelines: Pipelines,
    pipelines: Pipelines,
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
    /// The faces of one tile, for group `FACES`.
    pub faces: wgpu::BindGroupLayout,
    /// The ring that owns each column.
    owners: crate::gpu::Texture,
    /// The marks of loaded chunks, four times 32 for each column.
    marks: crate::gpu::Texture,
    heights: crate::gpu::Texture,
    /// The highest ground in each tile of `heights`.
    tops: RefCell<Tops>,
}

/// The group of the faces in every pipeline that draws tiles. See `packed.wgsl`.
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
                label: Some("Distant faces layout"),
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
        let pipeline = |part: Part, entry, groups: &[_], buffers: &[_]| {
            let liquid = part == Part::Liquid;
            let matching = part == Part::Matching;
            let mut groups = groups.to_vec();
            if part == Part::Depth {
                // Depth needs neither paint nor light.
                groups[1..3].fill(None);
            }
            let layout = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
                label: Some("Distant pipeline layout"),
                bind_group_layouts: &groups,
                immediate_size: 0,
            });
            let color = [Some(wgpu::ColorTargetState {
                format,
                blend: liquid.then_some(wgpu::BlendState::ALPHA_BLENDING),
                write_mask: wgpu::ColorWrites::ALL,
            })];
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
                    entry_point: Some(match part {
                        Part::Depth => "fs_depth",
                        Part::Liquid => "fs_liquid",
                        _ => "fs_solid",
                    }),
                    compilation_options: Default::default(),
                    targets: if part == Part::Depth { &[] } else { &color },
                }),
                primitive: wgpu::PrimitiveState {
                    cull_mode: (!liquid).then_some(wgpu::Face::Back),
                    ..Default::default()
                },
                depth_stencil: Some(wgpu::DepthStencilState {
                    format: wgpu::TextureFormat::Depth32Float,
                    // Fog needs to know where the surface of the water is.
                    depth_write_enabled: Some(!matching),
                    depth_compare: Some(if matching {
                        wgpu::CompareFunction::Equal
                    } else {
                        crate::DEPTH_COMPARE
                    }),
                    stencil: Default::default(),
                    bias: Default::default(),
                }),
                multisample: Default::default(),
                multiview_mask: None,
                cache: None,
            })
        };
        Self {
            faces: shared.faces.clone(),
            #[cfg(diagnostics)]
            loose: loose::wanted(),
            #[cfg(diagnostics)]
            loose_pipelines: Pipelines::new(|part| {
                let corners = Some(loose::TileVertex::layout());
                pipeline(part, "vs_loose", &groups[..3], &[corners])
            }),
            pipelines: Pipelines::new(|part| pipeline(part, "vs_main", &groups, &[])),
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
        self.remove(&key);
        let quads = mesh.solid.len() + mesh.liquid.len();
        if quads == 0 {
            return;
        }
        let buffer = |usage, parts: [&[u8]; 3]| {
            let buffer = device.create_buffer(&wgpu::BufferDescriptor {
                label: Some("Distant tile"),
                size: parts.iter().map(|part| part.len() as u64).sum(),
                usage: usage | wgpu::BufferUsages::COPY_DST,
                mapped_at_creation: false,
            });
            let mut at = 0;
            for part in parts {
                queue.write_buffer(&buffer, at, part);
                at += part.len() as u64;
            }
            buffer
        };
        let packed = || {
            let [solid, liquid] =
                [&mesh.solid, &mesh.liquid].map(|part| bytemuck::cast_slice(part));
            let tile = bytemuck::bytes_of(&mesh.tile);
            let records = buffer(wgpu::BufferUsages::STORAGE, [tile, solid, liquid]);
            Faces::Packed(device.create_bind_group(&wgpu::BindGroupDescriptor {
                label: Some("Distant tile"),
                layout: &self.faces,
                entries: &[wgpu::BindGroupEntry {
                    binding: 0,
                    resource: records.as_entire_binding(),
                }],
            }))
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
            Faces::Loose(buffer(wgpu::BufferUsages::VERTEX, [&[], solid, liquid]))
        } else {
            packed()
        };
        #[cfg(not(diagnostics))]
        let faces = packed();
        self.indices.reserve(
            device,
            queue,
            packed::FIRST + quads as u32,
            "Distant quad indices",
        );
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
        #[cfg(diagnostics)]
        if let Some(tile) = self.tiles.get(key) {
            self.bytes -= tile.bytes();
        }
        if let Some(tile) = self.tiles.remove(key) {
            self.changed.push([tile.low, tile.high]);
        }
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
        for (key, tile) in reach.nearest_first(shown) {
            tile.draw(pass, key, quads(tile), None);
        }
    }

    /// The tiles that a picture from there shows.
    pub fn in_sight(&self, (frustum, eye): (&Frustum, Vec3), coverage: &Coverage) -> Seen<'_> {
        #[cfg(diagnostics)]
        self.drawn.set([0; 2]);
        let visible = self
            .tiles
            .iter()
            .filter(|(key, tile)| {
                coverage.shows(key) && frustum.intersects_box(tile.low, tile.high)
            })
            .map(|(key, tile)| (distance_squared(eye, tile.low, tile.high), (key, tile)))
            .collect();
        Seen(nearest_first(visible))
    }

    /// Draws one part of the tiles in sight.
    pub fn draw(&self, pass: &mut crate::gpu::RenderPass<'_>, Seen(seen): &Seen, part: Part) {
        if seen.is_empty() {
            return;
        }
        pass.set_bind_group(0, &self.group, &[]);
        self.indices.bind(pass);
        #[cfg(diagnostics)]
        let mut drawn = self.drawn.get();
        let pipelines = &self.pipelines;
        #[cfg(diagnostics)]
        let pipelines = if self.loose {
            &self.loose_pipelines
        } else {
            pipelines
        };
        pass.set_pipeline(pipelines.of(part));
        // Where two faces are in the same place, the first one stays if a face has to be nearer, and
        // the last one if its depth only has to match. So those go backwards, tiles and faces.
        let matching = part == Part::Matching;
        for at in 0..seen.len() {
            let (key, tile) = seen[if matching { seen.len() - 1 - at } else { at }];
            let quads = if part == Part::Liquid {
                tile.solid..tile.solid + tile.liquid
            } else {
                0..tile.solid
            };
            if quads.is_empty() {
                continue;
            }
            #[cfg(diagnostics)]
            {
                drawn[0] += 1;
                drawn[1] += quads.len();
            }
            tile.draw(pass, key, quads, matching.then_some(&self.indices));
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
