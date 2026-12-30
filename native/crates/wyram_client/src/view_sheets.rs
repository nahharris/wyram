//! Pictures of what a player sees at different speeds and after impacts, drawn as in the game but
//! without a window. All of them are taken from the same spot. See `docs/testing.md`.
use crate::effects::Feel;
use crate::hud::inventory::Layout;
use crate::replica::Snapshot;
use crate::world::Vertex;
use crate::{Game, Graphics, Target, camera, decode_packet, hud, overlay, pose_sheets};
use glam::Vec3;
use serde_json::{Value, json};

const SIZE: [usize; 2] = [960, 540];
/// Seconds between two snapshots, and so between two frames here.
const TICK: f32 = 0.02;
const GROUND: i32 = 8;

#[test]
#[ignore = "needs a graphics adapter and WYRAM_VIEW_OUTPUT"]
fn draw_the_shoulder_at_a_pillar() {
    let mut player = Player::new(|x, y, z| {
        if x == 0 && z == -1 {
            if y % 3 == 0 { WOOD } else { STONE }
        } else if y < 2 {
            GRASS
        } else {
            0
        }
    });
    player.game.camera.mode = camera::Mode::Third;
    player.game.hud.settings.camera_effects = false;
    let mut rows = vec![];
    for angle in [34_f32, 57., 69., 77.] {
        let pictures = [angle, -angle].map(|pitch| {
            let pitch = pitch.to_radians();
            player.look = [0., pitch];
            player.see(
                &json!({"pitch":pitch, "grounded":false, "mode":"swing",
                "pose":{"id":"wyram:swing","part":0.5,"elapsed":0.5},
                "shown":[{"kind":"rope","data":{"state":"attached","range":32.,
                  "hook":[0.5,16.,0.],"length":7.,"way":[0.,1.,0.]}}]}),
                0.6,
            );
            player.picture()
        });
        for row in 0..SIZE[1] {
            for picture in &pictures {
                rows.extend(&picture[row * SIZE[0]..][..SIZE[0]]);
            }
        }
    }
    save("pillar.png", [SIZE[0] * 2, SIZE[1] * 4], &rows);
}

#[test]
#[ignore = "needs a graphics adapter and WYRAM_VIEW_OUTPUT"]
fn draw_the_controls() {
    let mut player = Player::new(block);
    player.see(&json!({}), 0.2);
    player.game.hud.screen = hud::Screen::Controls;
    let (view, feel, (characters, seen)) = player.game.look(0.);
    let frame = overlay::Frame::picture(&mut player.game.hud, SIZE.map(|side| side as u32));
    save(
        "controls.png",
        SIZE,
        &player.draw(&view, &feel, &characters, seen, frame),
    );
}

/// `WYRAM_HELLO` is the first packet of a real session, for its items and tabs.
#[test]
#[ignore = "needs a graphics adapter, WYRAM_HELLO and WYRAM_VIEW_OUTPUT"]
fn draw_the_inventory() {
    let hello = std::fs::read(std::env::var("WYRAM_HELLO").unwrap()).unwrap();
    for (size, scale) in [([1280, 720], 2), ([480, 360], 1)] {
        let mut player = Player::at_size(size, block);
        player.see(&json!({}), 0.2);
        let mut told = Game::new();
        told.apply_server_packet(decode_packet(&hello).unwrap());
        let screen = egui::Rect::from_min_size(
            egui::Pos2::ZERO,
            egui::vec2(size[0] as f32, size[1] as f32) / scale as f32,
        );
        for (name, survival, tab, column) in [
            ("stone", false, 0, 3),
            ("plants", false, 4, 14),
            ("combat", false, 7, 5),
            ("search", false, 9, 11),
            ("survival", true, 0, 12),
        ] {
            let hud = &mut told.hud;
            let mut slots = vec![None; 39];
            for (i, number) in [0_u16, 20, 40, 95, 120, 200, 260].into_iter().enumerate() {
                slots[i] = Some((number, if number < 16 { 1 } else { 128 }));
                slots[9 + i * 2] = Some((number + 30, 7 + 13 * i as u16));
            }
            slots[36] = Some((13, 1));
            hud.set_slots(&slots);
            hud.survival = survival;
            hud.screen = hud::Screen::Inventory;
            hud.picker.open = tab;
            let layout = Layout::new(screen, (!survival).then_some(hud.picker.tabs.len()));
            let panel = if survival { layout.pack } else { layout.picker };
            let mut events = vec![];
            if name == "search" {
                events.push(egui::Event::Text("oak".into()));
            }
            events.push(egui::Event::PointerMoved(
                Layout::cell(panel, column).center(),
            ));
            let (view, feel, (characters, seen)) = player.game.look(0.);
            let frame =
                overlay::Frame::with_events(&mut told.hud, size.map(|side| side as u32), events);
            save(
                &format!("inventory-{name}-{}.png", size[0]),
                size,
                &player.draw(&view, &feel, &characters, seen, frame),
            );
        }
    }
}

#[test]
#[ignore = "needs a graphics adapter and WYRAM_VIEW_OUTPUT"]
fn draw_the_main_hand() {
    let mut player = Player::new(block);
    equip_grass(&mut player);
    for (camera, mode) in [
        ("first", camera::Mode::First),
        ("third", camera::Mode::Third),
        ("front", camera::Mode::Front),
    ] {
        player.game.camera.mode = mode;
        for (hand, left, slot) in [("right", false, 0), ("left", true, 0), ("empty", true, 8)] {
            player.game.hud.settings.left_handed = left;
            player.game.hud.hotbar.select(slot);
            player.see(&json!({}), 0.6);
            player.game.hud.press(winit::keyboard::KeyCode::F1);
            save(
                &format!("hidden-{camera}-{hand}.png"),
                SIZE,
                &player.picture(),
            );
            player.game.hud.press(winit::keyboard::KeyCode::F1);
            save(
                &format!("hand-{camera}-{hand}.png"),
                SIZE,
                &player.picture(),
            );
        }
    }
}

