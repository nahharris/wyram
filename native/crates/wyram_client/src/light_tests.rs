use super::*;

const EYE: Vec3 = Vec3::new(700.3, 41.7, -1000.9);

fn ahead() -> Vec3 {
    Vec3::new(0.6, -0.3, 0.7).normalize()
}

fn toward() -> Vec3 {
    crate::sky::mood(10.0, Default::default()).toward
}

fn inside(matrix: Mat4, place: Vec3) -> bool {
    let p = matrix.project_point3(place);
    p.x.abs() < 1.0 && p.y.abs() < 1.0 && (0.0..1.0).contains(&p.z)
}

#[test]
fn the_sun_maps_favor_the_view_ahead_and_the_overhead_map_covers_both_sides() {
    let maps = maps(EYE, ahead(), toward(), 11, true);
    for (i, half) in SUN_BOXES.into_iter().enumerate() {
        assert!(inside(maps[i], EYE), "eye in map {i}");
        assert!(inside(maps[i], EYE + ahead() * half * 1.5), "ahead {i}");
        assert!(!inside(maps[i], EYE - ahead() * half * 1.5), "behind {i}");
    }
    let level = Vec3::new(ahead().x, 0.0, ahead().z).normalize();
    assert!(inside(maps[OVERHEAD], EYE + level * OVERHEAD_BOX));
    assert!(inside(maps[OVERHEAD], EYE - level * OVERHEAD_BOX));
}

/// Otherwise the edges of shadows would crawl while the camera moves.
#[test]
fn moving_the_eye_shifts_maps_by_whole_texels() {
    let mark = Vec3::new(690.0, 40.0, -990.0);
    let texel = |eye: Vec3, ahead: Vec3, map: usize| {
        let p = maps(eye, ahead, toward(), 11, true)[map].project_point3(mark);
        [p.x, p.y].map(|v| v * SIDE as f32 / 2.0)
    };
    for map in 0..MAPS {
        let still = texel(EYE, ahead(), map);
        let moved = texel(EYE + Vec3::new(3.13, 0.77, -2.41), Vec3::NEG_X, map);
        for (a, b) in still.into_iter().zip(moved) {
            let shift = a - b;
            assert!((shift - shift.round()).abs() < 0.05, "map {map}: {shift}");
        }
    }
}

#[test]
fn casters_are_kept_only_where_their_shadow_can_reach_the_map() {
    let maps = maps(EYE, ahead(), toward(), 11, true);
    let touches = |map: usize, place: Vec3| {
        let corner = |step: f32| (place + Vec3::splat(step)).to_array();
        Reach::new(maps[map], true, false).touches(corner(-8.0), corner(8.0))
    };
    let ground = EYE + ahead() * 10.0;
    for map in 0..MAPS - 1 {
        assert!(touches(map, ground), "the ground itself in map {map}");
        assert!(touches(map, ground + toward() * 600.0), "towards the sun");
    }
    let aside = toward().cross(Vec3::Y).normalize();
    assert!(!touches(0, ground + aside * 60.0));
    assert!(touches(1, ground + aside * 60.0));
    assert!(touches(OVERHEAD, EYE + Vec3::Y * 60.0));
    // A floating island this high does not make a cave of the land below.
    assert!(!touches(OVERHEAD, EYE + Vec3::Y * 120.0));
    assert!(!touches(OVERHEAD, EYE + aside * 400.0));
}

#[test]
fn the_last_map_looks_straight_down() {
    let map = maps(EYE, ahead(), toward(), 11, true)[OVERHEAD];
    let floor = map.project_point3(EYE);
    let roof = map.project_point3(EYE + Vec3::Y * 30.0);
    assert!((floor - roof).truncate().length() < 1e-4);
    assert!(roof.z < floor.z);
}

#[test]
fn looking_straight_down_or_up_keeps_the_maps_finite() {
    for direction in [Vec3::NEG_Y, Vec3::Y] {
        for map in maps(EYE, direction, toward(), 11, true) {
            assert!(map.is_finite());
            assert!(inside(map, EYE));
        }
    }
}

