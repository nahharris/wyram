//! Looks at a wall of bark at dusk, through the shaders that draw chunks.
use super::*;
use crate::paint::{Paint, Painter, Palette, Texture};
use crate::sky::{Weather, mood};
use crate::world::Descriptors;
use base64::Engine;
use std::collections::HashMap;
#[cfg(not(diagnostics))]
use wgpu::util::DeviceExt;

const PIXELS: u32 = 128;
/// Blocks along each side of the picture.
const WIDE: f32 = 16.0;
const BARK: u16 = 1;
const EAST: usize = 0;
const WEST: usize = 1;
const FORMAT: wgpu::TextureFormat = wgpu::TextureFormat::Rgba32Float;

/// The upper half of each block of bark holds sunlight. Both halves have the same color.
fn palette() -> Palette {
    let bytes = |low: u8| -> Vec<u8> {
        (0..64)
            .flat_map(|i| [200, 200, if i < 32 { 200 } else { low }])
            .collect()
    };
    let face = serde_json::json!([[
        1,
        base64::engine::general_purpose::STANDARD.encode(bytes(201))
    ]]);
    let bark: Texture = serde_json::from_value(serde_json::json!({
        "upright": true, "motion": 0.0, "afterglow": [[200, 200, 200]],
        "top": face, "side": face, "bottom": face,
    }))
    .unwrap();
    let colors = HashMap::from([(BARK, [200; 3])]);
    let textures = HashMap::from([(BARK, bark)]);
    Palette::new(&colors, &Descriptors::default(), &textures, 16)
}

struct Dusk {
    device: crate::gpu::Device,
    queue: crate::gpu::Queue,
    painter: Painter,
    shared: crate::distant::Shared,
}

/// Which light the picture shows, by the row from the top and the column from the left, in
/// eighths of a block.
type Picture = Vec<[f32; 4]>;

impl Dusk {
    fn new() -> Self {
        let instance = wgpu::Instance::default();
        let adapter = pollster::block_on(instance.request_adapter(&Default::default())).unwrap();
        let gpu = pollster::block_on(adapter.request_device(&Default::default())).unwrap();
        let (device, queue) = crate::gpu::plain(gpu);
        let painter = Painter::new(&device, &queue, &palette());
        let shared = crate::distant::Shared::new(&device);
        Self {
            device,
            queue,
            painter,
            shared,
        }
    }

    /// A wall at x = 0 that looks west or east, from y = 0 and z = 0 on, with a post before
    /// it. One sees it straight from the front.
    fn picture(&self, side: usize, hour: f32, weather: Weather, lasting: bool) -> Picture {
        let (device, queue) = (&self.device, &self.queue);
        let quad = |x: f32, [low, high]: [f32; 2], face: usize| {
            let corners = [[-40.0, low], [-40.0, high], [40.0, high], [40.0, low]];
            let vertices = [0, 1, 2, 0, 2, 3].map(|i: usize| Vertex {
                position: [x, corners[i][0], corners[i][1]],
                paint: Paint::block(BARK, face, false),
            });
            device.create_buffer_init(&wgpu::util::BufferInitDescriptor {
                label: None,
                contents: bytemuck::cast_slice(&vertices),
                usage: wgpu::BufferUsages::VERTEX,
            })
        };
        let away = if side == WEST { -1.0 } else { 1.0 };
        let wall = quad(0.0, [-40.0, 40.0], side);
        let post = quad(away * 6.0, POST, side);

        let mut light = Light::new(device, queue, &self.shared, &self.painter.layout);
        light.loose_chunks = true;
        light.set_lasting(lasting);
        let eye = Vec3::new(away * 5.0, WIDE / 2.0, WIDE / 2.0);
        let view = View {
            eye,
            ahead: Vec3::X * -away,
            up: Vec3::Y,
            reach: [1.0; 2],
        };
        light.prepare(queue, &mood(hour, weather), &view);
        let half = WIDE / 2.0;
        let camera = Mat4::orthographic_rh(-half, half, -half, half, 0.0, 20.0)
            * Mat4::look_to_rh(eye, view.ahead, Vec3::Y);
        let camera = device.create_buffer_init(&wgpu::util::BufferInitDescriptor {
            label: None,
            contents: bytemuck::cast_slice(&camera.to_cols_array()),
            usage: wgpu::BufferUsages::UNIFORM,
        });
        let camera_layout = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
            label: None,
            entries: &[uniform_entry(wgpu::ShaderStages::VERTEX)],
        });
        let camera_group = device.create_bind_group(&wgpu::BindGroupDescriptor {
            label: None,
            layout: &camera_layout,
            entries: &[wgpu::BindGroupEntry {
                binding: 0,
                resource: camera.as_entire_binding(),
            }],
        });
        let layout = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
            label: None,
            bind_group_layouts: &[
                Some(&camera_layout),
                Some(&self.painter.layout),
                Some(&light.layout),
            ],
            immediate_size: 0,
        });
        let module = shader(device, "Bark", crate::quads::SHADER);
        let pipeline = device.create_render_pipeline(&wgpu::RenderPipelineDescriptor {
            label: None,
            layout: Some(&layout),
            vertex: wgpu::VertexState {
                module: &module,
                entry_point: Some("vs_main"),
                compilation_options: Default::default(),
                buffers: &[Some(Vertex::layout())],
            },
            fragment: Some(wgpu::FragmentState {
                module: &module,
                entry_point: Some("fs_main"),
                compilation_options: Default::default(),
                targets: &[Some(FORMAT.into())],
            }),
            primitive: Default::default(),
            depth_stencil: None,
            multisample: Default::default(),
            multiview_mask: None,
            cache: None,
        });
        let extent = wgpu::Extent3d {
            width: PIXELS,
            height: PIXELS,
            depth_or_array_layers: 1,
        };
        let image = device.create_texture(&wgpu::TextureDescriptor {
            label: None,
            size: extent,
            mip_level_count: 1,
            sample_count: 1,
            dimension: wgpu::TextureDimension::D2,
            format: FORMAT,
            usage: wgpu::TextureUsages::RENDER_ATTACHMENT | wgpu::TextureUsages::COPY_SRC,
            view_formats: &[],
        });
        let readback = device.create_buffer(&wgpu::BufferDescriptor {
            label: None,
            size: u64::from(PIXELS * PIXELS * 16),
            usage: wgpu::BufferUsages::COPY_DST | wgpu::BufferUsages::MAP_READ,
            mapped_at_creation: false,
        });
        let mut encoder = device.create_command_encoder(&Default::default());
        light.cast(
            crate::Recorder::new(&mut encoder),
            &self.painter.group,
            |pass, reach| {
                if !reach.clear {
                    for part in [&wall, &post] {
                        pass.set_vertex_buffer(0, part.slice(..));
                        pass.draw(0..6, 0..1);
                    }
                }
            },
            |_, _| {},
        );
        {
            let view = image.create_view(&Default::default());
            let mut pass = encoder.begin_render_pass(&wgpu::RenderPassDescriptor {
                color_attachments: &[Some(wgpu::RenderPassColorAttachment {
                    view: &view,
                    depth_slice: None,
                    resolve_target: None,
                    ops: Default::default(),
                })],
                ..Default::default()
            });
            pass.set_pipeline(&pipeline);
            pass.set_bind_group(0, &camera_group, &[]);
            pass.set_bind_group(1, &self.painter.group, &[]);
            pass.set_bind_group(2, &light.group, &[]);
            pass.set_vertex_buffer(0, wall.slice(..));
            pass.draw(0..6, 0..1);
        }
        encoder.copy_texture_to_buffer(
            image.as_image_copy(),
            wgpu::TexelCopyBufferInfo {
                buffer: &readback,
                layout: wgpu::TexelCopyBufferLayout {
                    offset: 0,
                    bytes_per_row: Some(PIXELS * 16),
                    rows_per_image: None,
                },
            },
            extent,
        );
        queue.submit([encoder.finish()]);
        readback.slice(..).map_async(wgpu::MapMode::Read, |_| {});
        device.poll(wgpu::PollType::wait_indefinitely()).unwrap();
        let bytes = readback.slice(..).get_mapped_range().unwrap();
        bytemuck::cast_slice(&bytes).to_vec()
    }

    /// What the bark adds to a picture without it, by row and column.
    fn added(&self, side: usize, hour: f32, weather: Weather) -> Vec<Vec3> {
        let [with, without] = [true, false].map(|on| self.picture(side, hour, weather, on));
        let rgb = |p: &[f32; 4]| Vec3::new(p[0], p[1], p[2]);
        with.iter()
            .zip(&without)
            .map(|(a, b)| rgb(a) - rgb(b))
            .collect()
    }
}