/// The bar of the gadgets beside each weapon in either hand, and in the inventory. Takes the models from
/// `WYRAM_POSE_MODELS`.
#[test]
#[ignore = "needs a graphics adapter, WYRAM_POSE_MODELS and WYRAM_VIEW_OUTPUT"]
fn draw_the_gadgets() {
    let path = std::env::var("WYRAM_POSE_MODELS").expect("set WYRAM_POSE_MODELS");
    let catalog: Value = serde_json::from_str(&std::fs::read_to_string(path).unwrap()).unwrap();
    let weapons = catalog["weapons"].as_array().unwrap().clone();
    for size in [[480, 360], SIZE] {
        let mut player = Player::build(catalog.clone(), block, size);
        let mut worn = player.game.hud.items.iter().map(|entry| entry.item);
        let first = worn.find(|item| item.worn == Some(0)).unwrap();
        player.game.hud.gadgets.slots[0] = Some(first.into());
        for (hand, left) in [("right", false), ("left", true)] {
            player.game.hud.settings.left_handed = left;
            for weapon in &weapons {
                let id = weapon["id"].as_str().unwrap();
                player.see(&json!({"weapon":id}), 0.6);
                let name = id.split(':').next_back().unwrap();
                save(
                    &format!("gadgets-{name}-{hand}-{}.png", size[0]),
                    size,
                    &player.picture(),
                );
            }
        }
        let (view, feel, (characters, seen)) = player.game.look(0.);
        player.game.hud.screen = hud::Screen::Inventory;
        let frame = overlay::Frame::picture(&mut player.game.hud, size.map(|side| side as u32));
        save(
            &format!("gadgets-inventory-{}.png", size[0]),
            size,
            &player.draw(&view, &feel, &characters, seen, frame),
        );
    }
}

/// Far from the center of the world, places are rounded to more than a pixel of what is held. The
/// block in the hand and an arm that strikes have to look the same there: whole, and lit evenly.
#[test]
#[ignore = "needs a graphics adapter"]
fn the_main_hand_looks_the_same_far_from_the_center_of_the_world() {
    let punch = json!({"pose":{"id":"wyram:punch_left","part":0.5,"elapsed":0.15}});
    for (name, state) in [("held", json!({})), ("strike", punch)] {
        let places = [[8., 14., 8.], [-930., 14., 3010.], [-9_930., 14., 30_010.]];
        let [center, away @ ..] = places.map(|place: [f32; 3]| {
            // How a strike began still shows, so everyone begins anew.
            let mut player = Player::new(|_, _, _| 0);
            equip_grass(&mut player);
            player.game.camera.mode = camera::Mode::First;
            player.game.hud.hotbar.select(0);
            // Only loaded chunks can be aimed at. Nobody draws these.
            let near = place.map(|v| (v as i32).div_euclid(16));
            for at in 0..7 * 7 * 2 {
                let key = [near[0] - 3 + at % 7, at / 49, near[2] - 3 + at / 7 % 7];
                let empty = vec![0; wyram_core::BLOCK_COUNT * 2];
                player.game.world.receive_packed(key, 1, empty);
            }
            player.see(&state, 0.6);
            // A pose goes on for 0.04 seconds after the last snapshot.
            std::thread::sleep(std::time::Duration::from_millis(50));
            // Some steps, because the rounding differs from place to place.
            [0., 1., 2., 3., 4., 5., 6., 7.].map(|step| {
                player.game.position = Vec3::from_array(place) + step * 0.0371;
                player.picture()
            })
        });
        if std::env::var("WYRAM_VIEW_OUTPUT").is_ok() {
            for (at, pictures) in [&center, &away[0], &away[1]].iter().enumerate() {
                save(&format!("{name}-{at}.png"), SIZE, &pictures[0]);
            }
        }
        // Clouds pass over the sky, which is blue.
        let solid = |c: &[u8; 3]| c[2] < c[1].max(c[0]);
        let hand = center[0].iter().filter(|c| solid(c)).count();
        assert!(hand > 20_000, "{name}: only {hand} pixels of the hand");
        for pictures in &away {
            for (picture, center) in pictures.iter().zip(&center) {
                let odd = picture.iter().zip(center).filter(|(there, here)| {
                    solid(here) && (0..3).any(|i| there[i].abs_diff(here[i]) > 12)
                });
                let odd = odd.count();
                assert!(odd < 40, "{name}: {odd} pixels differ");
            }
        }
    }
}

fn equip_grass(player: &mut Player) {
    // First drawings of ForestLoamGrass in plugins/wyram/lib/blocks/woodland_grass.ex.
    let pixels = |rows: [&str; 8]| {
        let bytes = rows.concat().into_bytes();
        std::array::from_fn(|i| match bytes[i] {
            b'A' => [98, 130, 57],
            b'B' => [108, 139, 61],
            b'C' => [85, 118, 55],
            b'D' => [121, 150, 67],
            b'E' => [72, 95, 47],
            b'd' => [67, 47, 38],
            b'e' => [53, 39, 34],
            b'l' => [79, 56, 42],
            b'm' => [92, 68, 48],
            _ => panic!("unknown forest loam pixel"),
        })
    };
    let top = pixels([
        "ABBAACAA", "ABDAACCB", "AABBAAAB", "CAAABBAA", "BAACABBD", "BCCAAAAB", "AAABBACA",
        "BAABDABA",
    ]);
    let side = pixels([
        "BDABBADB", "ABCABACB", "CAmCBlAC", "EedElmCl", "llllddll", "mlldllle", "llelllml",
        "dlllmlld",
    ]);
    let bottom = pixels([
        "lldllmll", "dlllldel", "llmlllld", "ledllmll", "llllddll", "mlldllle", "llelllml",
        "dlllmlld",
    ]);
    player.game.characters.pieces.insert(
        GRASS,
        crate::paint::Piece::new([top, side, bottom], 1., false),
    );
    player.game.hud.set_items(vec![hud::Entry {
        item: crate::hotbar::Item {
            places: Some(GRASS),
            ..Default::default()
        },
        name: "wyram:forest_loam_grass".into(),
        limit: 128,
        icon: crate::icon::Icon::enlarged(&top),
    }]);
    player.game.hud.set_slots(&[Some((0, 1))]);
}