#[test]
fn large_maps_wait_their_turn_and_rest_while_nothing_changes() {
    let mut plan = Plan::new(Mat4::IDENTITY);
    let here = maps(EYE, ahead(), toward(), 11, true);
    assert_eq!(land(&mut plan, here, false), [true; MAPS]);
    assert_eq!(
        land(&mut plan, here, false),
        [true, true, false, false, false]
    );

    plan.changed(|_| Squares::ALL);
    let mut drawn = [0; MAPS];
    for _ in 0..3 {
        let due = land(&mut plan, here, false);
        assert_eq!(due.iter().filter(|due| **due).count(), 3);
        for (count, due) in drawn.iter_mut().zip(due) {
            *count += usize::from(due);
        }
    }
    assert_eq!(drawn, [3, 3, 1, 1, 1]);
    assert_eq!(
        land(&mut plan, here, false),
        [true, true, false, false, false]
    );
}

/// The maps that draw their land in the next frame.
fn land(plan: &mut Plan<Mat4>, wanted: [Mat4; MAPS], kept: bool) -> [bool; MAPS] {
    let land = plan.step(wanted, [None; STEADY], kept).land;
    land.map(|squares| !squares.is_empty())
}

/// One frame of a walk at five blocks per second, with a look that sways from side to side.
fn walk(frame: usize, kept: bool) -> [Mat4; MAPS] {
    let seconds = frame as f32 / 120.0;
    let eye = EYE + Vec3::new(3.0, 0.2, -4.0).normalize() * seconds * 5.0;
    let ahead = glam::Quat::from_rotation_y((seconds * 2.0).sin() * 0.5) * ahead();
    maps(eye, ahead, toward(), 11, kept)
}

#[test]
fn the_nearest_maps_keep_their_land_until_they_move_a_step_or_the_land_or_light_changes() {
    let mut plan = Plan::new(Mat4::IDENTITY);
    let here = maps(EYE, ahead(), toward(), 11, true);
    assert_eq!(land(&mut plan, here, true), [true; MAPS]);
    assert_eq!(land(&mut plan, here, true), [false; MAPS]);
    // A step of the eye that is shorter than a step of the maps.
    let near = maps(EYE + Vec3::splat(0.01), ahead(), toward(), 11, true);
    assert_eq!(land(&mut plan, near, true), [false; MAPS]);
    // The light turns.
    let later = crate::sky::mood(10.5, Default::default()).toward;
    let turned = maps(EYE, ahead(), later, 11, true);
    assert_eq!(land(&mut plan, turned, true)[..STEADY], [true; STEADY]);
    assert_eq!(plan.places[..STEADY], turned[..STEADY]);
    (0..MAPS).for_each(|_| _ = land(&mut plan, turned, true));
    assert_eq!(land(&mut plan, turned, true), [false; MAPS]);
    // The eye walks on.
    let away = maps(EYE + Vec3::X * 30.0, ahead(), later, 11, true);
    assert_eq!(land(&mut plan, away, true)[..STEADY], [true; STEADY]);

    let mut drawn = [[0; STEADY]; 2];
    for (kept, drawn) in [false, true].into_iter().zip(&mut drawn) {
        let mut plan = Plan::new(Mat4::IDENTITY);
        land(&mut plan, walk(0, kept), kept);
        for frame in 1..=120 {
            let land = land(&mut plan, walk(frame, kept), kept);
            (0..STEADY).for_each(|map| drawn[map] += usize::from(land[map]));
        }
    }
    let [every, kept] = drawn;
    assert_eq!(every, [120; STEADY]);
    assert!(kept[0] <= 30 && kept[1] <= 30, "{kept:?}");
}

#[test]
fn a_change_of_land_marks_only_the_maps_that_hold_it() {
    let here = maps(EYE, ahead(), toward(), 11, true);
    let marked = |place: Vec3| {
        let mut plan = Plan::new(Mat4::IDENTITY);
        land(&mut plan, here, true);
        let (low, high) = ((place - 8.0).to_array(), (place + 8.0).to_array());
        plan.changed(|map| Reach::new(*map, false, false).squares(low, high));
        plan.stale.map(|squares| !squares.is_empty())
    };
    let ground = EYE + ahead() * 10.0;
    let aside = toward().cross(Vec3::Y).normalize();
    assert_eq!(marked(ground), [true; MAPS]);
    assert_eq!(
        marked(ground + aside * 60.0),
        [false, true, true, true, true]
    );
    assert_eq!(
        marked(ground + aside * 200.0),
        [false, false, true, true, true]
    );
    assert_eq!(
        marked(ground + aside * 800.0),
        [false, false, false, true, false]
    );
    assert_eq!(marked(ground + aside * 5000.0), [false; MAPS]);
    // A mountain towards the sun throws its shadow from far away.
    assert_eq!(
        marked(ground + toward() * 600.0),
        [true, true, true, true, false]
    );
}

