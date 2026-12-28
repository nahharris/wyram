use super::super::coverage::Coverage;
use super::super::place::tile;
use super::*;
use crate::paint::{Painter, Palette};
use crate::world::{Descriptors, RenderDescriptor, VoxelWorld};
use std::sync::Arc;
#[cfg(not(diagnostics))]
use wgpu::util::DeviceExt;
use wyram_core::worldgen::{Generator, Settings, TileColumns};

const PIXELS: u32 = 512;
/// Tiles and loaded chunks on each side of the one in the middle.
const TILES: i32 = 2;
const CHUNKS: i32 = 3;

const NEAR: &str = "
@group(0) @binding(0) var<uniform> camera: mat4x4<f32>;
@vertex fn vs_main(@location(0) position: vec3<f32>) -> @builtin(position) vec4<f32> {
  return camera * vec4<f32>(position, 1.0);
}
@fragment fn fs_main() -> @location(0) vec4<f32> { return vec4<f32>(1.0); }
";

/// Draws generated land from above, with a part of its chunks loaded.
struct Scene {
    device: crate::gpu::Device,
    queue: crate::gpu::Queue,
    painter: Painter,
    light: light::Light,
    shared: Shared,
    renderer: Renderer,
    coverage: Coverage,
    near: crate::gpu::RenderPipeline,
    chunks: HashMap<[i32; 3], (crate::gpu::Buffer, u32)>,
    marked: Vec<[i32; 3]>,
    middle: Vec3,
}

impl Scene {
    fn new() -> Self {
        Self::with_palette(&Palette::default())
    }

