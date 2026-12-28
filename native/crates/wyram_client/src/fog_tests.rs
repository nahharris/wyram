use super::*;
use crate::world::{RenderDescriptor, VoxelWorld};
use crate::{film, glow, paint, sky};
use glam::Vec3;
use std::collections::HashMap;
#[cfg(not(diagnostics))]
use wgpu::util::DeviceExt;

/// Look straight across a lake at a black or white wall a known distance away.
/// A roof covers the half at negative X. Read the center after fog and exposure.
#[test]
#[ignore = "requires a graphics adapter"]
fn the_view_inside_liquids() {
    let instance = wgpu::Instance::default();
    let adapter = pollster::block_on(instance.request_adapter(&Default::default())).unwrap();
    let (device, queue) =
        crate::gpu::plain(pollster::block_on(adapter.request_device(&Default::default())).unwrap());
    let mut world = VoxelWorld::default();
    let water = RenderDescriptor {
        liquid: 1,
        opacity: 180,
        ..Default::default()
    };
    let lava = RenderDescriptor {
        liquid: 2,
        emissive: true,
        ..Default::default()
    };
    world.set_descriptors(
        HashMap::from([("1".into(), water), ("2".into(), lava)]),
        vec![1, 2],
    );
    let colors = HashMap::from([(1, [30, 112, 152]), (2, [245, 90, 18])]);
    let mut glow = glow::Glow::new();
    glow.set_kinds(glow::Kinds::new(&colors, &world.descriptors()));
    let palette = paint::Palette::new(&colors, &world.descriptors(), &HashMap::new(), 1);
    let painter = paint::Painter::new(&device, &queue, &palette);
    let shared = crate::distant::Shared::new(&device);
    let mut light = light::Light::new(&device, &queue, &shared, &painter.layout);
    light.loose_chunks = true;
    let slab = |from: f32, to: f32, y: f32| {
        let vertices = [0, 1, 2, 0, 2, 3].map(|i: usize| crate::Vertex {
            position: [
                [from, y, -100.],
                [from, y, 100.],
                [to, y, 100.],
                [to, y, -100.],
            ][i],
            paint: paint::Paint::block(1, 2, true),
        });
        device.create_buffer_init(&wgpu::util::BufferInitDescriptor {
            label: None,
            contents: bytemuck::cast_slice(&vertices),
            usage: wgpu::BufferUsages::VERTEX,
        })
    };
    // Another rock rises out of the water and leaves a gap in the surface.
    let surfaces = [slab(-100., 79., 16.), slab(81., 100., 16.)];
    let roof = slab(-100., 0., 17.);
    // A narrow rock that hangs in the water, just below the surface.
    let rock = slab(59., 61., 15.5);
    let size = wgpu::Extent3d {
        width: 64,
        height: 64,
        depth_or_array_layers: 1,
    };
    let texture = |format, usage| {
        device.create_texture(&wgpu::TextureDescriptor {
            label: None,
            size,
            mip_level_count: 1,
            sample_count: 1,
            dimension: wgpu::TextureDimension::D2,
            format,
            usage: wgpu::TextureUsages::RENDER_ATTACHMENT | usage,
            view_formats: &[],
        })
    };
    let depth = texture(
        wgpu::TextureFormat::Depth32Float,
        wgpu::TextureUsages::TEXTURE_BINDING,
    )
    .create_view(&Default::default());
    let screen = texture(
        wgpu::TextureFormat::Rgba8Unorm,
        wgpu::TextureUsages::COPY_SRC,
    );
    let fog = Fog::new(&device, &light.layout, &depth, [64; 2]);
    let film = film::Film::new(&device, screen.format(), [64; 2], &depth, &fog.views);
    let pixel = device.create_buffer(&wgpu::BufferDescriptor {
        label: None,
        size: 4,
        usage: wgpu::BufferUsages::COPY_DST | wgpu::BufferUsages::MAP_READ,
        mapped_at_creation: false,
    });
    let mut revision = 0;
    let mut see = |id: u16, eye: Vec3, hour, distance: f32, wall| {
        let chunk = eye.floor().as_ivec3().to_array().map(|v| v.div_euclid(16));
        revision += 1;
        world.receive_packed(
            chunk,
            revision,
            id.to_le_bytes().repeat(wyram_core::BLOCK_COUNT),
        );
        let mood = sky::mood(hour, Default::default());
        light.set_liquid(glow.liquid_at(&world, eye));
        film.expose(&queue, &mood, light.clouds_first(&mood, eye.y));
        light.prepare(
            &queue,
            &mood,
            &light::View {
                eye,
                ahead: Vec3::Z,
                up: Vec3::Y,
                reach: [0.1; 2],
            },
        );
        let mut encoder = device.create_command_encoder(&Default::default());
        light.cast(
            crate::Recorder::new(&mut encoder),
            &painter.group,
            |pass, reach| {
                let slabs = if reach.clear {
                    &[&surfaces[0], &surfaces[1]]
                } else {
                    &[&roof, &rock]
                };
                for slab in slabs {
                    pass.set_vertex_buffer(0, slab.slice(..));
                    pass.draw(0..6, 0..1);
                }
            },
            |_, _| {},
        );
        encoder.begin_render_pass(&wgpu::RenderPassDescriptor {
            color_attachments: &[Some(wgpu::RenderPassColorAttachment {
                view: &film.view,
                depth_slice: None,
                resolve_target: None,
                ops: wgpu::Operations {
                    load: wgpu::LoadOp::Clear(wall),
                    store: wgpu::StoreOp::Store,
                },
            })],
            depth_stencil_attachment: Some(wgpu::RenderPassDepthStencilAttachment {
                view: &depth,
                depth_ops: Some(wgpu::Operations {
                    load: wgpu::LoadOp::Clear(0.05 / distance),
                    store: wgpu::StoreOp::Store,
                }),
                stencil_ops: None,
            }),
            ..Default::default()
        });
        fog.draw(&mut encoder, &light.group);
        film.develop(
            crate::Recorder::new(&mut encoder),
            &screen.create_view(&Default::default()),
        );
        let mut center = screen.as_image_copy();
        center.origin = wgpu::Origin3d { x: 32, y: 32, z: 0 };
        encoder.copy_texture_to_buffer(
            center,
            wgpu::TexelCopyBufferInfo {
                buffer: &pixel,
                layout: Default::default(),
            },
            wgpu::Extent3d::default(),
        );
        queue.submit([encoder.finish()]);
        pixel.slice(..).map_async(wgpu::MapMode::Read, |_| {});
        device.poll(wgpu::PollType::wait_indefinitely()).unwrap();
        let rgb = <[u8; 3]>::try_from(&pixel.slice(..).get_mapped_range().unwrap()[..3]).unwrap();
        pixel.unmap();
        rgb
    };
    let shallow = Vec3::new(24., 15., 0.);
    let black = wgpu::Color::BLACK;
    let white = wgpu::Color::WHITE;
    let water = see(1, shallow, 12., 24., black);
    let pale = see(1, shallow, 12., 24., white);
    let near = see(1, shallow, 12., 3., white);
    assert!(water[2] > water[1] && water[1] > water[0], "{water:?}");
    assert!(
        near[0] > 100 && pale[0].abs_diff(water[0]) < 20,
        "{near:?} {pale:?} {water:?}"
    );
    let deep = see(1, shallow - Vec3::Y * 14., 12., 24., black);
    let cave = see(1, shallow - Vec3::X * 48., 12., 24., black);
    let night = see(1, shallow, 0., 24., black);
    assert!(deep[2] + 20 < water[2], "{deep:?} {water:?}");
    // The morning sun shines at a slant below the rock, through as much water as beside it.
    let beside = see(1, shallow - Vec3::Y * 14., 9., 24., black);
    let below = see(1, Vec3::new(60., 1., 0.), 9., 24., black);
    assert!(
        (0..3).all(|i| below[i] <= beside[i] + 4) && below[2] > 20,
        "{below:?} {beside:?}"
    );
    let gap = see(1, Vec3::new(80., 1., 0.), 9., 24., black);
    assert!(
        (0..3).all(|i| gap[i].abs_diff(beside[i]) < 12),
        "{gap:?} {beside:?}"
    );
    assert!(
        cave[2] < water[2] / 3 && night[2] < water[2] / 2,
        "{cave:?} {night:?}"
    );

    // Even in darkness lava glows and hides the wall within three blocks.
    let lava = see(2, shallow, 0., 3., black);
    let bright = see(2, shallow, 0., 3., white);
    assert!(
        lava[0] > 150 && lava[0] > lava[1] && lava[1] > lava[2],
        "{lava:?}"
    );
    assert!(bright[2].abs_diff(lava[2]) < 10, "{lava:?} {bright:?}");
}
