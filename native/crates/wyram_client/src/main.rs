// The browser's files keep their own format check, so that nothing under web/ can fail this
// crate's.
#[cfg(target_arch = "wasm32")]
#[rustfmt::skip]
#[path = "../../../../web/client/browser.rs"]
mod browser;
#[cfg(target_arch = "wasm32")]
use browser::UserEvent;
#[cfg(target_arch = "wasm32")]
use winit::window::{Window, WindowId};
mod animation;
mod bearing;
mod camera;
mod characters;
mod chunk_faces;
mod chunk_mesh;
mod chunk_wire;
mod clear;
mod clouds;
mod descriptors;
mod distant;
mod double_tap;
mod effects;
#[cfg(diagnostics)]
mod events;
mod faces;
mod facing;
mod film;
mod fog;
mod frustum;
mod gadgets;
mod glow;
mod gpu;
#[cfg(diagnostics)]
mod gpu_timer;
mod hits;
mod hotbar;
mod hud;
mod icon;
mod jointed;
mod light;
mod meshing;
mod navigation;
#[cfg(not(target_arch = "wasm32"))]
mod outbound;
mod overlay;
mod packet;
mod pages;
mod paint;
mod passages;
#[cfg(diagnostics)]
mod picture;
mod pixel;
#[cfg(diagnostics)]
mod play;
#[cfg(diagnostics)]
mod play_session;
#[cfg(test)]
mod pose_sheets;
mod posed;
mod projectiles;
mod quads;
#[cfg(not(target_arch = "wasm32"))]
mod queue;
#[cfg(not(target_arch = "wasm32"))]
mod refresh;
mod replica;
mod rig;
mod rings;
mod rooms;
mod rope;
mod settings;
mod sight;
mod sky;
#[cfg(diagnostics)]
mod stacks;
#[cfg(diagnostics)]
mod telemetry;
mod transparency;
#[cfg(test)]
mod view_sheets;
#[cfg(all(test, diagnostics))]
mod whole_pictures;
mod world;

use std::collections::{HashMap, HashSet};
#[cfg(not(target_arch = "wasm32"))]
use std::io::{self, Read};
#[cfg(not(target_arch = "wasm32"))]
use std::path::PathBuf;
use std::sync::Arc;
#[cfg(not(target_arch = "wasm32"))]
use std::time::{Duration, Instant};
#[cfg(target_arch = "wasm32")]
use web_time::{Duration, Instant};

use glam::{Mat4, Quat, Vec3};
use serde::Deserialize;
#[cfg(not(diagnostics))]
use wgpu::util::DeviceExt;
use winit::application::ApplicationHandler;
use winit::event::{DeviceEvent, ElementState, MouseButton, MouseScrollDelta, WindowEvent};
use winit::event_loop::ActiveEventLoop;
#[cfg(not(target_arch = "wasm32"))]
use winit::event_loop::{EventLoop, EventLoopProxy};
use winit::keyboard::{KeyCode, PhysicalKey};
#[cfg(windows)]
use winit::platform::windows::WindowAttributesExtWindows;
#[cfg(not(target_arch = "wasm32"))]
use winit::window::{CursorGrabMode, Icon, Window, WindowId};

use crate::double_tap::DoubleTap;
use crate::hud::Screen;
use crate::meshing::MeshPipeline;
use crate::packet::{ClientPacket, Intent, Presses};
use crate::passages::Passages;
use crate::replica::{Replica, Snapshot};
use crate::settings::Settings;
#[cfg(diagnostics)]
use crate::telemetry::{FrameSample, FrameTelemetry};
use crate::world::{RenderDescriptor, Vertex, VoxelWorld};

/// An item as the engine tells it. Each trait has the number of what it names.
#[derive(Debug, Deserialize)]
struct ToldItem {
    name: String,
    stack: u16,
    /// Base64 RGBA pixels, if it doesn't look like what its traits name.
    #[serde(default)]
    look: Option<String>,
    #[serde(default)]
    places: Option<u16>,
    #[serde(default)]
    strikes: Option<u16>,
    #[serde(default)]
    worn: Option<u16>,
}

#[derive(Debug, Deserialize)]
#[serde(tag = "type", rename_all = "snake_case")]
#[cfg_attr(
    not(target_arch = "wasm32"),
    expect(
        clippy::large_enum_variant,
        reason = "packets are few and handled at once"
    )
)]
enum ServerPacket {
    CharacterStates {
        characters: Vec<Snapshot>,
        /// The projectiles that changed since the last packet.
        #[serde(default)]
        entities: Vec<projectiles::Told>,
        #[serde(default)]
        gone: Vec<u64>,
        /// Every slot of the player with the number of its item and the amount, when one has changed.
        #[serde(default)]
        inventory: Option<Vec<Option<(u16, u16)>>>,
    },
    #[cfg(diagnostics)]
    BenchmarkYaw {
        yaw: f32,
    },
    Teleport {
        x: f32,
        y: f32,
        z: f32,
        yaw: f32,
        pitch: f32,
    },
    Hello {
        #[serde(default)]
        world_start: Option<[f32; 2]>,
        colors: HashMap<String, [u8; 3]>,
        #[serde(default)]
        textures: HashMap<String, paint::Texture>,
        #[serde(default)]
        icons: HashMap<String, String>,
        descriptors: HashMap<String, RenderDescriptor>,
        noncolliding: Vec<u16>,
        #[serde(default)]
        connecting: Vec<(u16, u8, Vec<u16>)>,
        #[serde(default)]
        refusing_hooks: Vec<u16>,
        /// The place in this list is the number of an item.
        #[serde(default)]
        items: Vec<ToldItem>,
        #[serde(default)]
        tabs: Vec<hud::inventory::Tab>,
        /// What the player reads for each biome, by its ID.
        #[serde(default)]
        biomes: HashMap<String, String>,
        characters: Vec<Snapshot>,
        #[serde(default)]
        models: Vec<rig::Source>,
        #[serde(default)]
        poses: Vec<serde_json::Value>,
        /// The place in this list is the number of a weapon.
        #[serde(default)]
        weapons: Vec<rig::Weapon>,
        #[serde(default)]
        gadgets: Vec<rig::Gadget>,
        #[serde(default)]
        projectiles: Vec<projectiles::Kind>,
        #[serde(default)]
        distant: distant::Config,
        #[serde(default)]
        notices: Vec<String>,
    },
    Chunk {
        key: [i32; 3],
        revision: u64,
        data: String,
    },
    Chunks {
        chunks: Vec<ChunkPacket>,
    },
    #[serde(skip)]
    PackedChunks {
        chunks: Vec<chunk_wire::PackedChunk>,
    },
    Sky(sky::Message),
    Forget {
        key: [i32; 3],
    },
    ForgetChunks {
        keys: Vec<[i32; 3]>,
    },
    #[serde(skip)]
    DistantTiles {
        tiles: Vec<distant::Tile>,
    },
    /// The view distance changed.
    View {
        distant: distant::Config,
    },
    ForgetDistant {
        keys: Vec<[i32; 3]>,
    },
    /// An agent in a development session wants to play.
    #[cfg(diagnostics)]
    Play {
        request: u64,
        /// Read later, so that a wrong command is refused instead of lost.
        #[serde(flatten)]
        command: serde_json::Value,
    },
}

#[derive(Debug, Deserialize)]
struct ChunkPacket {
    key: [i32; 3],
    revision: u64,
    data: String,
}

#[cfg(not(target_arch = "wasm32"))]
#[derive(Debug)]
enum UserEvent {
    PacketReady,
    Disconnected,
}

struct ReceivedPacket {
    packet: ServerPacket,
    #[cfg(diagnostics)]
    decode_cpu_ms: f64,
    #[cfg(diagnostics)]
    wire_bytes: usize,
    #[cfg(diagnostics)]
    queued_at: Instant,
}

#[cfg(not(target_arch = "wasm32"))]
fn start_reader(proxy: EventLoopProxy<UserEvent>) -> std::sync::mpsc::Receiver<ReceivedPacket> {
    let (sender, receiver) = std::sync::mpsc::sync_channel(32);
    std::thread::spawn(move || {
        let mut input = io::stdin().lock();
        loop {
            let mut prefix = [0u8; 4];
            if input.read_exact(&mut prefix).is_err() {
                let _ = proxy.send_event(UserEvent::Disconnected);
                break;
            }
            let length = u32::from_be_bytes(prefix) as usize;
            if length > 4 * 1024 * 1024 {
                let _ = proxy.send_event(UserEvent::Disconnected);
                break;
            }
            let mut bytes = vec![0u8; length];
            if input.read_exact(&mut bytes).is_err() {
                let _ = proxy.send_event(UserEvent::Disconnected);
                break;
            }
            #[cfg(diagnostics)]
            let start = Instant::now();
            if let Some(packet) = decode_packet(&bytes) {
                let packet = ReceivedPacket {
                    packet,
                    #[cfg(diagnostics)]
                    decode_cpu_ms: start.elapsed().as_secs_f64() * 1000.0,
                    #[cfg(diagnostics)]
                    wire_bytes: length,
                    #[cfg(diagnostics)]
                    queued_at: Instant::now(),
                };
                if sender.send(packet).is_err() || proxy.send_event(UserEvent::PacketReady).is_err()
                {
                    break;
                }
            }
        }
    });
    receiver
}

fn decode_packet(bytes: &[u8]) -> Option<ServerPacket> {
    use base64::Engine;
    if bytes.starts_with(chunk_wire::MAGIC) {
        return chunk_wire::decode(bytes)
            .ok()
            .map(|chunks| ServerPacket::PackedChunks { chunks });
    }
    if bytes.starts_with(distant::MAGIC) {
        return distant::decode(bytes).map(|tiles| ServerPacket::DistantTiles { tiles });
    }
    let packet: ServerPacket = serde_json::from_slice(bytes).ok()?;
    let chunks = match packet {
        ServerPacket::ForgetChunks { ref keys } if keys.len() > 16 => return None,
        ServerPacket::Chunk {
            key,
            revision,
            data,
        } => vec![ChunkPacket {
            key,
            revision,
            data,
        }],
        ServerPacket::Chunks { chunks } if chunks.len() <= 16 => chunks,
        ServerPacket::Chunks { .. } => return None,
        packet => return Some(packet),
    };
    let chunks = chunks
        .into_iter()
        .filter_map(|chunk| {
            let data = base64::engine::general_purpose::STANDARD
                .decode(chunk.data)
                .ok()?;
            if data.len() != wyram_core::BYTE_COUNT {
                return None;
            }
            Some(chunk_wire::PackedChunk {
                key: chunk.key,
                revision: chunk.revision,
                data,
            })
        })
        .collect();
    Some(ServerPacket::PackedChunks { chunks })
}

/// Engine tables have block numbers as keys, which JSON sends as text.
fn by_id<T>(table: HashMap<String, T>) -> HashMap<u16, T> {
    table
        .into_iter()
        .filter_map(|(id, value)| Some((id.parse().ok()?, value)))
        .collect()
}

/// Depth runs from 1 at the eye towards 0 without a far limit. This spreads precision
/// evenly enough to draw both a held block and the horizon.
pub(crate) const DEPTH_COMPARE: wgpu::CompareFunction = wgpu::CompareFunction::Greater;

/// How long the right button can be down and still count as a tap.
const TAP: Duration = Duration::from_millis(200);

/// Nothing that is closer to the eye is drawn.
const NEAREST: f32 = 0.05;

/// Most drops of rain at once. `rain.wgsl` tells both kinds apart by their number.
const DROPS: u32 = 6000;
const SPLASHES: u32 = 1500;

/// Where the finished picture goes.
enum Target {
    Window(wgpu::Surface<'static>),
    /// Tests draw without a window and read the picture back.
    #[cfg(test)]
    Picture(crate::gpu::Texture),
}
impl Target {
    fn configure(&self, device: &crate::gpu::Device, config: &wgpu::SurfaceConfiguration) {
        match self {
            Self::Window(surface) => surface.configure(device, config),
            #[cfg(test)]
            Self::Picture(_) => {}
        }
    }
}

struct Recorder<'a> {
    encoder: &'a mut crate::gpu::CommandEncoder,
}
impl<'a> Recorder<'a> {
    fn new(encoder: &'a mut crate::gpu::CommandEncoder) -> Self {
        Self { encoder }
    }
}

struct Graphics {
    target: Target,
    device: crate::gpu::Device,
    queue: crate::gpu::Queue,
    config: wgpu::SurfaceConfiguration,
    /// Solid faces of chunks, and then everything solid that has whole corners.
    chunk_pipeline: crate::gpu::RenderPipeline,
    pipeline: crate::gpu::RenderPipeline,
    /// For what the player holds in first person, see `characters::Scene::foreground`.
    hand_pipeline: crate::gpu::RenderPipeline,
    blended_pipeline: crate::gpu::RenderPipeline,
    spray_pipeline: crate::gpu::RenderPipeline,
    blended: transparency::BlendedMeshes,
    depth: crate::gpu::TextureView,
    camera: crate::gpu::Buffer,
    camera_group: crate::gpu::BindGroup,
    painter: paint::Painter,
    mood: sky::Mood,
    light: light::Light,
    backdrop: crate::gpu::RenderPipeline,
    rain: crate::gpu::RenderPipeline,
    fog: fog::Fog,
    film: film::Film,
    distant_shared: distant::Shared,
    chunk_indices: quads::Indices,
    /// Where `meshes` are. In a development build, it can hold whole corners instead of records, to
    /// compare the two. Change it before any land arrives.
    solid_faces: pages::Pages,
    /// Where `sprays` are.
    spray_faces: pages::Pages,
    meshes: HashMap<[i32; 3], quads::Mesh>,
    /// The sprays of the same chunks. They cast no shadow, so only the world pass draws them.
    sprays: HashMap<[i32; 3], quads::Mesh>,
    sight: sight::Sight,
    #[cfg(diagnostics)]
    culling: bool,
    /// Whether to leave out chunks that are hidden behind blocks.
    #[cfg(diagnostics)]
    hiding: bool,
    /// Whether to leave out faces that point away from the eye.
    #[cfg(diagnostics)]
    facing: bool,
    /// Whether to read the next frame back, and the result of that.
    #[cfg(diagnostics)]
    picture_wanted: bool,
    #[cfg(diagnostics)]
    readback: Option<Result<picture::Readback, String>>,
    /// Measurements of the last frame.
    #[cfg(diagnostics)]
    sample: FrameSample,
    /// Whether the last frame drew a chunk. The page shows the game from the first such frame.
    #[cfg(target_arch = "wasm32")]
    terrain_drawn: bool,
    characters: crate::gpu::Buffer,
    distant: Option<distant::Distant>,
    overlay: overlay::Renderer,
    #[cfg(not(target_arch = "wasm32"))]
    modes: Vec<wgpu::PresentMode>,
}