#[test]
#[ignore = "needs a graphics adapter and WYRAM_VIEW_OUTPUT"]
fn draw_survival_warnings() {
    use crate::settings::Visibility::Dynamic;
    for (size, scale) in [([480, 360], 1), ([960, 720], 2), (SIZE, 1)] {
        let mut player = Player::at_size(size, block);
        equip_grass(&mut player);
        let hud = &mut player.game.hud;
        hud.settings.hud_scale = scale;
        hud.settings.health = Dynamic;
        hud.settings.thirst = Dynamic;
        hud.settings.hunger = Dynamic;
        hud.settings.breath = Dynamic;
        sample_navigation(hud);
        for (name, mode, left) in [
            ("first", camera::Mode::First, false),
            ("third", camera::Mode::Third, true),
        ] {
            player.game.camera.mode = mode;
            player.game.hud.settings.left_handed = left;
            player.see(
                &json!({"play_mode":"survival","health":0.65,"thirst":0.45,
                "hunger":0.30,"breath":0.20}),
                0.6,
            );
            save(
                &format!("warning-{name}-{}x{}.png", size[0], size[1]),
                size,
                &player.picture(),
            );
        }
    }
}

const GRASS: u16 = 1;
const DIRT: u16 = 2;
const STONE: u16 = 3;
const WOOD: u16 = 4;
const LEAVES: u16 = 5;
const WATER: u16 = 6;

/// The renderer of the game, on the same graphics card but without a window.
pub fn graphics(size: [usize; 2]) -> Graphics {
    graphics_with(size, wgpu::Features::empty()).unwrap()
}

/// None if the card lacks some features. With any of them, the work of each frame is noted.
pub fn graphics_with(size: [usize; 2], features: wgpu::Features) -> Option<Graphics> {
    let instance = wgpu::Instance::default();
    let adapter = pollster::block_on(instance.request_adapter(&wgpu::RequestAdapterOptions {
        power_preference: wgpu::PowerPreference::HighPerformance,
        ..Default::default()
    }))
    .unwrap();
    if !adapter.features().contains(features) {
        return None;
    }
    let device = wgpu::DeviceDescriptor {
        required_features: features,
        required_limits: wgpu::Limits {
            // Every drawing on a block is a layer.
            max_texture_array_layers: adapter.limits().max_texture_array_layers,
            ..Default::default()
        },
        ..Default::default()
    };
    let gpu = pollster::block_on(adapter.request_device(&device)).unwrap();
    #[cfg(diagnostics)]
    let gpu = crate::gpu::watch(gpu, !features.is_empty());
    let [width, height] = size.map(|side| side as u32);
    let config = wgpu::SurfaceConfiguration {
        usage: wgpu::TextureUsages::RENDER_ATTACHMENT,
        format: wgpu::TextureFormat::Rgba8UnormSrgb,
        color_space: Default::default(),
        width,
        height,
        present_mode: wgpu::PresentMode::Fifo,
        desired_maximum_frame_latency: 2,
        alpha_mode: wgpu::CompositeAlphaMode::Auto,
        view_formats: vec![],
    };
    let picture = gpu.0.create_texture(&wgpu::TextureDescriptor {
        label: None,
        size: wgpu::Extent3d {
            width,
            height,
            depth_or_array_layers: 1,
        },
        mip_level_count: 1,
        sample_count: 1,
        dimension: wgpu::TextureDimension::D2,
        format: config.format,
        usage: wgpu::TextureUsages::RENDER_ATTACHMENT | wgpu::TextureUsages::COPY_SRC,
        view_formats: &[],
    });
    Some(Graphics::build(Target::Picture(picture), gpu, config, vec![]).unwrap())
}

fn luck(x: i32, z: i32) -> u32 {
    let mixed = (x as u32).wrapping_mul(0x9e37_79b1) ^ (z as u32).wrapping_mul(0x85eb_ca6b);
    (mixed ^ mixed >> 15).wrapping_mul(0x2c1b_3c6d) >> 16
}
/// A path of dirt through a wood with some stones, which shows how fast the ground passes.
fn block(x: i32, y: i32, z: i32) -> u16 {
    let rise = |x: i32, z: i32| ((x.abs() - 6).max(0) / 5).min(5) + (z.div_euclid(16) & 1);
    let ground = |x: i32, z: i32| GROUND + if x.abs() < 7 { 0 } else { rise(x, z) };
    let top = ground(x, z);
    if y < top {
        return match () {
            () if y < top - 3 => STONE,
            () if x.abs() < 2 && !luck(x, z).is_multiple_of(5) => DIRT,
            () if luck(x, z).is_multiple_of(23) => STONE,
            () if y == top - 1 => GRASS,
            () => DIRT,
        };
    }
    for tx in x - 2..=x + 2 {
        for tz in z - 2..=z + 2 {
            if tx.abs() < 4 || !luck(tx, tz).is_multiple_of(41) {
                continue;
            }
            let up = y - ground(tx, tz);
            let wide = (tx - x).abs().max((tz - z).abs());
            if wide == 0 && up < 5 {
                return WOOD;
            }
            if (4..7).contains(&up) && wide < 7 - up.max(4) {
                return LEAVES;
            }
        }
    }
    0
}

/// The same place in front of a cliff with an overhang.
fn cliff(x: i32, y: i32, z: i32) -> u16 {
    let wall = (-24..-18).contains(&z) && y < 26;
    let roof = (-24..-12).contains(&z) && (22..26).contains(&y);
    if x.abs() < 12 && (wall || roof) {
        return if luck(x + y * 31, z).is_multiple_of(9) {
            DIRT
        } else {
            STONE
        };
    }
    block(x, y, z)
}

