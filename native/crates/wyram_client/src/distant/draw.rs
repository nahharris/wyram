//! GPU resources for distant tiles.
use std::cell::RefCell;
use std::collections::HashMap;

use glam::{Mat4, Vec3};
use wyram_core::worldgen::TILE_CELLS;

use super::coverage::Coverage;
use super::ground::{self, Heights};
use super::mesh::{Quad, TileMesh, TileVertex};
use super::place::{SIDE, TileKey, ring};
use super::top::{self, Tops};
use crate::frustum::{Frustum, distance_squared, nearest_first};
use crate::light;
#[cfg(test)]
use crate::world::Vertex;

struct Buffers {
    vertices: crate::gpu::Buffer,
    solid: u32,
    liquid: u32,
    low: [f32; 3],
    high: [f32; 3],
}

pub struct Renderer {
    solid: crate::gpu::RenderPipeline,
    liquid: crate::gpu::RenderPipeline,
    view: crate::gpu::Buffer,
    group: crate::gpu::BindGroup,
    /// Two triangles per quad, shared by all tiles.
    indices: Option<(crate::gpu::Buffer, u32)>,
    tiles: HashMap<TileKey, Buffers>,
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
    /// The ring that owns each column.
    owners: crate::gpu::Texture,
    /// The marks of loaded chunks, four times 32 for each column.
    marks: crate::gpu::Texture,
    heights: crate::gpu::Texture,
    /// The highest ground in each tile of `heights`.
    tops: RefCell<Tops>,
}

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
        let layout = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
            label: Some("Distant pipeline layout"),
            bind_group_layouts: &[Some(layout), Some(paint), Some(light)],
            immediate_size: 0,
        });
        let source = [super::COVERAGE, include_str!("far.wgsl")].concat();
        let shader = light::shader(device, "Distant shader", &source);
        let pipeline = |liquid: bool| {
            device.create_render_pipeline(&wgpu::RenderPipelineDescriptor {
                label: Some("Distant pipeline"),
                layout: Some(&layout),
                vertex: wgpu::VertexState {
                    module: &shader,
                    entry_point: Some("vs_main"),
                    compilation_options: Default::default(),
                    buffers: &[Some(TileVertex::layout())],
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
            solid: pipeline(false),
            liquid: pipeline(true),
            view,
            group,
            indices: None,
            tiles: HashMap::new(),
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
        let vertices = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("Distant tile"),
            size: (quads * size_of::<Quad>()) as u64,
            usage: wgpu::BufferUsages::VERTEX | wgpu::BufferUsages::COPY_DST,
            mapped_at_creation: false,
        });
        let solid = bytemuck::cast_slice(&mesh.solid);
        queue.write_buffer(&vertices, 0, solid);
        queue.write_buffer(
            &vertices,
            solid.len() as u64,
            bytemuck::cast_slice(&mesh.liquid),
        );
        self.reserve_indices(device, queue, quads as u32);
        #[cfg(diagnostics)]
        {
            self.bytes += quads * size_of::<Quad>();
        }
        let width = (key[0] * wyram_core::worldgen::TILE_CELLS) as f32;
        let corner = |offset: f32, y: f32| {
            [
                (key[1] as f32 + offset) * width,
                y,
                (key[2] as f32 + offset) * width,
            ]
        };
        self.tiles.insert(
            key,
            Buffers {
                vertices,
                solid: mesh.solid.len() as u32,
                liquid: mesh.liquid.len() as u32,
                low: corner(0.0, mesh.low),
                high: corner(1.0, mesh.high),
            },
        );
    }

    pub fn remove(&mut self, key: &TileKey) {
        #[cfg(diagnostics)]
        if let Some(tile) = self.tiles.get(key) {
            self.bytes -= (tile.solid + tile.liquid) as usize * size_of::<Quad>();
        }
        self.tiles.remove(key);
    }

    #[cfg(diagnostics)]
    pub fn len(&self) -> usize {
        self.tiles.len()
    }

    /// Fog starts and ends at the two given distances. Returns whether places changed hands.
    pub fn prepare(
        &self,
        queue: &crate::gpu::Queue,
        shared: &Shared,
        coverage: &mut Coverage,
        matrix: Mat4,
        eye: Vec3,
        [start, end]: [f32; 2],
    ) -> bool {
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
        !changes.is_empty()
    }

    /// Draws the solid or the clear part of tiles that `reach` keeps.
    pub fn cast(
        &self,
        pass: &mut crate::gpu::RenderPass<'_>,
        reach: &light::Reach,
        coverage: &Coverage,
    ) {
        let Some((indices, _)) = &self.indices else {
            return;
        };
        pass.set_bind_group(0, &self.group, &[]);
        pass.set_index_buffer(indices.slice(..), wgpu::IndexFormat::Uint32);
        for (key, tile) in &self.tiles {
            let quads = if reach.clear {
                tile.solid..tile.solid + tile.liquid
            } else {
                0..tile.solid
            };
            if !quads.is_empty() && coverage.shows(key) && reach.touches(tile.low, tile.high) {
                pass.set_vertex_buffer(0, tile.vertices.slice(..));
                let ring = u32::from(ring(key[0]));
                pass.draw_indexed(quads.start * 6..quads.end * 6, 0, ring..ring + 1);
            }
        }
    }

    /// Draws the tiles in sight, those nearest to the eye first.
    pub fn draw(
        &self,
        pass: &mut crate::gpu::RenderPass<'_>,
        (frustum, eye): (&Frustum, Vec3),
        coverage: &Coverage,
    ) {
        let Some((indices, _)) = &self.indices else {
            return;
        };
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
        pass.set_index_buffer(indices.slice(..), wgpu::IndexFormat::Uint32);
        #[cfg(diagnostics)]
        let mut drawn = [0; 2];
        for (pipeline, liquid) in [(&self.solid, false), (&self.liquid, true)] {
            pass.set_pipeline(pipeline);
            for (key, tile) in &visible {
                let range = if liquid {
                    tile.solid * 6..(tile.solid + tile.liquid) * 6
                } else {
                    0..tile.solid * 6
                };
                if range.is_empty() {
                    continue;
                }
                #[cfg(diagnostics)]
                {
                    drawn[0] += 1;
                    drawn[1] += range.len() / 6;
                }
                pass.set_vertex_buffer(0, tile.vertices.slice(..));
                let ring = u32::from(ring(key[0]));
                pass.draw_indexed(range, 0, ring..ring + 1);
            }
        }
        #[cfg(diagnostics)]
        self.drawn.set(drawn);
    }

    fn reserve_indices(
        &mut self,
        device: &crate::gpu::Device,
        queue: &crate::gpu::Queue,
        quads: u32,
    ) {
        if self
            .indices
            .as_ref()
            .is_some_and(|(_, size)| *size >= quads)
        {
            return;
        }
        let quads = quads.next_power_of_two().max(4096);
        let indices: Vec<u32> = (0..quads)
            .flat_map(|quad| [0, 1, 2, 0, 2, 3].map(|corner| quad * 4 + corner))
            .collect();
        let buffer = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("Distant quad indices"),
            size: (indices.len() * size_of::<u32>()) as u64,
            usage: wgpu::BufferUsages::INDEX | wgpu::BufferUsages::COPY_DST,
            mapped_at_creation: false,
        });
        queue.write_buffer(&buffer, 0, bytemuck::cast_slice(&indices));
        self.indices = Some((buffer, quads));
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
