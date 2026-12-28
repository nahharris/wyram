use super::super::coverage::Coverage;
use super::*;
use crate::paint::{Paint, Painter, Palette};
use crate::{clouds::Heights, film, fog, sky};
use wyram_core::worldgen::TileColumns;

/// Chunks are loaded this far around the eye.
const NEAR: i32 = 4;
const CENTER: Vec3 = Vec3::new(8.0, -200.0, 8.0);
const BLACK: [u8; 3] = [0; 3];

/// Asks for the light on a white floor.
const FLOOR: &str = "
@group(0) @binding(0) var<uniform> middle: vec4<f32>;
@vertex fn vs_main(@builtin(vertex_index) i: u32) -> @builtin(position) vec4<f32> {
  return vec4<f32>(f32(i % 2u) * 4.0 - 1.0, f32(i / 2u) * 4.0 - 1.0, 0.5, 1.0);
}
@fragment fn fs_main(@builtin(position) at: vec4<f32>) -> @location(0) vec4<f32> {
  return lit(middle.xyz + vec3<f32>(at.x, 0.0, at.y) * 0.01, bitcast<u32>(middle.w));
}
";

/// A tile of cells of 2 blocks whose columns differ along Z.
fn columns(z: i32, column: &impl Fn(i32) -> Vec<(i16, u16)>) -> TileColumns {
    let mut bytes = (-1000i16).to_le_bytes().to_vec();
    for row in -1..=TILE_CELLS {
        for _ in -1..=TILE_CELLS {
            let runs = column((z * TILE_CELLS + row) * 2 + 1);
            bytes.extend((runs.len() as u16).to_le_bytes());
            for (top, id) in runs {
                bytes.extend(top.to_le_bytes());
                bytes.extend(id.to_le_bytes());
            }
        }
    }
    TileColumns::decode(&bytes).unwrap()
}

/// A world whose columns differ along Z. No chunk above the eye casts any shadow, as if none
/// of them was loaded.
pub(super) struct World {
    device: crate::gpu::Device,
    pub queue: crate::gpu::Queue,
    painter: Painter,
    pub shared: Shared,
    renderer: Renderer,
    light: light::Light,
    coverage: Coverage,
    near: i32,
    /// Whether the light is told where it need not search, as in the game.
    pub shortcuts: bool,
    pub hour: f32,
    pub weather: sky::Weather,
    pub cloud_heights: Heights,
}

impl World {
    pub fn new(column: impl Fn(i32) -> Vec<(i16, u16)>) -> Self {
        let instance = wgpu::Instance::default();
        let adapter = pollster::block_on(instance.request_adapter(&Default::default())).unwrap();
        let (device, queue) = crate::gpu::plain(
            pollster::block_on(adapter.request_device(&Default::default())).unwrap(),
        );
        let palette = Palette::new(
            &HashMap::from([(1, [255; 3])]),
            &Default::default(),
            &HashMap::new(),
            1,
        );
        let painter = Painter::new(&device, &queue, &palette);
        let shared = Shared::new(&device);
        let mut light = light::Light::new(&device, &queue, &shared, &painter.layout);
        light.set_depths(NEAR, [NEAR * 16 - 8, 256, 1408].map(|v| v as f32));
        let renderer = Renderer::new(
            &device,
            film::FORMAT,
            &shared,
            &painter.layout,
            &light.layout,
        );
        let mut slots = ground::Slots::default();
        for (x, z) in (-6..6).flat_map(|x| (-6..6).map(move |z| (x, z))) {
            let tile = columns(z, &column);
            let place = slots.insert([ground::CELL, x, z]).unwrap();
            shared.write_heights(&queue, place, &ground::measure(&tile, &|id| id != 0));
        }
        Self {
            device,
            queue,
            painter,
            shared,
            renderer,
            light,
            coverage: Coverage::new(128, 4),
            near: NEAR,
            shortcuts: true,
            hour: 10.0,
            weather: Default::default(),
            cloud_heights: Default::default(),
        }
    }

    fn mood(&self) -> sky::Mood {
        sky::Mood {
            heights: self.cloud_heights,
            ..sky::mood(self.hour, self.weather)
        }
    }

