//! GPU resources for distant tiles.
use std::collections::HashMap;

use glam::{Mat4, Vec3};

use super::coverage::{Coverage, SIDE, TileKey, ring};
use super::mesh::{Quad, TileMesh};
use crate::frustum::Frustum;
use crate::light;
use crate::world::Vertex;

struct Buffers {
    vertices: wgpu::Buffer,
    solid: u32,
    liquid: u32,
    low: [f32; 3],
    high: [f32; 3],
}

pub struct Renderer {
    solid: wgpu::RenderPipeline,
    liquid: wgpu::RenderPipeline,
    view: wgpu::Buffer,
    owners: wgpu::Texture,
    group: wgpu::BindGroup,
    /// Two triangles per quad, shared by all tiles.
    indices: Option<(wgpu::Buffer, u32)>,
    tiles: HashMap<TileKey, Buffers>,
    #[cfg(diagnostics)]
    pub bytes: usize,
    /// Draw calls and quads of the last picture.
    #[cfg(diagnostics)]
    pub drawn: std::cell::Cell<[usize; 2]>,
}

/// The view of distant terrain and the owners of all columns.
pub fn layout(device: &wgpu::Device) -> wgpu::BindGroupLayout {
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
            wgpu::BindGroupLayoutEntry {
                binding: 1,
                visibility: wgpu::ShaderStages::FRAGMENT,
                ty: wgpu::BindingType::Texture {
                    sample_type: wgpu::TextureSampleType::Uint,
                    view_dimension: wgpu::TextureViewDimension::D2,
                    multisampled: false,
                },
                count: None,
            },
        ],
    })
}

impl Renderer {
    /// Draws need the paint and the light with those layouts in groups 1 and 2.
    pub fn new(
        device: &wgpu::Device,
        format: wgpu::TextureFormat,
        layout: &wgpu::BindGroupLayout,
        paint: &wgpu::BindGroupLayout,
        light: &wgpu::BindGroupLayout,
    ) -> Self {
        let view = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("Distant view"),
            size: 96,
            usage: wgpu::BufferUsages::UNIFORM | wgpu::BufferUsages::COPY_DST,
            mapped_at_creation: false,
        });
        let owners = device.create_texture(&wgpu::TextureDescriptor {
            label: Some("Column owners"),
            size: wgpu::Extent3d {
                width: SIDE as u32,
                height: SIDE as u32,
                depth_or_array_layers: 1,
            },
            mip_level_count: 1,
            sample_count: 1,
            dimension: wgpu::TextureDimension::D2,
            format: wgpu::TextureFormat::R8Uint,
            usage: wgpu::TextureUsages::TEXTURE_BINDING | wgpu::TextureUsages::COPY_DST,
            view_formats: &[],
        });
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
                    resource: wgpu::BindingResource::TextureView(
                        &owners.create_view(&wgpu::TextureViewDescriptor::default()),
                    ),
                },
            ],
        });
        let layout = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
            label: Some("Distant pipeline layout"),
            bind_group_layouts: &[Some(layout), Some(paint), Some(light)],
            immediate_size: 0,
        });
        let shader = light::shader(device, "Distant shader", include_str!("far.wgsl"));
        let pipeline = |liquid: bool| {
            device.create_render_pipeline(&wgpu::RenderPipelineDescriptor {
                label: Some("Distant pipeline"),
                layout: Some(&layout),
                vertex: wgpu::VertexState {
                    module: &shader,
                    entry_point: Some("vs_main"),
                    compilation_options: Default::default(),
                    buffers: &[Some(Vertex::layout())],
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
            owners,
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
        device: &wgpu::Device,
        queue: &wgpu::Queue,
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

    /// Fog starts and ends at the two given distances. Returns whether columns changed
    /// owners.
    pub fn prepare(
        &self,
        queue: &wgpu::Queue,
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
        let Some((rows, owners)) = coverage.take_changes() else {
            return false;
        };
        queue.write_texture(
            wgpu::TexelCopyTextureInfo {
                texture: &self.owners,
                mip_level: 0,
                origin: wgpu::Origin3d {
                    x: 0,
                    y: rows.start as u32,
                    z: 0,
                },
                aspect: wgpu::TextureAspect::All,
            },
            owners,
            wgpu::TexelCopyBufferLayout {
                offset: 0,
                bytes_per_row: Some(SIDE as u32),
                rows_per_image: None,
            },
            wgpu::Extent3d {
                width: SIDE as u32,
                height: rows.len() as u32,
                depth_or_array_layers: 1,
            },
        );
        true
    }

    /// Draws the solid or the clear part of tiles that `reach` keeps.
    pub fn cast(&self, pass: &mut wgpu::RenderPass<'_>, reach: &light::Reach, coverage: &Coverage) {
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

    pub fn draw(&self, pass: &mut wgpu::RenderPass<'_>, frustum: &Frustum, coverage: &Coverage) {
        let Some((indices, _)) = &self.indices else {
            return;
        };
        let visible: Vec<_> = self
            .tiles
            .iter()
            .filter(|(key, tile)| {
                coverage.shows(key) && frustum.intersects_box(tile.low, tile.high)
            })
            .collect();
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

    fn reserve_indices(&mut self, device: &wgpu::Device, queue: &wgpu::Queue, quads: u32) {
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