/// Where the post stands along z, 6 blocks before the wall.
const POST: [f32; 2] = [4.0, 6.0];
const DUSK: f32 = 18.6;

#[test]
#[ignore = "requires a graphics adapter"]
fn bark_gives_back_the_last_sun_where_it_shone() {
    let scene = Dusk::new();
    let toward = crate::sky::last_toward();
    let clear = mood(DUSK, Weather::default());
    let expected = clear.afterglow * (sky::DAYLIGHT / clear.exposure).powf(0.9) * -toward.x;
    let expected = expected.x * crate::paint::light(200);

    let added = scene.added(WEST, DUSK, Weather::default());
    // The shadow of the post lies as far along z as the sun stood aside.
    let shadow = POST.map(|z| z - 6.0 * toward.z / -toward.x);
    let (mut lit, mut shaded) = (0, 0);
    for (i, found) in added.iter().enumerate() {
        let (row, column) = (i as u32 / PIXELS, i as u32 % PIXELS);
        // One who looks east sees the south on the right.
        let z = (column as f32 + 0.5) / 8.0;
        let near = shadow.iter().any(|edge| (z - edge).abs() < 0.5);
        let holds = row % 8 < 4;
        // The pixels next to a border mix both halves.
        if near || [0, 3, 4, 7].contains(&(row % 8)) {
            continue;
        }
        if holds && !(shadow[0]..shadow[1]).contains(&z) {
            assert!(
                (found.x / expected - 1.0).abs() < 0.06,
                "{row} {column}: {found} {expected}"
            );
            lit += 1;
        } else {
            assert!(found.abs().max_element() < 1e-5, "{row} {column}: {found}");
            shaded += u32::from(holds);
        }
    }
    assert!(lit > 2000 && shaded > 200, "{lit} {shaded}");

    let most = |added: Vec<Vec3>| added.iter().fold(0.0_f32, |most, v| most.max(v.x));
    // The other side of the wall never saw that sun, and the glow has its time.
    assert_eq!(most(scene.added(EAST, DUSK, Weather::default())), 0.0);
    for hour in [6.0, 12.0, 17.0, 20.5] {
        assert_eq!(
            most(scene.added(WEST, hour, Weather::default())),
            0.0,
            "{hour}"
        );
    }
    let overcast = Weather {
        rain_clouds: 1.0,
        ..Weather::default()
    };
    let less = most(scene.added(WEST, DUSK, overcast));
    assert!(less > 0.0 && less < expected * 0.15, "{less}");
}