    fn with_palette(palette: &Palette) -> Self {
        let instance = wgpu::Instance::default();
        let adapter = pollster::block_on(instance.request_adapter(&Default::default())).unwrap();
        let (device, queue) = crate::gpu::plain(
            pollster::block_on(adapter.request_device(&Default::default())).unwrap(),
        );
        let painter = Painter::new(&device, &queue, palette);
        let shared = Shared::new(&device);
        let light = light::Light::new(&device, &queue, &shared, &painter.layout);
        let format = wgpu::TextureFormat::Rgba8Unorm;
        let renderer = Renderer::new(&device, format, &shared, &painter.layout, &light.layout);
        let module = device.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: None,
            source: wgpu::ShaderSource::Wgsl(NEAR.into()),
        });
        let near = device.create_render_pipeline(&wgpu::RenderPipelineDescriptor {
            label: None,
            layout: None,
            vertex: wgpu::VertexState {
                module: &module,
                entry_point: None,
                compilation_options: Default::default(),
                buffers: &[Some(Vertex::layout())],
            },
            fragment: Some(wgpu::FragmentState {
                module: &module,
                entry_point: None,
                compilation_options: Default::default(),
                targets: &[Some(format.into())],
            }),
            primitive: wgpu::PrimitiveState {
                cull_mode: Some(wgpu::Face::Back),
                ..Default::default()
            },
            depth_stencil: Some(wgpu::DepthStencilState {
                format: wgpu::TextureFormat::Depth32Float,
                depth_write_enabled: Some(true),
                depth_compare: Some(crate::DEPTH_COMPARE),
                stencil: Default::default(),
                bias: Default::default(),
            }),
            multisample: Default::default(),
            multiview_mask: None,
            cache: None,
        });
        Self {
            device,
            queue,
            painter,
            light,
            shared,
            renderer,
            coverage: Coverage::new(32, 1),
            near,
            chunks: HashMap::new(),
            marked: Vec::new(),
            middle: Vec3::ZERO,
        }
    }

    /// Moves to a tile with distant terrain around it.
    fn go(&mut self, land: &Generator, water: &Arc<Descriptors>, tile: [i32; 2]) {
        self.coverage = Coverage::new(32, 1);
        for x in -TILES..=TILES {
            for z in -TILES..=TILES {
                let key = [2, tile[0] + x, tile[1] + z];
                let bytes = land.distant_tile(2, [key[1], key[2]], &[]).unwrap();
                let columns = TileColumns::decode(&bytes).unwrap();
                let mesh = super::super::mesh::build(key, &columns, water);
                self.renderer.insert(&self.device, &self.queue, key, &mesh);
                self.coverage.add_tile(key, &mesh.faces);
            }
        }
        let [x, z] = tile.map(|v| v * 64 + 32);
        let height = land.column(x, z).height;
        self.middle = Vec3::new(x as f32, height as f32, z as f32);
    }

    /// Draws only these of the chunks that are loaded.
    fn load(&mut self, world: &mut VoxelWorld, keys: &[[i32; 3]]) {
        self.chunks.clear();
        for key in self.marked.drain(..) {
            self.coverage.leave(key);
        }
        self.coverage.release([0, 0], 0);
        self.marked.extend(keys);
        for key in keys {
            self.coverage.mark(*key);
            let vertices = world.mesh_job(*key).unwrap().build();
            if !vertices.is_empty() {
                let buffer = self
                    .device
                    .create_buffer_init(&wgpu::util::BufferInitDescriptor {
                        label: None,
                        contents: bytemuck::cast_slice(&vertices),
                        usage: wgpu::BufferUsages::VERTEX,
                    });
                self.chunks.insert(*key, (buffer, vertices.len() as u32));
            }
        }
    }

    /// Finishes the work and returns the picture.
    fn read(
        &self,
        mut encoder: crate::gpu::CommandEncoder,
        image: &crate::gpu::Texture,
    ) -> Vec<[u8; 4]> {
        let readback = self.device.create_buffer(&wgpu::BufferDescriptor {
            label: None,
            size: u64::from(PIXELS * PIXELS * 4),
            usage: wgpu::BufferUsages::COPY_DST | wgpu::BufferUsages::MAP_READ,
            mapped_at_creation: false,
        });
        encoder.copy_texture_to_buffer(
            image.as_image_copy(),
            wgpu::TexelCopyBufferInfo {
                buffer: &readback,
                layout: wgpu::TexelCopyBufferLayout {
                    offset: 0,
                    bytes_per_row: Some(PIXELS * 4),
                    rows_per_image: None,
                },
            },
            image.size(),
        );
        self.queue.submit([encoder.finish()]);
        readback.slice(..).map_async(wgpu::MapMode::Read, |_| {});
        self.device
            .poll(wgpu::PollType::wait_indefinitely())
            .unwrap();
        let bytes = readback.slice(..).get_mapped_range().unwrap();
        bytes.as_chunks::<4>().0.to_vec()
    }

    fn texture(
        &self,
        format: wgpu::TextureFormat,
        usage: wgpu::TextureUsages,
    ) -> crate::gpu::Texture {
        self.device.create_texture(&wgpu::TextureDescriptor {
            label: None,
            size: wgpu::Extent3d {
                width: PIXELS,
                height: PIXELS,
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

    /// Counts places that show nothing at all, seen against a direction. Faces only show
    /// their front, so a crack shows nothing even with other land behind it. A block is
    /// about 8 pixels wide. Single empty pixels occur wherever long faces meet short ones.
    fn picture(&mut self, toward: Vec3) -> Vec<[u8; 4]> {
        self.picture_at(toward, 600.0, [1e6, 2e6])
    }

    fn picture_at(&mut self, toward: Vec3, distance: f32, fog: [f32; 2]) -> Vec<[u8; 4]> {
        let eye = self.middle + toward.normalize() * distance;
        let up = if toward.x == 0.0 && toward.z == 0.0 {
            Vec3::Z
        } else {
            Vec3::Y
        };
        let matrix = Mat4::perspective_infinite_reverse_rh(0.107, 1.0, 1.0)
            * Mat4::look_to_rh(eye, -toward.normalize(), up);
        self.renderer.prepare(
            &self.queue,
            &self.shared,
            &mut self.coverage,
            matrix,
            eye,
            fog,
        );
        let image = self.texture(
            wgpu::TextureFormat::Rgba8Unorm,
            wgpu::TextureUsages::COPY_SRC,
        );
        let depth = self.texture(
            wgpu::TextureFormat::Depth32Float,
            wgpu::TextureUsages::empty(),
        );
        let camera = self
            .device
            .create_buffer_init(&wgpu::util::BufferInitDescriptor {
                label: None,
                contents: bytemuck::cast_slice(&matrix.to_cols_array()),
                usage: wgpu::BufferUsages::UNIFORM,
            });
        let group = self.device.create_bind_group(&wgpu::BindGroupDescriptor {
            label: None,
            layout: &self.near.get_bind_group_layout(0),
            entries: &[wgpu::BindGroupEntry {
                binding: 0,
                resource: camera.as_entire_binding(),
            }],
        });
        let mut encoder = self.device.create_command_encoder(&Default::default());
        {
            let [color, depth] = [&image, &depth].map(|t| t.create_view(&Default::default()));
            let mut pass = encoder.begin_render_pass(&wgpu::RenderPassDescriptor {
                color_attachments: &[Some(wgpu::RenderPassColorAttachment {
                    view: &color,
                    depth_slice: None,
                    resolve_target: None,
                    ops: wgpu::Operations {
                        load: wgpu::LoadOp::Clear(wgpu::Color::TRANSPARENT),
                        store: wgpu::StoreOp::Store,
                    },
                })],
                depth_stencil_attachment: Some(wgpu::RenderPassDepthStencilAttachment {
                    view: &depth,
                    depth_ops: Some(wgpu::Operations {
                        load: wgpu::LoadOp::Clear(0.0),
                        store: wgpu::StoreOp::Discard,
                    }),
                    stencil_ops: None,
                }),
                ..Default::default()
            });
            pass.set_pipeline(&self.near);
            pass.set_bind_group(0, &group, &[]);
            for (buffer, count) in self.chunks.values() {
                pass.set_vertex_buffer(0, buffer.slice(..));
                pass.draw(0..*count, 0..1);
            }
            pass.set_bind_group(1, &self.painter.group, &[]);
            pass.set_bind_group(2, &self.light.group, &[]);
            self.renderer
                .draw(&mut pass, (&Frustum::new(matrix), eye), &self.coverage);
        }
        self.read(encoder, &image)
    }

    fn holes(&mut self, toward: Vec3) -> usize {
        let pixels = self.picture(toward);
        let empty = |x: usize, y: usize| pixels[y * PIXELS as usize + x][3] == 0;
        let inside = 1..PIXELS as usize - 1;
        inside
            .clone()
            .flat_map(|y| inside.clone().map(move |x| (x, y)))
            .filter(|(x, y)| (y - 1..=y + 1).all(|y| (x - 1..=x + 1).all(|x| empty(x, y))))
            .count()
    }
}

#[test]
#[ignore = "requires a graphics adapter"]
fn distant_water_colors_the_floor_beyond_the_overhead_map() {
    let liquid = RenderDescriptor {
        liquid: 2,
        opacity: 160,
        ..Default::default()
    };
    let descriptors = Descriptors::new([(2, liquid)].into_iter());
    let palette = Palette::new(
        &HashMap::from([(1, [255; 3]), (2, [64, 128, 255])]),
        &descriptors,
        &HashMap::new(),
        1,
    );
    let mut scene = Scene::with_palette(&palette);
    // The light map stays at the player. Look straight down at the tile
    // 352 blocks away to read the two halves of the same white floor.
    let key = [2, 5, 0];
    let tile = super::super::mesh_tests::columns(|x, _| {
        if x < 16 {
            vec![(-2, 1), (23, 2)]
        } else {
            vec![(-2, 1)]
        }
    });
    let mut mesh = super::super::mesh::build(key, &tile, &descriptors);
    // Read the light falling on the floor without a reflection in front of it.
    mesh.liquid.clear();
    scene
        .renderer
        .insert(&scene.device, &scene.queue, key, &mesh);
    scene.coverage.add_tile(key, &mesh.faces);
    scene.middle = Vec3::new(352., -1., 32.);
    let view = light::View {
        eye: Vec3::Y * 5.,
        ahead: Vec3::X,
        up: Vec3::Y,
        reach: [1.; 2],
    };
    scene.light.prepare(
        &scene.queue,
        &crate::sky::mood(12., Default::default()),
        &view,
    );
    let mut encoder = scene.device.create_command_encoder(&Default::default());
    scene.light.cast(
        crate::Recorder::new(&mut encoder),
        &scene.painter.group,
        |_, _| {},
        |_, _| {},
    );
    scene.queue.submit([encoder.finish()]);
    let pixels = scene.picture(Vec3::Y);
    let center = (PIXELS * (PIXELS / 2) + PIXELS / 2) as usize;
    let [wet, dry] = [pixels[center + 100], pixels[center - 100]];
    assert!(
        dry[0] > 100 && wet[0] < dry[0] / 10 && wet[2] > 50,
        "wet {wet:?}, dry {dry:?}"
    );
}

const TOWARD: [Vec3; 5] = [
    Vec3::Y,
    Vec3::new(1.0, 1.0, 0.2),
    Vec3::new(-1.0, 1.0, 0.3),
    Vec3::new(0.2, 1.0, 1.0),
    Vec3::new(-0.3, 0.8, -1.0),
];

/// Draws random sets of loaded chunks and looks for pixels without any land.
#[test]
#[ignore = "requires a graphics adapter"]
fn land_has_no_cracks_wherever_loaded_chunks_and_distant_terrain_meet() {
    let settings = Settings::default();
    let water = settings.biomes[0].water;
    let descriptor = RenderDescriptor {
        opacity: 160,
        emissive: false,
        height: 0.875,
        liquid: 1,
        block: 0,
    };
    let (low, high) = (settings.min_y, settings.min_y + settings.height - 1);
    let land = Generator::new(2026, settings).unwrap();
    let mut scene = Scene::new();
    let mut random = 5u64;
    let mut found = Vec::new();
    for (tile, fine) in [
        ([14, 12], false),
        ([-8, 5], false),
        ([14, 12], true),
        ([-8, 5], true),
    ] {
        let mut full = VoxelWorld::default();
        full.set_descriptors(
            HashMap::from([(water.to_string(), descriptor)]),
            vec![water],
        );
        full.set_top(high.div_euclid(16));
        let descriptors = full.descriptors();
        scene.go(&land, &descriptors, tile);
        if fine {
            // Two diagonally opposite quarters now use one-block cells.
            // Loaded chunks below will meet both sizes at the center.
            for offset in 0..2 {
                let [x, z] = tile.map(|v| v * 2 + offset);
                let key = [1, x, z];
                let bytes = land.distant_tile(1, [x, z], &[]).unwrap();
                let columns = TileColumns::decode(&bytes).unwrap();
                let mesh = super::super::mesh::build(key, &columns, &descriptors);
                scene
                    .renderer
                    .insert(&scene.device, &scene.queue, key, &mesh);
                scene.coverage.add_tile(key, &mesh.faces);
            }
        }
        let around = |v: i32| (v * 4 + 2 - CHUNKS)..=(v * 4 + 2 + CHUNKS);
        let keys: Vec<[i32; 3]> = around(tile[0])
            .flat_map(|x| around(tile[1]).map(move |z| (x, z)))
            .flat_map(|(x, z)| (low.div_euclid(16)..=high.div_euclid(16)).map(move |y| [x, y, z]))
            .collect();
        let data: HashMap<_, _> = keys.iter().map(|k| (*k, land.chunk(*k).unwrap())).collect();
        for key in &keys {
            full.receive_packed(*key, 1, data[key].clone());
        }
        for toward in TOWARD {
            assert_eq!(scene.holes(toward), 0, "distant terrain alone");
        }
        for round in [1, 3, 5] {
            let drawn: Vec<_> = keys
                .iter()
                .filter(|_| {
                    random = random.wrapping_mul(6364136223846793005).wrapping_add(1);
                    (random >> 33) % 6 < round
                })
                .copied()
                .collect();
            // Chunks around them are not loaded, or loaded but not drawn yet.
            let mut few = VoxelWorld::default();
            few.set_descriptors(
                HashMap::from([(water.to_string(), descriptor)]),
                vec![water],
            );
            for key in &drawn {
                few.receive_packed(*key, 1, data[key].clone());
            }
            let mut holes = |world: &mut VoxelWorld| {
                scene.load(world, &drawn);
                TOWARD.map(|toward| scene.holes(toward))
            };
            found.push((tile, round, holes(&mut few), holes(&mut full)));
        }
    }
    for line in &found {
        println!("{line:?}");
    }
    assert!(
        found
            .iter()
            .all(|(_, _, few, full)| few.iter().chain(full).all(|count| *count == 0))
    );
}

/// A half-tile of finer land ends above the fifth ring. From the low side
/// a missing skirt would expose the clear background between the two tops.
#[test]
#[ignore = "requires a graphics adapter"]
fn the_fifth_ring_meets_the_fourth_without_cracks() {
    let mut scene = Scene::new();
    scene.coverage = Coverage::new(32, 5);
    for (key, top) in [([32, -3, 0], 0), ([16, -6, 0], 18)] {
        let tile = super::super::mesh_tests::columns(|_, _| vec![(top, 1)]);
        let mesh = super::super::mesh::build(key, &tile, &Descriptors::default());
        scene
            .renderer
            .insert(&scene.device, &scene.queue, key, &mesh);
        scene.coverage.add_tile(key, &mesh.faces);
    }
    scene.middle = Vec3::new(-2560., 9., 256.);
    for toward in TOWARD {
        assert_eq!(scene.holes(toward), 0, "{toward:?}");
    }

    // The outer edge should already look like fully fogged land.
    let toward = Vec3::new(1., 0.3, 0.);
    let center = (PIXELS * (PIXELS / 2) + PIXELS / 2) as usize;
    scene.middle = Vec3::new(-2304., 1., 256.);
    let distance = 5632.0 / toward.normalize().x;
    scene.light.prepare(
        &scene.queue,
        &crate::sky::mood(12., Default::default()),
        &light::View {
            eye: scene.middle + toward.normalize() * distance,
            ahead: -toward.normalize(),
            up: Vec3::Y,
            reach: [1.; 2],
        },
    );
    let clear = scene.picture_at(toward, distance, [1e6, 2e6])[center];
    let edge = scene.picture_at(toward, distance, [4212., 5616.])[center];
    let air = scene.picture_at(toward, distance, [1., 2.])[center];
    assert_eq!(edge[3], 255);
    assert_eq!(edge, air);
    assert_ne!(edge, clear);
}

const ASK: &str = "
@group(1) @binding(0) var<storage, read> faces: array<vec4<f32>>;
@vertex fn vs_main(@builtin(vertex_index) i: u32) -> @builtin(position) vec4<f32> {
  return vec4<f32>(f32(i % 2u) * 4.0 - 1.0, f32(i / 2u) * 4.0 - 1.0, 0.5, 1.0);
}
@fragment fn fs_main(@builtin(position) at: vec4<f32>) -> @location(0) vec4<f32> {
  let face = faces[u32(at.y) * 512u + u32(at.x)];
  let number = bitcast<u32>(face.w);
  let gone = gives_way(face.xyz, (number & 7u) << 16u, number >> 3u);
  return vec4<f32>(f32(gone), 0.0, 0.0, 1.0);
}
";

/// Asks the shader about random faces. It must leave out a face of a tile exactly if another
/// ring owns the column, or if the chunk that holds the block behind the face is marked.
#[test]
#[ignore = "requires a graphics adapter"]
fn the_shader_finds_the_same_owner_and_mark_as_the_client() {
    let mut scene = Scene::new();
    scene.coverage = Coverage::new(128, 5);
    let mut random = 3u64;
    let mut pick = |from: i32, to: i32| {
        random = random.wrapping_mul(6364136223846793005).wrapping_add(1);
        from + ((random >> 33) % (to - from) as u64) as i32
    };
    // Around a corner far from the middle of the world, on both sides of a repetition.
    let corner = [-SIDE * 7, SIDE * 3];
    for _ in 0..400 {
        let ring = pick(0, 6) as u8;
        let column = corner.map(|v| v + pick(-200, 200));
        scene.coverage.add_tile(tile(ring, column), &[]);
    }
    for _ in 0..1_000_000 {
        let [x, z] = corner.map(|v| v + pick(-200, 200));
        scene.coverage.mark([x, pick(-64, 64), z]);
    }
    let mut faces = Vec::new();
    let mut expected = Vec::new();
    for _ in 0..PIXELS * PIXELS {
        let [x, z] = corner.map(|v| v * 16 + pick(-3200, 3200));
        // Half of them lie at the border of a chunk, where faces belong to one side.
        let block = [x, pick(-1024, 1024), z].map(|v| match pick(0, 4) {
            0 => v & !15,
            1 => v | 15,
            _ => v,
        });
        let [face, ring] = [pick(0, 6), pick(0, 6)];
        let axis = (face / 2) as usize;
        let mut point = block.map(|v| v as f32 + pick(1, 16) as f32 / 16.0);
        point[axis] = (block[axis] + 1 - face % 2) as f32;
        let number = f32::from_bits((face | ring << 3) as u32);
        faces.push([point[0], point[1], point[2], number]);
        let place = block.map(|v| v.div_euclid(16));
        let owner = scene.coverage.owner([place[0], place[2]]);
        expected.push(i32::from(owner) != ring || scene.coverage.is_marked(place));
    }
    let kept = expected.iter().filter(|gone| !**gone).count();
    assert!(kept > 10_000, "{kept}");

    scene.renderer.prepare(
        &scene.queue,
        &scene.shared,
        &mut scene.coverage,
        Mat4::IDENTITY,
        Vec3::ZERO,
        [1.0, 2.0],
    );
    let (questions, group) = storage(&scene.device, bytemuck::cast_slice(&faces));
    let groups = [
        (0, &scene.shared.layout, &scene.renderer.group),
        (1, &questions, &group),
    ];
    let answers = ask(&scene, ASK, &groups);
    let wrong = (0..faces.len()).find(|i| answers[*i] != [u8::from(expected[*i]) * 255, 0, 0, 255]);
    assert_eq!(wrong.map(|i| (faces[i], answers[i], expected[i])), None);
}

/// Something for a fragment shader to read.
fn storage(
    device: &crate::gpu::Device,
    contents: &[u8],
) -> (wgpu::BindGroupLayout, crate::gpu::BindGroup) {
    let buffer = device.create_buffer_init(&wgpu::util::BufferInitDescriptor {
        label: None,
        contents,
        usage: wgpu::BufferUsages::STORAGE,
    });
    let layout = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
        label: None,
        entries: &[wgpu::BindGroupLayoutEntry {
            binding: 0,
            visibility: wgpu::ShaderStages::FRAGMENT,
            ty: wgpu::BindingType::Buffer {
                ty: wgpu::BufferBindingType::Storage { read_only: true },
                has_dynamic_offset: false,
                min_binding_size: None,
            },
            count: None,
        }],
    });
    let group = device.create_bind_group(&wgpu::BindGroupDescriptor {
        label: None,
        layout: &layout,
        entries: &[wgpu::BindGroupEntry {
            binding: 0,
            resource: buffer.as_entire_binding(),
        }],
    });
    (layout, group)
}

/// Lets the graphics card answer one question with each pixel.
fn ask(
    scene: &Scene,
    question: &str,
    groups: &[(usize, &wgpu::BindGroupLayout, &crate::gpu::BindGroup)],
) -> Vec<[u8; 4]> {
    let device = &scene.device;
    let mut layouts = [None; 4];
    for (at, layout, _) in groups {
        layouts[*at] = Some(*layout);
    }
    let layout = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
        label: None,
        bind_group_layouts: &layouts,
        immediate_size: 0,
    });
    let module = device.create_shader_module(wgpu::ShaderModuleDescriptor {
        label: None,
        source: wgpu::ShaderSource::Wgsl([super::super::COVERAGE, question].concat().into()),
    });
    let format = wgpu::TextureFormat::Rgba8Unorm;
    let pipeline = device.create_render_pipeline(&wgpu::RenderPipelineDescriptor {
        label: None,
        layout: Some(&layout),
        vertex: wgpu::VertexState {
            module: &module,
            entry_point: None,
            compilation_options: Default::default(),
            buffers: &[],
        },
        fragment: Some(wgpu::FragmentState {
            module: &module,
            entry_point: None,
            compilation_options: Default::default(),
            targets: &[Some(format.into())],
        }),
        primitive: Default::default(),
        depth_stencil: None,
        multisample: Default::default(),
        multiview_mask: None,
        cache: None,
    });
    let image = scene.texture(format, wgpu::TextureUsages::COPY_SRC);
    let mut encoder = device.create_command_encoder(&Default::default());
    {
        let mut pass = encoder.begin_render_pass(&wgpu::RenderPassDescriptor {
            color_attachments: &[Some(wgpu::RenderPassColorAttachment {
                view: &image.create_view(&Default::default()),
                depth_slice: None,
                resolve_target: None,
                ops: wgpu::Operations {
                    load: wgpu::LoadOp::Clear(wgpu::Color::TRANSPARENT),
                    store: wgpu::StoreOp::Store,
                },
            })],
            ..Default::default()
        });
        pass.set_pipeline(&pipeline);
        for (at, _, group) in groups {
            pass.set_bind_group(*at as u32, group, &[]);
        }
        pass.draw(0..3, 0..1);
    }
    scene.read(encoder, &image)
}