/// Land that is loaded at the end of the view changes a few squares of the large maps.
#[test]
fn a_change_of_land_draws_only_the_squares_that_it_can_fall_on() {
    let mut plan = Plan::new(Mat4::IDENTITY);
    let here = maps(EYE, ahead(), toward(), 11, true);
    land(&mut plan, here, true);
    let away = EYE + Vec3::new(150.0, 0.0, -90.0);
    let (low, high) = (away.to_array(), (away + 16.0).to_array());
    plan.changed(|map| Reach::new(*map, false, false).squares(low, high));
    let mut seen = [Squares::NONE; MAPS];
    for _ in 0..3 {
        let frame = plan.step(here, [None; STEADY], true);
        for (seen, land) in seen.iter_mut().zip(frame.land) {
            *seen = seen.with(land);
        }
    }
    for map in STEADY..MAPS {
        let count: u32 = seen[map].0.iter().map(|row| row.count_ones()).sum();
        assert!((1..=16).contains(&count), "map {map} draws {count} squares");
        let reach = Reach {
            squares: seen[map],
            ..Reach::new(here[map], false, false)
        };
        assert!(reach.draws(low, high), "map {map} leaves it out");
        let beside = Vec3::new(0.0, 0.0, 200.0);
        let other = [low, high].map(|v| (Vec3::from(v) + beside).to_array());
        assert!(!reach.draws(other[0], other[1]), "map {map} draws too much");
        // Without squares, the map holds both.
        assert!(Reach::new(here[map], false, false).draws(low, high));
    }
}

/// Otherwise the picture would reach past a map that waits for its next step, or shadows would
/// crawl while it waits.
#[test]
fn while_walking_and_turning_pixels_use_a_part_of_each_kept_map_that_lies_inside_it() {
    let mark = EYE + Vec3::new(4.0, -1.0, 3.0);
    for frame in 0..600 {
        let seconds = frame as f32 / 120.0;
        let eye = EYE + Vec3::new(3.0, 0.2, -4.0).normalize() * seconds * 5.0;
        let ahead = glam::Quat::from_rotation_y((seconds * 2.0).sin() * 0.5) * ahead();
        let drawn = maps(eye, ahead, toward(), 11, true);
        let smooth = maps(eye, ahead, toward(), 11, false);
        let asides = asides(&drawn, eye, ahead, toward());
        for map in 0..STEADY {
            let texel = |maps: &[Mat4; MAPS]| {
                let place = maps[map].project_point3(mark);
                Vec2::new(place.x, -place.y) * SIDE as f32 / 2.0
            };
            let aside = Vec2::new(asides[map][0], asides[map][1]) * SIDE as f32;
            // The part that counts lies where the map would lie if it moved texel by texel.
            let apart = texel(&smooth) - texel(&drawn);
            assert!(
                (apart - aside).abs().max_element() < 0.02,
                "{apart} {aside}"
            );
            assert!(
                (aside - aside.round()).abs().max_element() < 0.02,
                "{aside}"
            );
            // It ends 0.485 of the width from its middle, and pixels look three texels further.
            let reach = 0.485 * SIDE as f32 + aside.abs().max_element() + 3.0;
            assert!(reach <= SIDE as f32 / 2.0, "map {map} ends at {reach}");
            assert!(aside.abs().max_element() <= STRIDE / 2.0 + 0.02);
        }
        assert_eq!(asides[STEADY..], [[0.0; 4]; OVERHEAD - STEADY]);
    }
}

