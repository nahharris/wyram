//! Sunlight. The land is drawn once more for each shadow map: four boxes seen from the
//! sun, each larger and coarser than the one before, and one seen from straight above
//! that tells how much of the sky a place sees. `light.wgsl` reads them for every pixel.
use glam::{Mat4, Vec2, Vec3, Vec4};

use crate::Recorder;
use crate::clouds::{self, LAYERS, RAIN};
use crate::glow::{self, Brick};
use crate::sky::{self, Mood};
use crate::world::Vertex;
use wyram_core::CHUNK_SIDE;

mod plan;
use plan::{Frame, MAPS, Patch, Plan, SQUARE, SQUARES, STEADY, Squares};

const SIDE: u32 = 2048;
const _: () = assert!(SIDE == SQUARE * SQUARES as u32);
/// Half the width of each box seen from the sun, in blocks.
const SUN_BOXES: [f32; 4] = [24.0, 90.0, 350.0, 1600.0];
// Keep the original maps through radius 11. Above that, double the extent so water
// texels still line up with blocks. Even 19 chunks (18 retained plus the eye chunk)
// and 16 blocks of snapping fit before skylight starts fading at 80% of the half-width.
const OVERHEAD_BOX: f32 = 256.0;
/// The map seen from above comes after those seen from the sun.
const OVERHEAD: usize = SUN_BOXES.len();
const _: () = assert!(MAPS == OVERHEAD + 1);
/// One more map comes after them, seen from the sun of the last hour of the day. Only blocks that
/// give its light back at dusk need it, so it is drawn at no other time. This is half its width.
/// A texel is as wide as a pixel of a block.
const LAST_BOX: f32 = 128.0;
/// The nearest maps keep their land and move in steps of this many texels. The part of them
/// that pixels use moves on texel by texel inside. It ends 30 texels before the edge of a map,
/// which leaves room for half a step and for pixels that look three texels beside their place.
const STRIDE: f32 = 32.0;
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

/// Turns the world into the space of each map. Maps that keep their land move in longer steps.
fn maps(eye: Vec3, ahead: Vec3, toward: Vec3, near: i32, kept: bool) -> [Mat4; MAPS] {
    let sun = Mat4::look_to_rh(Vec3::ZERO, -toward, Vec3::Y);
    let down = Mat4::look_to_rh(Vec3::ZERO, Vec3::NEG_Y, Vec3::Z);
    std::array::from_fn(|i| {
        let texels = match i < STEADY {
            true if kept => STRIDE,
            true => 1.0,
            false => 64.0,
        };
        if let Some(half) = SUN_BOXES.get(i) {
            let center = eye + ahead * half * 0.6;
            return fitted(sun, center, *half, texels, [DEPTH; 2]);
        }
        let half = if near > 11 {
            OVERHEAD_BOX * 2.0
        } else {
            OVERHEAD_BOX
        };
        fitted(down, eye, half, texels, [CEILING, DEPTH])
    })
}

/// How far the part of each map that pixels use lies beside its middle, as a share of its width.
/// A map that keeps its land waits for a whole step, and this part goes on texel by texel as if
/// the map had followed. So shadows change from one map to the next where they always did.
fn asides(drawn: &[Mat4; MAPS], eye: Vec3, ahead: Vec3, toward: Vec3) -> [[f32; 4]; OVERHEAD] {
    // How far chunks are loaded only matters for the map from above.
    let smooth = maps(eye, ahead, toward, 0, false);
    std::array::from_fn(|map| {
        if map >= STEADY {
            return [0.0; 4];
        }
        let aside = smooth[map].project_point3(eye) - drawn[map].project_point3(eye);
        [aside.x * 0.5, aside.y * -0.5, 0.0, 0.0]
    })
}