impl Graphics {
    #[cfg(not(target_arch = "wasm32"))]
    fn new(window: Arc<Window>) -> Result<Self, String> {
        let instance = wgpu::Instance::default();
        let surface = instance
            .create_surface(window.clone())
            .map_err(|error| error.to_string())?;
        let adapter = pollster::block_on(instance.request_adapter(&wgpu::RequestAdapterOptions {
            power_preference: wgpu::PowerPreference::HighPerformance,
            compatible_surface: Some(&surface),
            force_fallback_adapter: false,
            apply_limit_buckets: false,
        }))
        .map_err(|error| error.to_string())?;
        #[cfg(diagnostics)]
        let required_features = if std::env::var_os("WYRAM_CLIENT_METRICS").is_some() {
            adapter.features() & wgpu::Features::TIMESTAMP_QUERY
        } else {
            wgpu::Features::empty()
        };
        #[cfg(not(diagnostics))]
        let required_features = wgpu::Features::empty();
        let (device, queue) = pollster::block_on(adapter.request_device(&wgpu::DeviceDescriptor {
            label: Some("Wyram device"),
            required_features,
            required_limits: wgpu::Limits {
                // Every drawing on a block is a layer.
                max_texture_array_layers: adapter.limits().max_texture_array_layers,
                ..wgpu::Limits::default()
            },
            experimental_features: wgpu::ExperimentalFeatures::disabled(),
            memory_hints: wgpu::MemoryHints::MemoryUsage,
            trace: wgpu::Trace::Off,
        }))
        .map_err(|error| error.to_string())?;
        device.set_device_lost_callback(|reason, message| {
            // The game drops its device when it ends.
            if reason != wgpu::DeviceLostReason::Destroyed {
                eprintln!("graphics device lost: {message}");
                // The call that found out tells more than the message does.
                #[cfg(diagnostics)]
                eprintln!("{}", std::backtrace::Backtrace::force_capture());
            }
        });
        #[cfg(diagnostics)]
        let (device, queue) = gpu::watch(
            (device, queue),
            std::env::var_os("WYRAM_CLIENT_METRICS").is_some(),
        );
        let size = window.inner_size();
        #[cfg_attr(
            not(diagnostics),
            expect(unused_mut, reason = "only sessions with pictures change it")
        )]
        let mut config = surface
            .get_default_config(&adapter, size.width.max(1), size.height.max(1))
            .ok_or("GPU surface is unavailable")?;
        let capabilities = surface.get_capabilities(&adapter);
        // Only sessions that an agent can reach pay for frames that can be read.
        #[cfg(diagnostics)]
        if std::env::var_os("WYRAM_CONTROL_PORT").is_some() {
            config.usage |= capabilities.usages & wgpu::TextureUsages::COPY_SRC;
        }
        let modes = capabilities.present_modes;
        let target = Target::Window(surface);
        Self::build(target, (device, queue), config, modes)
    }

    fn build(
        target: Target,
        (device, queue): (crate::gpu::Device, crate::gpu::Queue),
        mut config: wgpu::SurfaceConfiguration,
        #[cfg(not(target_arch = "wasm32"))] modes: Vec<wgpu::PresentMode>,
    ) -> Result<Self, String> {
        config.desired_maximum_frame_latency = 2;
        let screen = config.format;
        // WebGPU requires a plain UNORM canvas. Let the render target encode
        // the film's linear output to sRGB, as the native surface already does.
        #[cfg(target_arch = "wasm32")]
        let screen = {
            let srgb = screen.add_srgb_suffix();
            config.view_formats.push(srgb);
            srgb
        };
        target.configure(&device, &config);
        #[cfg(diagnostics)]
        let timing = device.features().contains(wgpu::Features::TIMESTAMP_QUERY);
        #[cfg(diagnostics)]
        let culling = std::env::var("WYRAM_FRUSTUM_CULLING").as_deref() != Ok("0");
        #[cfg(diagnostics)]
        let hiding = std::env::var("WYRAM_SKIP_HIDDEN").as_deref() != Ok("0");
        #[cfg(diagnostics)]
        let facing = facing::wanted();
        #[cfg(diagnostics)]
        if let Some(path) = std::env::var_os("WYRAM_CLIENT_METRICS") {
            let info = device.adapter_info();
            let metadata = serde_json::json!({ "adapter": info.name, "vendor": info.vendor,
                "device": info.device, "backend": format!("{:?}", info.backend), "driver": info.driver,
                "driver_info": info.driver_info, "width": config.width, "height": config.height,
                "present_mode": format!("{:?}", config.present_mode), "timestamp_queries": timing,
                "culling": culling, "skip_hidden": hiding, "skip_back_faces": facing,
                "mesh_upload_limit": meshing::upload_limit(),
                "chunk_protocol": std::env::var("WYRAM_CHUNK_PROTOCOL").as_deref() != Ok("0") });
            let path = std::path::Path::new(&path).with_extension("adapter.json");
            match std::fs::File::create_new(path)
                .and_then(|file| serde_json::to_writer(file, &metadata).map_err(io::Error::other))
            {
                Ok(()) => {}
                Err(error) => eprintln!("GPU capture metadata unavailable: {error}"),
            }
        }
        let overlay = overlay::Renderer::new(&device, screen);
        let camera = device.create_buffer_init(&wgpu::util::BufferInitDescriptor {
            label: Some("Camera matrix"),
            contents: bytemuck::cast_slice(&[Mat4::IDENTITY.to_cols_array(); 2]),
            usage: wgpu::BufferUsages::UNIFORM | wgpu::BufferUsages::COPY_DST,
        });
        let camera_layout = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
            label: Some("Camera layout"),
            entries: &[wgpu::BindGroupLayoutEntry {
                binding: 0,
                visibility: wgpu::ShaderStages::VERTEX,
                ty: wgpu::BindingType::Buffer {
                    ty: wgpu::BufferBindingType::Uniform,
                    has_dynamic_offset: false,
                    min_binding_size: wgpu::BufferSize::new(128),
                },
                count: None,
            }],
        });
        let camera_group = device.create_bind_group(&wgpu::BindGroupDescriptor {
            label: Some("Camera"),
            layout: &camera_layout,
            entries: &[wgpu::BindGroupEntry {
                binding: 0,
                resource: camera.as_entire_binding(),
            }],
        });
        let painter = paint::Painter::new(&device, &queue, &paint::Palette::default());
        let mood = sky::Sky::default().mood(0.0);
        let distant_shared = distant::Shared::new(&device);
        let light = light::Light::new(&device, &queue, &distant_shared, &painter.layout);
        let depth = Self::create_depth(&device, &config);
        let size = [config.width, config.height];
        let fog = fog::Fog::new(&device, &light.layout, &depth, size);
        let film = film::Film::new(&device, screen, size, &depth, &fog.views);
        let layout = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
            label: Some("Voxel pipeline layout"),
            bind_group_layouts: &[
                Some(&camera_layout),
                Some(&painter.layout),
                Some(&light.layout),
            ],
            immediate_size: 0,
        });
        // Keep the light group at the same binding across the world pass.
        // Omitting the camera or paint layout here can leave the sky with
        // stale bindings when the last visible geometry was a spray.
        let backdrop = Self::backdrop(&device, &layout);
        let rain = Self::rain(&device, &layout);
        let chunk_layout = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
            label: Some("Chunk pipeline layout"),
            bind_group_layouts: &[
                Some(&camera_layout),
                Some(&painter.layout),
                Some(&light.layout),
                Some(&distant_shared.faces),
            ],
            immediate_size: 0,
        });
        let shader = light::shader(&device, "Voxel shader", quads::SHADER);
        let corners = [Some(Vertex::layout())];
        let make_pipeline = |vertex: &'static str, blended, spray| {
            let chunk = vertex == "vs_chunk";
            device.create_render_pipeline(&wgpu::RenderPipelineDescriptor {
                label: Some("Voxel pipeline"),
                layout: Some(if chunk { &chunk_layout } else { &layout }),
                vertex: wgpu::VertexState {
                    module: &shader,
                    entry_point: Some(vertex),
                    compilation_options: Default::default(),
                    buffers: if chunk { &[] } else { &corners },
                },
                fragment: Some(wgpu::FragmentState {
                    module: &shader,
                    entry_point: Some(match vertex {
                        "vs_hand" => "fs_hand",
                        _ if spray => "fs_spray",
                        _ => "fs_main",
                    }),
                    compilation_options: Default::default(),
                    targets: &[Some(wgpu::ColorTargetState {
                        format: film::FORMAT,
                        blend: if blended {
                            Some(wgpu::BlendState::ALPHA_BLENDING)
                        } else {
                            None
                        },
                        write_mask: wgpu::ColorWrites::ALL,
                    })],
                }),
                primitive: wgpu::PrimitiveState {
                    // Liquid surfaces stay visible from below, and the sheets of sprays from
                    // behind, so only faces of solid blocks cull.
                    cull_mode: (!blended && !spray).then_some(wgpu::Face::Back),
                    ..Default::default()
                },
                depth_stencil: Some(wgpu::DepthStencilState {
                    format: wgpu::TextureFormat::Depth32Float,
                    // Fog needs to know where the surface of the water is.
                    depth_write_enabled: Some(true),
                    depth_compare: Some(DEPTH_COMPARE),
                    stencil: Default::default(),
                    bias: Default::default(),
                }),
                multisample: Default::default(),
                multiview_mask: None,
                cache: None,
            })
        };
        let chunk_pipeline = make_pipeline("vs_chunk", false, false);
        let pipeline = make_pipeline("vs_main", false, false);
        let hand_pipeline = make_pipeline("vs_hand", false, false);
        let blended_pipeline = make_pipeline("vs_main", true, false);
        let spray_pipeline = make_pipeline("vs_main", false, true);
        let characters = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("Character vertex batch"),
            size: (characters::MAX_VERTICES * size_of::<Vertex>()) as u64,
            usage: wgpu::BufferUsages::VERTEX | wgpu::BufferUsages::COPY_DST,
            mapped_at_creation: false,
        });
        let kind = distant::records("Chunk faces", &distant_shared.faces);
        #[cfg(diagnostics)]
        let kind = if quads::loose_wanted() {
            quads::corners("Chunk faces")
        } else {
            kind
        };
        let solid_faces = pages::Pages::new(kind);
        Ok(Self {
            target,
            device,
            queue,
            config,
            chunk_pipeline,
            pipeline,
            hand_pipeline,
            blended_pipeline,
            spray_pipeline,
            blended: transparency::BlendedMeshes::default(),
            depth,
            camera,
            camera_group,
            painter,
            mood,
            light,
            backdrop,
            rain,
            fog,
            film,
            distant_shared,
            chunk_indices: quads::Indices::default(),
            solid_faces,
            spray_faces: pages::Pages::new(quads::corners("Chunk sprays")),
            meshes: HashMap::new(),
            sprays: HashMap::new(),
            sight: sight::Sight::default(),
            #[cfg(diagnostics)]
            culling,
            #[cfg(diagnostics)]
            hiding,
            #[cfg(diagnostics)]
            facing,
            #[cfg(diagnostics)]
            picture_wanted: false,
            #[cfg(diagnostics)]
            readback: None,
            #[cfg(diagnostics)]
            sample: FrameSample::default(),
            #[cfg(target_arch = "wasm32")]
            terrain_drawn: false,
            characters,
            distant: None,
            overlay,
            #[cfg(not(target_arch = "wasm32"))]
            modes,
        })
    }

    /// Draws the sky wherever nothing else is.
    fn backdrop(
        device: &crate::gpu::Device,
        layout: &wgpu::PipelineLayout,
    ) -> crate::gpu::RenderPipeline {
        let shader = light::shader(device, "Sky shader", include_str!("backdrop.wgsl"));
        device.create_render_pipeline(&wgpu::RenderPipelineDescriptor {
            label: Some("Sky pipeline"),
            layout: Some(layout),
            vertex: wgpu::VertexState {
                module: &shader,
                entry_point: Some("vs_main"),
                compilation_options: Default::default(),
                buffers: &[],
            },
            fragment: Some(wgpu::FragmentState {
                module: &shader,
                entry_point: Some("fs_main"),
                compilation_options: Default::default(),
                targets: &[Some(film::FORMAT.into())],
            }),
            primitive: Default::default(),
            depth_stencil: Some(wgpu::DepthStencilState {
                format: wgpu::TextureFormat::Depth32Float,
                depth_write_enabled: Some(false),
                depth_compare: Some(wgpu::CompareFunction::Equal),
                stencil: Default::default(),
                bias: Default::default(),
            }),
            multisample: Default::default(),
            multiview_mask: None,
            cache: None,
        })
    }

    /// Drops that fall around the eye, in front of everything that is already drawn.
    fn rain(
        device: &crate::gpu::Device,
        layout: &wgpu::PipelineLayout,
    ) -> crate::gpu::RenderPipeline {
        let shader = light::shader(device, "Rain shader", include_str!("rain.wgsl"));
        device.create_render_pipeline(&wgpu::RenderPipelineDescriptor {
            label: Some("Rain pipeline"),
            layout: Some(layout),
            vertex: wgpu::VertexState {
                module: &shader,
                entry_point: Some("vs_main"),
                compilation_options: Default::default(),
                buffers: &[],
            },
            fragment: Some(wgpu::FragmentState {
                module: &shader,
                entry_point: Some("fs_main"),
                compilation_options: Default::default(),
                targets: &[Some(wgpu::ColorTargetState {
                    format: film::FORMAT,
                    blend: Some(wgpu::BlendState::ALPHA_BLENDING),
                    write_mask: wgpu::ColorWrites::ALL,
                })],
            }),
            primitive: Default::default(),
            depth_stencil: Some(wgpu::DepthStencilState {
                format: wgpu::TextureFormat::Depth32Float,
                depth_write_enabled: Some(false),
                depth_compare: Some(DEPTH_COMPARE),
                stencil: Default::default(),
                bias: Default::default(),
            }),
            multisample: Default::default(),
            multiview_mask: None,
            cache: None,
        })
    }

    fn create_depth(
        device: &crate::gpu::Device,
        config: &wgpu::SurfaceConfiguration,
    ) -> crate::gpu::TextureView {
        device
            .create_texture(&wgpu::TextureDescriptor {
                label: Some("Depth"),
                size: wgpu::Extent3d {
                    width: config.width,
                    height: config.height,
                    depth_or_array_layers: 1,
                },
                mip_level_count: 1,
                sample_count: 1,
                dimension: wgpu::TextureDimension::D2,
                format: wgpu::TextureFormat::Depth32Float,
                usage: wgpu::TextureUsages::RENDER_ATTACHMENT
                    | wgpu::TextureUsages::TEXTURE_BINDING,
                view_formats: &[],
            })
            .create_view(&wgpu::TextureViewDescriptor::default())
    }

    fn resize(&mut self, width: u32, height: u32) {
        self.config.width = width.max(1);
        self.config.height = height.max(1);
        self.target.configure(&self.device, &self.config);
        self.depth = Self::create_depth(&self.device, &self.config);
        let size = [self.config.width, self.config.height];
        self.fog.resize(&self.device, &self.depth, size);
        self.film
            .resize(&self.device, size, &self.depth, &self.fog.views);
    }

    #[cfg(not(target_arch = "wasm32"))]
    fn show_frames(&mut self, mode: wgpu::PresentMode) {
        if self.config.present_mode != mode {
            self.config.present_mode = mode;
            self.target.configure(&self.device, &self.config);
        }
    }

    /// Draws this mesh of a chunk from now on, and looks through the chunk along these passages.
    fn replace_mesh(&mut self, key: [i32; 3], vertices: &[Vertex], passages: Passages) {
        self.sight.set(key, passages);
        self.land_changed(key, vertices);
        if let Some(distant) = &mut self.distant {
            distant.mark(key);
        }
        self.blended.replace(key, vertices);
        let [solid, sprays] = quads::split(vertices);
        let gpu = (&self.device, &self.queue);
        let most = solid.len().max(sprays.len()) as u32;
        if most > 0 {
            self.chunk_indices
                .reserve(&self.device, &self.queue, most, "Chunk quad indices");
        }
        let solid = (!solid.is_empty())
            .then(|| quads::Mesh::solid(gpu, &mut self.solid_faces, key, &solid));
        let sprays =
            (!sprays.is_empty()).then(|| quads::Mesh::loose(gpu, &mut self.spray_faces, &sprays));
        self.set_meshes(key, [solid, sprays]);
    }

    /// Replaces the solid faces and the sprays of a chunk. The old ones keep their room until the new
    /// ones have theirs.
    fn set_meshes(&mut self, key: [i32; 3], new: [Option<quads::Mesh>; 2]) {
        let kinds = [
            (&mut self.meshes, &mut self.solid_faces),
            (&mut self.sprays, &mut self.spray_faces),
        ];
        for ((meshes, pages), new) in kinds.into_iter().zip(new) {
            let old = match new {
                Some(new) => meshes.insert(key, new),
                None => meshes.remove(&key),
            };
            if let Some(old) = old {
                pages.give(old.place);
            }
        }
    }

    /// A dropped chunk is drawn until distant terrain takes its place.
    fn forget_mesh(&mut self, key: [i32; 3]) {
        match &mut self.distant {
            Some(distant) => distant.leave(key),
            None => self.remove_mesh(key),
        }
    }

    /// Tells the light that a chunk casts another shadow from now on. Call this while its old faces
    /// are still there. Most chunks are only air or buried rock and never have any.
    fn land_changed(&mut self, key: [i32; 3], vertices: &[Vertex]) {
        if vertices.is_empty() && !self.meshes.contains_key(&key) && !self.blended.holds(&key) {
            return;
        }
        let low = key.map(|chunk| chunk as f32 * 16.0);
        self.light.changed(low, low.map(|v| v + 16.0));
    }

    fn remove_mesh(&mut self, key: [i32; 3]) {
        self.land_changed(key, &[]);
        self.sight.forget(key);
        self.set_meshes(key, [None, None]);
        self.blended.replace(key, &[]);
    }

    fn render(
        &mut self,
        (view, field_of_view): (&camera::View, f32),
        feel: &effects::Feel,
        mood: sky::Mood,
        (characters, seen, foreground): (&[Vertex], usize, std::ops::Range<u32>),
        mut interface: overlay::Frame,
        hides: impl Fn([i32; 3]) -> bool,
    ) {
        let (position, direction) = (view.position, view.direction);
        let up = feel.up(direction);
        let field_of_view = feel.field_of_view(field_of_view);
        self.overlay
            .prepare(&self.device, &self.queue, &mut interface);
        #[cfg(target_arch = "wasm32")]
        {
            self.terrain_drawn = false;
        }
        #[cfg(diagnostics)]
        {
            self.sample = FrameSample::default();
        }
        if !characters.is_empty() {
            self.queue
                .write_buffer(&self.characters, 0, bytemuck::cast_slice(characters));
        }
        self.mood = mood;
        let clouds_first = self.light.clouds_first(&mood, position.y);
        self.film.expose(&self.queue, &mood, clouds_first);
        let aspect = self.config.width as f32 / self.config.height as f32;
        let height = (field_of_view.to_radians() / 2.0).tan();
        let picture =
            Mat4::perspective_infinite_reverse_rh(field_of_view.to_radians(), aspect, NEAREST);
        let matrix = picture * Mat4::look_to_rh(position, direction, up);
        let around_eye = picture * Mat4::look_to_rh(Vec3::ZERO, direction, up);
        let frustum = frustum::Frustum::new(matrix);
        self.queue.write_buffer(
            &self.camera,
            0,
            bytemuck::cast_slice(&[matrix, around_eye].map(|matrix| matrix.to_cols_array())),
        );
        if let Some(distant) = &mut self.distant {
            let (changed, released) = distant.prepare(
                &self.device,
                &self.queue,
                &self.distant_shared,
                (matrix, position),
            );
            self.light.set_depths(distant.near(), distant.depths());
            self.light.set_free(distant.free());
            released.into_iter().for_each(|key| self.remove_mesh(key));
            for [low, high] in changed {
                self.light.changed(low, high);
            }
        }
        #[cfg(diagnostics)]
        {
            let mut held = vec![self.solid_faces.held(), self.spray_faces.held()];
            if let Some(distant) = &self.distant {
                distant.report_prepared(&mut self.sample);
                held.push(distant.held());
            }
            for [buffers, bytes] in held {
                self.sample.face_buffers += buffers;
                self.sample.face_buffer_bytes += bytes;
            }
        }
        #[cfg(diagnostics)]
        let sight_start = Instant::now();
        // What is cut off reaches farthest in the corners of the picture. Large coordinates are
        // rounded.
        let corner = NEAREST * Vec3::new(height * aspect, height, 1.0).length();
        let around = corner + position.abs().max_element() * f32::EPSILON * 8.0;
        let chunk = position
            .to_array()
            .map(|v| (v.floor() as i32).div_euclid(16));
        let open = sight::in_the_open(position.to_array(), around, hides);
        #[cfg(diagnostics)]
        let open = open && self.hiding;
        self.sight.look(chunk, open);
        #[cfg(diagnostics)]
        {
            self.sample.sight_cpu_ms = sight_start.elapsed().as_secs_f64() * 1000.0;
        }
        let view = light::View {
            eye: position,
            ahead: direction,
            up,
            reach: [height * aspect, height],
        };
        let (before, after) = (foreground.start as usize, foreground.end as usize);
        let casting = characters[..before].iter().chain(&characters[after..]);
        self.light
            .set_moving(light::around(casting.map(|corner| corner.position)));
        self.light.prepare(&self.queue, &self.mood, &view);
        self.film.rush(&self.queue, &view, feel);
        #[cfg(diagnostics)]
        let blended_start = Instant::now();
        let distant = self.distant.as_ref();
        self.blended.prepare(&self.device, &self.queue, position);
        #[cfg(diagnostics)]
        {
            let blended = &self.blended.stats;
            self.sample.blended_write_bytes = blended.bytes;
            self.sample.blended_collect_cpu_ms = blended.collect_ms;
            self.sample.blended_sort_cpu_ms = blended.sort_ms;
            self.sample.blended_write_cpu_ms = blended.write_ms;
            self.sample.blended_quads = blended.quads;
            self.sample.blended_prepare_cpu_ms = blended_start.elapsed().as_secs_f64() * 1000.0;
        }
        #[cfg(diagnostics)]
        let acquire_start = Instant::now();
        let acquired = match &self.target {
            Target::Window(surface) => Some(surface.get_current_texture()),
            #[cfg(test)]
            Target::Picture(_) => None,
        };
        #[cfg(diagnostics)]
        {
            self.sample.surface_acquire_ms = acquire_start.elapsed().as_secs_f64() * 1000.0;
        }
        let frame = acquired.map(|acquired| match acquired {
            wgpu::CurrentSurfaceTexture::Success(frame) => Some(frame),
            wgpu::CurrentSurfaceTexture::Suboptimal(frame) => {
                self.target.configure(&self.device, &self.config);
                Some(frame)
            }
            wgpu::CurrentSurfaceTexture::Outdated | wgpu::CurrentSurfaceTexture::Lost => {
                self.target.configure(&self.device, &self.config);
                None
            }
            _ => None,
        });
        let texture = match (&self.target, &frame) {
            (_, Some(Some(frame))) => &frame.texture,
            #[cfg(test)]
            (Target::Picture(texture), _) => texture,
            _ => {
                // The light planned a frame that nobody draws.
                self.light.missed();
                return;
            }
        };
        #[cfg(diagnostics)]
        let encode_start = Instant::now();
        let view = texture.create_view(&wgpu::TextureViewDescriptor {
            #[cfg(target_arch = "wasm32")]
            format: Some(self.config.format.add_srgb_suffix()),
            ..Default::default()
        });
        let mut encoder = self
            .device
            .create_command_encoder(&wgpu::CommandEncoderDescriptor {
                label: Some("Frame"),
            });
        let recorder = Recorder::new(&mut encoder);
        self.light.cast(
            recorder,
            &self.painter.group,
            |pass, reach| {
                if reach.clear {
                    self.blended.draw(pass);
                    return;
                }
                if reach.land {
                    self.chunk_indices.bind(pass);
                    let chunks = self.meshes.iter().map(|(key, mesh)| {
                        let low = key.map(|chunk| chunk as f32 * 16.0);
                        ([low, low.map(|v| v + 16.0)], mesh)
                    });
                    let mut bound = None;
                    for mesh in reach.nearest_first(chunks) {
                        mesh.draw(pass, &self.solid_faces, &mut bound);
                    }
                }
                if reach.moving && !characters.is_empty() {
                    pass.set_vertex_buffer(0, self.characters.slice(..));
                    if foreground.start > 0 {
                        pass.draw(0..foreground.start, 0..1);
                    }
                    pass.draw(foreground.end..characters.len() as u32, 0..1);
                }
            },
            |pass, reach| {
                if let Some(distant) = distant {
                    distant.cast(pass, reach);
                }
            },
        );
        {
            let mut pass = encoder.begin_render_pass(&wgpu::RenderPassDescriptor {
                label: Some("World"),
                color_attachments: &[Some(wgpu::RenderPassColorAttachment {
                    view: &self.film.view,
                    depth_slice: None,
                    resolve_target: None,
                    ops: wgpu::Operations {
                        load: wgpu::LoadOp::Clear(wgpu::Color {
                            r: f64::from(self.mood.horizon.x),
                            g: f64::from(self.mood.horizon.y),
                            b: f64::from(self.mood.horizon.z),
                            a: 1.0,
                        }),
                        store: wgpu::StoreOp::Store,
                    },
                })],
                depth_stencil_attachment: Some(wgpu::RenderPassDepthStencilAttachment {
                    view: &self.depth,
                    depth_ops: Some(wgpu::Operations {
                        load: wgpu::LoadOp::Clear(0.0),
                        store: wgpu::StoreOp::Store,
                    }),
                    stencil_ops: None,
                }),
                timestamp_writes: None,
                occlusion_query_set: None,
                multiview_mask: None,
            });
            pass.set_pipeline(&self.chunk_pipeline);
            #[cfg(diagnostics)]
            if !self.solid_faces.has_records() {
                pass.set_pipeline(&self.pipeline);
            }
            pass.set_bind_group(0, &self.camera_group, &[]);
            pass.set_bind_group(1, &self.painter.group, &[]);
            pass.set_bind_group(2, &self.light.group, &[]);
            let in_sight = self
                .meshes
                .iter()
                .filter(|(key, _)| {
                    #[cfg(diagnostics)]
                    if !self.culling {
                        return self.sight.reaches(**key);
                    }
                    frustum.intersects_chunk(**key) && self.sight.reaches(**key)
                })
                .map(|(key, mesh)| {
                    let low = key.map(|chunk| chunk as f32 * 16.0);
                    let high = low.map(|v| v + 16.0);
                    (frustum::distance_squared(position, low, high), mesh)
                })
                .collect();
            self.chunk_indices.bind(&mut pass);
            let mut bound = None;
            for mesh in frustum::nearest_first(in_sight) {
                let runs = mesh.runs(position.into());
                #[cfg(diagnostics)]
                let runs = if self.facing {
                    runs
                } else {
                    facing::all(0..mesh.quads)
                };
                for quads in runs.into_iter().filter(|quads| !quads.is_empty()) {
                    #[cfg(diagnostics)]
                    {
                        self.sample.opaque_draws += 1;
                        self.sample.opaque_vertices += quads.len() * 4;
                    }
                    mesh.draw_some(&mut pass, quads, &self.solid_faces, &mut bound);
                }
                #[cfg(target_arch = "wasm32")]
                {
                    self.terrain_drawn = true;
                }
            }
            if seen > 0 {
                pass.set_pipeline(&self.pipeline);
                pass.set_vertex_buffer(0, self.characters.slice(..));
                let seen = seen as u32;
                let hand = foreground.start.min(seen)..foreground.end.min(seen);
                for others in [0..hand.start, hand.end..seen] {
                    if !others.is_empty() {
                        pass.draw(others, 0..1);
                    }
                }
                if !hand.is_empty() {
                    pass.set_pipeline(&self.hand_pipeline);
                    pass.draw(hand, 0..1);
                }
            }
            if let Some(distant) = &self.distant {
                distant.draw(&mut pass, (&frustum, position));
                #[cfg(diagnostics)]
                distant.report_drawn(&mut self.sample);
                pass.set_bind_group(0, &self.camera_group, &[]);
            }
            // After everything solid, so that hidden sprays cost no light.
            if !self.sprays.is_empty() {
                pass.set_pipeline(&self.spray_pipeline);
                // Distant terrain binds its own index buffer.
                self.chunk_indices.bind(&mut pass);
                let mut bound = None;
                for (key, mesh) in &self.sprays {
                    if frustum.intersects_chunk(*key) && self.sight.reaches(*key) {
                        mesh.draw(&mut pass, &self.spray_faces, &mut bound);
                        #[cfg(diagnostics)]
                        {
                            self.sample.opaque_draws += 1;
                            self.sample.opaque_vertices += mesh.quads as usize * 4;
                        }
                    }
                }
            }
            pass.set_pipeline(&self.backdrop);
            pass.draw(0..3, 0..1);
            pass.set_pipeline(&self.blended_pipeline);
            self.blended.draw(&mut pass);
            if self.mood.rain > 0.0 {
                let share = |count: f32| (count * self.mood.rain) as u32;
                pass.set_pipeline(&self.rain);
                pass.draw(0..6, 0..share(DROPS as f32));
                pass.draw(0..6, DROPS..DROPS + share(SPLASHES as f32));
            }
        }
        self.fog.draw(&mut encoder, &self.light.group);
        let recorder = Recorder::new(&mut encoder);
        self.film.develop(recorder, &view);
        self.overlay.draw(
            &self.device,
            &self.queue,
            &mut encoder,
            &view,
            [self.config.width, self.config.height],
            &interface,
        );
        #[cfg(diagnostics)]
        if std::mem::take(&mut self.picture_wanted) {
            self.readback = Some(picture::Readback::new(&self.device, &mut encoder, texture));
        }
        let commands = encoder.finish();
        #[cfg(diagnostics)]
        {
            self.sample.render_encode_cpu_ms = encode_start.elapsed().as_secs_f64() * 1000.0;
        }
        #[cfg(diagnostics)]
        let submit_start = Instant::now();
        self.queue.submit(Some(commands));
        if let Some(Some(frame)) = frame {
            self.queue.present(frame);
            #[cfg(diagnostics)]
            {
                self.sample.presented = true;
                self.sample.view = Some(frustum);
            }
        }
        #[cfg(diagnostics)]
        {
            self.sample.render_submit_cpu_ms = submit_start.elapsed().as_secs_f64() * 1000.0;
        }
    }
}