    /// Draws all chunks in a ball around a place, except some.
    pub fn load(&mut self, center: Vec3, except: &[[i32; 3]]) {
        self.coverage = Coverage::new(128, 4);
        let middle = center.to_array().map(|v| (v as i32).div_euclid(16));
        let steps = || -self.near..=self.near;
        for x in steps() {
            for (y, z) in steps().flat_map(|y| steps().map(move |z| (y, z))) {
                let key = [middle[0] + x, middle[1] + y, middle[2] + z];
                if x * x + y * y + z * z <= self.near * self.near && !except.contains(&key) {
                    self.coverage.mark(key);
                }
            }
        }
    }

    fn prepare(&mut self, eye: Vec3, ahead: Vec3) -> crate::gpu::CommandEncoder {
        let mood = self.mood();
        let (queue, coverage) = (&self.queue, &mut self.coverage);
        self.renderer.prepare(
            queue,
            &self.shared,
            coverage,
            Mat4::IDENTITY,
            eye,
            [1.0, 2.0],
        );
        let view = light::View {
            eye,
            ahead,
            up: Vec3::Y,
            reach: [0.1; 2],
        };
        let drawn = super::super::drawn(coverage, eye, self.near);
        let highest = f32::from(self.shared.highest_ground());
        let free = [highest, drawn];
        self.light.set_free(if self.shortcuts {
            free
        } else {
            [f32::MAX, 0.0]
        });
        self.light.prepare(queue, &mood, &view);
        let mut encoder = self.device.create_command_encoder(&Default::default());
        let nothing = |_: &mut crate::gpu::RenderPass<'_>, _: &light::Reach| {};
        let recorder = crate::Recorder::new(&mut encoder);
        self.light
            .cast(recorder, &self.painter.group, nothing, nothing);
        encoder
    }

    fn texture(
        &self,
        format: wgpu::TextureFormat,
        usage: wgpu::TextureUsages,
    ) -> crate::gpu::Texture {
        self.device.create_texture(&wgpu::TextureDescriptor {
            label: None,
            size: wgpu::Extent3d {
                width: 64,
                height: 64,
                depth_or_array_layers: 1,
            },
            mip_level_count: 1,
            sample_count: 1,
            dimension: wgpu::TextureDimension::D2,
            format,
            usage: wgpu::TextureUsages::RENDER_ATTACHMENT | usage,
            view_formats: &[],
        })
    }

    /// Finishes the work and reads the middle of a picture.
    fn read(
        &self,
        mut encoder: crate::gpu::CommandEncoder,
        image: &crate::gpu::Texture,
    ) -> Vec<u8> {
        let buffer = self.device.create_buffer(&wgpu::BufferDescriptor {
            label: None,
            size: 16,
            usage: wgpu::BufferUsages::COPY_DST | wgpu::BufferUsages::MAP_READ,
            mapped_at_creation: false,
        });
        let mut middle = image.as_image_copy();
        middle.origin = wgpu::Origin3d { x: 32, y: 32, z: 0 };
        encoder.copy_texture_to_buffer(
            middle,
            wgpu::TexelCopyBufferInfo {
                buffer: &buffer,
                layout: Default::default(),
            },
            wgpu::Extent3d::default(),
        );
        self.queue.submit([encoder.finish()]);
        buffer.slice(..).map_async(wgpu::MapMode::Read, |_| {});
        self.device
            .poll(wgpu::PollType::wait_indefinitely())
            .unwrap();
        buffer.slice(..).get_mapped_range().unwrap().to_vec()
    }

