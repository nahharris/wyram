//! Sunlight. The land is drawn once more for each shadow map: four boxes seen from the
//! sun, each larger and coarser than the one before, and one seen from straight above
//! that tells how much of the sky a place sees. `light.wgsl` reads them for every pixel.
use glam::{Mat4, Vec3, Vec4};

use crate::Recorder;
use crate::clouds::{self, LAYERS, RAIN};
use crate::glow::{self, Brick};
use crate::sky::{self, Mood};
use crate::world::Vertex;
use wyram_core::CHUNK_SIDE;

const SIDE: u32 = 2048;
/// Half the width of each box seen from the sun, in blocks.
const SUN_BOXES: [f32; 4] = [24.0, 90.0, 350.0, 1600.0];
// Cover all 13 retained chunk radii, including the snap to whole texels.
// One water texel spans half a block. Distant faces carry their own depth.
const OVERHEAD_BOX: f32 = 256.0;
/// The map seen from above comes after those seen from the sun.
const OVERHEAD: usize = SUN_BOXES.len();
const MAPS: usize = OVERHEAD + 1;
/// One more map, seen from the sun of the last hour of the day. Only blocks that give its light
/// back at dusk need it, so it is drawn at no other time.
const LAST: usize = MAPS;
/// Half its width. A texel is as wide as a pixel of a block.
const LAST_BOX: f32 = 128.0;
/// Maps before this one are drawn in every frame.
const STEADY: usize = 2;
/// How far a map reaches towards the light and away from it.
const DEPTH: f32 = 1200.0;
const DEPTH_STEP: f32 = 4.0;
/// Only what is less than this high above the eye makes a place below it dark. Floating
/// islands are higher, and light still comes in from their sides.
const CEILING: f32 = 96.0;
const FORMAT: wgpu::TextureFormat = wgpu::TextureFormat::Depth32Float;
/// Water is seen from the same place as the map from above, in less detail.
const WATER_SIDE: u32 = 1024;
const WATER_FORMAT: wgpu::TextureFormat = wgpu::TextureFormat::Rgba8Unorm;
/// Rain looks for a roof before it falls.
const VISIBLE: wgpu::ShaderStages = wgpu::ShaderStages::VERTEX_FRAGMENT;

/// Where the world is seen from.
pub struct View {
    pub eye: Vec3,
    pub ahead: Vec3,
    /// Which way the top of the picture points, more or less.
    pub up: Vec3,
    /// How far the picture reaches to the right and up, one block ahead of the eye.
    pub reach: [f32; 2],
}

impl View {
    /// Where the picture reaches from its middle, to the right and up.
    pub fn sides(&self) -> [Vec3; 2] {
        let right = self.ahead.cross(self.up).normalize_or(Vec3::X);
        [
            right * self.reach[0],
            right.cross(self.ahead) * self.reach[1],
        ]
    }
}

/// Whole texels keep the edges of shadows still while the camera moves. Large maps move in
/// longer steps, so that they need to be drawn less often.
fn fitted(view: Mat4, center: Vec3, half: f32, texels: f32, [above, below]: [f32; 2]) -> Mat4 {
    let step = half * 2.0 / SIDE as f32 * texels;
    let p = view.transform_point3(center);
    let [x, y] = [p.x, p.y].map(|v| (v / step).round() * step);
    let z = (p.z / DEPTH_STEP).round() * DEPTH_STEP;
    let (near, far) = (-z - above, -z + below);
    Mat4::orthographic_rh(x - half, x + half, y - half, y + half, near, far) * view
}

/// The map for the last sun of the day. It does not turn with the eye.
fn last_map(eye: Vec3) -> Mat4 {
    let sun = Mat4::look_to_rh(Vec3::ZERO, -sky::last_toward(), Vec3::Y);
    fitted(sun, eye, LAST_BOX, 64.0, [DEPTH; 2])
}

/// Turns the world into the space of each map.
fn maps(eye: Vec3, ahead: Vec3, toward: Vec3) -> [Mat4; MAPS] {
    let sun = Mat4::look_to_rh(Vec3::ZERO, -toward, Vec3::Y);
    let down = Mat4::look_to_rh(Vec3::ZERO, Vec3::NEG_Y, Vec3::Z);
    std::array::from_fn(|i| {
        let texels = if i < STEADY { 1.0 } else { 64.0 };
        if let Some(half) = SUN_BOXES.get(i) {
            let center = eye + ahead * half * 0.6;
            return fitted(sun, center, *half, texels, [DEPTH; 2]);
        }
        fitted(down, eye, OVERHEAD_BOX, texels, [CEILING, DEPTH])
    })
}

