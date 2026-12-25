//! What the faces of blocks look like. Meshes only name a block and a direction; the
//! colors and drawings behind those names live in tables that `paint.wgsl` reads.
use std::collections::HashMap;

use base64::Engine;
use serde::Deserialize;
#[cfg(not(diagnostics))]
use wgpu::util::DeviceExt;

use crate::icon::Icon;
use crate::world::Descriptors;

pub const SIDE: usize = 8;
pub const PIXELS: usize = SIDE * SIDE;
const MIPS: u32 = SIDE.ilog2() + 1;
const PLAIN: u32 = 1 << 31;
const CLEAR: u32 = 1 << 19;
const SUBMERGED: u32 = 1 << 20;
const WET: u32 = 1 << 21;
const EMISSIVE: u32 = 1 << 24;
const UPRIGHT: u32 = 1 << 25;
const LIQUID: u32 = 1 << 26;
/// The highest bits hold the speed of moving drawings in steps of an eighth.
const MOTION: u32 = 27;
/// How fast the top of a liquid that stands still churns, compared to one that flows.
const STILL: f32 = 1.0 / 6.0;
const MISSING: [u8; 3] = [255, 0, 255];

pub type Pixels = [[u8; 3]; PIXELS];

/// The look of one face: a block and an index in `chunk_mesh::FACES`, or a plain color.
#[repr(transparent)]
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, bytemuck::Pod, bytemuck::Zeroable)]
#[cfg_attr(target_arch = "wasm32", derive(serde::Serialize, serde::Deserialize))]
pub struct Paint(u32);

impl Paint {
    pub fn block(id: u16, face: usize, clear: bool) -> Self {
        Self(u32::from(id) | (face as u32) << 16 | if clear { CLEAR } else { 0 })
    }

    pub fn plain([r, g, b]: [u8; 3]) -> Self {
        Self(PLAIN | u32::from_le_bytes([r, g, b, 0]))
    }

    /// The solid inside a liquid casts a shadow but is not the bed of the liquid.
    pub fn submerged(self) -> Self {
        Self(self.0 | SUBMERGED)
    }

    /// The face lies in a clear liquid or against one, so the light on it has crossed it.
    pub fn wet(self) -> Self {
        Self(self.0 | WET)
    }

    #[cfg(test)]
    pub fn is_wet(self) -> bool {
        self.0 & (PLAIN | WET) == WET
    }

    /// Whether something behind the face shows through.
    pub fn is_clear(self) -> bool {
        self.0 & (PLAIN | CLEAR) == CLEAR
    }

    #[cfg(test)]
    pub fn id(self) -> u16 {
        self.0 as u16
    }

    #[cfg(test)]
    pub fn face(self) -> usize {
        (self.0 >> 16 & 7) as usize
    }
}

/// Drawings of one face with their weights, as sent by the engine.
type Face = Vec<(u32, String)>;

#[derive(Debug, Deserialize)]
pub struct Texture {
    upright: bool,
    /// Speed in blocks per second.
    motion: f32,
    top: Face,
    side: Face,
    bottom: Face,
}

fn decode(face: &Face) -> Option<Vec<(u32, Pixels)>> {
    let drawings: Vec<_> = face
        .iter()
        .map(|(weight, text)| {
            let bytes = base64::engine::general_purpose::STANDARD
                .decode(text)
                .ok()?;
            let pixels = Pixels::try_from(bytes.as_chunks::<3>().0).ok()?;
            (bytes.len() == PIXELS * 3 && (1..=16).contains(weight)).then_some((*weight, pixels))
        })
        .collect::<Option<_>>()?;
    (1..=16).contains(&drawings.len()).then_some(drawings)
}

/// The tables behind `Paint`, ready for the graphics card.
#[derive(Default)]
pub struct Palette {
    /// Average color and opacity, then the first of the drawings to pick from, their
    /// number and flags. Every block has one entry for its top, sides and bottom.
    surfaces: Vec<[u32; 2]>,
    /// Drawings that a surface shows, repeated by weight.
    picks: Vec<u32>,
    drawings: Vec<Pixels>,
    icons: HashMap<u16, Icon>,
}

