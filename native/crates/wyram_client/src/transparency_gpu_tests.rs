use super::BlendedMeshes;
use crate::light::{self, Light, View};
use crate::paint::{Paint, Painter, Palette};
use crate::world::{Descriptors, RenderDescriptor, Vertex};
use glam::{Mat4, Vec3};
use std::collections::HashMap;
#[cfg(not(diagnostics))]
use wgpu::util::DeviceExt;

#[test]
#[ignore = "requires a graphics adapter; manual offscreen rendering parity check"]
fn resident_blended_draw_matches_vertex_reference_pixels() {
    let instance = wgpu::Instance::default();
    let adapter = pollster::block_on(instance.request_adapter(&wgpu::RequestAdapterOptions {
        power_preference: wgpu::PowerPreference::HighPerformance,
        ..Default::default()
    }))
    .expect("offscreen parity requires a graphics adapter");
    let (device, queue) = crate::gpu::plain(
        pollster::block_on(adapter.request_device(&Default::default()))
            .expect("offscreen parity device"),
    );
    println!("offscreen adapter: {:?}", adapter.get_info());
    let camera = device.create_buffer_init(&wgpu::util::BufferInitDescriptor {
        label: Some("Parity camera"),
        contents: bytemuck::cast_slice(&Mat4::IDENTITY.to_cols_array()),
        usage: wgpu::BufferUsages::UNIFORM,
    });
    let camera_layout = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
        label: Some("Parity camera layout"),
        entries: &[wgpu::BindGroupLayoutEntry {
            binding: 0,
            visibility: wgpu::ShaderStages::VERTEX,
            ty: wgpu::BindingType::Buffer {
                ty: wgpu::BufferBindingType::Uniform,
                has_dynamic_offset: false,
                min_binding_size: wgpu::BufferSize::new(64),
            },
            count: None,
        }],
    });
    let group = device.create_bind_group(&wgpu::BindGroupDescriptor {
        label: Some("Parity camera group"),
        layout: &camera_layout,
        entries: &[wgpu::BindGroupEntry {
            binding: 0,
            resource: camera.as_entire_binding(),
        }],
    });
    let clear = RenderDescriptor {
        opacity: 128,
        ..Default::default()
    };
    let colors = HashMap::from([(1, [0, 180, 255]), (2, [255, 50, 0]), (3, [0, 255, 25])]);
    let descriptors = Descriptors::new((1..4).map(|id| (id, clear)));
    let palette = Palette::new(&colors, &descriptors, &HashMap::new(), 1);
    let painter = Painter::new(&device, &queue, &palette);
    let shared = crate::distant::Shared::new(&device);
    let mut light = Light::new(&device, &queue, &shared, &painter.layout);
    let view = View {
        eye: Vec3::ZERO,
        ahead: Vec3::Z,
        up: Vec3::Y,
        reach: [1.0; 2],
    };
    light.prepare(&queue, &crate::sky::mood(10.0, Default::default()), &view);
    let layout = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
        label: Some("Parity pipeline layout"),
        bind_group_layouts: &[
            Some(&camera_layout),
            Some(&painter.layout),
            Some(&light.layout),
        ],
        immediate_size: 0,
    });
    let shader = light::shader(&device, "Parity", include_str!("shader.wgsl"));
    let pipeline = device.create_render_pipeline(&wgpu::RenderPipelineDescriptor {
        label: Some("Parity pipeline"),
        layout: Some(&layout),
        vertex: wgpu::VertexState {
            module: &shader,
            entry_point: Some("vs_main"),
            compilation_options: Default::default(),
            buffers: &[Some(Vertex::layout())],
        },
        fragment: Some(wgpu::FragmentState {
            module: &shader,
            entry_point: Some("fs_main"),
            compilation_options: Default::default(),
            targets: &[Some(wgpu::ColorTargetState {
                format: wgpu::TextureFormat::Rgba8Unorm,
                blend: Some(wgpu::BlendState::ALPHA_BLENDING),
                write_mask: wgpu::ColorWrites::ALL,
            })],
        }),
        primitive: wgpu::PrimitiveState::default(),
        depth_stencil: None,
        multisample: Default::default(),
        multiview_mask: None,
        cache: None,
    });
    let extent = wgpu::Extent3d {
        width: 32,
        height: 32,
        depth_or_array_layers: 1,
    };
    let images = [0, 1].map(|_| {
        device.create_texture(&wgpu::TextureDescriptor {
            label: Some("Parity image"),
            size: extent,
            mip_level_count: 1,
            sample_count: 1,
            dimension: wgpu::TextureDimension::D2,
            format: wgpu::TextureFormat::Rgba8Unorm,
            usage: wgpu::TextureUsages::RENDER_ATTACHMENT | wgpu::TextureUsages::COPY_SRC,
            view_formats: &[],
        })
    });
    let readback = device.create_buffer(&wgpu::BufferDescriptor {
        label: Some("Parity pixels"),
        size: 256 * 32 * 2,
        usage: wgpu::BufferUsages::COPY_DST | wgpu::BufferUsages::MAP_READ,
        mapped_at_creation: false,
    });
    let quad = |x: f32, z: f32, id| {
        [
            [x - 0.55, -0.75, z],
            [x + 0.55, -0.75, z],
            [x + 0.55, 0.75, z],
            [x + 0.55, 0.75, z],
            [x - 0.55, 0.75, z],
            [x - 0.55, -0.75, z],
        ]
        .map(|position| Vertex {
            position,
            paint: Paint::block(id, 4, true),
        })
    };
    let mut scene = BlendedMeshes::default();
    scene.replace([1, 0, 0], &quad(0.25, 0.6, 1));
    scene.replace([0, 0, 0], &quad(-0.25, 0.6, 2));
    let mut previous = None;
    for (step, eye) in [Vec3::ZERO, -Vec3::X * 4.0, Vec3::X * 4.0, Vec3::ZERO]
        .into_iter()
        .enumerate()
    {
        if step == 2 {
            scene.replace([0, 0, 0], &quad(-0.25, 0.4, 3));
        } else if step == 3 {
            scene.replace([1, 0, 0], &[]);
        }
        scene.prepare(&device, &queue, eye);
        let mut reference: Vec<_> = scene
            .chunks
            .values()
            .flat_map(|quads| quads.iter().copied())
            .collect();
        reference.sort_by(|a, b| {
            let distance = |quad: &[Vertex; 6]| {
                ((Vec3::from_array(quad[0].position) + Vec3::from_array(quad[2].position)) * 0.5)
                    .distance_squared(eye)
            };
            distance(b).total_cmp(&distance(a))
        });
        let buffer = device.create_buffer_init(&wgpu::util::BufferInitDescriptor {
            label: Some("Reference blended vertices"),
            contents: bytemuck::cast_slice(&reference),
            usage: wgpu::BufferUsages::VERTEX,
        });
        let mut encoder = device.create_command_encoder(&Default::default());
        for (index, image) in images.iter().enumerate() {
            let view = image.create_view(&Default::default());
            {
                let mut pass = encoder.begin_render_pass(&wgpu::RenderPassDescriptor {
                    color_attachments: &[Some(wgpu::RenderPassColorAttachment {
                        view: &view,
                        depth_slice: None,
                        resolve_target: None,
                        ops: wgpu::Operations {
                            load: wgpu::LoadOp::Clear(wgpu::Color {
                                r: 0.43,
                                g: 0.65,
                                b: 0.86,
                                a: 1.0,
                            }),
                            store: wgpu::StoreOp::Store,
                        },
                    })],
                    ..Default::default()
                });
                pass.set_pipeline(&pipeline);
                pass.set_bind_group(0, &group, &[]);
                pass.set_bind_group(1, &painter.group, &[]);
                pass.set_bind_group(2, &light.group, &[]);
                if index == 0 {
                    pass.set_vertex_buffer(0, buffer.slice(..));
                    pass.draw(0..reference.len() as u32 * 6, 0..1);
                } else {
                    scene.draw(&mut pass);
                }
            }
            encoder.copy_texture_to_buffer(
                wgpu::TexelCopyTextureInfo {
                    texture: image,
                    mip_level: 0,
                    origin: wgpu::Origin3d::ZERO,
                    aspect: wgpu::TextureAspect::All,
                },
                wgpu::TexelCopyBufferInfo {
                    buffer: &readback,
                    layout: wgpu::TexelCopyBufferLayout {
                        offset: index as u64 * 256 * 32,
                        bytes_per_row: Some(256),
                        rows_per_image: Some(32),
                    },
                },
                extent,
            );
        }
        let submission = queue.submit([encoder.finish()]);
        let (send, receive) = std::sync::mpsc::channel();
        readback
            .slice(..)
            .map_async(wgpu::MapMode::Read, move |result| {
                send.send(result).expect("parity receiver alive");
            });
        device
            .poll(wgpu::PollType::Wait {
                submission_index: Some(submission),
                timeout: Some(std::time::Duration::from_secs(10)),
            })
            .expect("parity GPU poll");
        receive
            .recv_timeout(std::time::Duration::from_secs(10))
            .expect("parity readback callback")
            .expect("parity readback map");
        let pixels = readback
            .slice(..)
            .get_mapped_range()
            .expect("parity mapped pixels");
        let rows = |offset: usize| {
            (0..32)
                .flat_map(|row| {
                    pixels[offset + row * 256..offset + row * 256 + 128]
                        .iter()
                        .copied()
                })
                .collect::<Vec<_>>()
        };
        let expected = rows(0);
        let actual = rows(256 * 32);
        assert!(
            actual == expected,
            "offscreen alpha pixels differ at step {step}"
        );
        if let Some(previous) = previous {
            assert!(actual != previous, "fixture must exercise visible changes");
        }
        previous = Some(actual);
        drop(pixels);
        readback.unmap();
    }
}