/// The mouse buttons that are down.
#[derive(Default)]
struct Buttons {
    left: bool,
    right: Option<Instant>,
    /// Whether the right one is down for long enough to charge a kick.
    kicking: bool,
}

struct Game {
    #[cfg(target_arch = "wasm32")]
    browser: browser::Browser,
    window: Option<Arc<Window>>,
    graphics: Option<Graphics>,
    #[cfg(not(target_arch = "wasm32"))]
    inbound: Option<std::sync::mpsc::Receiver<ReceivedPacket>>,
    /// What happened since the last frame, which becomes part of its sample.
    #[cfg(diagnostics)]
    received: FrameSample,
    world: VoxelWorld,
    sky: sky::Sky,
    position: Vec3,
    yaw: f32,
    pitch: f32,
    replica: Replica,
    characters: characters::Scene,
    camera: camera::Camera,
    effects: effects::Effects,
    last_intent: Option<Intent>,
    input_sequence: u64,
    last_input: Instant,
    cancel_actions: bool,
    presses: Presses,
    buttons: Buttons,
    forward: DoubleTap,
    pressed: HashSet<KeyCode>,
    hud: hud::Hud,
    interface: Option<overlay::Input>,
    wheel: hotbar::Wheel,
    #[cfg(not(target_arch = "wasm32"))]
    settings_file: Option<PathBuf>,
    /// Settings as last applied and saved.
    applied: Settings,
    meshing: MeshPipeline,
    glow: glow::Glow,
    #[cfg(diagnostics)]
    telemetry: FrameTelemetry,
    #[cfg(diagnostics)]
    play: play_session::Session,
    last_redraw: Instant,
    #[cfg(not(target_arch = "wasm32"))]
    pace: refresh::Pace,
    #[cfg(not(target_arch = "wasm32"))]
    outbound: Option<outbound::Outbound>,
    #[cfg(not(target_arch = "wasm32"))]
    outbound_error: Option<outbound::SendError>,
    /// Why the game cannot go on with what the engine sent.
    refusal: Option<String>,
}