impl Palette {
    /// Holds up to `limit` different drawings. Faces beyond that keep their average color.
    pub fn new(
        colors: &HashMap<u16, [u8; 3]>,
        descriptors: &Descriptors,
        textures: &HashMap<u16, Texture>,
        limit: usize,
    ) -> Self {
        let mut palette = Self::default();
        let mut drawings = HashMap::new();
        let mut lists = HashMap::new();
        let last = colors.keys().copied().max().unwrap_or(0);
        for id in 0..=last {
            let color = colors.get(&id).copied().unwrap_or(MISSING);
            let descriptor = descriptors.get(id);
            let texture = textures.get(&id);
            let mut icon = Icon::enlarged(&[color; PIXELS]);
            let mut flags = 0;
            let mut motion = [0; 3];
            if descriptor.emissive {
                flags |= EMISSIVE;
            }
            if descriptor.liquid != 0 {
                flags |= LIQUID;
            }
            if let Some(texture) = texture {
                if texture.upright {
                    flags |= UPRIGHT;
                }
                // The source of a liquid is the one that does not flow.
                let level = if descriptor.liquid == id { STILL } else { 1.0 };
                motion = [level, 1.0, level].map(|share| match texture.motion * 8.0 {
                    0.0 => 0,
                    steps => ((steps * share).round() as u32).clamp(1, 31),
                });
            }
            for kind in 0..3 {
                let face = texture.and_then(|texture| {
                    decode([&texture.top, &texture.side, &texture.bottom][kind])
                });
                let mut average = color;
                let mut look = 0;
                if let Some(face) = face {
                    average = blend(&face);
                    if kind == 1 {
                        icon = Icon::enlarged(&face[0].1);
                    }
                    let layers: Option<Vec<u32>> = face
                        .iter()
                        .map(|(weight, pixels)| {
                            let next = drawings.len();
                            let layer = *drawings.entry(*pixels).or_insert_with(|| {
                                palette.drawings.push(*pixels);
                                next as u32
                            });
                            ((layer as usize) < limit).then(|| vec![layer; *weight as usize])
                        })
                        .collect::<Option<Vec<_>>>()
                        .map(|lists| lists.concat());
                    if let Some(layers) = layers {
                        let count = layers.len() as u32;
                        let first = *lists.entry(layers).or_insert_with_key(|layers| {
                            let first = palette.picks.len() as u32;
                            palette.picks.extend(layers);
                            first
                        });
                        if first <= u32::from(u16::MAX) {
                            look = first | count << 16;
                        }
                    }
                }
                let [r, g, b] = average;
                palette.surfaces.push([
                    u32::from_le_bytes([r, g, b, descriptor.opacity]),
                    look | flags | motion[kind] << MOTION,
                ]);
            }
            if colors.contains_key(&id) {
                palette.icons.insert(id, icon);
            }
        }
        palette.drawings.truncate(limit);
        palette
    }

    /// The side of a block, for those that have no icon of their own.
    pub fn icon(&self, id: u16) -> Icon {
        self.icons
            .get(&id)
            .cloned()
            .unwrap_or_else(|| Icon::enlarged(&[MISSING; PIXELS]))
    }
}

/// The light that a color value stands for.
pub fn light(value: u8) -> f32 {
    egui::ecolor::linear_f32_from_gamma_u8(value)
}

fn color(light: [f32; 3]) -> [u8; 3] {
    light.map(egui::ecolor::gamma_u8_from_linear_f32)
}

fn blend(face: &[(u32, Pixels)]) -> [u8; 3] {
    let total: u32 = face.iter().map(|(weight, _)| weight).sum();
    let sum = |channel: usize| -> f32 {
        face.iter()
            .map(|(weight, pixels)| {
                *weight as f32 * pixels.iter().map(|p| light(p[channel])).sum::<f32>()
            })
            .sum()
    };
    color([0, 1, 2].map(|channel| sum(channel) / (total as f32 * PIXELS as f32)))
}

/// The drawing followed by smaller versions down to a single pixel.
fn mips(pixels: &Pixels) -> Vec<u8> {
    let mut level: Vec<[f32; 3]> = pixels.iter().map(|pixel| pixel.map(light)).collect();
    let mut bytes = Vec::new();
    let mut side = SIDE;
    loop {
        for pixel in &level {
            bytes.extend(color(*pixel));
            bytes.push(255);
        }
        if side == 1 {
            return bytes;
        }
        side /= 2;
        level = (0..side * side)
            .map(|i| {
                let corner = i / side * 2 * side * 2 + i % side * 2;
                let four = [0, 1, side * 2, side * 2 + 1].map(|step| level[corner + step]);
                std::array::from_fn(|channel| four.iter().map(|p| p[channel]).sum::<f32>() / 4.0)
            })
            .collect();
    }
}

/// Compiles a shader that can use `paint.wgsl`, whose bindings are in group 1.
pub fn shader(device: &crate::gpu::Device, label: &str, source: &str) -> crate::gpu::ShaderModule {
    device.create_shader_module(wgpu::ShaderModuleDescriptor {
        label: Some(label),
        source: wgpu::ShaderSource::Wgsl([include_str!("paint.wgsl"), source].concat().into()),
    })
}