/// Every pixel looks at one corner of a face. The tile of a face lies right before it.
const CORNER: &str = "
@group(0) @binding(0) var<storage, read> expected: array<array<vec4<u32>, 2>>;
@vertex fn vs(@builtin(vertex_index) i: u32) -> @builtin(position) vec4<f32> {
  return vec4<f32>(vec2<f32>(vec2<u32>(i & 1u, i >> 1u)) * 4.0 - 1.0, 0.0, 1.0);
}
@fragment fn fs(@builtin(position) at: vec4<f32>) -> @location(0) vec4<f32> {
  let pixel = u32(at.y) * 512u + u32(at.x);
  let tile = pixel / 4u * 2u;
  let found = corner_of((tile + 1u) * 4u + pixel % 4u, tile);
  let wanted = expected[pixel];
  let place = all(bitcast<vec3<u32>>(found.world) == wanted[0].xyz);
  let rest = all(vec3<u32>(found.paint, found.water, found.ring) == wanted[1].xyz);
  return vec4<f32>(f32(place), f32(rest), 0.0, 1.0);
}
";

/// The same for the face of a loaded chunk.
const CHUNK_CORNER: &str = "
@group(0) @binding(0) var<storage, read> expected: array<vec4<u32>>;
@vertex fn vs(@builtin(vertex_index) i: u32) -> @builtin(position) vec4<f32> {
  return vec4<f32>(vec2<f32>(vec2<u32>(i & 1u, i >> 1u)) * 4.0 - 1.0, 0.0, 1.0);
}
@fragment fn fs(@builtin(position) at: vec4<f32>) -> @location(0) vec4<f32> {
  let pixel = u32(at.y) * 512u + u32(at.x);
  let chunk = pixel / 4u * 2u;
  let found = chunk_corner((chunk + 1u) * 4u + pixel % 4u, chunk);
  let wanted = expected[pixel];
  let place = all(bitcast<vec3<u32>>(found.world) == wanted.xyz);
  return vec4<f32>(f32(place), f32(found.paint == wanted.w), 0.0, 1.0);
}
";