struct Player {
    game: Game,
    size: [usize; 2],
    sequence: u64,
    /// Where the player looks.
    look: [f32; 2],
}
impl Player {
    fn new(block: fn(i32, i32, i32) -> u16) -> Self {
        Self::at_size(SIZE, block)
    }
    fn at_size(size: [usize; 2], block: fn(i32, i32, i32) -> u16) -> Self {
        let models = include_str!("fixtures/dwarves.json");
        Self::build(serde_json::from_str(models).unwrap(), block, size)
    }
    /// In a world of these blocks, with these models and poses.
    fn inside(catalog: Value, block: impl Fn(i32, i32, i32) -> u16) -> Self {
        Self::build(catalog, block, SIZE)
    }
    fn build(catalog: Value, block: impl Fn(i32, i32, i32) -> u16, size: [usize; 2]) -> Self {
        let mut game = Game::new();
        game.graphics = Some(graphics(size));
        let water = json!({"opacity":180,"emissive":false,"height":1.,"liquid":WATER});
        let named = |list: &str, trait_name: &str| -> Vec<Value> {
            let all = catalog.get(list).and_then(Value::as_array);
            let all = all.into_iter().flatten().enumerate();
            all.map(|(number, one)| json!({"id":one["id"],trait_name:number}))
                .collect()
        };
        let items = [named("weapons", "strikes"), named("gadgets", "worn")].concat();
        let hello = json!({"type":"hello","descriptors":{"6":water},"noncolliding":[WATER],
            "items":items,"colors":{"1":[96,140,62],"2":[122,88,60],"3":[122,122,120],
            "4":[92,66,42],"5":[58,104,48],"6":[30,112,152]},
            "models":catalog["models"],"poses":catalog["poses"],"characters":[],
            "weapons":catalog.get("weapons").cloned().unwrap_or(json!([])),
            "gadgets":catalog.get("gadgets").cloned().unwrap_or(json!([])),
            "projectiles":catalog.get("projectiles").cloned().unwrap_or(json!([]))});
        game.apply_server_packet(decode_packet(&serde_json::to_vec(&hello).unwrap()).unwrap());
        for x in -4..4 {
            for y in 0..2 {
                for z in -7..2 {
                    let blocks = (0..wyram_core::BLOCK_COUNT as i32).flat_map(|at| {
                        let [dx, dy, dz] = [at % 16, at / 256, at / 16 % 16];
                        block(x * 16 + dx, y * 16 + dy, z * 16 + dz).to_le_bytes()
                    });
                    game.world.receive_packed([x, y, z], 1, blocks.collect());
                }
            }
        }
        for x in -4..4 {
            for y in 0..2 {
                for z in -7..2 {
                    let job = game.world.mesh_job([x, y, z]).unwrap();
                    let graphics = game.graphics.as_mut().unwrap();
                    graphics.replace_mesh([x, y, z], &job.build(), job.passages());
                }
            }
        }
        Self {
            game,
            size,
            sequence: 0,
            look: [0., -0.08],
        }
    }
    /// Lets the player see this for some seconds.
    fn see(&mut self, changes: &Value, seconds: f32) {
        for _ in 0..(seconds / TICK).round() as usize {
            self.sequence += 1;
            let feet = [0.5, GROUND as f32, 0.5];
            let mut state = json!({"id":"player","model":"wyram:player",
                "x":feet[0],"y":feet[1] + 1.125,"z":feet[2],"feet":feet,"velocity":[0.,0.,0.],
                "radius":0.375,"height":1.375,"standing_height":1.375,"eye_height":1.125,"yaw":0.,
                "pitch":0.,"epoch":1,"sequence":self.sequence,"unavailable":false,"grounded":true,
                "mode":"run","posture":"stand"});
            for (key, value) in changes.as_object().unwrap() {
                state[key] = value.clone();
            }
            self.game
                .accept_characters(vec![serde_json::from_value(state).unwrap()]);
            self.game.position = Vec3::new(feet[0], feet[1] + 1.125, feet[2]);
            // The first snapshot turns the view.
            [self.game.yaw, self.game.pitch] = self.look;
            self.game.look(TICK);
        }
    }
    /// Lets the player see what the engine reported.
    fn follow(&mut self, state: &Value) {
        let state: Snapshot = serde_json::from_value(state.clone()).unwrap();
        self.game.position = Vec3::from_array(state.feet) + Vec3::Y * state.eye_height;
        (self.game.yaw, self.game.pitch) = (state.yaw, state.pitch);
        self.game.accept_characters(vec![state]);
        self.game.look(TICK);
    }
    fn picture(&mut self) -> Vec<[u8; 3]> {
        let (view, feel, (characters, seen)) = self.game.look(0.);
        self.game.hud.screen = hud::Screen::Play;
        self.game.hud.captured = true;
        self.game.hud.crosshair = self.game.camera.mode != camera::Mode::Front;
        let interface =
            overlay::Frame::picture(&mut self.game.hud, self.size.map(|side| side as u32));
        self.draw(&view, &feel, &characters, seen, interface)
    }
    fn draw(
        &mut self,
        view: &camera::View,
        feel: &Feel,
        characters: &[Vertex],
        seen: usize,
        interface: overlay::Frame,
    ) -> Vec<[u8; 3]> {
        let mood = self.game.sky.mood(view.position.y);
        let fov = self.game.hud.settings.field_of_view;
        let graphics = self.game.graphics.as_mut().unwrap();
        graphics.render(
            (view, fov),
            feel,
            mood,
            (characters, seen, self.game.characters.foreground.clone()),
            interface,
            |place| self.game.world.hides(place),
        );
        read(graphics)
    }
}

/// The picture that the last frame drew.
pub fn read(graphics: &Graphics) -> Vec<[u8; 3]> {
    let Target::Picture(picture) = &graphics.target else {
        unreachable!()
    };
    let size = picture.size();
    let [width, height] = [size.width, size.height].map(|side| side as usize);
    let row = (width * 4).next_multiple_of(256);
    let buffer = graphics.device.create_buffer(&wgpu::BufferDescriptor {
        label: None,
        size: (row * height) as u64,
        usage: wgpu::BufferUsages::COPY_DST | wgpu::BufferUsages::MAP_READ,
        mapped_at_creation: false,
    });
    let mut encoder = graphics.device.create_command_encoder(&Default::default());
    encoder.copy_texture_to_buffer(
        picture.as_image_copy(),
        wgpu::TexelCopyBufferInfo {
            buffer: &buffer,
            layout: wgpu::TexelCopyBufferLayout {
                offset: 0,
                bytes_per_row: Some(row as u32),
                rows_per_image: None,
            },
        },
        picture.size(),
    );
    graphics.queue.submit([encoder.finish()]);
    buffer.slice(..).map_async(wgpu::MapMode::Read, |_| {});
    let device = &graphics.device;
    device.poll(wgpu::PollType::wait_indefinitely()).unwrap();
    let bytes = buffer.slice(..).get_mapped_range().unwrap();
    let rows = bytes.chunks(row).map(|row| &row[..width * 4]);
    rows.flat_map(|row| row.chunks(4).map(|c| [c[0], c[1], c[2]]))
        .collect()
}