impl Game {
    // FIFO admission is bounded by both time and count. Packet-ready events
    // only request a redraw, so a burst cannot postpone rendering indefinitely.
    fn receive_packets(&mut self) {
        let start = Instant::now();
        for _ in 0..32 {
            if self.refusal.is_some() || start.elapsed() >= Duration::from_millis(1) {
                break;
            }
            #[cfg(not(target_arch = "wasm32"))]
            let packet = self.inbound.as_ref().and_then(|r| r.try_recv().ok());
            #[cfg(target_arch = "wasm32")]
            let packet = browser::next_packet();
            let Some(packet) = packet else {
                break;
            };
            #[cfg(diagnostics)]
            {
                self.received.inbound_decode_ms += packet.decode_cpu_ms;
                self.received.inbound_wire_bytes += packet.wire_bytes;
                self.received.inbound_queue_max_ms = self
                    .received
                    .inbound_queue_max_ms
                    .max(packet.queued_at.elapsed().as_secs_f64() * 1000.0);
            }
            self.apply_server_packet(packet.packet);
        }
        // End the session even when a hidden page drains outside a frame.
        #[cfg(target_arch = "wasm32")]
        if let Some(reason) = &self.refusal {
            browser::fail(&format!("The session ended: {reason}."));
        }
    }

    fn apply_server_packet(&mut self, packet: ServerPacket) {
        match packet {
            ServerPacket::PackedChunks { chunks } => {
                #[cfg(diagnostics)]
                let start = Instant::now();
                for chunk in chunks {
                    self.world
                        .receive_packed(chunk.key, chunk.revision, chunk.data);
                }
                #[cfg(diagnostics)]
                {
                    self.received.decode_ms += start.elapsed().as_secs_f64() * 1000.0;
                }
            }
            #[cfg(diagnostics)]
            ServerPacket::BenchmarkYaw { yaw } => self.yaw = yaw,
            ServerPacket::Teleport {
                x,
                y,
                z,
                yaw,
                pitch,
            } => self.apply_teleport(x, y, z, yaw, pitch),
            ServerPacket::Hello {
                world_start,
                colors,
                textures,
                icons,
                descriptors,
                noncolliding,
                connecting,
                refusing_hooks,
                items,
                tabs,
                biomes,
                characters,
                models,
                poses,
                weapons,
                gadgets,
                projectiles,
                distant,
                notices,
            } => {
                let shapes = match wyram_core::shape::Shapes::new(connecting) {
                    Ok(shapes) => shapes,
                    // Without them, blocks would look and collide in another way than they do
                    // for the engine.
                    Err(reason) => {
                        self.refusal = Some(format!(
                            "the engine sent shapes of connecting blocks that this client cannot read: {reason}"
                        ));
                        return;
                    }
                };
                self.world.set_catalog(descriptors, noncolliding, shapes);
                self.world.set_top(distant.top());
                self.hud.navigation = navigation::Navigation::default();
                self.hud.navigation.start = world_start;
                self.world.set_refusing_hooks(refusing_hooks);
                let (colors, textures) = (by_id(colors), by_id(textures));
                self.hud.navigation.colors = colors.clone();
                let icons = by_id(icons);
                let limit = self.graphics.as_ref().map_or(0, |graphics| {
                    graphics.device.limits().max_texture_array_layers as usize
                });
                let descriptors = self.world.descriptors();
                self.glow.set_kinds(glow::Kinds::new(&colors, &descriptors));
                let palette = paint::Palette::new(&colors, &descriptors, &textures, limit);
                if let Some(graphics) = self.graphics.as_mut() {
                    graphics
                        .painter
                        .set(&graphics.device, &graphics.queue, &palette);
                    graphics.light.set_lasting(palette.has_afterglow());
                    // Until the new world tells its heights, the light takes no shortcut.
                    graphics.light.set_free([f32::MAX, 0.0]);
                    graphics.distant = distant::Distant::new(
                        &graphics.device,
                        film::FORMAT,
                        &graphics.distant_shared,
                        [&graphics.painter.layout, &graphics.light.layout],
                        distant,
                        descriptors,
                    );
                }
                let block = |id: u16| {
                    let drawn = icons.get(&id).and_then(|text| icon::Icon::decode(text));
                    let known = colors.contains_key(&id);
                    drawn.or_else(|| known.then(|| palette.icon(id)))
                };
                let look = |item: &ToldItem| {
                    let own = item.look.as_deref().and_then(icon::Icon::decode);
                    let weapon = item.strikes.and_then(|id| weapons.get(usize::from(id)));
                    let gadget = item.worn.and_then(|id| gadgets.get(usize::from(id)));
                    own.or_else(|| weapon.map(|weapon| icon::Icon::of(&weapon.boxes)))
                        .or_else(|| gadget.map(icon::Icon::of_gadget))
                        .or_else(|| item.places.and_then(block))
                };
                let entry = |(number, item): (u16, ToldItem)| {
                    Some(hud::Entry {
                        icon: look(&item)?,
                        item: hotbar::Item {
                            number,
                            places: item.places,
                            strikes: item.strikes,
                            worn: item.worn,
                        },
                        name: item.name,
                        limit: item.stack,
                    })
                };
                self.hud
                    .set_items((0..).zip(items).filter_map(entry).collect());
                self.hud.picker = hud::inventory::Picker::new(tabs);
                self.hud.navigation.names = biomes;
                self.characters.models(models, poses);
                self.characters.pieces = palette.pieces;
                self.characters.weapons = weapons.into_iter().map(|w| (w.id.clone(), w)).collect();
                self.characters.gadgets = gadgets.into_iter().map(|g| (g.id.clone(), g)).collect();
                self.characters.projectiles.kinds =
                    projectiles.into_iter().map(|k| (k.id.clone(), k)).collect();
                self.hud.notices = notices;
                self.accept_characters(characters);
            }
            ServerPacket::Sky(mut message) => {
                if let Some(name) = message.biome.take() {
                    self.hud.biome(name);
                }
                self.sky.receive(message);
            }
            ServerPacket::CharacterStates {
                characters,
                entities,
                gone,
                inventory,
            } => {
                self.characters.projectiles.receive(entities, &gone);
                if let Some(slots) = inventory {
                    self.hud.set_slots(&slots);
                }
                self.accept_characters(characters);
            }
            ServerPacket::Chunk {
                key,
                revision,
                data,
            } => {
                #[cfg(diagnostics)]
                let start = Instant::now();
                self.world.receive_chunk(key, revision, &data);
                #[cfg(diagnostics)]
                {
                    self.received.decode_ms += start.elapsed().as_secs_f64() * 1000.0;
                }
            }
            ServerPacket::Chunks { chunks } => {
                if chunks.len() <= 16 {
                    #[cfg(diagnostics)]
                    let start = Instant::now();
                    for chunk in chunks {
                        self.world
                            .receive_chunk(chunk.key, chunk.revision, &chunk.data);
                    }
                    #[cfg(diagnostics)]
                    {
                        self.received.decode_ms += start.elapsed().as_secs_f64() * 1000.0;
                    }
                }
            }
            ServerPacket::Forget { key } => {
                self.world.forget(key);
                #[cfg(diagnostics)]
                self.meshing.receipts.forget(key);
                if let Some(graphics) = self.graphics.as_mut() {
                    graphics.forget_mesh(key);
                }
            }
            ServerPacket::DistantTiles { tiles } => {
                if let Some(distant) = self.graphics.as_mut().and_then(|g| g.distant.as_mut()) {
                    tiles.into_iter().for_each(|tile| distant.receive(tile));
                }
            }
            ServerPacket::View { distant } => {
                if let Some(view) = self.graphics.as_mut().and_then(|g| g.distant.as_mut()) {
                    view.configure(distant);
                }
            }
            ServerPacket::ForgetDistant { keys } => {
                if let Some(distant) = self.graphics.as_mut().and_then(|g| g.distant.as_mut()) {
                    keys.into_iter().for_each(|key| distant.forget(key));
                }
            }
            ServerPacket::ForgetChunks { keys } => {
                for key in keys {
                    self.apply_server_packet(ServerPacket::Forget { key });
                }
            }
            #[cfg(diagnostics)]
            ServerPacket::Play { request, command } => self.play(request, command),
        }
    }