    /// The color on the screen where something white is a distance away, or nothing at all.
    pub fn see(&mut self, eye: Vec3, ahead: Vec3, distance: Option<f32>) -> [u8; 3] {
        let mut encoder = self.prepare(eye, ahead);
        let depth = self
            .texture(
                wgpu::TextureFormat::Depth32Float,
                wgpu::TextureUsages::TEXTURE_BINDING,
            )
            .create_view(&Default::default());
        let screen = self.texture(
            wgpu::TextureFormat::Rgba8Unorm,
            wgpu::TextureUsages::COPY_SRC,
        );
        let size = [64; 2];
        let fog = fog::Fog::new(&self.device, &self.light.layout, &depth, size);
        let film = film::Film::new(&self.device, screen.format(), size, &depth, &fog.views);
        let mood = self.mood();
        film.expose(&self.queue, &mood, self.light.clouds_first(&mood, eye.y));
        encoder.begin_render_pass(&wgpu::RenderPassDescriptor {
            color_attachments: &[Some(wgpu::RenderPassColorAttachment {
                view: &film.view,
                depth_slice: None,
                resolve_target: None,
                ops: wgpu::Operations {
                    load: wgpu::LoadOp::Clear(wgpu::Color::WHITE),
                    store: wgpu::StoreOp::Store,
                },
            })],
            depth_stencil_attachment: Some(wgpu::RenderPassDepthStencilAttachment {
                view: &depth,
                depth_ops: Some(wgpu::Operations {
                    load: wgpu::LoadOp::Clear(distance.map_or(0.0, |blocks| 0.05 / blocks)),
                    store: wgpu::StoreOp::Store,
                }),
                stencil_ops: None,
            }),
            ..Default::default()
        });
        fog.draw(&mut encoder, &self.light.group);
        film.develop(
            crate::Recorder::new(&mut encoder),
            &screen.create_view(&Default::default()),
        );
        self.read(encoder, &screen)[..3].try_into().unwrap()
    }

    /// The light on a white floor, seen from right above it.
    pub fn floor(&mut self, place: Vec3) -> [f32; 3] {
        self.floor_from(place, place.y + 2.0)
    }