/// Which maps to draw in a frame. The nearest ones follow everything that moves. The
/// others only hold land, so they take turns and rest while it stays the same.
#[derive(Default)]
struct Plan {
    /// Where each map was when it was last drawn.
    matrices: [Mat4; MAPS],
    stale: [bool; MAPS],
    last: usize,
    begun: bool,
}

impl Plan {
    fn changed(&mut self) {
        self.stale = [true; MAPS];
    }

    fn step(&mut self, wanted: [Mat4; MAPS]) -> [bool; MAPS] {
        let next = (1..=MAPS)
            .map(|turn| (self.last + turn) % MAPS)
            .find(|&map| map >= STEADY && (self.stale[map] || self.matrices[map] != wanted[map]));
        self.last = next.unwrap_or(self.last);
        let due = std::array::from_fn(|map| !self.begun || map < STEADY || next == Some(map));
        self.begun = true;
        for map in (0..MAPS).filter(|map| due[*map]) {
            self.matrices[map] = wanted[map];
            self.stale[map] = false;
        }
        due
    }
}

/// The map for the last sun of the day, which rests while nothing needs it.
#[derive(Default)]
struct Evening {
    matrix: Mat4,
    drawn: bool,
}

impl Evening {
    fn step(&mut self, wanted: Mat4, needed: bool) -> bool {
        let due = needed && !(self.drawn && self.matrix == wanted);
        if due {
            (self.matrix, self.drawn) = (wanted, true);
        }
        due
    }
}

/// The part of the world that matters for a map.
pub struct Reach {
    rows: [Vec4; 3],
    /// Whether the map is drawn in every frame, so that moving things may appear in it.
    pub steady: bool,
    /// Whether it shows clear blocks instead of solid ones.
    pub clear: bool,
}

impl Reach {
    fn new(map: Mat4, steady: bool, clear: bool) -> Self {
        let rows = map.transpose();
        Self {
            rows: [rows.x_axis, rows.y_axis, rows.z_axis],
            steady,
            clear,
        }
    }

    pub fn touches(&self, low: [f32; 3], high: [f32; 3]) -> bool {
        let (low, high) = (Vec3::from(low), Vec3::from(high));
        let center = ((low + high) / 2.0).extend(1.0);
        let half = (high - low) / 2.0;
        // Depth runs from 0 to 1, the other two from -1 to 1.
        let [x, y, z] = self.rows.map(|row| {
            let reach = row.truncate().abs().dot(half);
            (row.dot(center), reach)
        });
        x.0.abs() < 1.0 + x.1 && y.0.abs() < 1.0 + y.1 && (z.0 - 0.5).abs() < 0.5 + z.1
    }
}

#[repr(C)]
#[derive(Clone, Copy, bytemuck::Pod, bytemuck::Zeroable)]
struct Uniform {
    maps: [[f32; 16]; MAPS],
    /// Width of a texel in each map seen from the sun, in blocks.
    texels: [f32; 4],
    /// Then how bright glowing blocks are.
    eye: [f32; 4],
    toward: [f32; 4],
    sun: [f32; 4],
    sky: [f32; 4],
    ground: [f32; 4],
    dark: [f32; 4],
    horizon: [f32; 4],
    zenith: [f32; 4],
    /// Direction of the sun or the moon, then 1 for the moon.
    body: [f32; 4],
    /// How much clouds take from the light of the sky, stars, seconds, and 1 if any block nearby glows.
    heaven: [f32; 4],
    /// Fog, rain, lightning and the direction of its bolt.
    weather: [f32; 4],
    /// How far chunks, heights of the ground and all land reach, and the light that the
    /// deepest places keep.
    deep: [f32; 4],
    /// What spares the search underground: no ground that a tile tells of is higher than
    /// the first value, and all chunks are drawn up to the second distance from the eye.
    free: [f32; 4],
    /// Middle, right and upper edge of the picture, one block ahead of the eye.
    rays: [[f32; 4]; 3],
    /// Liquid color, then 0 for air, 1 for ordinary liquid or -1 for glowing liquid.
    liquid: [f32; 4],
    /// Base, thickness and share of each layer of clouds, and how wide its squares are.
    layers: [[f32; 4]; LAYERS],
    /// How far each has drifted, in squares. Then the order in which they are met.
    drifts: [[f32; 4]; LAYERS],
    /// Where the storm flickers along X and Z, how bright, and how bright a bolt rises there.
    storm: [f32; 4],
    last_map: [f32; 16],
    /// Direction of the last sun of the day, then the width of a texel in its map.
    last_toward: [f32; 4],
    /// What blocks that hold its light give back.
    last_light: [f32; 4],
}