    fn new(#[cfg(target_arch = "wasm32")] browser: browser::Browser) -> Self {
        Self {
            #[cfg(target_arch = "wasm32")]
            browser,
            window: None,
            graphics: None,
            #[cfg(not(target_arch = "wasm32"))]
            inbound: None,
            #[cfg(diagnostics)]
            received: FrameSample::default(),
            world: VoxelWorld::default(),
            sky: sky::Sky::default(),
            position: Vec3::new(0.5, 73.0, 0.5),
            yaw: 0.0,
            pitch: -0.15,
            replica: Replica::default(),
            characters: characters::Scene::default(),
            camera: camera::Camera::default(),
            effects: effects::Effects::default(),
            last_intent: None,
            input_sequence: 0,
            #[cfg(not(target_arch = "wasm32"))]
            last_input: Instant::now() - Duration::from_secs(1),
            #[cfg(target_arch = "wasm32")]
            last_input: Instant::now(),
            pressed: HashSet::new(),
            presses: Presses::default(),
            buttons: Buttons::default(),
            forward: DoubleTap::default(),
            cancel_actions: false,
            hud: hud::Hud::default(),
            interface: None,
            wheel: hotbar::Wheel::default(),
            #[cfg(not(target_arch = "wasm32"))]
            settings_file: None,
            applied: Settings::default(),
            meshing: MeshPipeline::new(),
            glow: glow::Glow::new(),
            #[cfg(diagnostics)]
            telemetry: FrameTelemetry::from_env(),
            #[cfg(diagnostics)]
            play: play_session::Session::default(),
            last_redraw: Instant::now(),
            #[cfg(not(target_arch = "wasm32"))]
            pace: refresh::Pace::new(),
            #[cfg(not(target_arch = "wasm32"))]
            outbound: None,
            #[cfg(not(target_arch = "wasm32"))]
            outbound_error: None,
            refusal: None,
        }
    }

    fn direction(&self) -> Vec3 {
        Vec3::new(
            self.yaw.sin() * self.pitch.cos(),
            self.pitch.sin(),
            -self.yaw.cos() * self.pitch.cos(),
        )
    }

    #[cfg(not(target_arch = "wasm32"))]
    fn send_packet(&mut self, packet: ClientPacket) {
        if let Some(outbound) = &self.outbound
            && let Err(error) = outbound.send(packet)
        {
            self.outbound_error = Some(error);
        }
    }

    fn apply_teleport(&mut self, x: f32, y: f32, z: f32, yaw: f32, pitch: f32) {
        self.presses = Presses::default();
        self.position = Vec3::new(x, y, z);
        self.yaw = yaw;
        self.pitch = pitch;
        self.release_input();
    }

    fn release_input(&mut self) {
        self.pressed.clear();
        self.buttons = Buttons::default();
        self.forward = DoubleTap::default();
        self.cancel_actions = true;
        self.update_input(true);
    }

    fn press_key(&mut self, code: KeyCode, repeat: bool) {
        if !repeat {
            self.change_screen(|hud| hud.press(code));
        }
        if self.hud.screen != Screen::Play || matches!(code, KeyCode::Escape | KeyCode::F3) {
            return;
        }
        if code == KeyCode::F5 {
            if !repeat {
                self.camera.cycle();
            }
            return;
        }
        self.cancel_actions = false;
        if self.pressed.insert(code) && !repeat {
            match code {
                KeyCode::Space => self.presses.jump += 1,
                KeyCode::KeyV if !self.hud.survival => self.presses.flight += 1,
                KeyCode::KeyQ => self.presses.roll += 1,
                KeyCode::KeyW => {
                    let sneaking = self.pressed.contains(&KeyCode::ShiftLeft);
                    self.forward.press(Instant::now(), sneaking);
                }
                _ => {
                    if let Some(slot) = gadgets::Gadgets::slot_of(code) {
                        self.presses.gadgets[slot].count += 1;
                        self.presses.gadgets[slot].look = [self.yaw, self.pitch];
                        self.hud.use_gadget(slot);
                    }
                }
            }
        }
    }

    fn release_key(&mut self, code: KeyCode) {
        self.pressed.remove(&code);
        if code == KeyCode::KeyW {
            self.forward.release();
        }
    }

    /// The left button strikes and breaks the block that it aims at. The right one uses or places on a
    /// tap, and winds up a heavy strike once it is held for longer.
    fn press_button(&mut self, button: MouseButton) {
        if self.hud.screen != Screen::Play {
            return;
        }
        self.cancel_actions = false;
        match button {
            MouseButton::Middle => {
                if let Some([x, y, z]) = self.world.edit_target(self.position, self.direction(), 0)
                {
                    self.hud.pick_block(self.world.block(x, y, z));
                }
            }
            MouseButton::Left if !self.buttons.left => {
                self.buttons.left = true;
                self.presses.punch += 1;
                self.edit(false);
            }
            MouseButton::Right if self.buttons.right.is_none() => {
                self.buttons.right = Some(Instant::now());
            }
            _ => {}
        }
    }

    fn release_button(&mut self, button: MouseButton) {
        match button {
            MouseButton::Left => self.buttons.left = false,
            MouseButton::Right => {
                self.charge_kick();
                let tapped = self.buttons.right.take().is_some() && !self.buttons.kicking;
                self.buttons.kicking = false;
                if tapped {
                    self.edit(true);
                }
            }
            _ => {}
        }
    }

    /// Begins a kick when the right button is held for longer than a tap.
    fn charge_kick(&mut self) {
        let held = self
            .buttons
            .right
            .is_some_and(|since| since.elapsed() >= TAP);
        if held && !self.buttons.kicking {
            self.buttons.kicking = true;
            self.presses.kick += 1;
        }
    }

    fn update_input(&mut self, force: bool) {
        self.charge_kick();
        let axis = |positive, negative| {
            f32::from(u8::from(self.pressed.contains(&positive)))
                - f32::from(u8::from(self.pressed.contains(&negative)))
        };
        let intent = Intent {
            forward: axis(KeyCode::KeyW, KeyCode::KeyS),
            right: axis(KeyCode::KeyD, KeyCode::KeyA),
            yaw: self.yaw,
            pitch: self.pitch,
            running: self.pressed.contains(&KeyCode::ControlLeft) || self.forward.held(),
            jump: self.pressed.contains(&KeyCode::Space),
            jump_request: self.presses.jump,
            roll_request: self.presses.roll,
            flight_request: self.presses.flight,
            gadgets: packet::Slots(std::array::from_fn(|slot| packet::Slot {
                press: self.presses.gadgets[slot],
                held: self.pressed.contains(&gadgets::GADGET_KEYS[slot].0),
            })),
            sneaking: self.pressed.contains(&KeyCode::ShiftLeft),
            crawling: self.pressed.contains(&KeyCode::KeyE),
            rolling: self.pressed.contains(&KeyCode::KeyQ),
            punch_request: self.presses.punch,
            punching: self.buttons.left,
            kick_request: self.presses.kick,
            kicking: self.buttons.kicking,
            left_handed: self.hud.settings.left_handed,
            slot: self.hud.hotbar.selected as u8,
            cancel_actions: self.cancel_actions,
        };
        if force
            || self.last_intent != Some(intent)
            || self.last_input.elapsed() >= Duration::from_millis(100)
        {
            self.input_sequence += 1;
            self.send_packet(ClientPacket::Input {
                #[cfg(diagnostics)]
                jump_frame: self.replica.jump_frame(),
                sequence: self.input_sequence,
                epoch: self.replica.epoch(),
                intent,
            });
            self.last_intent = Some(intent);
            self.last_input = Instant::now();
        }
    }

    #[cfg(not(target_arch = "wasm32"))]
    fn load_settings(&mut self) {
        self.settings_file = settings::path();
        let settings = Settings::load(self.settings_file.as_deref());
        #[cfg(diagnostics)]
        let settings = settings.with_environment(|name| std::env::var(name).ok());
        // Development can compare the packed protocol with the one before it.
        #[cfg(diagnostics)]
        let packed = std::env::var("WYRAM_CHUNK_PROTOCOL").as_deref() != Ok("0");
        #[cfg(not(diagnostics))]
        let packed = true;
        self.start_desktop(settings, packed);
    }

    #[cfg(not(target_arch = "wasm32"))]
    fn start_desktop(&mut self, settings: Settings, packed: bool) {
        self.install_settings(settings);
        if packed {
            self.send_packet(ClientPacket::Capabilities {
                chunk_protocol: 2,
                forget_protocol: 1,
                distant_protocol: 1,
            });
        }
    }

    fn install_settings(&mut self, settings: Settings) {
        self.applied = settings.clone();
        // The engine learns the distance before it sends distant terrain.
        self.send_packet(ClientPacket::View {
            near: settings.near,
            rings: settings.shown_rings(),
            detail: (settings.detail() > settings.near).then_some(settings.detail()),
        });
        self.hud = hud::Hud::new(settings);
    }

    /// Applies and saves changed settings.
    fn apply_settings(&mut self) {
        let settings = self.hud.settings.clone();
        if settings == self.applied {
            return;
        }
        let distance =
            |settings: &Settings| (settings.near, settings.shown_rings(), settings.detail());
        if distance(&settings) != distance(&self.applied) {
            let (near, rings, detail) = distance(&settings);
            self.send_packet(ClientPacket::View {
                near,
                rings,
                detail: (detail > near).then_some(detail),
            });
        }
        #[cfg(not(target_arch = "wasm32"))]
        if let Some(path) = &self.settings_file
            && let Err(error) = settings.save(path)
        {
            eprintln!("settings not saved: {error}");
        }
        self.applied = settings;
    }

    /// Locks the mouse to the window to steer the view, or frees it.
    #[cfg(not(target_arch = "wasm32"))]
    fn capture(&mut self, on: bool) {
        self.hud.captured = false;
        let Some(window) = &self.window else {
            return;
        };
        if on && window.has_focus() {
            self.hud.captured = window.set_cursor_grab(CursorGrabMode::Locked).is_ok();
        } else {
            let _ = window.set_cursor_grab(CursorGrabMode::None);
        }
        window.set_cursor_visible(!self.hud.captured);
    }

    /// Lets the interface react, then gives the mouse to whichever side needs it.
    fn change_screen<T>(&mut self, react: impl FnOnce(&mut hud::Hud) -> T) -> T {
        let before = self.hud.screen;
        let result = react(&mut self.hud);
        let playing = self.hud.screen == Screen::Play;
        if playing != (before == Screen::Play) {
            self.release_input();
            self.capture(playing && !self.agent_plays());
        }
        result
    }

    fn draw_interface(&mut self, seconds: f32) -> Option<overlay::Frame> {
        self.hud.crosshair = self.camera.mode != camera::Mode::Front;
        if let Some(distant) = self.graphics.as_mut().and_then(|g| g.distant.as_mut()) {
            for (key, surface) in distant.surfaces.drain(..) {
                self.hud.navigation.update(key, surface);
            }
        }
        self.hud
            .navigation
            .look([self.position.x, self.position.z], self.yaw);
        self.hud.position = self.replica.standing_in(self.position);
        self.hud.sky = self.sky.shown().map(|(hour, name)| (hour, name.to_owned()));
        let window = self.window.clone()?;
        let mut input = self.interface.take()?;
        let frame = self.change_screen(|hud| input.run(&window, hud, seconds));
        // A slider that is still moving would reload the view at every step.
        if !input.dragging() {
            self.apply_settings();
        }
        self.interface = Some(input);
        for ask in std::mem::take(&mut self.hud.asks) {
            self.send_packet(match ask {
                hud::Ask::Take { item, slot, amount } => ClientPacket::Take { item, slot, amount },
                hud::Ask::Move { from, to, amount } => ClientPacket::Move { from, to, amount },
            });
        }
        match self.hud.wish.take() {
            Some(hud::Wish::PlayMode(mode)) => self.send_packet(ClientPacket::SetPlayMode { mode }),
            Some(hud::Wish::Hours(hours)) => self.send_packet(ClientPacket::PassTime { hours }),
            Some(hud::Wish::Weather(weather)) => {
                self.send_packet(ClientPacket::SetWeather { weather });
            }
            None => {}
        }
        Some(frame)
    }

    fn accept_characters(&mut self, characters: Vec<Snapshot>) {
        if let Some(snapshot) = self.characters.receive(characters) {
            let reset = snapshot.epoch != self.replica.epoch();
            let (x, y, z, yaw, pitch) = (
                snapshot.x,
                snapshot.y,
                snapshot.z,
                snapshot.yaw,
                snapshot.pitch,
            );
            if self.replica.accept(snapshot) {
                self.hud.set_vitals(self.replica.state.as_ref().unwrap());
                if reset {
                    self.apply_teleport(x, y, z, yaw, pitch);
                }
                self.position = Vec3::new(x, y, z);
            }
        }
    }

    /// Sends the measurements of a frame that is done to the capture.
    #[cfg(diagnostics)]
    fn record_frame(&mut self, start: Instant, frame_ms: f64, center: [i32; 3], eye: Vec3) {
        let Some(graphics) = &mut self.graphics else {
            return;
        };
        let mut drawn = std::mem::take(&mut graphics.sample);
        if let Some(report) = graphics.device.take_frame() {
            drawn.frame_id = report.frame_id;
            drawn.report = Some(report);
        }
        if drawn.presented {
            self.replica.presented();
            if let Some(view) = drawn.view.take().filter(|_| events::enabled()) {
                self.meshing
                    .receipts
                    .present(&self.world, drawn.frame_id, &view, |key| {
                        let solid =
                            graphics.meshes.contains_key(key) || graphics.sprays.contains_key(key);
                        solid && graphics.sight.reaches(*key) || graphics.blended.draws(key)
                    });
            }
        }
        let unfinished = (self.telemetry.is_on())
            .then(|| {
                let distant = graphics.distant.as_mut()?;
                Some(distant.unfinished(center, |key| self.world.awaits_surface(key)))
            })
            .flatten();
        let received = std::mem::take(&mut self.received);
        let meshing = &self.meshing.stats;
        let outbound = self
            .outbound
            .as_ref()
            .map(|writer| writer.snapshot())
            .unwrap_or_default();
        self.telemetry.record(FrameSample {
            frame_ms,
            redraw_cpu_ms: start.elapsed().as_secs_f64() * 1000.0,
            decode_ms: received.decode_ms,
            inbound_decode_ms: received.inbound_decode_ms,
            inbound_wire_bytes: received.inbound_wire_bytes,
            inbound_queue_max_ms: received.inbound_queue_max_ms,
            worker_mesh_ms: meshing.mesh_ms,
            upload_cpu_ms: meshing.upload_ms,
            uploaded_meshes: meshing.uploads,
            uploaded_bytes: meshing.upload_bytes,
            stale_meshes: meshing.stale,
            loaded_chunks: self.world.chunk_count(),
            dirty_chunks: self.world.dirty_count(),
            in_flight: self.meshing.in_flight(),
            column: distant::column(eye),
            undrawn_columns: unfinished.map(|columns| columns.undrawn),
            waiting_columns: unfinished.map(|columns| columns.waiting),
            waiting_near_columns: unfinished.map(|columns| columns.near),
            outbound_queued: outbound.queued,
            outbound_sent: outbound.sent,
            outbound_coalesced_inputs: outbound.coalesced_inputs,
            outbound_queue_max_ms: outbound.queue_max_ms,
            outbound_write_max_ms: outbound.write_max_ms,
            ..drawn
        });
    }