/// The box around some places, if there are any.
pub fn around(places: impl Iterator<Item = [f32; 3]>) -> Option<[Vec3; 2]> {
    places.map(Vec3::from).fold(None, |around, place| {
        let [low, high] = around.unwrap_or([place; 2]);
        Some([low.min(place), high.max(place)])
    })
}

/// The texels of a map that a box in the world can fall on, with one more around them.
fn patch(map: Mat4, [low, high]: [Vec3; 2]) -> Option<Patch> {
    Reach::new(map, false, false).patch(low, high)
}

/// The texels between two places in a map, which run from -1 to 1, with one more around them.
fn texels(low: Vec2, high: Vec2) -> Option<Patch> {
    let texel = |x: f32, y: f32| (Vec2::new(x, -y) * 0.5 + 0.5) * SIDE as f32;
    let (first, last) = (texel(low.x, high.y), texel(high.x, low.y));
    let side = Vec2::splat(SIDE as f32);
    let first = (first.floor() - 1.0).clamp(Vec2::ZERO, side);
    let last = (last.ceil() + 1.0).clamp(Vec2::ZERO, side);
    (first.cmplt(last).all() && first.is_finite() && last.is_finite()).then(|| Patch {
        low: first.to_array().map(|v| v as u32),
        high: last.to_array().map(|v| v as u32),
    })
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
    /// Whether the land is drawn now.
    pub land: bool,
    /// Whether things that move are drawn now.
    pub moving: bool,
    /// Whether it shows clear blocks instead of solid ones.
    pub clear: bool,
    /// Whether land enters the map from near to far as the light sees it.
    ordered: bool,
    /// The squares of the map that are drawn. The others already show the land.
    squares: Squares,
}

impl Reach {
    fn new(map: Mat4, moving: bool, clear: bool) -> Self {
        let rows = map.transpose();
        Self {
            rows: [rows.x_axis, rows.y_axis, rows.z_axis],
            land: true,
            moving,
            clear,
            ordered: true,
            squares: Squares::ALL,
        }
    }

    /// The texels of the map that a box can fall on, with one more around them.
    fn patch(&self, low: Vec3, high: Vec3) -> Option<Patch> {
        let (center, half) = (((low + high) / 2.0).extend(1.0), (high - low) / 2.0);
        let [x, y] = [self.rows[0], self.rows[1]].map(|row| {
            let reach = row.truncate().abs().dot(half);
            (row.dot(center) - reach, row.dot(center) + reach)
        });
        texels(Vec2::new(x.0, y.0), Vec2::new(x.1, y.1))
    }

    /// The squares of the map that a box can fall on.
    fn squares(&self, low: [f32; 3], high: [f32; 3]) -> Squares {
        if !self.touches(low, high) {
            return Squares::NONE;
        }
        let patch = self.patch(low.into(), high.into());
        patch.map_or(Squares::ALL, Squares::under)
    }

    /// Whether a box can fall on what is drawn.
    fn draws(&self, low: [f32; 3], high: [f32; 3]) -> bool {
        let drawn = |patch| self.squares.hold_part_of(patch);
        self.touches(low, high)
            && (self.squares == Squares::ALL
                || self.patch(low.into(), high.into()).is_none_or(drawn))
    }