/// Compiles a shader that can use `sky.wgsl`, `clouds.wgsl`, `light.wgsl`, `underground.wgsl`
/// and `paint.wgsl`. They have bindings in group 2, and the last one in group 1.
pub fn shader(device: &crate::gpu::Device, label: &str, source: &str) -> crate::gpu::ShaderModule {
    crate::paint::shader(device, label, &[SOURCE, source].concat())
}

/// What every shader that lights something starts with, after `paint.wgsl`.
pub const SOURCE: &str = concat!(
    include_str!("sky.wgsl"),
    include_str!("clouds.wgsl"),
    include_str!("light.wgsl"),
    include_str!("underground.wgsl"),
);

fn uniform_entry(visibility: wgpu::ShaderStages) -> wgpu::BindGroupLayoutEntry {
    wgpu::BindGroupLayoutEntry {
        binding: 0,
        visibility,
        ty: wgpu::BindingType::Buffer {
            ty: wgpu::BufferBindingType::Uniform,
            has_dynamic_offset: false,
            min_binding_size: None,
        },
        count: None,
    }
}

/// A picture that says which squares of each layer hold clouds.
fn cloud_squares(
    device: &crate::gpu::Device,
    queue: &crate::gpu::Queue,
) -> crate::gpu::TextureView {
    let side = clouds::SIDE as u32;
    let size = wgpu::Extent3d {
        width: side,
        height: side,
        depth_or_array_layers: 1,
    };
    let texture = device.create_texture(&wgpu::TextureDescriptor {
        label: Some("Clouds"),
        size,
        mip_level_count: 1,
        sample_count: 1,
        dimension: wgpu::TextureDimension::D2,
        format: wgpu::TextureFormat::Rgba8Unorm,
        usage: wgpu::TextureUsages::TEXTURE_BINDING | wgpu::TextureUsages::COPY_DST,
        view_formats: &[],
    });
    queue.write_texture(
        texture.as_image_copy(),
        clouds::picture().as_flattened(),
        wgpu::TexelCopyBufferLayout {
            offset: 0,
            bytes_per_row: Some(side * 4),
            rows_per_image: None,
        },
        size,
    );
    texture.create_view(&Default::default())
}

struct Map {
    view: crate::gpu::TextureView,
    matrix: crate::gpu::Buffer,
    group: crate::gpu::BindGroup,
}

pub struct Light {
    pub layout: wgpu::BindGroupLayout,
    pub group: crate::gpu::BindGroup,
    uniform: crate::gpu::Buffer,
    maps: Vec<Map>,
    plan: Plan,
    evening: Evening,
    due: [bool; MAPS + 1],
    /// Whether any block gives back the last sunlight of the day.
    lasting: bool,
    /// Light from blocks that glow, and where it comes from.
    glow: [crate::gpu::Texture; 2],
    glows: bool,
    /// For things made of `Vertex` alone and for distant terrain.
    sun: [crate::gpu::RenderPipeline; 2],
    overhead: [crate::gpu::RenderPipeline; 2],
    water: [crate::gpu::RenderPipeline; 2],
    /// Whether tiles keep whole corners, and the last pipeline of each pair for those.
    #[cfg(diagnostics)]
    pub loose: bool,
    #[cfg(diagnostics)]
    loose_pipelines: [crate::gpu::RenderPipeline; 3],
    /// Color and height of the topmost water.
    water_views: [crate::gpu::TextureView; 2],
    eye_liquid: Option<glow::Liquid>,
    /// How far chunks, heights of the ground and all land reach, in blocks.
    depths: [f32; 3],
    /// The highest ground, and how far all chunks around the eye are drawn, in blocks.
    free: [f32; 2],
    /// How far beside their place the shadows of the sun are looked up, in texels of each map.
    #[cfg(test)]
    pub nudge: [f32; 2],
}

/// Where a pipeline that draws from the light finds the corners of faces.
#[derive(Clone, Copy, PartialEq)]
enum Source {
    Vertices,
    /// Tiles of distant terrain keep whole faces, see `distant/packed.rs`.
    Faces,
    #[cfg(diagnostics)]
    Loose,
}

impl Source {
    /// Where the shader starts, with this for vertices.
    fn entry(self, vertices: &'static str) -> &'static str {
        match self {
            Self::Vertices => vertices,
            Self::Faces => "vs_far",
            #[cfg(diagnostics)]
            Self::Loose => "vs_loose",
        }
    }

    fn buffers(self) -> Vec<Option<wgpu::VertexBufferLayout<'static>>> {
        match self {
            Self::Vertices => vec![Some(Vertex::layout())],
            Self::Faces => Vec::new(),
            #[cfg(diagnostics)]
            Self::Loose => vec![Some(crate::distant::loose::TileVertex::layout())],
        }
    }
}