    /// Whether an agent holds the controls. Only development sessions let one.
    fn agent_plays(&self) -> bool {
        #[cfg(diagnostics)]
        return self.play.held();
        #[cfg(not(diagnostics))]
        false
    }

    /// A person used the keyboard or the mouse.
    fn person_acts(&mut self) {
        #[cfg(diagnostics)]
        self.touched();
    }

    fn look_at(&mut self, yaw: f32, pitch: f32) {
        self.yaw = yaw.rem_euclid(std::f32::consts::TAU);
        self.pitch = pitch.clamp(-1.55, 1.55);
    }

    fn scroll(&mut self, amount: f32) {
        let zooms =
            self.pressed.contains(&KeyCode::ControlLeft) && self.camera.mode != camera::Mode::First;
        if zooms {
            self.camera.zoom(amount);
        } else {
            self.hud.hotbar.scroll(-self.wheel.turn(amount));
        }
    }

    fn step(&mut self) {
        #[cfg(diagnostics)]
        self.play_script();
        self.update_input(false);
        self.position = self.replica.sample(&self.world);
    }

    /// The view of this frame, what it feels like, and the vertices of everyone in it.
    fn look(&mut self, seconds: f32) -> (camera::View, effects::Feel, (Vec<Vertex>, usize)) {
        let direction = self.direction();
        let state = self.replica.state.as_ref();
        let radius = state.map_or(0.28, |s| s.radius);
        let on = self.hud.settings.camera_effects;
        self.effects.advance_with_hand(
            state,
            self.characters.stride(),
            on,
            seconds,
            self.hud.settings.left_handed,
        );
        let feel = self.effects.feel();
        let eye = self
            .camera
            .eye(self.position, state, seconds, &self.world, &feel);
        let target = self.world.aim_point(self.position, direction);
        let mut view = self
            .camera
            .view_at(eye, direction, target, &self.world, radius, feel.back);
        let spin = self.characters.spin(&self.replica, on, seconds);
        if !view.show_player {
            view.direction = Quat::from_rotation_y(spin) * view.direction;
        }
        let field_of_view = feel.field_of_view(self.hud.settings.field_of_view);
        self.hud.draw = state.and_then(|state| state.draw()).map(|draw| draw.part);
        self.hud.landing = self.landing(&view, feel.up(view.direction), field_of_view);
        let eyes = [view.position, view.direction, feel.up(view.direction)];
        self.hud.hits = self.characters.hits(&self.world, eyes, field_of_view);
        self.characters.left_handed = self.hud.settings.left_handed;
        self.characters.selected = self.hud.hotbar.block();
        let size = self
            .graphics
            .as_ref()
            .map_or([480, 360], |g| [g.config.width, g.config.height]);
        self.characters.aspect = size[0] as f32 / size[1] as f32;
        self.characters.up = feel.up(view.direction);
        self.characters.hand_inset =
            self.hud.hand_inset() * overlay::scale_for(&self.hud, size) as f32 / size[0] as f32;
        self.characters.bob = feel.bob;
        let characters =
            self.characters
                .vertices(&self.replica, &self.world, &view, field_of_view, seconds);
        (view, feel, characters)
    }

    /// The chunk that holds the player's eyes.
    fn center(&self) -> [i32; 3] {
        let position = self.position.to_array();
        position.map(|v| (v.floor() as i32).div_euclid(16))
    }

    /// Uploads land that is ready and starts work on what arrived or changed since.
    fn take_land(&mut self) {
        let center = self.center();
        let Some(graphics) = self.graphics.as_mut() else {
            return;
        };
        self.meshing
            .update(&mut self.world, center, |key, vertices, passages| {
                graphics.replace_mesh(key, vertices, passages)
            });
        self.glow
            .update(&mut self.world, self.position, |key, brick| {
                graphics.light.set_brick(&graphics.queue, key, brick)
            });
        graphics.light.set_glowing(self.glow.is_lit());
    }

    fn draw(
        &mut self,
        view: &camera::View,
        feel: &effects::Feel,
        (characters, seen): (&[Vertex], usize),
        interface: overlay::Frame,
    ) {
        let Some(graphics) = self.graphics.as_mut() else {
            return;
        };
        let liquid = self.glow.liquid_at(&self.world, view.position);
        graphics.light.set_liquid(liquid);
        #[cfg(diagnostics)]
        {
            graphics.picture_wanted = self.play.wants_picture();
        }
        graphics.render(
            (view, self.hud.settings.field_of_view),
            feel,
            self.sky.mood(view.position.y),
            (characters, seen, self.characters.foreground.clone()),
            interface,
            |place| self.meshing.may_hide(&self.world, place),
        );
    }

    /// Where the player sees the block that a hook would hold on to, from the middle of the window to
    /// the right and down, in halves of its height.
    fn landing(&self, view: &camera::View, up: Vec3, field_of_view: f32) -> Option<[f32; 2]> {
        let rope = self.replica.state.as_ref().and_then(rope::Rope::of)?;
        let range = rope.range().clamp(0., 64.);
        let place = self
            .world
            .hook_landing(self.position, self.direction(), range)?;
        hits::on_screen([view.position, view.direction, up], field_of_view, place)
    }
    fn edit(&mut self, place: bool) {
        // Weapons change no block, and the engine refuses it too. It has to know first that the last one
        // is away.
        if self.hud.hotbar.weapon().is_some() {
            return;
        }
        let slot = self.hud.hotbar.selected as u8;
        if self.last_intent.is_some_and(|last| last.slot != slot) {
            self.update_input(true);
        }
        let Some(id) = (if place {
            self.hud.hotbar.block()
        } else {
            Some(0)
        }) else {
            if self.hud.survival {
                self.send_packet(ClientPacket::UseHand {
                    epoch: self.replica.epoch(),
                    slot,
                    yaw: self.yaw,
                    pitch: self.pitch,
                });
            }
            return;
        };
        // Whoever stands in front of a block is struck instead of it.
        let (eye, way) = (self.position, self.direction());
        if !place && self.characters.meets(eye, self.world.edit_way(eye, way)) {
            return;
        }
        if let Some([x, y, z]) = self.world.edit_target(eye, way, id) {
            self.send_packet(ClientPacket::Edit {
                x,
                y,
                z,
                slot: place.then_some(slot),
            });
        }
    }
}

impl ApplicationHandler<UserEvent> for Game {
    #[cfg(target_arch = "wasm32")]
    fn resumed(&mut self, event_loop: &ActiveEventLoop) {
        self.start_graphics(event_loop);
    }

    #[cfg(target_arch = "wasm32")]
    fn user_event(&mut self, event_loop: &ActiveEventLoop, event: UserEvent) {
        self.browser_event(event_loop, event);
    }

    #[cfg(not(target_arch = "wasm32"))]
    fn resumed(&mut self, event_loop: &ActiveEventLoop) {
        if self.window.is_some() {
            return;
        }
        let icon = Icon::from_rgba(
            include_bytes!(concat!(env!("OUT_DIR"), "/wyram.rgba")).to_vec(),
            72,
            72,
        )
        .expect("valid Sixpeak icon");
        let attributes = Window::default_attributes()
            .with_title("Wyram")
            .with_window_icon(Some(icon.clone()))
            .with_inner_size(winit::dpi::LogicalSize::new(1280.0, 720.0))
            .with_min_inner_size(winit::dpi::PhysicalSize::new(480, 360));
        #[cfg(windows)]
        let attributes = attributes.with_taskbar_icon(Some(icon));
        match event_loop.create_window(attributes) {
            Ok(window) => {
                let window = Arc::new(window);
                match Graphics::new(window.clone()) {
                    Ok(graphics) => {
                        let limits = graphics.device.limits();
                        let largest = limits.max_texture_dimension_2d as usize;
                        self.interface = Some(overlay::Input::new(&window, largest));
                        self.graphics = Some(graphics);
                        self.window = Some(window);
                    }
                    Err(error) => {
                        eprintln!("graphics initialization failed: {error}");
                        event_loop.exit();
                    }
                }
            }
            Err(error) => {
                eprintln!("window creation failed: {error}");
                event_loop.exit();
            }
        }
    }

    #[cfg(not(target_arch = "wasm32"))]
    fn user_event(&mut self, event_loop: &ActiveEventLoop, event: UserEvent) {
        match event {
            UserEvent::PacketReady => {
                if let Some(window) = &self.window {
                    window.request_redraw();
                }
            }
            UserEvent::Disconnected => event_loop.exit(),
        }
    }
    fn window_event(&mut self, event_loop: &ActiveEventLoop, id: WindowId, event: WindowEvent) {
        #[cfg(target_arch = "wasm32")]
        if browser::failed() {
            return;
        }
        if self.window.as_ref().map(|window| window.id()) != Some(id) {
            return;
        }
        if let (Some(interface), Some(window)) = (&mut self.interface, &self.window) {
            interface.event(window, &event);
        }
        match event {
            WindowEvent::CloseRequested => event_loop.exit(),
            WindowEvent::Focused(true) => {
                #[cfg(not(target_arch = "wasm32"))]
                self.pace.focus(true);
            }
            WindowEvent::Focused(false) => {
                #[cfg(not(target_arch = "wasm32"))]
                self.pace.focus(false);
                // An agent plays on while the person works in another window.
                if self.agent_plays() {
                    return;
                }
                if self.hud.captured {
                    self.hud.screen = Screen::Menu;
                    self.capture(false);
                }
                self.release_input();
            }
            WindowEvent::Resized(size) => {
                if let Some(graphics) = self.graphics.as_mut() {
                    graphics.resize(size.width, size.height);
                }
            }
            WindowEvent::KeyboardInput {
                event,
                is_synthetic,
                ..
            } => {
                // The system repeats held keys when the window gets the focus. Nobody pressed them.
                if !is_synthetic {
                    self.person_acts();
                } else if self.agent_plays() {
                    return;
                }
                if let PhysicalKey::Code(code) = event.physical_key {
                    #[cfg(target_arch = "wasm32")]
                    let Some(code) = self.browser_key(code, event.repeat) else {
                        return;
                    };
                    match event.state {
                        ElementState::Pressed => self.press_key(code, event.repeat),
                        ElementState::Released => self.release_key(code),
                    }
                }
            }
            WindowEvent::MouseWheel { delta, .. } => {
                self.person_acts();
                if self.hud.captured {
                    let amount = match delta {
                        MouseScrollDelta::LineDelta(_, y) => y,
                        MouseScrollDelta::PixelDelta(p) => p.y as f32 / 40.,
                    };
                    self.scroll(amount);
                }
            }
            WindowEvent::MouseInput {
                state: ElementState::Released,
                button,
                ..
            } => {
                // A person who lets go of a button didn't take over with that.
                if !self.agent_plays() {
                    self.release_button(button);
                }
            }
            WindowEvent::MouseInput {
                state: ElementState::Pressed,
                button,
                ..
            } => {
                self.person_acts();
                if self.hud.screen != Screen::Play {
                    return;
                }
                if !self.hud.captured {
                    self.capture(true);
                } else {
                    self.press_button(button);
                }
            }
            WindowEvent::RedrawRequested => {
                // Waiting first lets the frame use the latest input and packets.
                #[cfg(target_arch = "wasm32")]
                if self.graphics.is_none() || !self.browser.frame_due(self.hud.settings.fps_limit) {
                    return;
                }
                #[cfg(not(target_arch = "wasm32"))]
                if let Some(graphics) = &mut self.graphics {
                    let vsync = self.hud.settings.vsync;
                    graphics.show_frames(self.pace.mode(vsync, &graphics.modes));
                }
                #[cfg(not(target_arch = "wasm32"))]
                self.pace.wait(self.hud.settings.fps_limit);
                let start = Instant::now();
                let frame_ms = (start - self.last_redraw).as_secs_f64() * 1000.0;
                self.last_redraw = start;
                self.receive_packets();
                #[cfg(target_arch = "wasm32")]
                if self.world.chunk_count() == 0 && !self.browser.playing() {
                    return;
                }
                self.step();
                let seconds = (frame_ms / 1000.) as f32;
                let (view, feel, (characters, seen)) = self.look(seconds);
                self.sky.advance(seconds);
                let Some(interface) = self.draw_interface(seconds) else {
                    return;
                };
                if self.hud.quit {
                    event_loop.exit();
                }
                // A failed input callback destroys the device during this frame.
                #[cfg(target_arch = "wasm32")]
                if browser::failed() {
                    return;
                }
                self.take_land();
                self.draw(&view, &feel, (&characters, seen), interface);
                #[cfg(target_arch = "wasm32")]
                if !self.browser.playing()
                    && self.graphics.as_ref().is_some_and(|g| g.terrain_drawn)
                    && self.replica.state.as_ref().is_some_and(|s| !s.unavailable)
                {
                    self.browser.ready();
                }
                #[cfg(diagnostics)]
                if self.graphics.is_some() {
                    self.record_frame(start, frame_ms, self.center(), view.position);
                    self.frame_drawn();
                }
            }
            _ => {}
        }
    }

    fn device_event(
        &mut self,
        _event_loop: &ActiveEventLoop,
        _id: winit::event::DeviceId,
        event: DeviceEvent,
    ) {
        if self.hud.captured
            && let DeviceEvent::MouseMotion { delta } = event
        {
            let speed = 0.002 * self.hud.settings.sensitivity;
            self.person_acts();
            self.look_at(
                self.yaw + delta.0 as f32 * speed,
                self.pitch - delta.1 as f32 * speed,
            );
        }
    }