#[test]
fn a_patch_holds_every_texel_that_its_box_can_fall_on() {
    let map = maps(EYE, ahead(), toward(), 11, true)[0];
    let around = [
        EYE + Vec3::new(2.0, -3.0, 1.0),
        EYE + Vec3::new(3.5, -0.5, 2.5),
    ];
    let Patch { low, high } = patch(map, around).unwrap();
    for corner in 0..27 {
        let part = Vec3::new(
            (corner % 3) as f32,
            (corner / 3 % 3) as f32,
            (corner / 9) as f32,
        ) / 2.0;
        let place = map.project_point3(around[0] + (around[1] - around[0]) * part);
        let texel = (Vec2::new(place.x, -place.y) * 0.5 + 0.5) * SIDE as f32;
        assert!(low[0] as f32 + 1.0 <= texel.x && texel.x + 1.0 <= high[0] as f32);
        assert!(low[1] as f32 + 1.0 <= texel.y && texel.y + 1.0 <= high[1] as f32);
    }
    // A dwarf covers a small part of the nearest map, so little is drawn again for it.
    assert!((high[0] - low[0]) * (high[1] - low[1]) < SIDE * SIDE / 16);
    assert!(high[0] <= SIDE && high[1] <= SIDE);
    let far = [around[0] + Vec3::X * 500.0, around[1] + Vec3::X * 500.0];
    assert_eq!(patch(map, far), None);
    assert_eq!(super::around(std::iter::empty()), None);
    let corners = [[1.0, 5.0, -2.0], [0.0, 7.0, 3.0]].into_iter();
    let expected = [Vec3::new(0.0, 5.0, -2.0), Vec3::new(1.0, 7.0, 3.0)];
    assert_eq!(super::around(corners), Some(expected));
}

/// Pixels look places up with the matrix that a map was really drawn with.
#[test]
fn a_map_keeps_its_place_until_it_is_drawn_again() {
    let mut plan = Plan::new(Mat4::IDENTITY);
    let here = maps(EYE, ahead(), toward(), 11, true);
    let there = maps(EYE + Vec3::X * 5000.0, ahead(), toward(), 11, true);
    land(&mut plan, here, false);
    for _ in 0..3 {
        let due = land(&mut plan, there, false);
        for map in 0..MAPS {
            if due[map] {
                assert_eq!(plan.places[map], there[map]);
            }
        }
        if !due[2] {
            assert!(plan.places[2] == here[2] || plan.places[2] == there[2]);
        }
    }
    assert_eq!(plan.places, there);
}

#[test]
fn the_map_of_the_last_sun_is_only_drawn_while_something_needs_it() {
    let mut evening = Evening::default();
    let here = last_map(EYE);
    assert!(!evening.step(here, false));
    assert!(evening.step(here, true));
    assert!(!evening.step(here, true));
    assert!(!evening.step(last_map(EYE + Vec3::X * 500.0), false));
    assert_eq!(evening.matrix, here);
    evening.drawn = false;
    assert!(evening.step(here, true));
    let steps = |i: usize| last_map(EYE + Vec3::X * 0.4 * i as f32);
    assert!((1..20).filter(|i| steps(*i) != steps(i - 1)).count() <= 3);
    assert!(inside(here, EYE + Vec3::new(60.0, 40.0, -60.0)));
}

#[test]
fn a_few_steps_leave_the_large_maps_in_place() {
    let steps = |i: usize| maps(EYE + Vec3::X * 0.4 * i as f32, ahead(), toward(), 11, true);
    for map in STEADY..MAPS {
        let moved = (1..20).filter(|i| steps(*i)[map] != steps(i - 1)[map]);
        assert!(moved.count() <= 2, "map {map}");
    }
}

/// Looks down at a white floor with a roof over a part of it and water over another, and reads
/// the light there.
#[test]
#[ignore = "requires a graphics adapter"]
fn a_roof_throws_a_shadow_and_water_colors_the_light() {
    check_roof_and_water(11, 0.0);
    // Put the same floor under the farthest retained chunks.
    check_roof_and_water(16, 272.0);
}