fn save(name: &str, size: [usize; 2], pixels: &[[u8; 3]]) {
    let folder = std::env::var("WYRAM_VIEW_OUTPUT").expect("set WYRAM_VIEW_OUTPUT");
    let folder = std::path::PathBuf::from(folder);
    std::fs::create_dir_all(&folder).unwrap();
    std::fs::write(folder.join(name), pose_sheets::png(size, pixels)).unwrap();
}

/// Draws into the folder `WYRAM_VIEW_OUTPUT`: one picture for each speed and view, and a sheet of
/// all of them with first person on the left.
#[test]
#[ignore = "draws pictures for people to look at"]
fn draw_the_view_at_every_speed() {
    let mut player = Player::new(block);
    let mut rows = Vec::new();
    for speed in [0, 5, 10, 15, 25] {
        let mode = ["idle", "walk", "run"][usize::from(speed > 0) + usize::from(speed > 5)];
        let state = json!({"velocity":[0., 0., -speed], "mode":mode});
        let views = [
            ("first", camera::Mode::First),
            ("third", camera::Mode::Third),
        ];
        let pictures = views.map(|(name, mode)| {
            player.game.camera.mode = mode;
            player.see(&state, 2.);
            let picture = player.picture();
            save(&format!("speed-{speed:02}-{name}.png"), SIZE, &picture);
            picture
        });
        for row in 0..SIZE[1] {
            for picture in &pictures {
                rows.extend(&picture[row * SIZE[0]..][..SIZE[0]]);
            }
        }
    }
    save("speeds.png", [SIZE[0] * 2, SIZE[1] * 5], &rows);

    player.game.camera.mode = camera::Mode::First;
    for (name, impact) in [("jump", 10.7), ("heavy", 20.8), ("hardest", 40.)] {
        player.see(&json!({"velocity":[0., 0., 0.]}), 1.);
        let falling = json!({"velocity":[0., -impact, 0.],"grounded":false});
        player.see(&falling, TICK);
        player.see(&json!({"velocity":[0., 0., 0.]}), 0.08);
        save(&format!("landing-{name}.png"), SIZE, &player.picture());
    }
}

/// Draws the moves in water and on a rope of `scripts/export-moves.exs` into the folder
/// `WYRAM_VIEW_OUTPUT`: several moments of each in one picture, cut open at the side, and what the player
/// sees meanwhile.
#[test]
#[ignore = "draws pictures for people to look at"]
fn draw_the_moves_in_water_and_on_a_rope() {
    let read = |name: &str| {
        let path = std::env::var(name).unwrap_or_else(|_| panic!("set {name}"));
        std::fs::read_to_string(path).unwrap()
    };
    let folder = std::env::var("WYRAM_VIEW_OUTPUT").expect("set WYRAM_VIEW_OUTPUT");
    let folder = std::path::PathBuf::from(folder);
    std::fs::create_dir_all(&folder).unwrap();
    let catalog: Value = serde_json::from_str(&read("WYRAM_POSE_MODELS")).unwrap();
    let moves: Vec<pose_sheets::Move> = serde_json::from_str(&read("WYRAM_POSE_MOVES")).unwrap();
    // The world of the client begins above the bottom of these pools.
    const UP: f32 = 16.;
    let drawn = |shown: &&pose_sheets::Move| {
        shown.water.is_some()
            || ["swing", "reel"]
                .iter()
                .any(|name| shown.name.starts_with(name))
    };
    for shown in moves.iter().filter(drawn) {
        let within = |[low, high]: &[[f32; 3]; 2], at: [i32; 3]| {
            (0..3).all(|i| at[i] as f32 >= low[i] && (at[i] as f32) < high[i])
        };
        let block = |x: i32, y: i32, z: i32| {
            let at = [x, y - UP as i32, z];
            // Nothing stands between the camera and the character.
            if x > 1 {
                0
            } else if shown.boxes.iter().any(|solid| within(solid, at)) {
                [STONE, WOOD][(at[1].rem_euclid(2)) as usize]
            } else if shown.water.as_ref().is_some_and(|water| within(water, at)) {
                WATER
            } else if shown.water.is_none() && y < 2 {
                // Ground far below a swing shows how the view leans.
                block(x, GROUND - 1, z)
            } else {
                0
            }
        };
        let mut player = Player::inside(catalog.clone(), block);
        let mut eyes = Vec::new();
        let mut moments = Vec::new();
        let last = shown.snapshots.len() - 1;
        let mut before = Vec3::MAX;
        let (mut low, mut high) = (Vec3::MAX, Vec3::MIN);
        for (at, state) in shown.snapshots.iter().enumerate() {
            let mut state = state.clone();
            state["y"] = json!(state["y"].as_f64().unwrap() as f32 + UP);
            state["feet"][1] = json!(state["feet"][1].as_f64().unwrap() as f32 + UP);
            for shown in state["shown"].as_array_mut().into_iter().flatten() {
                if let Some(hook) = shown["data"].get_mut("hook") {
                    hook[1] = json!(hook[1].as_f64().unwrap() as f32 + UP);
                }
            }
            player.follow(&state);
            let feet = player.game.position;
            (low, high) = (low.min(feet), high.max(feet));
            // They hardly cover each other this far apart.
            if feet.distance(before) > 1.3 || at == last {
                before = feet;
                player.game.camera.mode = camera::Mode::Third;
                let (_, _, (characters, _)) = player.game.look(0.);
                moments.extend(characters);
            }
            if at % (last / 5).max(1) == 0 && eyes.len() < 6 {
                player.game.camera.mode = camera::Mode::First;
                eyes.push(player.picture());
            }
        }
        let middle = (low + high) * 0.5;
        let away = (high - low).length() * 0.62 + 2.6;
        let view = camera::View {
            position: middle + Vec3::new(away, away * 0.12, 0.),
            direction: Vec3::new(-1., -0.12, 0.).normalize(),
            show_player: true,
        };
        let seen = moments.len();
        let interface = overlay::Frame::default();
        let picture = player.draw(&view, &Feel::default(), &moments, seen, interface);
        let save = |name: String, size, pixels: &[[u8; 3]]| {
            std::fs::write(folder.join(name), pose_sheets::png(size, pixels)).unwrap();
        };
        save(format!("{}.png", shown.name), SIZE, &picture);
        // Two rows of three.
        let mut sheet = Vec::new();
        for row in eyes.chunks(3) {
            for line in 0..SIZE[1] {
                for picture in row {
                    sheet.extend(&picture[line * SIZE[0]..][..SIZE[0]]);
                }
            }
        }
        save(
            format!("{}-eyes.png", shown.name),
            [SIZE[0] * 3, SIZE[1] * 2],
            &sheet,
        );
    }
}