impl Light {
    /// Distant terrain needs its own group 0 to know where it gives way.
    pub fn new(
        device: &crate::gpu::Device,
        queue: &crate::gpu::Queue,
        shared: &crate::distant::Shared,
        paint: &wgpu::BindGroupLayout,
    ) -> Self {
        let distant = &shared.layout;
        let texture = device.create_texture(&wgpu::TextureDescriptor {
            label: Some("Shadow maps"),
            size: wgpu::Extent3d {
                width: SIDE,
                height: SIDE,
                depth_or_array_layers: MAPS as u32 + 1,
            },
            mip_level_count: 1,
            sample_count: 1,
            dimension: wgpu::TextureDimension::D2,
            format: FORMAT,
            usage: wgpu::TextureUsages::RENDER_ATTACHMENT | wgpu::TextureUsages::TEXTURE_BINDING,
            view_formats: &[],
        });
        let buffer = |label, size| {
            device.create_buffer(&wgpu::BufferDescriptor {
                label: Some(label),
                size,
                usage: wgpu::BufferUsages::UNIFORM | wgpu::BufferUsages::COPY_DST,
                mapped_at_creation: false,
            })
        };
        let uniform = buffer("Light", size_of::<Uniform>() as u64);
        let formats = [
            wgpu::TextureFormat::Rgba8Unorm,
            wgpu::TextureFormat::Rgba8Snorm,
        ];
        let glow = formats.map(|format| {
            let side = glow::CHUNKS as u32 * CHUNK_SIDE as u32;
            device.create_texture(&wgpu::TextureDescriptor {
                label: Some("Glow"),
                size: wgpu::Extent3d {
                    width: side,
                    height: side,
                    depth_or_array_layers: side,
                },
                mip_level_count: 1,
                sample_count: 1,
                dimension: wgpu::TextureDimension::D3,
                format,
                usage: wgpu::TextureUsages::TEXTURE_BINDING | wgpu::TextureUsages::COPY_DST,
                view_formats: &[],
            })
        });
        let water_views = [WATER_FORMAT, FORMAT].map(|format| {
            let texture = device.create_texture(&wgpu::TextureDescriptor {
                label: Some("Water from above"),
                size: wgpu::Extent3d {
                    width: WATER_SIDE,
                    height: WATER_SIDE,
                    depth_or_array_layers: 1,
                },
                mip_level_count: 1,
                sample_count: 1,
                dimension: wgpu::TextureDimension::D2,
                format,
                usage: wgpu::TextureUsages::RENDER_ATTACHMENT
                    | wgpu::TextureUsages::TEXTURE_BINDING,
                view_formats: &[],
            });
            texture.create_view(&Default::default())
        });
        let flat = |binding, sample_type| wgpu::BindGroupLayoutEntry {
            binding,
            visibility: VISIBLE,
            ty: wgpu::BindingType::Texture {
                sample_type,
                view_dimension: wgpu::TextureViewDimension::D2,
                multisampled: false,
            },
            count: None,
        };
        let volume = |binding| wgpu::BindGroupLayoutEntry {
            binding,
            visibility: VISIBLE,
            ty: wgpu::BindingType::Texture {
                sample_type: wgpu::TextureSampleType::Float { filterable: true },
                view_dimension: wgpu::TextureViewDimension::D3,
                multisampled: false,
            },
            count: None,
        };
        let layout = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
            label: Some("Light layout"),
            entries: &[
                uniform_entry(VISIBLE),
                wgpu::BindGroupLayoutEntry {
                    binding: 1,
                    visibility: VISIBLE,
                    ty: wgpu::BindingType::Texture {
                        sample_type: wgpu::TextureSampleType::Depth,
                        view_dimension: wgpu::TextureViewDimension::D2Array,
                        multisampled: false,
                    },
                    count: None,
                },
                wgpu::BindGroupLayoutEntry {
                    binding: 2,
                    visibility: VISIBLE,
                    ty: wgpu::BindingType::Sampler(wgpu::SamplerBindingType::Comparison),
                    count: None,
                },
                volume(3),
                volume(4),
                wgpu::BindGroupLayoutEntry {
                    binding: 5,
                    visibility: VISIBLE,
                    ty: wgpu::BindingType::Sampler(wgpu::SamplerBindingType::Filtering),
                    count: None,
                },
                flat(6, wgpu::TextureSampleType::Float { filterable: false }),
                flat(7, wgpu::TextureSampleType::Depth),
                flat(8, wgpu::TextureSampleType::Uint),
                flat(9, wgpu::TextureSampleType::Sint),
                flat(10, wgpu::TextureSampleType::Float { filterable: true }),
            ],
        });
        let all = texture.create_view(&wgpu::TextureViewDescriptor {
            dimension: Some(wgpu::TextureViewDimension::D2Array),
            ..Default::default()
        });
        let sampler = device.create_sampler(&wgpu::SamplerDescriptor {
            label: Some("Shadow comparison"),
            mag_filter: wgpu::FilterMode::Linear,
            min_filter: wgpu::FilterMode::Linear,
            compare: Some(wgpu::CompareFunction::LessEqual),
            ..Default::default()
        });
        // The volume repeats, so it can move without copying anything.
        let repeating = device.create_sampler(&wgpu::SamplerDescriptor {
            label: Some("Glow"),
            address_mode_u: wgpu::AddressMode::Repeat,
            address_mode_v: wgpu::AddressMode::Repeat,
            address_mode_w: wgpu::AddressMode::Repeat,
            mag_filter: wgpu::FilterMode::Linear,
            min_filter: wgpu::FilterMode::Linear,
            ..Default::default()
        });
        let volumes = glow.each_ref().map(|t| t.create_view(&Default::default()));
        let underground = shared.underground();
        let squares = cloud_squares(device, queue);
        let group = device.create_bind_group(&wgpu::BindGroupDescriptor {
            label: Some("Light"),
            layout: &layout,
            entries: &[
                wgpu::BindGroupEntry {
                    binding: 0,
                    resource: uniform.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 1,
                    resource: wgpu::BindingResource::TextureView(&all),
                },
                wgpu::BindGroupEntry {
                    binding: 2,
                    resource: wgpu::BindingResource::Sampler(&sampler),
                },
                wgpu::BindGroupEntry {
                    binding: 3,
                    resource: wgpu::BindingResource::TextureView(&volumes[0]),
                },
                wgpu::BindGroupEntry {
                    binding: 4,
                    resource: wgpu::BindingResource::TextureView(&volumes[1]),
                },
                wgpu::BindGroupEntry {
                    binding: 5,
                    resource: wgpu::BindingResource::Sampler(&repeating),
                },
                wgpu::BindGroupEntry {
                    binding: 6,
                    resource: wgpu::BindingResource::TextureView(&water_views[0]),
                },
                wgpu::BindGroupEntry {
                    binding: 7,
                    resource: wgpu::BindingResource::TextureView(&water_views[1]),
                },
                wgpu::BindGroupEntry {
                    binding: 8,
                    resource: wgpu::BindingResource::TextureView(&underground[0]),
                },
                wgpu::BindGroupEntry {
                    binding: 9,
                    resource: wgpu::BindingResource::TextureView(&underground[1]),
                },
                wgpu::BindGroupEntry {
                    binding: 10,
                    resource: wgpu::BindingResource::TextureView(&squares),
                },
            ],
        });
        let map_layout = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
            label: Some("Shadow map layout"),
            entries: &[uniform_entry(wgpu::ShaderStages::VERTEX)],
        });
        let maps = (0..=MAPS as u32)
            .map(|layer| {
                let matrix = buffer("Shadow map matrix", 64);
                let group = device.create_bind_group(&wgpu::BindGroupDescriptor {
                    label: Some("Shadow map"),
                    layout: &map_layout,
                    entries: &[wgpu::BindGroupEntry {
                        binding: 0,
                        resource: matrix.as_entire_binding(),
                    }],
                });
                let view = texture.create_view(&wgpu::TextureViewDescriptor {
                    dimension: Some(wgpu::TextureViewDimension::D2),
                    base_array_layer: layer,
                    array_layer_count: Some(1),
                    ..Default::default()
                });
                Map {
                    view,
                    matrix,
                    group,
                }
            })
            .collect();
        let shader = device.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: Some("Shadow shader"),
            source: wgpu::ShaderSource::Wgsl(
                [
                    crate::distant::COVERAGE,
                    include_str!("shadow.wgsl"),
                    crate::distant::LOOSE,
                ]
                .concat()
                .into(),
            ),
        });
        let faces = &shared.faces;
        let pipeline = |overhead: bool, source: Source| {
            let far = source != Source::Vertices;
            let entry = match (overhead, far) {
                (false, false) => None,
                (false, true) => Some("fs_far"),
                (true, false) => Some("fs_near_overhead"),
                (true, true) => Some("fs_far_overhead"),
            };
            let layout = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
                label: Some("Shadow layout"),
                bind_group_layouts: &[
                    far.then_some(distant),
                    Some(&map_layout),
                    None,
                    (source == Source::Faces).then_some(faces),
                ],
                immediate_size: 0,
            });
            device.create_render_pipeline(&wgpu::RenderPipelineDescriptor {
                label: Some("Shadow pipeline"),
                layout: Some(&layout),
                vertex: wgpu::VertexState {
                    module: &shader,
                    entry_point: Some(source.entry(if overhead {
                        "vs_near_overhead"
                    } else {
                        "vs_near"
                    })),
                    compilation_options: Default::default(),
                    buffers: &source.buffers(),
                },
                fragment: entry.map(|entry| wgpu::FragmentState {
                    module: &shader,
                    entry_point: Some(entry),
                    compilation_options: Default::default(),
                    targets: &[],
                }),
                // Both sides block light: missing chunks leave open walls, and ceilings
                // count from above.
                primitive: wgpu::PrimitiveState::default(),
                depth_stencil: Some(wgpu::DepthStencilState {
                    format: FORMAT,
                    depth_write_enabled: Some(true),
                    depth_compare: Some(wgpu::CompareFunction::Less),
                    stencil: Default::default(),
                    bias: wgpu::DepthBiasState {
                        slope_scale: 1.5,
                        ..Default::default()
                    },
                }),
                multisample: Default::default(),
                multiview_mask: None,
                cache: None,
            })
        };
        let shader = crate::paint::shader(
            device,
            "Water from above",
            &[
                crate::distant::COVERAGE,
                include_str!("water.wgsl"),
                crate::distant::LOOSE,
            ]
            .concat(),
        );
        let water = |source: Source| {
            let far = source != Source::Vertices;
            let layout = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
                label: Some("Water layout"),
                bind_group_layouts: &[
                    far.then_some(distant),
                    Some(paint),
                    Some(&map_layout),
                    (source == Source::Faces).then_some(faces),
                ],
                immediate_size: 0,
            });
            device.create_render_pipeline(&wgpu::RenderPipelineDescriptor {
                label: Some("Water from above"),
                layout: Some(&layout),
                vertex: wgpu::VertexState {
                    module: &shader,
                    entry_point: Some(source.entry("vs_near")),
                    compilation_options: Default::default(),
                    buffers: &source.buffers(),
                },
                fragment: Some(wgpu::FragmentState {
                    module: &shader,
                    entry_point: Some(if far { "fs_far" } else { "fs_near" }),
                    compilation_options: Default::default(),
                    targets: &[Some(WATER_FORMAT.into())],
                }),
                primitive: wgpu::PrimitiveState::default(),
                depth_stencil: Some(wgpu::DepthStencilState {
                    format: FORMAT,
                    depth_write_enabled: Some(true),
                    depth_compare: Some(wgpu::CompareFunction::Less),
                    stencil: Default::default(),
                    bias: Default::default(),
                }),
                multisample: Default::default(),
                multiview_mask: None,
                cache: None,
            })
        };
        let pair = [Source::Vertices, Source::Faces];
        Self {
            water: pair.map(water),
            #[cfg(diagnostics)]
            loose: crate::distant::loose::wanted(),
            #[cfg(diagnostics)]
            loose_pipelines: [
                pipeline(false, Source::Loose),
                pipeline(true, Source::Loose),
                water(Source::Loose),
            ],
            water_views,
            eye_liquid: None,
            depths: [0.0; 3],
            free: [f32::MAX, 0.0],
            sun: pair.map(|source| pipeline(false, source)),
            overhead: pair.map(|source| pipeline(true, source)),
            layout,
            group,
            uniform,
            maps,
            plan: Plan::default(),
            evening: Evening::default(),
            due: [false; MAPS + 1],
            lasting: false,
            glow,
            glows: false,
            #[cfg(test)]
            nudge: [0.0; 2],
        }
    }

    /// Call this after land has appeared, changed or gone.
    pub fn changed(&mut self) {
        self.plan.changed();
        self.evening.drawn = false;
    }

    /// Without blocks that give back the last sunlight, no map for it is ever drawn.
    pub fn set_lasting(&mut self, lasting: bool) {
        self.lasting = lasting;
    }

    /// Without glowing blocks nearby, the shaders skip looking for their light.
    pub fn set_glowing(&mut self, glows: bool) {
        self.glows = glows;
    }

    pub fn set_liquid(&mut self, liquid: Option<glow::Liquid>) {
        self.eye_liquid = liquid;
    }

    /// Whether clouds come before all fog for an eye at some height. Water is fog too.
    pub fn clouds_first(&self, mood: &Mood, height: f32) -> bool {
        self.eye_liquid.is_none() && height > mood.heights.slabs()[RAIN].base
    }

    /// Tells how far chunks, heights of the ground and all land reach. While these are 0, as
    /// without distant terrain, every place counts as open.
    pub fn set_depths(&mut self, depths: [f32; 3]) {
        self.depths = depths;
    }

    /// Tells that no ground is higher than the first value, and that all chunks are drawn up
    /// to the second distance from the eye, in blocks. The shaders then skip looking for
    /// cover and for the end of the chunks where there can be none.
    pub fn set_free(&mut self, free: [f32; 2]) {
        self.free = free;
    }

    /// Replaces the light of glowing blocks in one chunk.
    pub fn set_brick(&self, queue: &crate::gpu::Queue, key: [i32; 3], brick: &Brick) {
        let side = CHUNK_SIDE as u32;
        let [x, y, z] = glow::slot(key).map(|v| v * side);
        let parts = [
            bytemuck::cast_slice(&brick.light),
            bytemuck::cast_slice(&brick.toward),
        ];
        for (texture, bytes) in self.glow.iter().zip(parts) {
            queue.write_texture(
                wgpu::TexelCopyTextureInfo {
                    // Blocks lie in rows along X, then Z, then Y.
                    origin: wgpu::Origin3d { x, y: z, z: y },
                    ..texture.as_image_copy()
                },
                bytes,
                wgpu::TexelCopyBufferLayout {
                    offset: 0,
                    bytes_per_row: Some(side * 4),
                    rows_per_image: Some(side),
                },
                wgpu::Extent3d {
                    width: side,
                    height: side,
                    depth_or_array_layers: side,
                },
            );
        }
    }

    pub fn prepare(&mut self, queue: &crate::gpu::Queue, mood: &Mood, view: &View) {
        let View { eye, ahead, .. } = *view;
        let [right, up] = view.sides();
        let last_light = if self.lasting {
            mood.afterglow
        } else {
            Vec3::ZERO
        };
        let due = self.plan.step(maps(eye, ahead, mood.toward));
        self.due[..MAPS].copy_from_slice(&due);
        self.due[LAST] = self.evening.step(last_map(eye), last_light != Vec3::ZERO);
        for (matrix, map) in self.matrices().iter().zip(&self.maps) {
            queue.write_buffer(
                &map.matrix,
                0,
                bytemuck::cast_slice(&matrix.to_cols_array()),
            );
        }
        let [chunks, ground, land] = self.depths;
        let slabs = mood.heights.slabs();
        let order = clouds::order(slabs, eye.y);
        let order = [order.up, order.down, 0].map(|v| v as f32);
        let flicker = mood.flicker;
        let bolt = flicker.light * f32::from(u8::from(mood.rises));
        // Eyes that are used to the dark must not make lava blinding.
        let adapted = (sky::DAYLIGHT / mood.exposure).powf(0.9);
        let uniform = Uniform {
            maps: self.plan.matrices.map(|matrix| matrix.to_cols_array()),
            texels: SUN_BOXES.map(|half| half * 2.0 / SIDE as f32),
            eye: eye.extend(adapted).to_array(),
            toward: mood.toward.extend(0.0).to_array(),
            sun: mood.sun.extend(0.0).to_array(),
            sky: mood.sky.extend(0.0).to_array(),
            ground: mood.ground.extend(0.0).to_array(),
            dark: mood.dark.extend(0.0).to_array(),
            horizon: mood.horizon.extend(0.0).to_array(),
            zenith: mood.zenith.extend(0.0).to_array(),
            body: mood.body.extend(mood.moon).to_array(),
            heaven: [
                mood.covered,
                mood.stars,
                mood.seconds,
                f32::from(self.glows),
            ],
            weather: [mood.fog, mood.rain, mood.flash, mood.bolt],
            // The maps end this far towards the sun, even if there is more land.
            deep: [
                chunks,
                ground,
                (land * 0.8).min(DEPTH * 0.8),
                sky::DAYLIGHT / mood.exposure,
            ],
            free: [self.free[0], self.free[1], 0.0, 0.0],
            rays: [ahead, right, up].map(|ray| ray.extend(0.0).to_array()),
            liquid: self.eye_liquid.map_or([0.0; 4], |liquid| {
                liquid
                    .color
                    .extend(if liquid.emissive { -1.0 } else { 1.0 })
                    .to_array()
            }),
            layers: std::array::from_fn(|i| {
                let clouds::Slab { base, top } = slabs[i];
                [base, top - base, mood.clouds[i], clouds::SQUARES[i]]
            }),
            drifts: std::array::from_fn(|i| {
                let [x, z] = clouds::drift(i, mood.seconds);
                [x, z, order[i], 0.0]
            }),
            storm: [
                eye.x + flicker.away.x,
                eye.z + flicker.away.z,
                flicker.light,
                bolt,
            ],
            last_map: self.evening.matrix.to_cols_array(),
            last_toward: sky::last_toward()
                .extend(LAST_BOX * 2.0 / SIDE as f32)
                .to_array(),
            last_light: (last_light * adapted).extend(0.0).to_array(),
        };
        #[cfg(test)]
        let uniform = self.nudged(uniform);
        queue.write_buffer(&self.uniform, 0, bytemuck::bytes_of(&uniform));
    }

    /// Looks up the shadows of the sun beside their place. How they change shows where their edges
    /// may be if a map moves by that much.
    #[cfg(test)]
    fn nudged(&self, mut uniform: Uniform) -> Uniform {
        let [x, y] = self.nudge.map(|texels| texels * 2.0 / SIDE as f32);
        let suns = &mut uniform.maps[..OVERHEAD];
        for map in suns.iter_mut().chain([&mut uniform.last_map]) {
            let beside = Mat4::from_translation(Vec3::new(x, y, 0.0));
            *map = (beside * Mat4::from_cols_array(map)).to_cols_array();
        }
        uniform
    }

    /// Draws every map again in the next frame. From then on, the order in which they take turns
    /// no longer depends on how the land was loaded.
    #[cfg(test)]
    pub fn restart(&mut self) {
        (self.plan, self.evening) = (Plan::default(), Evening::default());
    }

    /// Where each map was when it was last drawn.
    fn matrices(&self) -> [Mat4; MAPS + 1] {
        std::array::from_fn(|i| {
            self.plan
                .matrices
                .get(i)
                .copied()
                .unwrap_or(self.evening.matrix)
        })
    }

    /// Draws what blocks the light into the maps that need it: first what uses `Vertex` alone, then
    /// distant terrain, which binds its own group 0. Water, which only colors the light, has a
    /// map of its own.
    pub fn cast(
        &self,
        recorder: Recorder<'_>,
        paint: &crate::gpu::BindGroup,
        mut near: impl FnMut(&mut crate::gpu::RenderPass<'_>, &Reach),
        mut far: impl FnMut(&mut crate::gpu::RenderPass<'_>, &Reach),
    ) {
        let matrices = self.matrices();
        for (i, map) in self.maps.iter().enumerate().filter(|(i, _)| self.due[*i]) {
            let mut pass = recorder
                .encoder
                .begin_render_pass(&wgpu::RenderPassDescriptor {
                    label: Some("Shadow"),
                    color_attachments: &[],
                    depth_stencil_attachment: Some(wgpu::RenderPassDepthStencilAttachment {
                        view: &map.view,
                        depth_ops: Some(wgpu::Operations {
                            load: wgpu::LoadOp::Clear(1.0),
                            store: wgpu::StoreOp::Store,
                        }),
                        stencil_ops: None,
                    }),
                    timestamp_writes: None,
                    occlusion_query_set: None,
                    multiview_mask: None,
                });
            let reach = Reach::new(matrices[i], i < STEADY, false);
            let [solid, distant] = if i == OVERHEAD {
                &self.overhead
            } else {
                &self.sun
            };
            pass.set_bind_group(1, &map.group, &[]);
            pass.set_pipeline(solid);
            near(&mut pass, &reach);
            pass.set_pipeline(distant);
            #[cfg(diagnostics)]
            if self.loose {
                pass.set_pipeline(&self.loose_pipelines[usize::from(i == OVERHEAD)]);
            }
            far(&mut pass, &reach);
        }
        if !self.due[OVERHEAD] {
            return;
        }
        let [color, height] = &self.water_views;
        let mut pass = recorder
            .encoder
            .begin_render_pass(&wgpu::RenderPassDescriptor {
                label: Some("Water from above"),
                color_attachments: &[Some(wgpu::RenderPassColorAttachment {
                    view: color,
                    depth_slice: None,
                    resolve_target: None,
                    ops: wgpu::Operations {
                        load: wgpu::LoadOp::Clear(wgpu::Color::TRANSPARENT),
                        store: wgpu::StoreOp::Store,
                    },
                })],
                depth_stencil_attachment: Some(wgpu::RenderPassDepthStencilAttachment {
                    view: height,
                    depth_ops: Some(wgpu::Operations {
                        load: wgpu::LoadOp::Clear(1.0),
                        store: wgpu::StoreOp::Store,
                    }),
                    stencil_ops: None,
                }),
                timestamp_writes: None,
                occlusion_query_set: None,
                multiview_mask: None,
            });
        let reach = Reach::new(self.plan.matrices[OVERHEAD], false, true);
        pass.set_bind_group(1, paint, &[]);
        pass.set_bind_group(2, &self.maps[OVERHEAD].group, &[]);
        pass.set_pipeline(&self.water[0]);
        near(&mut pass, &reach);
        pass.set_pipeline(&self.water[1]);
        #[cfg(diagnostics)]
        if self.loose {
            pass.set_pipeline(&self.loose_pipelines[2]);
        }
        far(&mut pass, &reach);
    }
}

#[cfg(test)]
#[path = "light_tests.rs"]
mod tests;