    fn about_to_wait(&mut self, event_loop: &ActiveEventLoop) {
        #[cfg(target_arch = "wasm32")]
        if browser::failed() {
            self.capture(false);
            event_loop.exit();
            return;
        }
        #[cfg(not(target_arch = "wasm32"))]
        if self.outbound_error.is_some() || self.refusal.is_some() {
            event_loop.exit();
            return;
        }
        if let Some(window) = &self.window {
            window.request_redraw();
        }
    }
}

/// Checks the models of a plugin when a developer asks for that. Returns whether one did.
#[cfg(diagnostics)]
fn validate_models() -> bool {
    let args: Vec<_> = std::env::args().collect();
    if args.get(1).is_none_or(|arg| arg != "--validate-models") {
        return false;
    }
    match args
        .get(2)
        .ok_or("missing model file".to_string())
        .and_then(|path| rig::validate_file(path))
    {
        Ok([models, poses]) => {
            println!("validated {models} character models and {poses} poses");
        }
        Err(reason) => {
            eprintln!("model import failed: {reason}");
            std::process::exit(2);
        }
    }
    true
}

#[cfg(not(target_arch = "wasm32"))]
fn main() {
    #[cfg(diagnostics)]
    if validate_models() {
        return;
    }
    #[cfg(diagnostics)]
    let event_writer = events::start();
    #[cfg(diagnostics)]
    stacks::start();
    let event_loop = EventLoop::<UserEvent>::with_user_event()
        .build()
        .expect("event loop creation failed");
    let inbound = start_reader(event_loop.create_proxy());
    let mut game = Game::new();
    game.inbound = Some(inbound);
    let proxy = event_loop.create_proxy();
    let (outbound, _worker) = outbound::Outbound::start(io::stdout(), move |error| {
        let _ = proxy.send_event(UserEvent::Disconnected);
        eprintln!("engine connection write failed: {error}");
    });
    game.outbound = Some(outbound);
    game.load_settings();
    event_loop
        .run_app(&mut game)
        .expect("game event loop failed");
    #[cfg(diagnostics)]
    if let Some(writer) = event_writer {
        writer.finish();
    }
    if let Some(error) = game.outbound_error {
        eprintln!(
            "engine send queue failed ({error:?}); session ended, pending edits may be undelivered"
        );
    }
    if let Some(reason) = game.refusal {
        eprintln!("session ended: {reason}");
        std::process::exit(1);
    }
}

#[cfg(test)]
mod tests {
    #[cfg(windows)]
    #[test]
    fn executable_contains_the_application_icon() {
        use winit::platform::windows::IconExtWindows;

        super::Icon::from_resource(1, None).expect("Windows can load the embedded icon");
    }

    #[test]
    fn sixpeak_icon_preserves_the_sprite_and_transparent_padding() {
        use std::io::Cursor;

        let png = include_bytes!(concat!(env!("OUT_DIR"), "/wyram.png"));
        let sprite = ico::IconImage::read_png(Cursor::new(png)).unwrap();
        assert_eq!((sprite.width(), sprite.height()), (72, 48));
        assert_eq!(sprite.rgba_data()[3], 0);
        let mut expected = vec![0; 72 * 72 * 4];
        expected[12 * 72 * 4..60 * 72 * 4].copy_from_slice(sprite.rgba_data());
        assert_eq!(
            include_bytes!(concat!(env!("OUT_DIR"), "/wyram.rgba")).as_slice(),
            expected
        );

        let ico = include_bytes!(concat!(env!("OUT_DIR"), "/wyram.ico"));
        let icons = ico::IconDir::read(Cursor::new(ico)).unwrap();
        for size in [16, 32, 48, 72, 256] {
            let entry = icons.entries().iter().find(|e| e.width() == size).unwrap();
            let frame = entry.decode().unwrap();
            assert_eq!(frame.height(), size);
            let (pixels, remainder) = frame.rgba_data().as_chunks::<4>();
            assert!(remainder.is_empty());
            assert!(pixels.iter().any(|p| p[3] == 255));
            assert!(pixels.iter().all(|p| matches!(p[3], 0 | 255)));
            assert_eq!(pixels[0][3], 0);
            if size == 72 {
                assert_eq!(frame.rgba_data(), expected);
            }
        }
    }