/// The proofs cover `chunk_faces.rs`, and this that the shaders take the same steps.
#[test]
#[ignore = "requires a graphics adapter"]
fn the_graphics_card_finds_every_corner_of_a_chunk_face() {
    use crate::chunk_faces;
    let mut random = 7_u64;
    let mut pick = |from: i32, to: i32| {
        random = random.wrapping_mul(6364136223846793005).wrapping_add(1);
        from + ((random >> 33) % (to - from) as u64) as i32
    };
    let mut records = Vec::new();
    let mut expected: Vec<[u32; 4]> = Vec::new();
    for _ in 0..PIXELS * PIXELS / 4 {
        let mut at = || match pick(0, 8) {
            0 => -62_500,
            1 => 62_500,
            _ => pick(-62_500, 62_501),
        };
        let chunk = chunk_faces::chunk([at(), 0, at()]);
        let mut ends = || {
            let [a, b] = [pick(0, 257), pick(0, 257)];
            [a.min(b), a.max(b)]
        };
        let ends = [chunk[0], chunk[1]]
            .map(|begin| ends().map(|end| (f64::from(begin as i32 + end) / 16.0) as f32));
        let parts = pick(2, 17);
        let low = pick(-4096, 4096) as f32 + pick(0, parts) as f32 / parts as f32;
        let ends = [
            ends[0],
            [low, low + pick(1, 17) as f32 / parts as f32],
            ends[1],
        ];
        let direction = pick(0, 6) as usize;
        let mut corners = crate::chunk_mesh::FACES[direction]
            .1
            .map(|corner| std::array::from_fn(|axis| ends[axis][corner[axis] as usize]));
        if pick(0, 2) == 1 {
            corners.swap(1, 3);
        }
        let marks = (pick(0, 4) as u32) << 20;
        let paint = pick(0, 0x10000) as u32 | (direction as u32) << 16 | marks;
        let record = chunk_faces::pack(chunk, corners, paint);
        records.extend([chunk, record]);
        for corner in 0..4 {
            let [x, y, z] = chunk_faces::corner(chunk, record, corner).map(f32::to_bits);
            expected.push([x, y, z, paint]);
        }
    }
    let scene = Scene::new();
    let [wanted, faces] = [
        bytemuck::cast_slice(&expected),
        bytemuck::cast_slice(&records),
    ]
    .map(|contents| storage(&scene.device, contents));
    let groups = [(0, &wanted.0, &wanted.1), (3, &faces.0, &faces.1)];
    let question = [include_str!("../chunk_faces.wgsl"), CHUNK_CORNER].concat();
    let answers = ask(&scene, &question, &groups);
    let wrong = (0..answers.len()).find(|i| answers[*i] != [255, 255, 0, 255]);
    assert_eq!(
        wrong.map(|i| (records[i / 4 * 2 + 1], i % 4, answers[i])),
        None
    );
}