    /// The things whose boxes fall on what is drawn, those nearest to the light first. What they hide
    /// is then never drawn.
    pub fn nearest_first<T>(&self, things: impl Iterator<Item = ([[f32; 3]; 2], T)>) -> Vec<T> {
        let depth = self.rows[2];
        let mut held: Vec<_> = things
            .filter(|([low, high], _)| self.draws(*low, *high))
            .map(|([low, high], thing)| {
                let (low, high) = (Vec3::from(low), Vec3::from(high));
                let nearest = depth.dot(((low + high) / 2.0).extend(1.0))
                    - depth.truncate().abs().dot((high - low) / 2.0);
                (nearest, thing)
            })
            .collect();
        if self.ordered {
            held.sort_by(|a, b| a.0.total_cmp(&b.0));
        }
        held.into_iter().map(|(_, thing)| thing).collect()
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
    /// How far the part of each of these maps that pixels use lies beside its middle.
    asides: [[f32; 4]; OVERHEAD],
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
    wind: [f32; 4],
    origin: [f32; 4],
    field: [[f32; 4]; 64],
    water_grid: [[u32; 4]; 256],
    strike: [f32; 4],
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
    plan: Plan<Mat4>,
    /// What this frame draws.
    frame: Frame,
    /// How far the part of each map from the sun that pixels use lies beside its middle.
    asides: [[f32; 4]; OVERHEAD],
    /// The land of the nearest maps without anything that moves, and a group to read each.
    kept: Vec<(crate::gpu::TextureView, crate::gpu::BindGroup)>,
    /// All layers of the maps and of the kept land, to copy the one into the other.
    textures: [crate::gpu::Texture; 2],
    restore: crate::gpu::RenderPipeline,
    /// Empties a part of a map before its land is drawn again.
    empty: crate::gpu::RenderPipeline,
    evening: Evening,
    evening_due: bool,
    /// A box around all things that move and throw a shadow.
    moving: Option<[Vec3; 2]>,
    /// Whether any block gives back the last sunlight of the day.
    lasting: bool,
    /// Light from blocks that glow, and where it comes from.
    glow: [crate::gpu::Texture; 2],
    glows: bool,
    /// For things made of `Vertex` alone, for solid chunks and for distant terrain.
    sun: [crate::gpu::RenderPipeline; 3],
    overhead: [crate::gpu::RenderPipeline; 3],
    /// For clear faces of chunks and for distant terrain.
    water: [crate::gpu::RenderPipeline; 2],
    /// Whether solid chunks are made of `Vertex` too.
    #[cfg(any(test, diagnostics))]
    pub loose_chunks: bool,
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
    near: i32,
    /// The highest ground, and how far all chunks around the eye are drawn, in blocks.
    free: [f32; 2],
    /// Whether the nearest maps keep their land while nothing changes it. Without it they draw it
    /// in every frame and move texel by texel, as before. Set it before the first frame.
    #[cfg(diagnostics)]
    pub keeping: bool,
    /// Whether maps that stay in place draw only the squares in which land has changed. Without it
    /// they draw everything again.
    #[cfg(diagnostics)]
    pub parts: bool,
    /// Whether land enters the maps from near to far. Without it, the order is that of a hash map.
    #[cfg(diagnostics)]
    pub ordered: bool,
    /// Leaves out what keeps the nearest maps up to date, so that tests see whether a shadow
    /// that stays behind would be found.
    #[cfg(test)]
    pub forgetful: bool,
    /// How many times a map has drawn only a part of its land.
    #[cfg(test)]
    pub drawn_parts: std::cell::Cell<usize>,
    /// How far beside their place the shadows of the sun are looked up, in texels of each map.
    #[cfg(test)]
    pub nudge: [f32; 2],
}

/// Where a pipeline that draws from the light finds the corners of faces.
#[derive(Clone, Copy, PartialEq)]
enum Source {
    Vertices,
    /// Solid chunks keep whole faces, see `chunk_faces.rs`.
    Chunks,
    /// Tiles of distant terrain do too, see `distant/packed.rs`.
    Tiles,
    #[cfg(diagnostics)]
    Loose,
}

impl Source {
    /// Whether this is distant terrain, which gives way to chunks.
    fn far(self) -> bool {
        !matches!(self, Self::Vertices | Self::Chunks)
    }