    #[test]
    fn unload_batches_are_bounded_and_keep_legacy_support() {
        let packet = serde_json::json!({"type":"forget_chunks","keys":[[-1,-12,0],[0,19,0]]});
        assert!(super::decode_packet(&serde_json::to_vec(&packet).unwrap()).is_some());
        let oversized = serde_json::json!({"type":"forget_chunks","keys":vec![[0,0,0];17]});
        assert!(super::decode_packet(&serde_json::to_vec(&oversized).unwrap()).is_none());
        assert!(super::decode_packet(br#"{"type":"forget","key":[0,0,0]}"#).is_some());
    }

    #[test]
    fn inbound_bursts_leave_work_for_the_next_frame_in_wire_order() {
        let (sender, receiver) = std::sync::mpsc::channel();
        let mut game = super::Game::new();
        let count = 100;
        for x in 0..count {
            game.world
                .receive_packed([x, 0, 0], 0, vec![0; wyram_core::BYTE_COUNT]);
            sender
                .send(super::ReceivedPacket {
                    packet: super::ServerPacket::Forget { key: [x, 0, 0] },
                    #[cfg(diagnostics)]
                    decode_cpu_ms: 0.0,
                    #[cfg(diagnostics)]
                    wire_bytes: 0,
                    #[cfg(diagnostics)]
                    queued_at: std::time::Instant::now(),
                })
                .unwrap();
        }
        game.inbound = Some(receiver);
        game.receive_packets();
        let remaining = game.world.chunk_count();
        assert!(remaining > 0 && remaining < count as usize);
        assert!(game.world.mesh_job([0, 0, 0]).is_none());
        assert!(game.world.mesh_job([count - 1, 0, 0]).is_some());
        while game.world.chunk_count() > 0 {
            game.receive_packets();
        }
    }

    #[test]
    fn shapes_that_cannot_be_read_end_the_session_with_a_reason() {
        let hello = |connecting: serde_json::Value| {
            serde_json::json!({"type": "hello", "colors": {}, "descriptors": {},
                "noncolliding": [], "characters": [], "connecting": connecting})
        };
        let greeted = |connecting| {
            let (sender, receiver) = std::sync::mpsc::channel();
            let forget = super::ServerPacket::Forget { key: [0, 0, 0] };
            let packets = [serde_json::from_value(hello(connecting)).unwrap(), forget];
            for packet in packets {
                let packet = super::ReceivedPacket {
                    packet,
                    #[cfg(diagnostics)]
                    decode_cpu_ms: 0.0,
                    #[cfg(diagnostics)]
                    wire_bytes: 0,
                    #[cfg(diagnostics)]
                    queued_at: std::time::Instant::now(),
                };
                sender.send(packet).unwrap();
            }
            let mut game = super::Game::new();
            let air = vec![0; wyram_core::BYTE_COUNT];
            game.world.receive_packed([0, 0, 0], 0, air);
            game.inbound = Some(receiver);
            game.receive_packets();
            (game.refusal, game.world.chunk_count())
        };
        assert_eq!(greeted(serde_json::json!([[4, 3, [4]]])).0, None);
        let (refusal, chunks) = greeted(serde_json::json!([[4, 3, [4]], [4, 3, [4]]]));
        assert!(
            refusal
                .unwrap()
                .ends_with("cannot read: duplicate connecting block")
        );
        // Nothing that comes after it is used any more.
        assert_eq!(chunks, 1);
    }

    #[test]
    fn background_decode_preserves_json_packed_parity_and_skips_bad_entries() {
        use base64::Engine;
        let data = vec![7; wyram_core::BYTE_COUNT];
        let encoded = base64::engine::general_purpose::STANDARD.encode(&data);
        let json = serde_json::to_vec(&serde_json::json!({"type":"chunks", "chunks":[
            {"key":[-1,-12,0],"revision":9,"data":encoded},
            {"key":[0,19,0],"revision":2,"data":"invalid"}
        ]}))
        .unwrap();
        let Some(super::ServerPacket::PackedChunks { chunks }) = super::decode_packet(&json) else {
            panic!("JSON chunks lost");
        };
        assert_eq!(chunks.len(), 1);
        assert_eq!(chunks[0].key, [-1, -12, 0]);
        assert_eq!(chunks[0].revision, 9);
        assert_eq!(chunks[0].data, data);
        assert!(super::decode_packet(b"WYC2\0\x01").is_none());
    }

    #[test]
    fn decodes_chunk_batches_at_negative_and_high_world_layers() {
        let packet = serde_json::json!({"type":"chunks","chunks":[{"key":[-1,-12,0],"revision":0,"data":""},{"key":[0,19,0],"revision":2,"data":""}]});
        assert!(serde_json::from_value::<super::ServerPacket>(packet).is_ok());
    }
    use super::*;
    #[test]
    fn desktop_requests_its_view_before_enabling_tile_delivery() {
        let (outbound, worker) =
            outbound::Outbound::start(Vec::<u8>::new(), |_| panic!("write failed"));
        let mut game = Game::new();
        game.outbound = Some(outbound);
        game.start_desktop(Settings::default(), true);
        drop(game);
        let bytes = worker.join().unwrap().unwrap();
        let end = 4 + u32::from_be_bytes(bytes[..4].try_into().unwrap()) as usize;
        let view: serde_json::Value = serde_json::from_slice(&bytes[4..end]).unwrap();
        assert_eq!(
            view,
            serde_json::json!({"type":"view","near":11,"detail":22,"rings":3})
        );
        let capabilities: serde_json::Value = serde_json::from_slice(&bytes[end + 4..]).unwrap();
        assert_eq!(capabilities["distant_protocol"], 1);
    }

    #[test]
    fn changing_full_detail_sends_the_fitted_view_without_reloading() {
        for (wish, rings) in [(11, 5), (22, 4), (44, 3)] {
            let (outbound, worker) =
                outbound::Outbound::start(Vec::<u8>::new(), |_| panic!("write failed"));
            let mut game = Game::new();
            game.outbound = Some(outbound);
            game.hud.settings.detail = Some(wish);
            game.hud.settings.rings = 5;
            game.apply_settings();
            game.apply_settings();
            drop(game);
            let bytes = worker.join().unwrap().unwrap();
            let packet: serde_json::Value = serde_json::from_slice(&bytes[4..]).unwrap();
            assert_eq!(packet["type"], "view");
            assert_eq!(packet["near"], 11);
            assert_eq!(packet["rings"], rings);
            assert_eq!(
                packet.get("detail").and_then(|v| v.as_i64()),
                (wish > 11).then_some(i64::from(wish))
            );
        }
    }

    #[test]
    fn empty_hand_sends_the_look_at_the_click_before_an_input_tick() {
        let (outbound, worker) =
            outbound::Outbound::start(Vec::<u8>::new(), |_| panic!("write failed"));
        let mut game = Game::new();
        game.outbound = Some(outbound);
        game.hud.survival = true;
        game.yaw = 1.5;
        game.pitch = -0.25;
        game.edit(true);
        drop(game);
        let bytes = worker.join().unwrap().unwrap();
        let packet: serde_json::Value = serde_json::from_slice(&bytes[4..]).unwrap();
        assert_eq!(packet["type"], "use_hand");
        assert_eq!(packet["yaw"], 1.5);
        assert_eq!(packet["pitch"], -0.25);
    }

    #[test]
    fn releasing_input_sends_idle_intent_with_current_epoch() {
        let (outbound, worker) =
            outbound::Outbound::start(Vec::<u8>::new(), |_| panic!("write failed"));
        let mut game = Game::new();
        game.outbound = Some(outbound);
        game.pressed.insert(KeyCode::ControlLeft);
        game.pressed.insert(KeyCode::ShiftLeft);
        game.pressed.insert(KeyCode::KeyC);
        game.pressed.insert(KeyCode::KeyE);
        game.pressed.insert(KeyCode::KeyQ);
        game.release_input();
        game.update_input(false);
        assert!(game.pressed.is_empty());
        drop(game);
        let bytes = worker.join().unwrap().unwrap();
        let length = u32::from_be_bytes(bytes[..4].try_into().unwrap()) as usize;
        assert_eq!(bytes.len(), length + 4);
        let packet: serde_json::Value = serde_json::from_slice(&bytes[4..]).unwrap();
        assert_eq!(packet["type"], "input");
        assert_eq!(packet["running"], false);
        assert_eq!(packet["sneaking"], false);
        assert_eq!(packet["crawling"], false);
        assert_eq!(packet["rolling"], false);
        assert_eq!(packet["cancel_actions"], true);
        assert_eq!(packet["forward"], 0.0);
    }
    #[test]
    fn raw_keys_cannot_move_a_player_without_authoritative_state() {
        let mut game = Game::new();
        game.pressed.insert(KeyCode::KeyW);
        game.pressed.insert(KeyCode::ControlLeft);
        game.step();
        assert_eq!(game.position, Vec3::new(0.5, 73.0, 0.5));
    }
    #[test]
    fn tapping_forward_twice_runs_until_it_is_released() {
        let mut game = Game::new();
        game.hud.screen = Screen::Play;
        let running = |game: &mut Game| {
            game.update_input(true);
            game.last_intent.unwrap().running
        };
        let tap_twice = |game: &mut Game| {
            for _ in 0..2 {
                game.release_key(KeyCode::KeyW);
                game.press_key(KeyCode::KeyW, false);
            }
        };
        game.press_key(KeyCode::KeyW, false);
        assert!(!running(&mut game));
        // Held keys repeat, and that is no second tap.
        game.press_key(KeyCode::KeyW, true);
        assert!(!running(&mut game));
        tap_twice(&mut game);
        assert!(running(&mut game));
        // Shift slides out of the run and doesn't end it.
        game.press_key(KeyCode::ShiftLeft, false);
        assert!(running(&mut game));
        game.release_key(KeyCode::ShiftLeft);
        game.release_key(KeyCode::KeyW);
        assert!(!running(&mut game));
        // A menu or a lost focus ends the run, also when the key stays down.
        tap_twice(&mut game);
        game.release_input();
        game.press_key(KeyCode::KeyW, true);
        assert!(!running(&mut game));
        // Tapping along an edge while sneaking must not end in a run off it.
        game.release_input();
        game.press_key(KeyCode::ShiftLeft, false);
        tap_twice(&mut game);
        game.release_key(KeyCode::ShiftLeft);
        assert!(!running(&mut game));
    }
    #[cfg(diagnostics)]
    #[test]
    fn benchmark_turn_changes_only_the_heading() {
        let mut game = Game::new();
        game.apply_teleport(1096.5, 76.0, 1640.5, 0.0, -0.35);
        let packet = decode_packet(br#"{"type":"benchmark_yaw","yaw":1.5}"#).unwrap();
        game.apply_server_packet(packet);
        assert_eq!(game.yaw, 1.5);
        assert_eq!(game.pitch, -0.35);
        assert_eq!(game.position, Vec3::new(1096.5, 76.0, 1640.5));
    }

    #[test]
    fn teleport_resets_held_input_and_repositions_player() {
        let mut game = Game::new();
        game.pressed.insert(KeyCode::KeyW);
        game.apply_teleport(32.5, 90.0, -7.5, 1.0, -0.25);
        assert_eq!(game.position, Vec3::new(32.5, 90.0, -7.5));
        assert!(game.pressed.is_empty());
    }
    #[test]
    fn all_camera_modes_preserve_the_character_edit_ray_and_reach() {
        use base64::Engine;
        for place in [false, true] {
            let mut targets = Vec::new();
            for left in [false, true] {
                for mode in [
                    camera::Mode::First,
                    camera::Mode::Third,
                    camera::Mode::Front,
                ] {
                    let (outbound, worker) =
                        outbound::Outbound::start(Vec::<u8>::new(), |_| panic!("write failed"));
                    let mut game = Game::new();
                    game.outbound = Some(outbound);
                    game.camera.mode = mode;
                    game.hud.settings.left_handed = left;
                    game.hud.hotbar.slots[0] = Some(
                        hotbar::Item {
                            places: Some(1),
                            ..Default::default()
                        }
                        .into(),
                    );
                    game.position = Vec3::new(8.5, 3.5, 8.5);
                    game.pitch = 0.;
                    game.yaw = 0.;
                    let mut bytes = vec![0; wyram_core::BYTE_COUNT];
                    bytes[((3 * 16 + 4) * 16 + 8) * 2] = 1;
                    game.world.receive_chunk(
                        [0, 0, 0],
                        1,
                        &base64::engine::general_purpose::STANDARD.encode(bytes),
                    );
                    let original = game.position;
                    let direction = game.direction();
                    let _ = game.look(0.02);
                    assert_eq!(game.position, original);
                    assert_eq!(game.direction(), direction);
                    game.edit(place);
                    drop(game);
                    let data = worker.join().unwrap().unwrap();
                    let packet: serde_json::Value = serde_json::from_slice(&data[4..]).unwrap();
                    targets.push(packet);
                }
            }
            assert!(targets.iter().all(|target| target == &targets[0]));
            assert_eq!(targets[0]["z"], if place { 5 } else { 4 });
        }
    }
    #[test]
    fn camera_effects_change_the_view_but_never_the_aim_and_can_be_off() {
        let mut game = Game::new();
        for x in -1..2 {
            for z in -1..2 {
                let empty = vec![0; wyram_core::BYTE_COUNT];
                game.world.receive_packed([x, 0, z], 1, empty);
            }
        }
        let mut sequence = 0;
        let mut look = |game: &mut Game, velocity: [f32; 3], grounded: bool| {
            sequence += 1;
            let state = serde_json::json!({"id":"player","x":8.,"y":6.,"z":8.,
                "feet":[8.,4.875,8.],"velocity":velocity,"radius":0.375,"height":1.375,
                "eye_height":1.125,"yaw":0.,"pitch":0.,"sequence":sequence,"epoch":1,
                "unavailable":false,"grounded":grounded,"mode":"run"});
            game.accept_characters(vec![serde_json::from_value(state).unwrap()]);
            let (view, feel, _) = game.look(0.02);
            (view.position, view.direction, feel)
        };
        let target = Vec3::new(8., 6., 2.);
        for on in [true, false] {
            game.hud.settings.camera_effects = on;
            let mut moved = false;
            for frame in 0..60 {
                let velocity = if frame < 30 {
                    [0., -30., -20.]
                } else {
                    [0., 0., -20.]
                };
                let (eye, ahead, feel) = look(&mut game, velocity, frame >= 30);
                // Editing starts here, and the crosshair stays on what it hits.
                assert_eq!(game.position, Vec3::new(8., 6., 8.));
                assert!(game.direction().abs_diff_eq(Vec3::NEG_Z, 1e-6));
                assert!(ahead.dot((target - eye).normalize()) > 0.99999);
                moved |= eye != game.position && feel.field_of_view(70.) > 75.;
                assert!(on || (eye == game.position && feel == effects::Feel::default()));
            }
            assert_eq!(moved, on);
        }
    }
    #[test]
    fn counted_presses_survive_snapshots_until_the_teleport_epoch_changes() {
        let snapshot = |sequence, epoch| {
            serde_json::from_value(serde_json::json!({"id":"player","x":0.5,"y":1.62,"z":0.5,"feet":[0.5,0.0,0.5],"velocity":[0.0,0.0,0.0],"radius":0.28,"height":1.8,"eye_height":1.62,"yaw":0.0,"pitch":0.0,"sequence":sequence,"epoch":epoch,"unavailable":false})).unwrap()
        };
        let mut game = Game::new();
        game.press_key(KeyCode::Space, false);
        game.press_key(KeyCode::KeyV, false);
        game.press_key(KeyCode::KeyX, false);
        game.press_key(KeyCode::KeyQ, false);
        game.accept_characters(vec![snapshot(1, 0)]);
        let feet = game.replica.standing_in(game.position);
        assert_eq!(feet, Some([0, 0, 0]));
        let below = game.position - Vec3::new(1.0, 1.0, 0.0);
        assert_eq!(game.replica.standing_in(below), Some([-1, -1, 0]));
        let counted = |game: &mut Game| {
            let intent = game.sent();
            [
                "jump_request",
                "roll_request",
                "flight_request",
                "gadget_2_request",
            ]
            .map(|name| intent[name].as_u64().unwrap())
        };
        assert_eq!(counted(&mut game), [1, 1, 1, 1]);
        game.accept_characters(vec![snapshot(2, 0)]);
        assert_eq!(counted(&mut game), [1, 1, 1, 1]);
        game.accept_characters(vec![snapshot(1, 1)]);
        assert_eq!(counted(&mut game), [0, 0, 0, 0]);
        // Key repeat restores the hold, even though this epoch has seen no press.
        game.press_key(KeyCode::Space, true);
        assert_eq!(game.sent()["jump"], true);
        assert_eq!(counted(&mut game), [0, 0, 0, 0]);
        game.release_key(KeyCode::Space);
        game.press_key(KeyCode::Space, false);
        assert_eq!(counted(&mut game), [1, 0, 0, 0]);
    }
    #[test]
    fn a_hint_shows_where_a_hook_would_hold() {
        let mut game = Game::new();
        // Stone 3 at z = -20, and ice 4 that refuses hooks next to it.
        game.world.set_refusing_hooks(vec![4]);
        for x in -1..=0 {
            for z in -3..=0 {
                let blocks = (0..wyram_core::BLOCK_COUNT as i32).flat_map(|at| {
                    let wall = z * 16 + at / 16 % 16 == -21;
                    let block = if x < 0 { 4_u16 } else { 3 };
                    (if wall { block } else { 0 }).to_le_bytes()
                });
                game.world.receive_packed([x, 0, z], 1, blocks.collect());
            }
        }
        let ready =
            |range| serde_json::json!([{"kind":"rope","data":{"state":"ready","range":range}}]);
        let mut sequence = 0;
        let mut see = |game: &mut Game, mode, shown: serde_json::Value| {
            sequence += 1;
            let state = serde_json::json!({"id":"player","x":0.5,"y":1.62,"z":0.5,
                "feet":[0.5,0.0,0.5],"velocity":[0.0,0.0,0.0],"radius":0.28,"height":1.8,
                "eye_height":1.62,"yaw":0.0,"pitch":0.0,"sequence":sequence,"epoch":1,
                "unavailable":false,"shown":shown});
            game.accept_characters(vec![serde_json::from_value(state).unwrap()]);
            game.camera.mode = mode;
            game.look(0.02);
            game.hud.landing
        };
        use camera::Mode;
        let [x, y] = see(&mut game, Mode::First, ready(32.)).unwrap();
        assert!(x.abs() < 1e-4 && y.abs() < 1e-4, "{x} {y}");
        // Behind the shoulder it is not where the crosshair is.
        let [x, _] = see(&mut game, Mode::Third, ready(32.)).unwrap();
        assert!(x.abs() > 0.005 && x.abs() < 0.3, "{x}");
        // In front of the player, who looks at the camera, it is out of view.
        assert_eq!(see(&mut game, Mode::Front, ready(32.)), None);
        // Out of reach, and without the ability.
        assert_eq!(see(&mut game, Mode::First, ready(20.)), None);
        assert_eq!(see(&mut game, Mode::First, serde_json::json!([])), None);
        // While a hook is out it shows where the next one would hold.
        let out = |state, range| {
            serde_json::json!([{"kind":"rope","data":{"state":state,
                "hook":[0.5,1.62,-3.0],"way":[0,0,-1],"speed":60.0,"length":8.0,"range":range}}])
        };
        for state in ["flying", "attached"] {
            assert!(see(&mut game, Mode::First, out(state, 32.)).is_some());
            assert_eq!(see(&mut game, Mode::First, out(state, 20.)), None);
        }
        // On the ice.
        game.yaw = -0.2;
        assert_eq!(see(&mut game, Mode::First, ready(32.)), None);
        game.yaw = 0.2;
        assert!(see(&mut game, Mode::First, ready(32.)).is_some());
    }
    #[test]
    fn a_tap_between_two_packets_still_arrives() {
        for (code, name) in [
            (KeyCode::Space, "jump_request"),
            (KeyCode::KeyQ, "roll_request"),
            (KeyCode::KeyV, "flight_request"),
            (KeyCode::KeyX, "gadget_2_request"),
        ] {
            let mut game = Game::new();
            assert_eq!(game.sent()[name], 0);
            for taps in 1..=2 {
                game.press_key(code, false);
                game.release_key(code);
                let intent = game.sent();
                assert_eq!(intent[name], taps);
                assert_eq!(intent["gadget_2"], false);
                assert_eq!(intent["jump"], false);
                assert_eq!(intent["rolling"], false);
                assert_eq!(intent["cancel_actions"], false);
            }
            // Losing the focus keeps the count, or the next press would look like an old one.
            game.release_input();
            assert_eq!(game.sent()[name], 2);
        }
    }
    #[test]
    fn a_gadget_remembers_where_the_player_looked_at_the_press() {
        let mut game = Game::new();
        (game.yaw, game.pitch) = (0.5, -1.0);
        game.press_key(KeyCode::KeyX, false);
        game.release_key(KeyCode::KeyX);
        (game.yaw, game.pitch) = (0.25, 1.0);
        // Other keys and a held one change nothing about it, nor does another gadget.
        game.press_key(KeyCode::KeyV, false);
        game.press_key(KeyCode::KeyZ, false);
        for _ in 0..2 {
            let intent = game.sent();
            assert_eq!(
                [&intent["gadget_2_yaw"], &intent["gadget_2_pitch"]],
                [0.5, -1.0]
            );
            assert_eq!([&intent["yaw"], &intent["pitch"]], [0.25, 1.0]);
        }
        game.press_key(KeyCode::KeyX, false);
        assert_eq!(game.sent()["gadget_2_pitch"], 1.0);
    }
    #[test]
    fn a_held_key_counts_once_and_only_for_itself() {
        let mut game = Game::new();
        for repeated in [false, true, true] {
            game.press_key(KeyCode::Space, repeated);
            game.press_key(KeyCode::KeyV, repeated);
            game.press_key(KeyCode::KeyX, repeated);
            game.press_key(KeyCode::KeyQ, repeated);
        }
        // Some systems repeat a key without saying so.
        game.press_key(KeyCode::Space, false);
        let intent = game.sent();
        assert_eq!(intent["jump"], true);
        assert_eq!(intent["jump_request"], 1);
        assert_eq!(intent["flight_request"], 1);
        assert_eq!(intent["roll_request"], 1);
        assert_eq!(intent["gadget_2_request"], 1);
        assert_eq!(intent["gadget_2"], true);
        for _ in 0..3 {
            game.release_key(KeyCode::Space);
            game.press_key(KeyCode::Space, false);
        }
        let intent = game.sent();
        assert_eq!(intent["jump_request"], 4);
        assert_eq!(intent["flight_request"], 1);
        assert_eq!(intent["gadget_2_request"], 1);
    }
    #[test]
    fn f3_preserves_gameplay_intent_even_after_releasing_input() {
        let mut game = Game::new();
        game.press_key(KeyCode::KeyW, false);
        let moving = game.sent();
        game.press_key(KeyCode::F3, false);
        assert_eq!(game.sent(), moving);
        game.release_input();
        let cancelled = game.sent();
        assert_eq!(cancelled["cancel_actions"], true);
        for repeat in [false, true] {
            game.press_key(KeyCode::F3, repeat);
            assert_eq!(game.sent(), cancelled);
        }
    }

    #[test]
    fn keys_pressed_in_a_menu_are_not_counted() {
        let mut game = Game::new();
        game.press_key(KeyCode::Escape, false);
        game.press_key(KeyCode::KeyV, false);
        game.press_key(KeyCode::KeyX, false);
        game.press_key(KeyCode::Space, false);
        game.press_key(KeyCode::KeyQ, false);
        let intent = game.sent();
        assert_eq!(intent["roll_request"], 0);
        assert_eq!(intent["jump_request"], 0);
        assert_eq!(intent["flight_request"], 0);
        assert_eq!(intent["gadget_2_request"], 0);
    }
    impl Game {
        /// The intent of the next packet.
        fn sent(&mut self) -> serde_json::Value {
            self.update_input(false);
            serde_json::to_value(self.last_intent.unwrap()).unwrap()
        }
    }
}