/// Draws the moves with a weapon of `scripts/export-moves.exs` into the folder `WYRAM_VIEW_OUTPUT`: eight
/// moments of each from left to right, as the player sees them and from behind.
#[test]
#[ignore = "draws pictures for people to look at"]
fn draw_the_moves_with_a_weapon() {
    let read = |name: &str| -> Value {
        let path = std::env::var(name).unwrap_or_else(|_| panic!("set {name}"));
        serde_json::from_str(&std::fs::read_to_string(path).unwrap()).unwrap()
    };
    let catalog = read("WYRAM_POSE_MODELS");
    const SMALL: [usize; 2] = [480, 270];
    for shown in read("WYRAM_POSE_MOVES").as_array().unwrap() {
        let mut snapshots = shown["snapshots"].as_array().unwrap().clone();
        if snapshots[0]["weapon"].is_null() {
            continue;
        }
        for state in &mut snapshots {
            state["feet"][1] = json!(state["feet"][1].as_f64().unwrap() + f64::from(GROUND));
            state["y"] = json!(state["y"].as_f64().unwrap() + f64::from(GROUND));
        }
        let mut frames = Vec::new();
        for mode in [camera::Mode::First, camera::Mode::Third] {
            let mut player = Player::build(catalog.clone(), block, SMALL);
            player.game.camera.mode = mode;
            for _ in 0..40 {
                player.follow(&snapshots[0]);
            }
            let last = snapshots.len() - 1;
            let mut seen = Vec::new();
            for (at, state) in snapshots.iter().enumerate() {
                player.follow(state);
                if at >= seen.len() * last / 7 {
                    seen.push(player.picture());
                }
            }
            frames.push(seen);
        }
        let mut pixels = Vec::new();
        for seen in frames.iter().flat_map(|seen| seen.chunks(4)) {
            for row in 0..SMALL[1] {
                for picture in seen {
                    pixels.extend(&picture[row * SMALL[0]..][..SMALL[0]]);
                }
            }
        }
        let name = shown["name"].as_str().unwrap();
        let size = [SMALL[0] * 4, SMALL[1] * 4];
        save(&format!("move-{name}.png"), size, &pixels);
    }
}