fn check_roof_and_water(near: i32, x: f32) {
    use crate::paint::{Paint, Painter, Palette};
    use crate::world::{Descriptors, RenderDescriptor};
    use std::collections::HashMap;
    #[cfg(not(diagnostics))]
    use wgpu::util::DeviceExt;

    const PIXELS: u32 = 64;
    let instance = wgpu::Instance::default();
    let adapter = pollster::block_on(instance.request_adapter(&Default::default())).unwrap();
    let (device, queue) =
        crate::gpu::plain(pollster::block_on(adapter.request_device(&Default::default())).unwrap());
    let slab = |id: u16, low: [f32; 2], high: [f32; 2], y: f32| {
        let corners = [
            [low[0], y, low[1]],
            [low[0], y, high[1]],
            [high[0], y, high[1]],
            [high[0], y, low[1]],
        ];
        [0, 1, 2, 0, 2, 3].map(|i: usize| Vertex {
            position: corners[i],
            paint: Paint::block(id, 2, false),
        })
    };
    let floor = slab(1, [-100.0, -100.0], [100.0, 100.0], 0.0);
    let roof = slab(1, [-60.0, -20.0], [0.0, 20.0], 8.0);
    let lake = slab(2, [5.0, 10.0], [60.0, 60.0], 4.0);
    let buffer = |vertices: &[Vertex]| {
        device.create_buffer_init(&wgpu::util::BufferInitDescriptor {
            label: None,
            contents: bytemuck::cast_slice(vertices),
            usage: wgpu::BufferUsages::VERTEX,
        })
    };
    let [floor, roof, lake] = [buffer(&floor), buffer(&roof), buffer(&lake)];
    // Same height and water level, but only the island has dry land underneath.
    let sea = buffer(&slab(2, [5.0, -30.0], [32.0, -10.0], 24.0));
    let branch = slab(1, [9.0, -24.0], [14.0, -16.0], 18.0);
    let branch = buffer(&branch.map(|v| Vertex {
        paint: v.paint.submerged(),
        ..v
    }));
    let island = buffer(&slab(1, [21.0, -24.0], [26.0, -16.0], 18.0));
    // A rock that hangs in the sea is as high as the island and as solid. Only the bed
    // below it tells the two apart: it lies against water.
    let rock = buffer(&slab(1, [-22.0, -30.0], [-17.0, -24.0], 18.0));
    // Where a rock rises out of the water, the surface has a hole.
    let sound = buffer(&slab(2, [-30.0, -32.0], [-14.0, -22.0], 24.0));
    let beyond = buffer(&slab(2, [-11.0, -32.0], [-4.0, -22.0], 24.0));
    let bed = slab(1, [-30.0, -32.0], [-4.0, -22.0], 0.0);
    let bed = buffer(&bed.map(|v| Vertex {
        paint: v.paint.wet(),
        ..v
    }));

    let water = RenderDescriptor {
        liquid: 2,
        opacity: 180,
        ..Default::default()
    };
    let palette = Palette::new(
        &HashMap::from([(1, [255; 3]), (2, [64, 128, 255])]),
        &Descriptors::new([(2, water)].into_iter()),
        &HashMap::new(),
        1,
    );
    let painter = Painter::new(&device, &queue, &palette);
    let shared = crate::distant::Shared::new(&device);
    let mut light = Light::new(&device, &queue, &shared, &painter.layout);
    light.loose_chunks = true;
    let mood = crate::sky::mood(10.0, Default::default());
    let view = View {
        eye: Vec3::new(x, 5.0, 0.0),
        ahead: Vec3::NEG_Y,
        up: Vec3::Y,
        reach: [1.0; 2],
    };
    light.set_depths(near, [0.0; 3]);
    light.prepare(&queue, &mood, &view);
    // One pixel shows one block of the floor, with X to the right and Z downwards.
    let half = PIXELS as f32 / 2.0;
    let camera = Mat4::orthographic_rh(-half, half, -half, half, 0.0, 20.0)
        * Mat4::look_to_rh(Vec3::Y * 7.0, Vec3::NEG_Y, Vec3::NEG_Z);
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
            Some(&painter.layout),
            Some(&light.layout),
        ],
        immediate_size: 0,
    });
    let module = shader(&device, "Lit", crate::quads::SHADER);
    let format = wgpu::TextureFormat::Rgba32Float;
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
            targets: &[Some(format.into())],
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
        format,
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
        &painter.group,
        |pass, reach| {
            let slabs = [
                &floor, &roof, &branch, &island, &rock, &lake, &sea, &sound, &beyond,
            ];
            let shown = if reach.clear { 5..9 } else { 0..5 };
            for slab in &slabs[shown] {
                pass.set_vertex_buffer(0, slab.slice(..));
                pass.draw(0..6, 0..1);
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
        pass.set_bind_group(1, &painter.group, &[]);
        pass.set_bind_group(2, &light.group, &[]);
        for slab in [&floor, &bed] {
            pass.set_vertex_buffer(0, slab.slice(..));
            pass.draw(0..6, 0..1);
        }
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
    let pixels: &[[f32; 4]] = bytemuck::cast_slice(&bytes);
    let color = |x: f32, z: f32| pixels[((z + half) as u32 * PIXELS + (x + half) as u32) as usize];
    let red = |x: f32, z: f32| color(x, z)[0];

    let sky = mood.sky.x + mood.dark.x;
    let sunny = mood.sun.x * mood.toward.y + sky;
    // The roof ends at x = 0 and the sun stands on that side, so its light reaches
    // 8 * x / y blocks below it.
    let reach = 8.0 * mood.toward.x / mood.toward.y;
    assert!((red(20.5, 0.5) - sunny).abs() < 0.05, "open land");
    let below = red(-reach + 1.5, 0.5);
    assert!(
        below > mood.sun.x * mood.toward.y,
        "sun below the edge: {below}"
    );
    let shaded = red(-reach - 1.5, 0.5);
    assert!(shaded < sky, "shadow: {shaded}");
    let deep = red(-25.5, 0.5);
    assert!((deep - mood.dark.x).abs() < 0.005, "deep: {deep}");

    let wet = red(11.5, -20.5);
    let dry = red(23.5, -20.5);
    assert!(
        dry > 0.01 && wet < dry * 0.1,
        "below a branch {wet}, below an island {dry}"
    );
    let [open, hidden, pierced] = [red(-8.5, -27.5), red(-19.5, -27.5), red(-12.5, -27.5)];
    assert!(
        open < dry * 0.1 && hidden <= open && pierced < dry * 0.1,
        "a bed in open water {open}, below a rock in the water {hidden}, \
         and below one that rises out of it {pierced}"
    );

    // The light of the sun falls at a slant, so it crosses more water.
    let depth = 3.8;
    let slant = depth / mood.toward.y;
    for (i, part) in [64, 128, 255].into_iter().enumerate() {
        let water = crate::paint::light(part);
        let kept = |blocks: f32| {
            water.powf(blocks * glow::WATER_COLORS) * (-blocks * glow::WATER_DIMS).exp()
        };
        let sun = mood.sun[i] * mood.toward.y * kept(slant);
        let expected = sun + (mood.sky[i] + mood.dark[i]) * kept(depth);
        let found = color(25.5, 25.5)[i];
        assert!((found / expected - 1.0).abs() < 0.03, "{found} {expected}");
    }
}

#[path = "afterglow_tests.rs"]
mod afterglow_tests;

#[test]
fn the_widest_retained_ball_stays_inside_full_skylight_and_water() {
    for eye in [Vec3::splat(15.99), Vec3::splat(-15.99)] {
        let map = maps(eye, Vec3::NEG_Y, toward(), 16, true)[OVERHEAD];
        for side in [Vec3::X, Vec3::Z, Vec3::NEG_X, Vec3::NEG_Z] {
            let edge = eye + side * (19.0 * 16.0) - Vec3::Y * 20.0;
            assert!(inside(map, edge));
            assert!(map.project_point3(edge).truncate().abs().max_element() < 0.8);
        }
    }
}

#[test]
fn loaded_seabeds_fit_the_water_map_even_when_looking_down() {
    // Eleven loaded chunks and two retained ones, with the eye at the
    // opposite edge of its own chunk.
    for ahead in [Vec3::NEG_Y, Vec3::X] {
        let map = maps(EYE, ahead, toward(), 11, true)[OVERHEAD];
        for side in [Vec3::X, Vec3::Z, Vec3::NEG_X, Vec3::NEG_Z] {
            assert!(inside(map, EYE + side * 224.0 - Vec3::Y * 20.0));
        }
    }
}

/// Rounding can leave a direction a little longer than 1. A power of the negative number that
/// remains is not a number, and such a pixel spreads into the glare around it.
#[test]
#[ignore = "requires a graphics adapter"]
fn the_air_and_its_mirror_have_a_color_straight_up_and_down() {
    let probe = "
        @group(0) @binding(9) var<storage, read_write> wrong: array<atomic<u32>, 2>;
        fn is_number(color: vec3<f32>) -> bool {
          return all((bitcast<vec3<u32>>(color) & vec3<u32>(0x7fffffffu)) < vec3<u32>(0x7f800000u));
        }
        @compute @workgroup_size(64) fn probe(@builtin(global_invocation_id) id: vec3<u32>) {
          let up = normalize(vec3<f32>(
            f32(id.x % 257u) * 0.00002, 0.3 + f32(id.y) * 0.00137, f32(id.x / 257u) * 0.00003));
          if !is_number(air(up)) { atomicAdd(&wrong[0], 1u); }
          let place = light.eye.xyz - up * (1.0 + f32(id.y) * 0.1);
          let shown = mirrored(place, vec4<f32>(0.2, 0.4, 0.5, 0.6), 0.0, 1.0, 1.0, vec3<f32>(0.0));
          if !is_number(shown.rgb) { atomicAdd(&wrong[1], 1u); }
        }";
    let source = [include_str!("paint.wgsl"), SOURCE, probe].concat();
    let instance = wgpu::Instance::default();
    let adapter = pollster::block_on(instance.request_adapter(&Default::default())).unwrap();
    let (device, queue) =
        crate::gpu::plain(pollster::block_on(adapter.request_device(&Default::default())).unwrap());
    let module = device.create_shader_module(wgpu::ShaderModuleDescriptor {
        label: None,
        source: wgpu::ShaderSource::Wgsl(source.into()),
    });
    let pipeline = device.create_compute_pipeline(&wgpu::ComputePipelineDescriptor {
        label: None,
        layout: None,
        module: &module,
        entry_point: None,
        compilation_options: Default::default(),
        cache: None,
    });
    let buffer = |size, usage| {
        device.create_buffer(&wgpu::BufferDescriptor {
            label: None,
            size,
            usage,
            mapped_at_creation: false,
        })
    };
    let wrong = buffer(
        8,
        wgpu::BufferUsages::STORAGE | wgpu::BufferUsages::COPY_SRC,
    );
    let read = buffer(
        8,
        wgpu::BufferUsages::MAP_READ | wgpu::BufferUsages::COPY_DST,
    );
    // No light at all is enough, because nothing times a wrong number is still wrong.
    let light = buffer(4096, wgpu::BufferUsages::UNIFORM);
    let mut encoder = device.create_command_encoder(&Default::default());
    let mut pass = encoder.begin_compute_pass(&Default::default());
    pass.set_pipeline(&pipeline);
    for (index, binding, buffer) in [(0, 9, &wrong), (2, 0, &light)] {
        let group = device.create_bind_group(&wgpu::BindGroupDescriptor {
            label: None,
            layout: &pipeline.get_bind_group_layout(index),
            entries: &[wgpu::BindGroupEntry {
                binding,
                resource: buffer.as_entire_binding(),
            }],
        });
        pass.set_bind_group(index, &group as &wgpu::BindGroup, &[]);
    }
    let empty = device.create_bind_group(&wgpu::BindGroupDescriptor {
        label: None,
        layout: &pipeline.get_bind_group_layout(1),
        entries: &[],
    });
    pass.set_bind_group(1, &empty as &wgpu::BindGroup, &[]);
    pass.dispatch_workgroups(256, 1024, 1);
    drop(pass);
    encoder.copy_buffer_to_buffer(&wrong, 0, &read, 0, 8);
    queue.submit([encoder.finish()]);
    read.slice(..).map_async(wgpu::MapMode::Read, |_| {});
    let _ = device.poll(wgpu::PollType::wait_indefinitely());
    let found = read.slice(..).get_mapped_range().unwrap().to_vec();
    assert_eq!(bytemuck::cast_slice::<u8, u32>(&found), [0, 0]);
}

/// What stands nearer to the sun hides what lies behind it, so it is drawn first.
#[test]
fn land_enters_a_map_from_near_to_far_as_the_light_sees_it() {
    let map = maps(EYE, ahead(), toward(), 11, true)[1];
    let towards = |blocks: f32| {
        let low = EYE + toward() * blocks;
        ([low.to_array(), (low + 16.0).to_array()], blocks)
    };
    let aside = toward().cross(Vec3::Y).normalize() * 400.0;
    let outside = ([aside.to_array(), (aside + 16.0).to_array()], 0.0);
    let boxes = [
        towards(40.0),
        towards(-30.0),
        outside,
        towards(300.0),
        towards(0.0),
    ];
    let mut reach = Reach::new(map, true, false);
    assert_eq!(
        reach.nearest_first(boxes.into_iter()),
        [300.0, 40.0, 0.0, -30.0]
    );
    reach.ordered = false;
    assert_eq!(
        reach.nearest_first(boxes.into_iter()),
        [40.0, -30.0, 300.0, 0.0]
    );
}