/// The proofs cover `packed.rs`, and this that the shaders take the same steps.
#[test]
#[ignore = "requires a graphics adapter"]
fn the_graphics_card_finds_every_corner_of_a_packed_face() {
    let mut random = 7_u64;
    let mut pick = |from: i32, to: i32| {
        random = random.wrapping_mul(6364136223846793005).wrapping_add(1);
        from + ((random >> 33) % (to - from) as u64) as i32
    };
    let mut records = Vec::new();
    let mut expected: Vec<[u32; 8]> = Vec::new();
    for i in 0..PIXELS * PIXELS / 4 {
        let ring = pick(0, 6);
        let cell = 1 << ring;
        let farthest = 1_000_000 / (cell * packed::CELLS) + 1;
        let mut at = || match pick(0, 8) {
            0 => -farthest,
            1 => farthest,
            _ => pick(-farthest, farthest + 1),
        };
        let tile = packed::tile([cell, at(), at()], ring as u8);
        let [first, cells]: [[i32; 2]; 2] = {
            let along = [(); 2].map(|_| {
                let first = pick(0, 32);
                [first, pick(1, 33 - first)]
            });
            [0, 1].map(|part| along.map(|one| one[part]))
        };
        let low = [pick(-4096, 4097), pick(-32768, 32768)][(i % 2) as usize];
        let parts = pick(2, 9);
        let face = packed::Face {
            paint: pick(0, 0x10000) as u32 | (pick(0, 6) as u32) << 16 | (pick(0, 2) as u32) << 19,
            water: (pick(0, 0x10000) as u32) << 16 | pick(0, 0x10000) as u32,
            first,
            cells,
            low,
            high: (low + pick(0, 4097)) as f32 + pick(0, parts) as f32 / parts as f32,
        };
        let record = if ring == 0 && i % 2 == 0 {
            let ends = [(); 3].map(|_| [pick(0, 8) as u32, pick(9, 17) as u32]);
            packed::partial(
                packed::Face {
                    cells: [1, 1],
                    ..face
                }
                .pack(),
                ends,
            )
        } else {
            face.pack()
        };
        records.extend([tile, record]);
        for corner in 0..4 {
            let [x, y, z] = packed::corner(tile, record, corner).map(f32::to_bits);
            expected.push([x, y, z, 0, face.paint, face.water, ring as u32, 0]);
        }
    }
    let scene = Scene::new();
    let [wanted, faces] = [
        bytemuck::cast_slice(&expected),
        bytemuck::cast_slice(&records),
    ]
    .map(|contents| storage(&scene.device, contents));
    let groups = [(0, &wanted.0, &wanted.1), (3, &faces.0, &faces.1)];
    let answers = ask(&scene, CORNER, &groups);
    let wrong = (0..answers.len()).find(|i| answers[*i] != [255, 255, 0, 255]);
    assert_eq!(
        wrong.map(|i| (records[i / 4 * 2 + 1], i % 4, answers[i])),
        None
    );
}