/// Films the moves with a weapon of `scripts/export-moves.exs` into the folder `WYRAM_VIEW_OUTPUT`, as raw
/// RGB pictures of 480 by 540, one for each step of the game: from the side above, through the eyes below.
/// Whoever is struck stands ahead and moves back from the player. Nobody hangs beside a rope. A shot goes at
/// somebody further away, whom the engine has moved, and the picture shows both.
#[test]
#[ignore = "films for people to look at"]
fn film_the_moves_with_a_weapon() {
    const SMALL: [usize; 2] = [480, 270];
    const UP: i32 = 16;
    let read = |name: &str| -> Value {
        let path = std::env::var(name).unwrap_or_else(|_| panic!("set {name}"));
        serde_json::from_str(&std::fs::read_to_string(path).unwrap()).unwrap()
    };
    let catalog = read("WYRAM_POSE_MODELS");
    for shown in read("WYRAM_POSE_MOVES").as_array().unwrap() {
        let mut steps = shown["snapshots"].as_array().unwrap().clone();
        // Somebody else can have the weapon.
        let alone = shown["target"].as_array().is_none_or(Vec::is_empty);
        let bare = shown["name"].as_str().unwrap().starts_with("hands");
        if steps[0]["weapon"].is_null() && alone && !bare {
            continue;
        }
        let boxes: Vec<[[f32; 3]; 2]> = serde_json::from_value(shown["boxes"].clone()).unwrap();
        let roped = boxes.iter().all(|[low, _]| low[1] > 0.);
        let block = |x: i32, y: i32, z: i32| {
            let at = Vec3::new(x as f32, (y - UP) as f32, z as f32);
            let within = |[low, high]: &[[f32; 3]; 2]| {
                at.cmpge(Vec3::from_array(*low)).all() && at.cmplt(Vec3::from_array(*high)).all()
            };
            if roped && boxes.iter().any(within) {
                WOOD
            } else if y < if roped { 2 } else { UP } {
                1 + u16::from((x + z) % 2 == 0)
            } else {
                0
            }
        };
        let raise = |value: &mut Value| *value = json!(value.as_f64().unwrap() + f64::from(UP));
        let mut hit = shown["target"].as_array().cloned().unwrap_or_default();
        let shot = shown["name"].as_str().unwrap();
        let shot = ["throw", "shot", "archer"]
            .iter()
            .any(|word| shot.contains(word));
        let mut entities = shown["entities"].as_array().cloned().unwrap_or_default();
        for entity in entities
            .iter_mut()
            .flat_map(|all| all.as_array_mut().unwrap())
        {
            if entity["state"] != "in_creature" {
                raise(&mut entity["at"][1]);
            }
        }
        for state in steps.iter_mut().chain(&mut hit) {
            raise(&mut state["y"]);
            raise(&mut state["feet"][1]);
            for shown in state["shown"].as_array_mut().into_iter().flatten() {
                if let Some(hook) = shown["data"].get_mut("hook") {
                    raise(&mut hook[1]);
                }
            }
        }
        // Who stands still is seen for a moment before the strike, which shows how it begins.
        let still = steps[0]["velocity"] == json!([0., 0., 0.]) && steps[0]["grounded"] == true;
        if still && !steps[0]["pose"].is_null() && hit.is_empty() && steps[0]["posture"] == "stand"
        {
            let mut rest = steps[0].clone();
            rest["pose"] = Value::Null;
            let first = steps[0]["sequence"].as_u64().unwrap_or(0);
            for before in (1..=8).rev() {
                let mut rest = rest.clone();
                rest["sequence"] = json!(first.saturating_sub(before));
                steps.insert(8 - before as usize, rest);
            }
        }
        let charges = |state: &Value| {
            let pose = state["pose"]["id"].as_str();
            let pose = pose.map(|id| id.trim_end_matches("_left"));
            pose.is_some_and(|id| id.ends_with("_charge") || id.ends_with("_draw"))
        };
        let strike = steps.iter().rposition(charges).map_or(0, |at| at + 1);
        let name = shown["name"].as_str().unwrap();
        let below = name.contains("air-") && strike > 0;
        let feet = |state: &Value| -> Vec3 {
            Vec3::from_array(serde_json::from_value(state["feet"].clone()).unwrap())
        };
        // Others are drawn where they were a moment ago.
        let lead = |state: &Value| 0.1 * state["velocity"][2].as_f64().unwrap().abs() as f32;
        let ahead = lead(&steps[strike]) + if below { 1.2 } else { 1.9 };
        let mut target = feet(&steps[strike]) - Vec3::Z * ahead;
        target.y = UP as f32;
        let mut player = Player::build(catalog.clone(), block, SMALL);
        for _ in 0..40 {
            player.follow(&steps[0]);
        }
        let mut film = Vec::new();
        for (at, state) in steps.iter().enumerate() {
            let me = feet(state);
            if at >= strike {
                let ahead = lead(state) + if below { 1.2 } else { 1.7 };
                target.z = target.z.min(me.z - ahead);
            }
            let mut other = steps[0].clone();
            other["id"] = json!("dummy");
            for part in ["weapon", "pose", "action"] {
                other[part] = Value::Null;
            }
            other["shown"] = json!([]);
            other["worn"] = json!([]);
            other["yaw"] = json!(std::f32::consts::PI);
            other["velocity"] = json!([0., 0., 0.]);
            other["feet"] = json!(target.to_array());
            other["y"] = json!(target.y + other["eye_height"].as_f64().unwrap() as f32);
            (other["x"], other["z"]) = (json!(target.x), json!(target.z));
            if let Some(hit) = hit.get(at) {
                other = hit.clone();
            }
            let alone =
                name.contains("block") && !name.ends_with("slash") || name.contains("-back-");
            let alone = alone && hit.is_empty();
            if alone || ["walk", "load"].iter().any(|word| name.ends_with(word)) {
                // Nobody is struck.
                other["feet"] = json!([0., -90., 0.]);
                other["y"] = json!(-89.);
            }
            let told = entities
                .get(at.min(entities.len().saturating_sub(1)))
                .cloned()
                .unwrap_or(json!([]));
            let told: Vec<crate::projectiles::Told> = serde_json::from_value(told).unwrap();
            player.game.characters.projectiles.receive(told, &[]);
            let states = [state, &other].map(|s| serde_json::from_value(s.clone()).unwrap());
            let [me_now, other]: [Snapshot; 2] = states;
            player.game.position = me + Vec3::Y * me_now.eye_height;
            (player.game.yaw, player.game.pitch) = (me_now.yaw, me_now.pitch);
            let alone = roped || shot && hit.is_empty();
            let all = [me_now, other].into_iter().take(if alone { 1 } else { 2 });
            player.game.accept_characters(all.collect());
            player.game.look(TICK);

            player.game.camera.mode = camera::Mode::Third;
            let (_, feel, (characters, seen)) = player.game.look(0.);
            let shielded = ["buckler", "round", "tower"]
                .iter()
                .any(|kind| name.starts_with(kind));
            let (to, from) = if name.ends_with("-struck") {
                (Vec3::new(0., 0.75, 0.9), Vec3::new(-2.4, 0.6, 0.9))
            } else if name.contains("-back") && shielded {
                // From behind, at the side that the shield goes around.
                (Vec3::new(0., 0.75, 0.1), Vec3::new(-1.5, 0.45, 1.8))
            } else if shielded {
                // The shield is on the left arm, and its front is what others see.
                (Vec3::new(0., 0.75, -0.4), Vec3::new(-1.7, 0.35, -1.6))
            } else if shot {
                (Vec3::new(0., 0.8, -1.7), Vec3::new(3., 0.5, 0.6))
            } else {
                (Vec3::new(0., 0.75, -0.9), Vec3::new(2., 0.45, 0.5))
            };
            let to = me + to;
            let from = to + from;
            let view = camera::View {
                position: from,
                direction: (to - from).normalize(),
                show_player: true,
            };
            let frame = overlay::Frame::default();
            film.extend(player.draw(&view, &feel, &characters, seen, frame));
            player.game.camera.mode = camera::Mode::First;
            film.extend(player.picture());
        }
        let folder = std::env::var("WYRAM_VIEW_OUTPUT").expect("set WYRAM_VIEW_OUTPUT");
        let path = std::path::Path::new(&folder).join(format!("film-{name}.rgb"));
        std::fs::write(path, film.as_flattened()).unwrap();
    }
}

/// Draws a player with a grappling hook into the folder `WYRAM_VIEW_OUTPUT`: the hint where it would
/// hold, the hook in flight, a slack rope, a tight one, and a look away from it, each in first and third person.
#[test]
#[ignore = "draws pictures for people to look at"]
fn draw_a_grappling_hook() {
    let mut player = Player::new(cliff);
    let eye = Vec3::new(0.5, GROUND as f32 + 1.125, 0.5);
    let shown = |data: Value| json!({"shown":[{"kind":"rope","data":data}]});
    for (name, mode) in [
        ("first", camera::Mode::First),
        ("third", camera::Mode::Third),
    ] {
        player.game.camera.mode = mode;
        player.look = [0., 0.25];
        let way = Vec3::new(0., 0.25_f32.sin(), -0.25_f32.cos());
        let tip = eye + way * (18.5 / -way.z);
        let mut take = |stage: &str, changes: &Value, seconds| {
            player.see(changes, seconds);
            save(&format!("hook-{stage}-{name}.png"), SIZE, &player.picture());
        };
        take("hint", &shown(json!({"state":"ready","range":32.})), 1.);
        for step in 1..=8 {
            let at = eye + way * (step as f32 * 1.2);
            let mut flying = shown(
                json!({"state":"flying","hook":at.to_array(),"way":way.to_array(),"speed":60.,"range":32.}),
            );
            let elapsed = step as f32 * TICK;
            flying["pose"] = json!({"id":"wyram:shoot","elapsed":elapsed,"seconds":0.35});
            let stage = if step == 8 { "flying" } else { "shot" };
            take(stage, &flying, TICK);
        }
        let rope = |length: f32| json!({"state":"attached","hook":tip.to_array(),"way":way.to_array(),"length":length,"range":32.});
        take("slack", &shown(rope(32.)), 2.);
        take("tight", &shown(rope(eye.distance(tip))), 2.);
        player.look = [-0.7, 0.1];
        player.see(&shown(rope(32.)), 2.);
        save(&format!("hook-aside-{name}.png"), SIZE, &player.picture());
    }
}