    /// The light on a white floor while the eye is at some height.
    pub fn floor_from(&mut self, place: Vec3, height: f32) -> [f32; 3] {
        // The large maps take turns to follow the eye.
        for _ in 0..3 {
            let maps = self.prepare(place.with_y(height), Vec3::Z);
            self.queue.submit([maps.finish()]);
        }
        let mut encoder = self.prepare(place.with_y(height), Vec3::Z);
        let paint = f32::from_bits(bytemuck::cast(Paint::block(1, 2, false)));
        let middle = self.device.create_buffer(&wgpu::BufferDescriptor {
            label: None,
            size: 16,
            usage: wgpu::BufferUsages::UNIFORM | wgpu::BufferUsages::COPY_DST,
            mapped_at_creation: false,
        });
        let values = place.extend(paint).to_array();
        self.queue
            .write_buffer(&middle, 0, bytemuck::cast_slice(&values));
        let layout = self
            .device
            .create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
                label: None,
                entries: &[wgpu::BindGroupLayoutEntry {
                    binding: 0,
                    visibility: wgpu::ShaderStages::FRAGMENT,
                    ty: wgpu::BindingType::Buffer {
                        ty: wgpu::BufferBindingType::Uniform,
                        has_dynamic_offset: false,
                        min_binding_size: None,
                    },
                    count: None,
                }],
            });
        let group = self.device.create_bind_group(&wgpu::BindGroupDescriptor {
            label: None,
            layout: &layout,
            entries: &[wgpu::BindGroupEntry {
                binding: 0,
                resource: middle.as_entire_binding(),
            }],
        });
        let module = light::shader(&self.device, "Floor", FLOOR);
        let format = wgpu::TextureFormat::Rgba32Float;
        let layouts = [
            Some(&layout),
            Some(&self.painter.layout),
            Some(&self.light.layout),
        ];
        let layout = self
            .device
            .create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
                label: None,
                bind_group_layouts: &layouts,
                immediate_size: 0,
            });
        let pipeline = self
            .device
            .create_render_pipeline(&wgpu::RenderPipelineDescriptor {
                label: None,
                layout: Some(&layout),
                vertex: wgpu::VertexState {
                    module: &module,
                    entry_point: Some("vs_main"),
                    compilation_options: Default::default(),
                    buffers: &[],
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
        let image = self.texture(format, wgpu::TextureUsages::COPY_SRC);
        {
            let mut pass = encoder.begin_render_pass(&wgpu::RenderPassDescriptor {
                color_attachments: &[Some(wgpu::RenderPassColorAttachment {
                    view: &image.create_view(&Default::default()),
                    depth_slice: None,
                    resolve_target: None,
                    ops: Default::default(),
                })],
                ..Default::default()
            });
            pass.set_pipeline(&pipeline);
            pass.set_bind_group(0, &group, &[]);
            pass.set_bind_group(1, &self.painter.group, &[]);
            pass.set_bind_group(2, &self.light.group, &[]);
            pass.draw(0..3, 0..1);
        }
        let found: Vec<f32> = bytemuck::pod_collect_to_vec(&self.read(encoder, &image));
        [found[0], found[1], found[2]]
    }
}

/// A few blocks of lit fog may lie in front of the darkness.
fn is_dark([r, g, b]: [u8; 3]) -> bool {
    r.max(g).max(b) <= 12
}

fn plain(_: i32) -> Vec<(i16, u16)> {
    vec![(0, 1)]
}

/// Until the next chunk arrives, distant terrain draws the tunnel in its place, but not the
/// natural cave above it.
#[test]
#[ignore = "requires a graphics adapter"]
fn a_missing_chunk_is_dark_except_where_distant_terrain_knows_the_cave() {
    let mut world = World::new(|_| vec![(-210, 1), (-200, 0), (0, 1)]);
    for (y, dark) in [(-152.0, true), (-184.0, true), (-204.0, false)] {
        let eye = Vec3::new(8.0, y, 8.0);
        world.load(eye, &[[1, (y / 16.0_f32).floor() as i32, 0]]);
        let seen = world.see(eye, Vec3::X, Some(20.0));
        assert_eq!(seen == BLACK, dark, "{y}: {seen:?}");
        world.load(eye, &[]);
        assert_eq!(world.see(eye, Vec3::X, None), BLACK, "{y}");
    }
    // The land under a bridge is not inside of anything.
    let mut world = World::new(|_| vec![(-110, 1), (-60, 0), (-50, 1)]);
    let eye = Vec3::new(8.0, -100.0, 8.0);
    world.load(eye, &[]);
    assert!(world.see(eye, Vec3::X, None)[0] > 150);
}

#[test]
#[ignore = "requires a graphics adapter"]
fn nobody_sees_the_end_of_the_loaded_chunks_underground() {
    let mut world = World::new(plain);
    world.load(CENTER, &[]);
    let directions = [
        Vec3::X,
        Vec3::NEG_Z,
        Vec3::Y,
        Vec3::new(0.3, -0.9, 0.2).normalize(),
        Vec3::new(1.0, 1.0, -1.0).normalize(),
        Vec3::new(-0.7, 0.1, 0.71).normalize(),
    ];
    for ahead in directions {
        assert_eq!(world.see(CENTER, ahead, None), BLACK, "sky, {ahead}");
        let far = world.see(CENTER, ahead, Some(300.0));
        assert_eq!(far, BLACK, "distant land, {ahead}");
        let wall = world.see(CENTER, ahead, Some(20.0));
        assert!(wall[0] > 150, "a wall close by, {ahead}: {wall:?}");
    }

    // Chunks that have not arrived yet are dark as well.
    let gap = [0, -13, 1];
    world.load(CENTER, &[gap]);
    assert_eq!(world.see(CENTER, Vec3::Z, Some(30.0)), BLACK);
    assert!(world.see(CENTER, Vec3::Z, Some(7.0))[0] > 150);

    // Down a narrow shaft from the surface.
    let above = Vec3::new(8.0, 3.0, 8.0);
    world.load(above, &[]);
    assert!(is_dark(world.see(above, Vec3::NEG_Y, None)));
    assert!(world.see(above, Vec3::NEG_Y, Some(12.0))[0] > 150);
}

#[test]
#[ignore = "requires a graphics adapter"]
fn the_end_of_a_sixteen_chunk_cave_is_dark() {
    let mut world = World::new(plain);
    world.near = 16;
    world.light.set_depths(16, [248.0, 448.0, 2048.0]);
    world.load(CENTER, &[]);
    for ahead in [Vec3::X, Vec3::new(0.61, -0.59, 0.53).normalize()] {
        assert!(world.see(CENTER, ahead, Some(160.0))[0] > 150);
        assert_eq!(world.see(CENTER, ahead, Some(300.0)), BLACK);
        assert_eq!(world.see(CENTER, ahead, None), BLACK);
    }
}

#[test]
#[ignore = "requires a graphics adapter"]
fn views_over_land_and_out_of_a_cave_stay_bright() {
    // A cliff 24 blocks ahead of a cave 100 blocks below the land above it.
    let mut world = World::new(|z| vec![(if z < 32 { 0 } else { -110 }, 1)]);
    let cave = Vec3::new(8.0, -100.0, 8.0);
    world.load(cave, &[]);
    assert!(world.see(cave, Vec3::Z, None)[0] > 150, "out of the cave");
    assert!(world.see(cave, Vec3::Z, Some(400.0))[0] > 150);
    assert_eq!(world.see(cave, Vec3::NEG_Z, None), BLACK, "into the cave");
    let outside = Vec3::new(8.0, -100.0, 40.0);
    world.load(outside, &[]);
    assert!(world.see(outside, Vec3::Z, None)[0] > 150);
    assert!(is_dark(world.see(outside, Vec3::NEG_Z, None)));
    // The face of the cliff, from far away.
    let far = Vec3::new(8.0, -60.0, 92.0);
    world.load(far, &[]);
    assert!(world.see(far, Vec3::NEG_Z, Some(60.0))[0] > 150);

    let meadow = Vec3::new(8.0, 6.0, -60.0);
    world.load(meadow, &[]);
    let down = Vec3::new(0.0, -0.04, -1.0).normalize();
    assert!(world.see(meadow, Vec3::Y, None)[0] > 150);
    assert!(world.see(meadow, down, Some(150.0))[0] > 150);
}

#[test]
#[ignore = "requires a graphics adapter"]
fn no_light_falls_through_ground_that_is_not_loaded() {
    let mut world = World::new(plain);
    let deep = Vec3::new(8.0, -150.0, 8.0);
    let mut faint = Vec::new();
    for hour in [7.0, 12.0, 17.5, 0.0] {
        world.hour = hour;
        let mood = sky::mood(hour, Default::default());
        let open = world.floor(Vec3::new(8.0, 0.0, 8.0));
        let full = mood.sun.x * mood.toward.y + mood.sky.x + mood.dark.x;
        assert!((open[0] / full - 1.0).abs() < 0.05, "{hour}: {open:?}");
        faint.push(world.floor(deep).map(|v| v * mood.exposure));
    }
    // The map from above starts 96 blocks over the eye. This cave is not deep, but the map
    // misses the land above it as soon as the eye is well below.
    world.hour = 12.0;
    let cave = Vec3::new(8.0, -30.0, 8.0);
    let mood = sky::mood(12.0, Default::default());
    let sunny = mood.sun.x * mood.toward.y;
    let near = world.floor_from(cave, cave.y + 2.0)[0];
    let far = world.floor_from(cave, cave.y - 60.0)[0];
    assert!(near > sunny + mood.sky.x * 0.9, "{near}");
    assert!(far < sunny + mood.dark.x + 0.01, "{far}");
    // The depths look the same at any time of day.
    for seen in &faint {
        for (a, b) in seen.iter().zip(&faint[0]) {
            assert!((a - b).abs() < 1e-4 && *a < 0.1, "{faint:?}");
        }
    }
    // Games without distant terrain do not know the ground.
    world.hour = 12.0;
    world.light.set_depths(NEAR, [0.0; 3]);
    assert!(world.floor(deep)[0] > 1.0);
    assert!(world.see(CENTER, Vec3::X, None)[0] > 150);
}

/// The marks are read a second time here, so they must be found in the same places.
#[test]
#[ignore = "requires a graphics adapter"]
fn the_darkness_finds_the_same_marks_as_the_client() {
    let mut world = World::new(plain);
    let mut random = 7u64;
    let mut pick = |from: i32, to: i32| {
        random = random.wrapping_mul(6364136223846793005).wrapping_add(1);
        from + ((random >> 33) % (to - from) as u64) as i32
    };
    for _ in 0..60 {
        // Around the corners of tiles and of the repeating layers, on both sides of zero.
        let chunk = [pick(-7, 7), pick(-50, -8), pick(-7, 7)];
        let eye = Vec3::from(chunk.map(|v| (v * 16 + 8) as f32));
        world.load(eye, &[]);
        let axis = pick(0, 3) as usize;
        let mut ahead = Vec3::ZERO;
        ahead[axis] = if pick(0, 2) == 0 { 1.0 } else { -1.0 };
        let mut next = chunk;
        next[axis] += ahead[axis] as i32;
        assert!(world.see(eye, ahead, Some(22.0))[0] > 150, "{chunk:?}");
        world.load(eye, &[next]);
        assert_eq!(world.see(eye, ahead, Some(22.0)), BLACK, "{chunk:?}");
    }
}

/// The orders of `verification/tla/Heights.tla`, through the real worker and texture.
#[test]
#[ignore = "requires a graphics adapter"]
fn heights_come_and_go_with_their_tiles() {
    use super::super::{Config, Distant, Shape, Tile};

    // Both lie at the same place in the texture, 1,024 blocks apart. One has high land, the
    // other a deep valley. The window around an eye holds only the one below it.
    let (high, deep) = ([2, 0, 0], [2, 16, 0]);
    let (here, there) = (CENTER, CENTER + Vec3::X * 1024.0);
    let tile = |key: TileKey| Tile {
        key,
        columns: columns(0, &|_| vec![(if key == high { 99 } else { -201 }, 1)]),
    };
    let mut world = World::new(plain);
    let config = Config {
        detail: None,
        near: NEAR,
        shape: Shape::Ball,
        rings: 3,
        layers: [-63, 64],
    };
    let layouts = [&world.painter.layout, &world.light.layout];
    let mut distant = Distant::new(
        &world.device,
        film::FORMAT,
        &world.shared,
        layouts,
        config,
        Default::default(),
    )
    .unwrap();
    fn frame(distant: &mut Distant, world: &World, eye: Vec3) {
        let (device, queue) = (&world.device, &world.queue);
        distant.prepare(device, queue, &world.shared, (Mat4::IDENTITY, eye));
    }
    // The worker keeps the order, so all earlier tiles are done together with this one.
    let settle = |distant: &mut Distant, world: &World, eye: Vec3| {
        let last = [2, (eye.x as i32).div_euclid(64) + 5, 5];
        distant.receive(tile(last));
        while !distant.heights.shows(last) {
            frame(distant, world, eye);
        }
        distant.forget(last);
    };
    // Below high land it is dark. Without heights the ground counts as 32 blocks below zero.
    let shown = |distant: &mut Distant, world: &mut World, eye: Vec3| {
        frame(distant, world, eye);
        let [zero, valley] = [0.0, -200.0].map(|y| world.floor(eye.with_y(y))[0] > 1.0);
        match (zero, valley) {
            (false, false) => Some(high),
            (true, true) => Some(deep),
            (true, false) => None,
            other => panic!("{other:?}"),
        }
    };

    let none = "an earlier world stays";
    assert_eq!(shown(&mut distant, &mut world, here), None, "{none}");
    distant.receive(tile(high));
    settle(&mut distant, &world, here);
    assert_eq!(shown(&mut distant, &mut world, here), Some(high));
    distant.forget(high);
    let none = "a dropped tile stays";
    assert_eq!(shown(&mut distant, &mut world, here), None, "{none}");

    distant.receive(tile(high));
    distant.forget(high);
    settle(&mut distant, &world, here);
    let none = "dropped while it was made";
    assert_eq!(shown(&mut distant, &mut world, here), None, "{none}");

    distant.receive(tile(high));
    settle(&mut distant, &world, here);
    distant.forget(high);
    distant.receive(tile(high));
    settle(&mut distant, &world, here);
    let again = "wanted again";
    assert_eq!(shown(&mut distant, &mut world, here), Some(high), "{again}");

    // A ring wider than the texture wants both at once.
    distant.receive(tile(deep));
    settle(&mut distant, &world, here);
    let outside = "a tile outside the window is written";
    assert_eq!(
        shown(&mut distant, &mut world, here),
        Some(high),
        "{outside}"
    );
    for (eye, under) in [(there, deep), (here, high), (there, deep)] {
        let entered = "a loaded tile is missing where the window has come";
        assert_eq!(
            shown(&mut distant, &mut world, eye),
            Some(under),
            "{entered}"
        );
    }
    // The eye is above `deep` now. Each tile is dropped from afar and from above.
    distant.forget(high);
    let other = "a tile dropped outside the window takes heights inside it";
    assert_eq!(
        shown(&mut distant, &mut world, there),
        Some(deep),
        "{other}"
    );
    let none = "a dropped tile comes back with the window";
    assert_eq!(shown(&mut distant, &mut world, here), None, "{none}");
    distant.receive(tile(high));
    settle(&mut distant, &world, here);
    distant.forget(high);
    distant.receive(tile(high));
    distant.forget(deep);
    settle(&mut distant, &world, here);
    let again = "replaced between two frames";
    assert_eq!(shown(&mut distant, &mut world, here), Some(high), "{again}");
    let none = "a tile dropped outside the window comes back";
    assert_eq!(shown(&mut distant, &mut world, there), None, "{none}");
    // A jump leaves one tile and reaches the other within a single frame.
    distant.receive(tile(deep));
    settle(&mut distant, &world, here);
    let jump = "the tile that the window left stays";
    assert_eq!(shown(&mut distant, &mut world, there), Some(deep), "{jump}");
}

/// The light is told above which height nothing is covered, and how far all chunks are
/// drawn. It skips its search there. The search itself must give the same.
#[test]
#[ignore = "requires a graphics adapter"]
fn the_shortcuts_of_the_search_change_no_picture() {
    // Land with a tunnel far below, a plain, and a valley beyond a cliff.
    let mut world = World::new(|z| match z {
        ..-32 => vec![(-210, 1), (-200, 0), (0, 1)],
        -32..32 => vec![(0, 1)],
        _ => vec![(-110, 1)],
    });
    let mut random = 11u64;
    let mut pick = |from: i32, to: i32| {
        random = random.wrapping_mul(6364136223846793005).wrapping_add(1);
        from + ((random >> 33) % (to - from) as u64) as i32
    };
    let mut taken = [0; 2];
    for round in 0..60 {
        // Above the land, in the valley, in the tunnel and inside the ground.
        let eye = [pick(-90, 90), pick(-230, 70), pick(-90, 90)].map(|v| v as f32 + 0.5);
        let eye = Vec3::from(eye);
        let ahead = Vec3::from([(); 3].map(|_| pick(-100, 101) as f32));
        // Every other time a chunk nearby has not arrived yet, and the eye looks there.
        let gap = [eye.x, eye.y, eye.z].map(|v| (v / 16.0).floor() as i32 + pick(-3, 4));
        let missing = round % 2 == 0;
        let gaps = [gap];
        world.load(eye, if missing { &gaps } else { &[] });
        let there = Vec3::from(gap.map(|v| v as f32 * 16.0 + 8.0)) - eye;
        let ahead = if missing { there } else { ahead };
        let ahead = ahead.try_normalize().unwrap_or(Vec3::X);
        let near = there.length() + pick(-8, 30) as f32;
        let far = [None, Some(near.max(2.0)), Some(pick(60, 400) as f32)];
        // The large maps take turns to follow the eye, so they settle first.
        world.floor(eye);
        let mut look = |shortcuts| {
            world.shortcuts = shortcuts;
            (far.map(|far| world.see(eye, ahead, far)), world.floor(eye))
        };
        let (with, without) = (look(true), look(false));
        assert_eq!(with, without, "{eye} {ahead} {far:?}");
        taken[0] += u32::from(eye.y > f32::from(world.shared.highest_ground()));
        let drawn = super::super::drawn(&world.coverage, eye, NEAR);
        taken[1] += u32::from(drawn > 0.0 && eye.y < 0.0);
    }
    // Both shortcuts had their turn.
    assert!(taken[0] > 5 && taken[1] > 5, "{taken:?}");
}