/// The palette on the graphics card.
pub struct Painter {
    pub layout: wgpu::BindGroupLayout,
    pub group: crate::gpu::BindGroup,
}

impl Painter {
    pub fn new(device: &crate::gpu::Device, queue: &crate::gpu::Queue, palette: &Palette) -> Self {
        let table = |binding| wgpu::BindGroupLayoutEntry {
            binding,
            visibility: wgpu::ShaderStages::FRAGMENT,
            ty: wgpu::BindingType::Buffer {
                ty: wgpu::BufferBindingType::Storage { read_only: true },
                has_dynamic_offset: false,
                min_binding_size: None,
            },
            count: None,
        };
        let layout = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
            label: Some("Paint layout"),
            entries: &[
                table(0),
                table(1),
                wgpu::BindGroupLayoutEntry {
                    binding: 2,
                    visibility: wgpu::ShaderStages::FRAGMENT,
                    ty: wgpu::BindingType::Texture {
                        sample_type: wgpu::TextureSampleType::Float { filterable: true },
                        view_dimension: wgpu::TextureViewDimension::D2Array,
                        multisampled: false,
                    },
                    count: None,
                },
                wgpu::BindGroupLayoutEntry {
                    binding: 3,
                    visibility: wgpu::ShaderStages::FRAGMENT,
                    ty: wgpu::BindingType::Sampler(wgpu::SamplerBindingType::Filtering),
                    count: None,
                },
            ],
        });
        let group = Self::bind(device, queue, &layout, palette);
        Self { layout, group }
    }

    pub fn set(
        &mut self,
        device: &crate::gpu::Device,
        queue: &crate::gpu::Queue,
        palette: &Palette,
    ) {
        self.group = Self::bind(device, queue, &self.layout, palette);
    }

    fn bind(
        device: &crate::gpu::Device,
        queue: &crate::gpu::Queue,
        layout: &wgpu::BindGroupLayout,
        palette: &Palette,
    ) -> crate::gpu::BindGroup {
        // Bindings may not be empty, even before the engine has sent any blocks.
        let table = |label, bytes: &[u8]| {
            device.create_buffer_init(&wgpu::util::BufferInitDescriptor {
                label: Some(label),
                contents: if bytes.is_empty() { &[0; 8] } else { bytes },
                usage: wgpu::BufferUsages::STORAGE,
            })
        };
        let surfaces = table("Block surfaces", bytemuck::cast_slice(&palette.surfaces));
        let picks = table("Block drawing picks", bytemuck::cast_slice(&palette.picks));
        let blank = [[MISSING; PIXELS]];
        let drawings = if palette.drawings.is_empty() {
            &blank[..]
        } else {
            &palette.drawings
        };
        let texture = device.create_texture_with_data(
            queue,
            &wgpu::TextureDescriptor {
                label: Some("Block drawings"),
                size: wgpu::Extent3d {
                    width: SIDE as u32,
                    height: SIDE as u32,
                    depth_or_array_layers: drawings.len() as u32,
                },
                mip_level_count: MIPS,
                sample_count: 1,
                dimension: wgpu::TextureDimension::D2,
                format: wgpu::TextureFormat::Rgba8UnormSrgb,
                usage: wgpu::TextureUsages::TEXTURE_BINDING,
                view_formats: &[],
            },
            wgpu::util::TextureDataOrder::LayerMajor,
            &drawings.iter().flat_map(mips).collect::<Vec<_>>(),
        );
        let view = texture.create_view(&wgpu::TextureViewDescriptor {
            dimension: Some(wgpu::TextureViewDimension::D2Array),
            ..Default::default()
        });
        let sampler = device.create_sampler(&wgpu::SamplerDescriptor {
            label: Some("Block drawings"),
            mag_filter: wgpu::FilterMode::Linear,
            min_filter: wgpu::FilterMode::Linear,
            mipmap_filter: wgpu::MipmapFilterMode::Linear,
            ..Default::default()
        });
        device.create_bind_group(&wgpu::BindGroupDescriptor {
            label: Some("Paint"),
            layout,
            entries: &[
                wgpu::BindGroupEntry {
                    binding: 0,
                    resource: surfaces.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 1,
                    resource: picks.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 2,
                    resource: wgpu::BindingResource::TextureView(&view),
                },
                wgpu::BindGroupEntry {
                    binding: 3,
                    resource: wgpu::BindingResource::Sampler(&sampler),
                },
            ],
        })
    }
}

#[cfg(test)]
#[path = "paint_tests.rs"]
mod tests;