    /// Where the shader starts, with these for vertices and chunks.
    fn entry(self, [vertices, chunks]: [&'static str; 2]) -> &'static str {
        match self {
            Self::Vertices => vertices,
            Self::Chunks => chunks,
            Self::Tiles => "vs_far",
            #[cfg(diagnostics)]
            Self::Loose => "vs_loose",
        }
    }

    fn buffers(self) -> Vec<Option<wgpu::VertexBufferLayout<'static>>> {
        match self {
            Self::Vertices => vec![Some(Vertex::layout())],
            Self::Chunks | Self::Tiles => Vec::new(),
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
            usage: wgpu::TextureUsages::RENDER_ATTACHMENT
                | wgpu::TextureUsages::TEXTURE_BINDING
                | wgpu::TextureUsages::COPY_DST
                | if cfg!(test) {
                    wgpu::TextureUsages::COPY_SRC
                } else {
                    wgpu::TextureUsages::empty()
                },
            view_formats: &[],
        });
        let kept_land = device.create_texture(&wgpu::TextureDescriptor {
            label: Some("Kept shadows"),
            size: wgpu::Extent3d {
                width: SIDE,
                height: SIDE,
                depth_or_array_layers: STEADY as u32,
            },
            mip_level_count: 1,
            sample_count: 1,
            dimension: wgpu::TextureDimension::D2,
            format: FORMAT,
            usage: wgpu::TextureUsages::RENDER_ATTACHMENT
                | wgpu::TextureUsages::TEXTURE_BINDING
                | wgpu::TextureUsages::COPY_SRC,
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
        let kept_layout = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
            label: Some("Kept shadow layout"),
            entries: &[wgpu::BindGroupLayoutEntry {
                binding: 0,
                visibility: wgpu::ShaderStages::FRAGMENT,
                ty: wgpu::BindingType::Texture {
                    sample_type: wgpu::TextureSampleType::Depth,
                    view_dimension: wgpu::TextureViewDimension::D2,
                    multisampled: false,
                },
                count: None,
            }],
        });
        let kept = (0..STEADY as u32)
            .map(|layer| {
                let view = kept_land.create_view(&wgpu::TextureViewDescriptor {
                    dimension: Some(wgpu::TextureViewDimension::D2),
                    base_array_layer: layer,
                    array_layer_count: Some(1),
                    ..Default::default()
                });
                let group = device.create_bind_group(&wgpu::BindGroupDescriptor {
                    label: Some("Kept shadow"),
                    layout: &kept_layout,
                    entries: &[wgpu::BindGroupEntry {
                        binding: 0,
                        resource: wgpu::BindingResource::TextureView(&view),
                    }],
                });
                (view, group)
            })
            .collect();
        let [restore, empty] = {
            let shader = device.create_shader_module(wgpu::ShaderModuleDescriptor {
                label: Some("Kept shadow shader"),
                source: wgpu::ShaderSource::Wgsl(include_str!("kept.wgsl").into()),
            });
            [Some("fs_main"), None].map(|entry| {
                let group = entry.map(|_| &kept_layout);
                let layout = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
                    label: Some("Kept shadow layout"),
                    bind_group_layouts: &[group],
                    immediate_size: 0,
                });
                device.create_render_pipeline(&wgpu::RenderPipelineDescriptor {
                    label: Some("Kept shadow pipeline"),
                    layout: Some(&layout),
                    vertex: wgpu::VertexState {
                        module: &shader,
                        entry_point: Some(if entry.is_some() {
                            "vs_main"
                        } else {
                            "vs_empty"
                        }),
                        compilation_options: Default::default(),
                        buffers: &[],
                    },
                    fragment: entry.map(|entry| wgpu::FragmentState {
                        module: &shader,
                        entry_point: Some(entry),
                        compilation_options: Default::default(),
                        targets: &[],
                    }),
                    primitive: wgpu::PrimitiveState::default(),
                    // Whatever was drawn there gives way to the kept land, or to nothing.
                    depth_stencil: Some(wgpu::DepthStencilState {
                        format: FORMAT,
                        depth_write_enabled: Some(true),
                        depth_compare: Some(wgpu::CompareFunction::Always),
                        stencil: Default::default(),
                        bias: Default::default(),
                    }),
                    multisample: Default::default(),
                    multiview_mask: None,
                    cache: None,
                })
            })
        };
        let shader = device.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: Some("Shadow shader"),
            source: wgpu::ShaderSource::Wgsl(
                [
                    crate::distant::COVERAGE,
                    include_str!("chunk_faces.wgsl"),
                    include_str!("shadow.wgsl"),
                    crate::distant::LOOSE,
                ]
                .concat()
                .into(),
            ),
        });
        let faces = &shared.faces;
        let packed = [Source::Chunks, Source::Tiles];
        let pipeline = |overhead: bool, source: Source| {
            let far = source.far();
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
                    packed.contains(&source).then_some(faces),
                ],
                immediate_size: 0,
            });
            device.create_render_pipeline(&wgpu::RenderPipelineDescriptor {
                label: Some("Shadow pipeline"),
                layout: Some(&layout),
                vertex: wgpu::VertexState {
                    module: &shader,
                    entry_point: Some(source.entry(if overhead {
                        ["vs_near_overhead", "vs_chunk_overhead"]
                    } else {
                        ["vs_near", "vs_chunk"]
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
        // Only clear faces are drawn here, and those of chunks keep whole corners.
        let water = |source: Source| {
            let far = source.far();
            let layout = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
                label: Some("Water layout"),
                bind_group_layouts: &[
                    far.then_some(distant),
                    Some(paint),
                    Some(&map_layout),
                    packed.contains(&source).then_some(faces),
                ],
                immediate_size: 0,
            });
            device.create_render_pipeline(&wgpu::RenderPipelineDescriptor {
                label: Some("Water from above"),
                layout: Some(&layout),
                vertex: wgpu::VertexState {
                    module: &shader,
                    entry_point: Some(source.entry(["vs_near"; 2])),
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
        let all = [Source::Vertices, Source::Chunks, Source::Tiles];
        Self {
            water: [Source::Vertices, Source::Tiles].map(water),
            #[cfg(any(test, diagnostics))]
            loose_chunks: crate::quads::loose_wanted(),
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
            near: 0,
            free: [f32::MAX, 0.0],
            sun: all.map(|source| pipeline(false, source)),
            overhead: all.map(|source| pipeline(true, source)),
            layout,
            group,
            uniform,
            maps,
            plan: Plan::new(Mat4::IDENTITY),
            frame: Frame::NOTHING,
            asides: [[0.0; 4]; OVERHEAD],
            kept,
            textures: [texture, kept_land],
            restore,
            empty,
            evening: Evening::default(),
            evening_due: false,
            moving: None,
            lasting: false,
            glow,
            glows: false,
            #[cfg(diagnostics)]
            ordered: true,
            #[cfg(diagnostics)]
            parts: true,
            #[cfg(diagnostics)]
            keeping: true,
            #[cfg(test)]
            nudge: [0.0; 2],
            #[cfg(test)]
            forgetful: false,
            #[cfg(test)]
            drawn_parts: Default::default(),
        }
    }

    /// Call this after land in a box has appeared, changed or gone. Only the maps that hold it draw
    /// their land again, and only in the squares that it can fall on.
    pub fn changed(&mut self, low: [f32; 3], high: [f32; 3]) {
        #[cfg(test)]
        if self.forgetful {
            return;
        }
        let (keeps, parts) = (self.keeps(), self.parts());
        let holds = |map: &Mat4| {
            let squares = Reach::new(*map, false, false).squares(low, high);
            if !keeps || !parts && !squares.is_empty() {
                Squares::ALL
            } else {
                squares
            }
        };
        self.plan.changed(holds);
        self.evening.drawn &= holds(&self.evening.matrix).is_empty();
    }

    /// Call this when a frame was prepared and then not drawn. The maps were told to move and
    /// have not, so all of them are drawn again.
    pub fn missed(&mut self) {
        self.plan.missed();
        self.evening.drawn = false;
    }

    /// Whether the nearest maps keep their land while nothing changes it.
    fn keeps(&self) -> bool {
        #[cfg(diagnostics)]
        return self.keeping;
        #[cfg(not(diagnostics))]
        true
    }

    /// Whether maps that stay in place draw only what has changed.
    fn parts(&self) -> bool {
        #[cfg(diagnostics)]
        return self.parts;
        #[cfg(not(diagnostics))]
        true
    }

    /// Tells where the things are that move and throw a shadow: a box around all of them, if
    /// there are any. Only what lies in it is drawn into the nearest maps in every frame.
    pub fn set_moving(&mut self, around: Option<[Vec3; 2]>) {
        self.moving = around;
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
    pub fn set_depths(&mut self, near: i32, depths: [f32; 3]) {
        self.near = near;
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
        let kept = self.keeps();
        let wanted = maps(eye, ahead, mood.toward, self.near, kept);
        // The nearest maps are where they should be in every frame.
        let moving = self.moving;
        let patches =
            std::array::from_fn(|map| moving.and_then(|around| patch(wanted[map], around)));
        self.frame = self.plan.step(wanted, patches, kept);
        #[cfg(test)]
        if self.forgetful {
            self.frame.restore = [None; STEADY];
        }
        self.asides = asides(&self.plan.places, eye, ahead, mood.toward);
        self.evening_due = self.evening.step(last_map(eye), last_light != Vec3::ZERO);
        for (matrix, map) in self.matrices().iter().zip(&self.maps) {
            queue.write_buffer(
                &map.matrix,
                0,
                bytemuck::cast_slice(&matrix.to_cols_array()),
            );
        }
        let [chunks, ground, land] = self.depths;
        let mut slabs = mood.heights.slabs();
        // Mature towers fill most of the gap, while their tops stay below
        // the next deck. Layer ordering and proximity mist use the same slab.
        for i in 0..LAYERS - 1 {
            let room = (slabs[i + 1].base - slabs[i].top).max(0.);
            slabs[i].top += room * 0.85 * mood.tower.clamp(0., 1.);
        }
        let order = clouds::order(slabs, eye.y);
        let order = [order.up, order.down, 0].map(|v| v as f32);
        let flicker = mood.flicker;
        let bolt = flicker.light * f32::from(u8::from(mood.rises));
        // Eyes that are used to the dark must not make lava blinding.
        let adapted = (sky::DAYLIGHT / mood.exposure).powf(0.9);
        let uniform = Uniform {
            maps: self.plan.places.map(|matrix| matrix.to_cols_array()),
            texels: SUN_BOXES.map(|half| half * 2.0 / SIDE as f32),
            asides: self.asides,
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
            origin: mood.origin,
            wind: mood.wind,
            field: mood.field,
            water_grid: mood.water_grid,
            strike: mood.strike.map_or([0.; 4], |[x, y, z]| [x, y, z, 1.]),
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
                let [x, z] = mood.drift[i];
                [x, z, order[i], 0.0]
            }),
            storm: [
                mood.cloud_flash.map_or(eye.x + flicker.away.x, |p| p[0]),
                mood.cloud_flash.map_or(eye.z + flicker.away.z, |p| p[2]),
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

    /// The depth of every texel of every map.
    #[cfg(test)]
    pub fn depths_of_maps(
        &self,
        device: &crate::gpu::Device,
        queue: &crate::gpu::Queue,
    ) -> Vec<Vec<u32>> {
        let extent = wgpu::Extent3d {
            width: SIDE,
            height: SIDE,
            depth_or_array_layers: 1,
        };
        let copy = |layer| {
            let buffer = device.create_buffer(&wgpu::BufferDescriptor {
                label: Some("Depths of a map"),
                size: u64::from(SIDE * SIDE * 4),
                usage: wgpu::BufferUsages::COPY_DST | wgpu::BufferUsages::MAP_READ,
                mapped_at_creation: false,
            });
            let mut encoder = device.create_command_encoder(&Default::default());
            encoder.copy_texture_to_buffer(
                wgpu::TexelCopyTextureInfo {
                    origin: wgpu::Origin3d {
                        x: 0,
                        y: 0,
                        z: layer,
                    },
                    ..self.textures[0].as_image_copy()
                },
                wgpu::TexelCopyBufferInfo {
                    buffer: &buffer,
                    layout: wgpu::TexelCopyBufferLayout {
                        offset: 0,
                        bytes_per_row: Some(SIDE * 4),
                        rows_per_image: None,
                    },
                },
                extent,
            );
            queue.submit([encoder.finish()]);
            buffer.slice(..).map_async(wgpu::MapMode::Read, |_| {});
            device.poll(wgpu::PollType::wait_indefinitely()).unwrap();
            let bytes = buffer.slice(..).get_mapped_range().unwrap();
            bytemuck::cast_slice(&bytes).to_vec()
        };
        (0..MAPS as u32).map(copy).collect()
    }

    /// Draws every map again in the next frame. From then on, the order in which they take turns
    /// no longer depends on how the land was loaded.
    #[cfg(test)]
    pub fn restart(&mut self) {
        (self.plan, self.evening) = (Plan::new(Mat4::IDENTITY), Evening::default());
    }

    /// Where each map was when it was last drawn.
    fn matrices(&self) -> [Mat4; MAPS + 1] {
        std::array::from_fn(|i| {
            self.plan
                .places
                .get(i)
                .copied()
                .unwrap_or(self.evening.matrix)
        })
    }

    fn reach(&self, map: Mat4, moving: bool, clear: bool) -> Reach {
        Reach {
            #[cfg(diagnostics)]
            ordered: self.ordered,
            ..Reach::new(map, moving, clear)
        }
    }

    /// Draws what blocks the light into the maps that need it: first solid chunks, then what moves,
    /// then distant terrain, which binds its own group 0. Water, which only colors the light, has a
    /// map of its own. Where only some squares are due, they are emptied, and all land that can fall
    /// on them is drawn. Its shadow in the other squares is there already, and a map holds the same
    /// whether a face is drawn once or twice. A nearest map draws its land into a layer that it
    /// keeps. The map itself starts from a copy of that, and in every frame gets back the part where
    /// things that move were drawn the last time, before they are drawn again.
    pub fn cast(
        &self,
        recorder: Recorder<'_>,
        paint: &crate::gpu::BindGroup,
        mut near: impl FnMut(&mut crate::gpu::RenderPass<'_>, &Reach),
        mut far: impl FnMut(&mut crate::gpu::RenderPass<'_>, &Reach),
    ) {
        let matrices = self.matrices();
        let encoder = recorder.encoder;
        for (i, map) in self.maps.iter().enumerate() {
            let evening = if self.evening_due {
                Squares::ALL
            } else {
                Squares::NONE
            };
            let squares = self.frame.land.get(i).copied().unwrap_or(evening);
            let land = !squares.is_empty();
            let kept = self.kept.get(i).filter(|_| self.keeps());
            let reach = Reach {
                squares,
                ..self.reach(matrices[i], i < STEADY && kept.is_none(), false)
            };
            let within = |pass: &mut crate::gpu::RenderPass<'_>, Patch { low, high }: Patch| {
                pass.set_scissor_rect(low[0], low[1], high[0] - low[0], high[1] - low[1]);
            };
            let [loose, solid, distant] = if i == OVERHEAD {
                &self.overhead
            } else {
                &self.sun
            };
            if land {
                let view = kept.map_or(&map.view, |(view, _)| view);
                let whole = squares == Squares::ALL;
                let load = if whole {
                    wgpu::LoadOp::Clear(1.0)
                } else {
                    wgpu::LoadOp::Load
                };
                let mut pass = shadow_pass(encoder, view, load);
                if !whole {
                    #[cfg(test)]
                    self.drawn_parts.update(|parts| parts + 1);
                    pass.set_pipeline(&self.empty);
                    for patch in squares.patches() {
                        within(&mut pass, patch);
                        pass.draw(0..3, 0..1);
                    }
                    pass.set_scissor_rect(0, 0, SIDE, SIDE);
                }
                pass.set_bind_group(1, &map.group, &[]);
                pass.set_pipeline(solid);
                #[cfg(any(test, diagnostics))]
                if self.loose_chunks {
                    pass.set_pipeline(loose);
                }
                let part = |land| Reach {
                    land,
                    moving: !land,
                    ..reach
                };
                near(&mut pass, &part(true));
                if reach.moving {
                    pass.set_pipeline(loose);
                    near(&mut pass, &part(false));
                }
                pass.set_pipeline(distant);
                #[cfg(diagnostics)]
                if self.loose {
                    pass.set_pipeline(&self.loose_pipelines[usize::from(i == OVERHEAD)]);
                }
                far(&mut pass, &reach);
            }
            let Some((_, group)) = kept else {
                continue;
            };
            if land {
                fn layer(texture: &crate::gpu::Texture, z: u32) -> wgpu::TexelCopyTextureInfo<'_> {
                    wgpu::TexelCopyTextureInfo {
                        origin: wgpu::Origin3d { x: 0, y: 0, z },
                        ..texture.as_image_copy()
                    }
                }
                let [maps, kept] = &self.textures;
                encoder.copy_texture_to_texture(
                    layer(kept, i as u32),
                    layer(maps, i as u32),
                    wgpu::Extent3d {
                        width: SIDE,
                        height: SIDE,
                        depth_or_array_layers: 1,
                    },
                );
            }
            // A scissor holds both in their patches, so that the plan knows every texel that
            // differs from the kept land.
            let (restore, moving) = (self.frame.restore[i], self.frame.moving[i]);
            if restore.is_none() && moving.is_none() {
                continue;
            }
            let mut pass = shadow_pass(encoder, &map.view, wgpu::LoadOp::Load);
            if let Some(patch) = restore {
                within(&mut pass, patch);
                pass.set_pipeline(&self.restore);
                pass.set_bind_group(0, group, &[]);
                pass.draw(0..3, 0..1);
            }
            if let Some(patch) = moving {
                within(&mut pass, patch);
                pass.set_bind_group(1, &map.group, &[]);
                pass.set_pipeline(loose);
                let reach = Reach {
                    land: false,
                    moving: true,
                    squares: Squares::ALL,
                    ..reach
                };
                near(&mut pass, &reach);
            }
        }
        if self.frame.land[OVERHEAD].is_empty() {
            return;
        }
        let [color, height] = &self.water_views;
        let mut pass = encoder.begin_render_pass(&wgpu::RenderPassDescriptor {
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
        let reach = self.reach(self.plan.places[OVERHEAD], false, true);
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

/// Begins to draw into one shadow map.
fn shadow_pass<'a>(
    encoder: &'a mut crate::gpu::CommandEncoder,
    view: &crate::gpu::TextureView,
    load: wgpu::LoadOp<f32>,
) -> crate::gpu::RenderPass<'a> {
    encoder.begin_render_pass(&wgpu::RenderPassDescriptor {
        label: Some("Shadow"),
        color_attachments: &[],
        depth_stencil_attachment: Some(wgpu::RenderPassDepthStencilAttachment {
            view,
            depth_ops: Some(wgpu::Operations {
                load,
                store: wgpu::StoreOp::Store,
            }),
            stencil_ops: None,
        }),
        timestamp_writes: None,
        occlusion_query_set: None,
        multiview_mask: None,
    })
}

#[cfg(test)]
#[path = "light_tests.rs"]
mod tests;