/// A bank of mud with a spray on it, right in front of the eye and far away. Empty pixels show
/// what is behind them and never their own color.
#[test]
#[ignore = "needs a graphics adapter"]
fn sprays_show_only_the_pixels_that_are_not_empty() {
    use base64::Engine;
    const REED: u16 = 7;
    const MUD: u16 = 8;
    let place = |reed: u16| {
        move |x: i32, y: i32, z: i32| match y - GROUND {
            ..-1 => STONE,
            -1 => MUD,
            0 if (x, z) == (0, -2) || (z < -4 && (x + z) % 3 == 0) => reed,
            _ => 0,
        }
    };
    let picture = |reed: u16| {
        let mut player = Player::inside(
            serde_json::from_str(include_str!("fixtures/dwarves.json")).unwrap(),
            place(reed),
        );
        // Red stems on every other column.
        let stems = (0..64).flat_map(|i| {
            if i % 2 == 0 {
                [250, 10, 10]
            } else {
                [255, 0, 255]
            }
        });
        let stems = base64::engine::general_purpose::STANDARD.encode(stems.collect::<Vec<u8>>());
        let face = json!([[1, stems]]);
        let hello = json!({"type":"hello","descriptors":{},"noncolliding":[REED],
            "connecting":[[REED, 8, []], [MUD, 23, []]],
            "colors":{"3":[122,122,120],"7":[250,10,10],"8":[90,70,50]},
            "textures":{"7":{"upright":true,"motion":0.,"top":face,"side":face,"bottom":face}},
            "characters":[]});
        let packet = decode_packet(&serde_json::to_vec(&hello).unwrap()).unwrap();
        player.game.apply_server_packet(packet);
        for x in -4..4 {
            for y in 0..2 {
                for z in -7..2 {
                    let job = player.game.world.mesh_job([x, y, z]).unwrap();
                    let graphics = player.game.graphics.as_mut().unwrap();
                    graphics.replace_mesh([x, y, z], &job.build(), job.passages());
                }
            }
        }
        player.look = [0., -0.3];
        player.see(&json!({}), 0.2);
        player.picture()
    };
    let (bare, reeds) = (picture(0), picture(REED));
    if std::env::var_os("WYRAM_VIEW_OUTPUT").is_some() {
        save("sprays.png", SIZE, &reeds);
    }
    // The sky must keep its light when the last draw before it changes from
    // solid terrain to crossed sheets. Nothing grows this high in the frame.
    let sky = |image: &[[u8; 3]]| image[SIZE[0] * 8 + SIZE[0] / 2];
    let [red, _, blue] = sky(&reeds);
    assert!(
        blue > 180 && blue > red,
        "daylight over reeds: {:?}",
        sky(&reeds)
    );
    assert_eq!(sky(&bare), sky(&reeds));
    let magenta = |p: &&[u8; 3]| p[0] > p[1].saturating_add(40) && p[2] > p[1].saturating_add(40);
    let before = bare.iter().filter(magenta).count();
    assert!(reeds.iter().filter(magenta).count() <= before);
    let red = |p: &[u8; 3]| p[0] > 60 && p[0] / 3 > p[1].max(p[2]);
    // The clump two blocks ahead has stems and gaps along one row of the picture.
    let changes = |pixels: &[[u8; 3]]| {
        let rows = pixels.chunks(SIZE[0]);
        let count = |row: &[[u8; 3]]| row.windows(2).filter(|w| red(&w[0]) != red(&w[1])).count();
        rows.map(count).max().unwrap()
    };
    assert_eq!(changes(&bare), 0);
    assert!(changes(&reeds) >= 8, "{}", changes(&reeds));
}

#[test]
#[ignore = "needs a graphics adapter and WYRAM_VIEW_OUTPUT"]
fn draw_navigation() {
    for size in [[480, 360], SIZE] {
        for (screen, name) in [
            (hud::Screen::Play, "navigation"),
            (hud::Screen::Play, "navigation-change"),
            (hud::Screen::Play, "navigation-long"),
            (hud::Screen::Play, "navigation-left"),
            (hud::Screen::Play, "navigation-f3"),
            (hud::Screen::Map, "map"),
            (hud::Screen::Settings, "navigation-settings"),
        ] {
            let mut player = Player::at_size(size, block);
            equip_grass(&mut player);
            player.game.hud.settings.left_handed = name == "navigation-left";
            player.see(
                &json!({"play_mode":"survival","health":0.8,"thirst":0.6,
                "hunger":0.7,"breath":0.5}),
                0.6,
            );
            let (view, feel, (characters, seen)) = player.game.look(0.);
            let hud = &mut player.game.hud;
            hud.captured = true;
            hud.crosshair = true;
            hud.screen = screen;
            if name == "navigation-f3" {
                hud.position = Some([0, GROUND, 0]);
                hud.press(winit::keyboard::KeyCode::F3);
            }
            sample_navigation(hud);
            match name {
                "navigation-change" | "navigation-f3" => hud.biome("open_sea".into()),
                "navigation-long" => hud.biome("very_long_high_meadows_of_the_north".into()),
                _ => {}
            }
            let frame = overlay::Frame::picture(hud, size.map(|v| v as u32));
            save(
                &format!("{name}-{}x{}.png", size[0], size[1]),
                size,
                &player.draw(&view, &feel, &characters, seen, frame),
            );
        }
    }
}

fn sample_navigation(hud: &mut hud::Hud) {
    hud.navigation.start = Some([52., -42.]);
    hud.biome("high_meadows".into());
    // Sample the same path, trees and stones as the scene at two-block intervals.
    for z in -5..5 {
        for x in -5..5 {
            let surface = (0..1024)
                .map(|i| {
                    let (wx, wz) = (64 * x + 2 * (i % 32), 64 * z + 2 * (i / 32));
                    (0..22)
                        .rev()
                        .map(|y| block(wx, y, wz))
                        .find(|&id| id != 0)
                        .unwrap()
                })
                .collect();
            hud.navigation.update([x, z], surface);
        }
    }
}
