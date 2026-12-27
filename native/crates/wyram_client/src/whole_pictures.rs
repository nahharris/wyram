//! Compares whole pictures of fixed scenes, drawn in different ways by the renderer of the game
//! but without a window.
//!
//! `fixtures/scenes.json` describes the scenes. The engine writes down the packets that a client
//! gets in each of them, so the land, distant terrain and blocks are those of the real game.
//! `scripts/compare-pictures.ps1` does both steps. See `docs/testing.md`.
use std::fmt;
use std::path::{Path, PathBuf};
use std::time::{Duration, Instant};

use glam::Vec3;
use serde::Deserialize;
use serde_json::{Map, Value, json};

use crate::view_sheets::{graphics, read};
use crate::world::Vertex;
use crate::{Game, Graphics, camera, decode_packet, effects, overlay, pages, pose_sheets, quads};

pub mod times;

/// A way to draw the world.
struct Way {
    name: &'static str,
    /// Sets it up when the game knows its blocks, before any land arrives.
    change: fn(&mut Game),
    /// What may differ from the way that it is compared with.
    allow: Allow,
}

#[derive(Clone, Copy, PartialEq)]
enum Allow {
    Nothing,
    /// Shadows of the sun may end up to one texel of their map away.
    ShadowEdges,
}

// Compile only the requested variant, before loading any land. Fail loudly
// if a shader edit would turn a comparison into a silent self-comparison.
fn fog(game: &mut Game, changes: &[(&str, &str)]) {
    let graphics = game.graphics.as_mut().unwrap();
    let mut source = include_str!("fog.wgsl").to_owned();
    for &(from, to) in changes {
        assert_eq!(source.matches(from).count(), 1, "{from}");
        source = source.replace(from, to);
    }
    graphics
        .fog
        .compare(&graphics.device, &graphics.light.layout, &source);
}

/// Each improvement of the renderer adds the way without it. The first one is the game as it is.
const WAYS: &[Way] = &[
    Way {
        name: "game",
        change: |_| {},
        allow: Allow::Nothing,
    },
    Way {
        name: "loaded-detail",
        change: |game| game.applied.detail = Some(game.applied.near),
        allow: Allow::Nothing,
    },
    Way {
        name: "widest-detail",
        change: |game| game.applied.detail = Some(44),
        allow: Allow::Nothing,
    },
    Way {
        name: "full-detail",
        change: |game| game.applied.detail = Some(22),
        allow: Allow::Nothing,
    },
    Way {
        name: "all-chunks",
        change: |game| game.graphics.as_mut().unwrap().culling = false,
        allow: Allow::Nothing,
    },
    Way {
        name: "hidden-chunks",
        change: |game| game.graphics.as_mut().unwrap().hiding = false,
        allow: Allow::Nothing,
    },
    Way {
        name: "shadows-in-any-order",
        change: |game| game.graphics.as_mut().unwrap().light.ordered = false,
        allow: Allow::Nothing,
    },
    Way {
        name: "shadows-every-frame",
        change: |game| game.graphics.as_mut().unwrap().light.keeping = false,
        allow: Allow::ShadowEdges,
    },
    // Maps that stay in place draw all their land again after every change of it.
    Way {
        name: "whole-shadows",
        change: |game| game.graphics.as_mut().unwrap().light.parts = false,
        allow: Allow::Nothing,
    },
    Way {
        name: "old-fog",
        change: |game| {
            fog(
                game,
                &[
                    ("if start != far {", "if true {"),
                    ("water_in_map(overhead, true)", "water_above(p, true)"),
                    (
                        "square_noise(p.xz + shift * layer, 0u)",
                        "noise2(p.xz + shift * layer)",
                    ),
                    (
                        "square_noise(p.xz + shift * (layer + 1.0), 1u)",
                        "noise2(p.xz + shift * (layer + 1.0))",
                    ),
                ],
            )
        },
        allow: Allow::Nothing,
    },
    // Negative control. Moving the conversion before storage can change
    // the rounding of a whole picture even with all the same samples.
    Way {
        name: "float-fog",
        change: |game| {
            fog(
                game,
                &[
                    ("corners: vec4<u32>", "corners: vec4<f32>"),
                    ("vec4<u32>(0u)", "vec4<f32>(0.0)"),
                    ("corners = vec4<u32>(", "corners = vec4<f32>("),
                    (
                        "fn bits_at(p: vec2<f32>) -> u32",
                        "fn bits_at(p: vec2<f32>) -> f32",
                    ),
                    ("dice(vec3<i32>(vec2<i32>(p), 7)) >> 8u", "chance(p)"),
                    (
                        "vec4<f32>(squares[index].corners) / 16777215.0",
                        "squares[index].corners",
                    ),
                ],
            )
        },
        allow: Allow::Nothing,
    },
    Way {
        name: "no-walk",
        change: |game| fog(game, &[("i < steps", "i < 0")]),
        allow: Allow::Nothing,
    },
    Way {
        name: "no-corners",
        change: |game| fog(game, &[("reach < 160.0", "false")]),
        allow: Allow::Nothing,
    },
    Way {
        name: "no-clouds",
        change: |game| {
            fog(
                game,
                &[(
                    "clouds_before(dir, edge.distance, depth == 0.0)",
                    "vec4<f32>(0.0)",
                )],
            )
        },
        allow: Allow::Nothing,
    },
    // Each chunk and each distant tile has a buffer of its own.
    Way {
        name: "own-buffers",
        change: |game| {
            let graphics = game.graphics.as_mut().unwrap();
            graphics.solid_faces.separate();
            graphics.spray_faces.separate();
            graphics.distant.as_mut().unwrap().separate();
        },
        allow: Allow::Nothing,
    },
    // Faces that point away from the eye go to the graphics card as well.
    Way {
        name: "all-faces",
        change: |game| {
            let graphics = game.graphics.as_mut().unwrap();
            graphics.facing = false;
            graphics.distant.as_mut().unwrap().draw_backs();
        },
        allow: Allow::Nothing,
    },
    // Loaded chunks with 64 bytes for each solid face.
    Way {
        name: "loose-chunks",
        change: |game| {
            let graphics = game.graphics.as_mut().unwrap();
            graphics.solid_faces = pages::Pages::new(quads::corners("Chunk faces"));
            graphics.light.loose_chunks = true;
        },
        allow: Allow::Nothing,
    },
    // Distant terrain with 80 bytes for each face.
    Way {
        name: "loose-faces",
        change: |game| {
            let graphics = game.graphics.as_mut().unwrap();
            graphics.light.loose = true;
            graphics.distant.as_mut().unwrap().loosen();
        },
        allow: Allow::Nothing,
    },
];
/// What is compared if nobody asks for something else. The rest is compared with the first.
const USUAL: &str = "game,game,all-chunks";

const SIZE: [usize; 2] = [960, 540];
/// Seconds between two frames while the player settles in a view.
const TICK: f32 = 0.02;
/// Shadow maps take turns. After this many frames, all of them know the view.
const REST: usize = 5;
/// Seconds since the game began. They decide where clouds, rain and lightning are.
const MOMENT: f32 = 20.0;

/// A place in the world of the game with its hour and weather. The engine reads more of it.
#[derive(Clone, Deserialize)]
struct Scene {
    name: String,
    near: i32,
    feet: [f32; 3],
    /// Degrees to the right of north and above the horizon.
    look: [f32; 2],
    /// What else the engine would tell about the player there.
    #[serde(default)]
    player: Map<String, Value>,
    /// The first and the last block of a hole that the player digs.
    dig: Option<[[i32; 3]; 2]>,
}

impl Scene {
    fn all() -> Vec<Self> {
        let list = std::fs::read(Self::folder().join("scenes.json")).unwrap();
        serde_json::from_slice(&list).unwrap()
    }

    /// Where the engine put the scenes and their packets.
    fn folder() -> PathBuf {
        let folder = std::env::var("WYRAM_PICTURE_SCENES_FROM");
        folder.expect("run scripts/compare-pictures.ps1").into()
    }

    fn named(name: &str) -> Self {
        let mut all = Self::all().into_iter();
        all.find(|scene| scene.name == name).unwrap()
    }

    /// What the engine sent, before or after the player dug.
    fn packets(&self, dug: bool) -> Vec<Vec<u8>> {
        let ending = if dug { ".dug.packets" } else { ".packets" };
        self.read_packets(ending)
    }

    fn read_packets(&self, ending: &str) -> Vec<Vec<u8>> {
        let path = Self::folder().join(format!("{}{ending}", self.name));
        let bytes =
            std::fs::read(&path).unwrap_or_else(|error| panic!("{}: {error}", path.display()));
        let mut rest = &bytes[..];
        let mut packets = Vec::new();
        while let Some((length, after)) = rest.split_first_chunk() {
            let (packet, after) = after.split_at(u32::from_be_bytes(*length) as usize);
            packets.push(packet.to_vec());
            rest = after;
        }
        packets
    }
}

#[derive(Clone, Copy, PartialEq)]
enum View {
    First,
    Third,
    Up,
    Down,
    /// The camera is in the middle of the nearest solid block below the player.
    Buried,
}

impl View {
    const ALL: [Self; 5] = [Self::First, Self::Third, Self::Up, Self::Down, Self::Buried];

    fn name(self) -> &'static str {
        match self {
            Self::First => "first-person",
            Self::Third => "third-person",
            Self::Up => "up",
            Self::Down => "down",
            Self::Buried => "in-a-block",
        }
    }
}

struct Picture {
    name: String,
    pixels: Vec<[u8; 3]>,
}

/// What the player sees now, until they move.
struct Shot {
    view: camera::View,
    feel: effects::Feel,
    characters: (Vec<Vertex>, usize),
}

/// A game in one of the scenes.
struct Stage<'a> {
    scene: &'a Scene,
    game: Game,
    player: Value,
    shot: Shot,
}

impl<'a> Stage<'a> {
    fn new(scene: &'a Scene, change: impl Fn(&mut Game)) -> Self {
        Self::on(graphics(SIZE), scene, change)
    }

    fn on(graphics: Graphics, scene: &'a Scene, change: impl Fn(&mut Game)) -> Self {
        let mut game = Game::new();
        game.graphics = Some(graphics);
        game.sky.advance(MOMENT);
        let packets = scene.packets(false);
        let (hello, land) = packets.split_first().unwrap();
        let mut player = player(hello);
        for (key, value) in &scene.player {
            player[key] = value.clone();
        }
        receive(&mut game, hello);
        game.applied.near = scene.near;
        change(&mut game);
        let detail = game.applied.detail() > scene.near;
        for packet in land {
            if !detail || !packet.starts_with(crate::distant::MAGIC) {
                receive(&mut game, packet);
            }
        }
        if detail {
            for packet in scene.read_packets(&format!(".detail-{}.packets", game.applied.detail()))
            {
                receive(&mut game, &packet);
            }
        }
        let shot = look(&mut game, scene, scene.feet, &mut player, View::First);
        let mut stage = Self {
            scene,
            game,
            player,
            shot,
        };
        stage.wait(true);
        stage
    }

    /// Lets the workers finish, with or without drawing meanwhile.
    fn wait(&mut self, drawing: bool) {
        let start = Instant::now();
        loop {
            self.game.take_land();
            if drawing {
                self.frame();
            }
            let distant = self.game.graphics.as_mut().unwrap().distant.as_mut();
            if distant.unwrap().settle()
                && self.game.world.dirty_count() == 0
                && self.game.meshing.in_flight() == 0
                && !self.game.glow.is_busy()
            {
                return;
            }
            assert!(
                start.elapsed() < Duration::from_secs(120),
                "loading never ends"
            );
            if !drawing {
                std::thread::sleep(Duration::from_millis(1));
            }
        }
    }

    /// What the solid faces of the loaded chunks take on the graphics card.
    fn chunk_faces(&self) -> String {
        let graphics = self.game.graphics.as_ref().unwrap();
        let quads: usize = { graphics.meshes.values() }
            .map(|mesh| mesh.quads as usize)
            .sum();
        let chunks = graphics.meshes.len();
        let [buffers, bytes] = graphics.solid_faces.held();
        format!("{chunks} chunks with {quads} solid faces in {buffers} buffers of {bytes} bytes")
    }

    fn frame(&mut self) {
        let graphics = self.game.graphics.as_mut().unwrap();
        graphics.distant.as_mut().unwrap().settle();
        let (characters, seen) = &self.shot.characters;
        self.game.draw(
            &self.shot.view,
            &self.shot.feel,
            (characters, *seen),
            overlay::Frame::default(),
        );
        let device = &self.game.graphics.as_ref().unwrap().device;
        device.poll(wgpu::PollType::wait_indefinitely()).unwrap();
    }

    fn picture(&mut self, name: String) -> Picture {
        self.frame();
        Picture {
            name,
            pixels: read(self.game.graphics.as_ref().unwrap()),
        }
    }

    /// The first frame after the player turned there, and one after all shadows followed.
    fn turn(&mut self, view: View, when: &str) -> [Picture; 2] {
        self.shot = look(
            &mut self.game,
            self.scene,
            self.scene.feet,
            &mut self.player,
            view,
        );
        self.settle(&format!("{}{when}", view.name()))
    }

    /// The first frame after something changed, and one after all shadows followed.
    fn settle(&mut self, name: &str) -> [Picture; 2] {
        let first = self.picture(format!("{name}-first-frame"));
        (2..REST).for_each(|_| self.frame());
        [first, self.picture(name.into())]
    }

    /// What changes while the camera stays where it is: the dwarf steps aside, a roof appears
    /// above them, the sun moves on by half an hour, and the roof goes. A shadow that stayed
    /// behind would show here, and one that came too late.
    fn changes(&mut self) -> Vec<Picture> {
        self.turn(View::Third, "");
        let [x, y, z] = self.scene.feet;
        let aside = [x + 1.5, y, z + 1.0];
        let moved = look(
            &mut self.game,
            self.scene,
            aside,
            &mut self.player,
            View::Third,
        );
        self.shot.characters = moved.characters;
        let mut pictures = Vec::from(self.settle("dwarf-moved"));

        // A place without land of its own, so that nothing is lost when the roof goes.
        let above = [x, y + 16.0, z].map(|v| (v.floor() as i32).div_euclid(16));
        let meshes = &self.game.graphics.as_ref().unwrap().meshes;
        let free = (0..8).map(|up| [above[0], above[1] + up, above[2]]);
        let above = { free }
            .find(|key| !meshes.contains_key(key))
            .expect("air above");
        let [low, high] = [0.0, 16.0].map(|v| above.map(|chunk| chunk as f32 * 16.0 + v));
        let height = low[1] + 8.0;
        let corners = [
            [low[0], low[2]],
            [low[0], high[2]],
            [high[0], high[2]],
            [high[0], low[2]],
        ];
        let ground = solid_below(&self.game, self.scene.feet).floor().as_ivec3();
        let block = self.game.world.block(ground.x, ground.y, ground.z);
        let roof = [0, 1, 2, 0, 2, 3].map(|i: usize| Vertex {
            position: [corners[i][0], height, corners[i][1]],
            paint: crate::paint::Paint::block(block, 2, false),
        });
        let graphics = self.game.graphics.as_mut().unwrap();
        graphics.replace_mesh(above, &roof, crate::passages::Passages::OPEN);
        pictures.extend(self.settle("roof"));

        let mut sky: Value = serde_json::from_slice(&self.scene.packets(false)[1]).unwrap();
        assert_eq!(sky["type"], "sky");
        sky["hours_per_second"] = (1.0 / 60.0).into();
        receive(&mut self.game, &serde_json::to_vec(&sky).unwrap());
        self.game.sky.advance(30.0);
        pictures.extend(self.settle("light-turned"));

        self.game.graphics.as_mut().unwrap().remove_mesh(above);
        pictures.extend(self.settle("roof-gone"));
        // The same game can draw all this again, under the sky that it began with.
        self.game.sky = Default::default();
        self.game.sky.advance(MOMENT);
        receive(&mut self.game, &self.scene.packets(false)[1]);
        pictures
    }

    /// Draws all views, always from the same beginning. After digging, only a new game can do that.
    fn pictures(&mut self, views: &[View]) -> Vec<Picture> {
        self.game.graphics.as_mut().unwrap().light.restart();
        let mut pictures = Vec::new();
        for view in views {
            pictures.extend(self.turn(*view, ""));
        }
        pictures.extend(self.changes());
        if self.scene.dig.is_some() {
            // The hole appears in a view that has been at rest.
            self.turn(View::First, "");
            for packet in self.scene.packets(true) {
                receive(&mut self.game, &packet);
            }
            self.wait(false);
            pictures.push(self.picture("digging".into()));
            for view in views {
                pictures.extend(self.turn(*view, "-dug"));
            }
        }
        // Keep the extra readbacks out of the usual still comparisons.
        if std::env::var_os("WYRAM_PICTURE_MOTION").is_some() {
            self.turn(View::First, "");
            let start = [self.shot.view.position, self.shot.view.direction];
            for frame in 1..=32 {
                self.game.sky.advance(times::STEP);
                if std::env::var_os("WYRAM_PICTURE_FLIGHT").is_some() {
                    // A 30 block/s camera flight above the fixed loaded ball at 16 frames/s.
                    let ahead = (start[1] * Vec3::new(1., 0., 1.)).normalize();
                    self.shot.view.position =
                        start[0] + Vec3::Y * 96. + ahead * (frame as f32 * 30. / 16.);
                    self.shot.view.direction = (ahead - Vec3::Y * 0.48).normalize();
                } else {
                    times::walk(&mut self.shot.view, start, frame);
                }
                pictures.push(self.picture(format!("moving-{frame:02}")));
            }
        }
        pictures
    }
}

/// What the engine tells about the player before they move.
fn player(hello: &[u8]) -> Value {
    let hello: Value = serde_json::from_slice(hello).unwrap();
    let characters = hello["characters"].as_array().unwrap();
    let player = characters.iter().find(|one| one["id"] == "player");
    player.expect("the engine has a player").clone()
}

fn receive(game: &mut Game, packet: &[u8]) {
    game.apply_server_packet(decode_packet(packet).expect("a packet of this version"));
    assert_eq!(game.refusal, None);
}

fn look(game: &mut Game, scene: &Scene, feet: [f32; 3], player: &mut Value, view: View) -> Shot {
    let [yaw, pitch] = scene.look.map(f32::to_radians);
    let pitch = match view {
        View::Up => 1.55,
        View::Down => -1.55,
        _ => pitch,
    };
    let [x, y, z] = feet;
    let eye = y + player["eye_height"].as_f64().unwrap() as f32;
    let sequence = player["sequence"].as_u64().unwrap() + 1;
    let place = json!({"x":x, "y":eye, "z":z, "feet":feet, "velocity":[0., 0., 0.],
        "yaw":yaw, "pitch":pitch, "sequence":sequence, "unavailable":false});
    for (key, value) in place.as_object().unwrap() {
        player[key] = value.clone();
    }
    let state = serde_json::from_value(player.clone()).unwrap();
    game.accept_characters(vec![state]);
    game.position = Vec3::new(x, eye, z);
    [game.yaw, game.pitch] = [yaw, pitch];
    game.camera.mode = match view {
        View::Third => camera::Mode::Third,
        _ => camera::Mode::First,
    };
    // Whatever the body and the camera did before, they come to rest.
    (0..100).for_each(|_| drop(game.look(TICK)));
    let (mut shown, feel, characters) = game.look(0.0);
    if view == View::Buried {
        shown.position = solid_below(game, feet);
    }
    Shot {
        view: shown,
        feel,
        characters,
    }
}

/// The middle of the nearest block below a place that fills all of its own.
fn solid_below(game: &Game, feet: [f32; 3]) -> Vec3 {
    let [x, y, z] = feet.map(|v| v.floor() as i32);
    let blocks = game.world.descriptors();
    let solid = |y: &i32| {
        let id = game.world.block(x, *y, z);
        let block = blocks.get(id);
        id != 0 && block.liquid == 0 && block.opacity == 255 && block.top() >= 1.0
    };
    let y = (y - 64..y).rev().find(solid).expect("ground below");
    Vec3::new(x as f32, y as f32, z as f32) + 0.5
}

/// Looks the shadows of the sun up beside their place, in texels of their maps.
fn beside(change: fn(&mut Game), texels: [f32; 2]) -> impl Fn(&mut Game) {
    move |game| {
        change(game);
        game.graphics.as_mut().unwrap().light.nudge = texels;
    }
}

/// The least and the most that each pixel may show.
struct Range([Vec<[u8; 3]>; 2]);

impl Range {
    /// What the pictures show while the shadows of the sun are looked up to one texel aside. Between
    /// two whole texels a shadow can be darker than at both, so halves count too.
    fn of_shadows(scene: &Scene, change: fn(&mut Game), views: &[View]) -> Vec<Self> {
        let mut ranges: Vec<Self> = Vec::new();
        let mut stage = Stage::new(scene, change);
        for (x, y) in (0..25).map(|i| (i % 5 - 2, i / 5 - 2)) {
            if scene.dig.is_some() || std::env::var_os("WYRAM_PICTURE_MOTION").is_some() {
                stage = Stage::new(scene, change);
            }
            let light = &mut stage.game.graphics.as_mut().unwrap().light;
            light.nudge = [x, y].map(|halves| halves as f32 * 0.5);
            let pictures = stage.pictures(views);
            if ranges.is_empty() {
                let one =
                    |picture: &Picture| Self([picture.pixels.clone(), picture.pixels.clone()]);
                ranges = pictures.iter().map(one).collect();
            }
            for (Self([low, high]), picture) in ranges.iter_mut().zip(&pictures) {
                for (i, pixel) in picture.pixels.iter().enumerate() {
                    low[i] = std::array::from_fn(|c| low[i][c].min(pixel[c]));
                    high[i] = std::array::from_fn(|c| high[i][c].max(pixel[c]));
                }
            }
        }
        ranges
    }

    fn allows(&self, at: usize, pixel: [u8; 3]) -> bool {
        let Self([low, high]) = self;
        (0..3).all(|c| {
            let [low, high] = [low[at][c], high[at][c]];
            // A place is at most a quarter of a texel from the next one that was drawn, and shadows
            // fade evenly over a texel. The rest is for rounding.
            let more = (high - low) / 4 + 1;
            pixel[c].saturating_add(more) >= low && pixel[c] <= high.saturating_add(more)
        })
    }
}

/// Where a picture differs from the expected one.
#[derive(Debug, PartialEq)]
struct Difference {
    pixels: Vec<usize>,
    /// The first and the last column and row.
    corners: [[usize; 2]; 2],
    /// The pixel that changed most, what it was and what it is.
    most: ([usize; 2], [u8; 3], [u8; 3]),
}

impl Difference {
    fn between(
        expected: &[[u8; 3]],
        range: Option<&Range>,
        actual: &[[u8; 3]],
        width: usize,
    ) -> Option<Self> {
        assert_eq!(expected.len(), actual.len());
        let differs = |at: &usize| {
            expected[*at] != actual[*at]
                && !range.is_some_and(|range| range.allows(*at, actual[*at]))
        };
        let pixels: Vec<_> = (0..actual.len()).filter(differs).collect();
        let place = |at: usize| [at % width, at / width];
        let change = |at: &&usize| -> u32 {
            let channels = expected[**at].iter().zip(&actual[**at]);
            channels.map(|(a, b)| u32::from(a.abs_diff(*b))).sum()
        };
        let most = *pixels.iter().max_by_key(change)?;
        let ends = |axis: usize| {
            let along = || pixels.iter().map(|at| place(*at)[axis]);
            [along().min().unwrap(), along().max().unwrap()]
        };
        let [[left, right], [top, bottom]] = [0, 1].map(ends);
        Some(Self {
            corners: [[left, top], [right, bottom]],
            most: (place(most), expected[most], actual[most]),
            pixels,
        })
    }

    /// The expected picture in gray, with what differs in red.
    fn marked(&self, expected: &[[u8; 3]]) -> Vec<[u8; 3]> {
        let gray = |pixel: &[u8; 3]| [(pixel.map(u32::from).iter().sum::<u32>() / 6) as u8; 3];
        let mut picture: Vec<_> = expected.iter().map(gray).collect();
        for at in &self.pixels {
            picture[*at] = [255, 0, 0];
        }
        picture
    }
}

impl fmt::Display for Difference {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        let [[left, top], [right, bottom]] = self.corners;
        let ([x, y], was, is) = self.most;
        write!(
            f,
            "{} pixels differ, from ({left}, {top}) to ({right}, {bottom}), \
             most at ({x}, {y}): {was:?} became {is:?}",
            self.pixels.len()
        )
    }
}

fn save(name: &str, pixels: &[[u8; 3]]) -> PathBuf {
    let folder = std::env::var("WYRAM_PICTURE_OUTPUT").expect("run scripts/compare-pictures.ps1");
    let path = Path::new(&folder).join(format!("{name}.png"));
    std::fs::create_dir_all(folder).unwrap();
    std::fs::write(&path, pose_sheets::png(SIZE, pixels)).unwrap();
    path
}

/// The parts of a list in the environment, or all of them.
fn chosen<T>(variable: &str, all: Vec<T>, name: impl Fn(&T) -> &str) -> Vec<T> {
    let Ok(list) = std::env::var(variable) else {
        return all;
    };
    let names: Vec<_> = all.iter().map(|one| name(one).to_owned()).collect();
    for wanted in list.split(',') {
        assert!(
            names.iter().any(|name| name == wanted),
            "{wanted} is none of {names:?}"
        );
    }
    let wanted = |one: &T| list.split(',').any(|part| part == name(one));
    all.into_iter().filter(wanted).collect()
}

/// The ways to compare. The first is the one that the others are compared with.
fn chosen_ways() -> Vec<&'static Way> {
    let ways = std::env::var("WYRAM_PICTURE_WAYS").unwrap_or(USUAL.into());
    ways.split(',')
        .map(|name| {
            let way = WAYS.iter().find(|way| way.name == name);
            way.unwrap_or_else(|| panic!("no way is called {name}"))
        })
        .collect()
}

#[test]
#[ignore = "needs a graphics adapter; run scripts/compare-pictures.ps1"]
fn whole_pictures_stay_the_same() {
    let scenes = chosen("WYRAM_PICTURE_SCENES", Scene::all(), |scene| &scene.name);
    let views = chosen("WYRAM_PICTURE_VIEWS", View::ALL.to_vec(), |view| {
        view.name()
    });
    let ways = chosen_ways();
    let (first, others) = ways.split_first().unwrap();
    let keep = std::env::var_os("WYRAM_PICTURE_KEEP").is_some();
    let mut found = Vec::new();
    for scene in &scenes {
        let start = Instant::now();
        let mut stage = Stage::new(scene, first.change);
        println!("{}, {}: {}", scene.name, first.name, stage.chunk_faces());
        let expected = stage.pictures(&views);
        drop(stage);
        if keep {
            for picture in &expected {
                save(&format!("{}-{}", scene.name, picture.name), &picture.pixels);
            }
        }
        let shadows = others.iter().any(|way| way.allow == Allow::ShadowEdges);
        let ranges = shadows.then(|| Range::of_shadows(scene, first.change, &views));
        for way in others {
            let ranges = ranges.as_ref().filter(|_| way.allow == Allow::ShadowEdges);
            let mut stage = Stage::new(scene, way.change);
            println!("{}, {}: {}", scene.name, way.name, stage.chunk_faces());
            let actual = stage.pictures(&views);
            assert_eq!(expected.len(), actual.len());
            for (i, (was, is)) in expected.iter().zip(&actual).enumerate() {
                let range = ranges.map(|ranges| &ranges[i]);
                let Some(difference) = Difference::between(&was.pixels, range, &is.pixels, SIZE[0])
                else {
                    continue;
                };
                let name = format!("{}-{}-{}", scene.name, was.name, way.name);
                let [before, after, marked] = [
                    ("expected", &was.pixels),
                    ("actual", &is.pixels),
                    ("difference", &difference.marked(&was.pixels)),
                ]
                .map(|(kind, pixels)| save(&format!("{name}-{kind}"), pixels));
                let line = format!(
                    "{}, {}, {} against {}: {difference}\n  {}\n  {}\n  {}",
                    scene.name,
                    was.name,
                    way.name,
                    first.name,
                    before.display(),
                    after.display(),
                    marked.display()
                );
                println!("{line}");
                found.push(line);
            }
        }
        println!(
            "{}: {} pictures in {} ways, {:.1} s",
            scene.name,
            expected.len(),
            ways.len(),
            start.elapsed().as_secs_f32()
        );
    }
    assert!(found.is_empty(), "{} pictures differ", found.len());
}

/// The chunk of the block that the player looks at.
fn chunk_ahead(game: &Game, view: &camera::View) -> [i32; 3] {
    let way = view.direction;
    let places = (0..400).map(|step| view.position + way * step as f32 * 0.25);
    let mut blocks = places.map(|place| place.floor().as_ivec3().to_array());
    let block = blocks.find(|[x, y, z]| game.world.block(*x, *y, *z) != 0);
    block.expect("something ahead").map(|v| v.div_euclid(16))
}

#[test]
#[ignore = "needs a graphics adapter; run scripts/compare-pictures.ps1"]
fn a_missing_chunk_is_found() {
    let scene = Scene::named("woodland");
    let mut stage = Stage::new(&scene, |_| {});
    let [_, whole] = stage.turn(View::First, "");
    let [_, again] = stage.turn(View::First, "");
    assert_eq!(
        Difference::between(&whole.pixels, None, &again.pixels, SIZE[0]),
        None
    );
    let chunk = chunk_ahead(&stage.game, &stage.shot.view);
    let meshes = &mut stage.game.graphics.as_mut().unwrap().meshes;
    assert!(meshes.remove(&chunk).is_some());
    let [_, broken] = stage.turn(View::First, "");
    let found = Difference::between(&whole.pixels, None, &broken.pixels, SIZE[0]);
    println!("without chunk {chunk:?}: {}", found.expect("a hole"));
}

/// The danger of maps that keep their land: a shadow that stays after the dwarf or the land that
/// threw it has gone, or that does not come with new land.
#[test]
#[ignore = "needs a graphics adapter; run scripts/compare-pictures.ps1"]
fn a_shadow_that_stays_behind_is_found() {
    let scene = Scene::named("island");
    let views = [View::Third];
    let right = Stage::new(&scene, |_| {}).pictures(&views);
    let ranges = Range::of_shadows(&scene, |_| {}, &views);
    let forgetful = |game: &mut Game| game.graphics.as_mut().unwrap().light.forgetful = true;
    let wrong = Stage::new(&scene, forgetful).pictures(&views);
    let mut found = Vec::new();
    for ((right, range), wrong) in right.iter().zip(&ranges).zip(&wrong) {
        let difference = Difference::between(&right.pixels, Some(range), &wrong.pixels, SIZE[0]);
        if let Some(difference) = difference {
            println!("{}: {difference}", right.name);
            found.push(right.name.as_str());
        }
    }
    // Before the dwarf moves, there is nothing to forget. From then on something is always
    // wrong: the old shadow of the dwarf, the roof that the map from above never learns of.
    let expected: Vec<_> = right.iter().map(|picture| picture.name.as_str()).collect();
    let begins = expected
        .iter()
        .position(|name| *name == "dwarf-moved-first-frame");
    assert_eq!(found, expected[begins.unwrap()..]);
}

/// While land comes and goes, maps draw only the squares in which it changes. Then they must hold,
/// texel by texel, what they would if they drew everything.
#[test]
#[ignore = "needs a graphics adapter; run scripts/compare-pictures.ps1"]
fn maps_drawn_in_parts_hold_the_same_as_whole_ones() {
    for name in ["woodland", "cave", "lake", "island"] {
        let scene = Scene::named(name);
        let mut stage = Stage::new(&scene, |_| {});
        let rest = |stage: &mut Stage| (0..REST).for_each(|_| stage.frame());
        let maps = |stage: &Stage| {
            let graphics = stage.game.graphics.as_ref().unwrap();
            graphics
                .light
                .depths_of_maps(&graphics.device, &graphics.queue)
        };
        let parts = |stage: &Stage| {
            let light = &stage.game.graphics.as_ref().unwrap().light;
            light.drawn_parts.get()
        };
        let mut before = 0;
        for when in ["loaded", "dropped"] {
            if when == "dropped" {
                let graphics = stage.game.graphics.as_ref().unwrap();
                let mut keys: Vec<_> = graphics.meshes.keys().copied().collect();
                keys.sort_unstable();
                let some: Vec<_> = keys.into_iter().step_by(11).collect();
                for keys in some.chunks(12) {
                    let graphics = stage.game.graphics.as_mut().unwrap();
                    keys.iter().for_each(|key| graphics.remove_mesh(*key));
                    stage.frame();
                }
            }
            rest(&mut stage);
            let drawn = parts(&stage) - before;
            assert!(drawn > 5, "{name} {when}: only {drawn} parts");
            let found = maps(&stage);
            stage.game.graphics.as_mut().unwrap().light.restart();
            rest(&mut stage);
            before = parts(&stage);
            for (map, (found, whole)) in found.iter().zip(maps(&stage)).enumerate() {
                let empty = whole.iter().filter(|depth| **depth == 1.0f32.to_bits());
                assert!(empty.count() < whole.len(), "map {map} is empty");
                let wrong = found.iter().zip(&whole).filter(|(a, b)| a != b).count();
                assert_eq!(wrong, 0, "{name} {when}: texels of map {map}");
            }
            println!("{name} {when}: {drawn} parts and no other texel");
        }
    }
}

#[test]
#[ignore = "needs a graphics adapter; run scripts/compare-pictures.ps1"]
fn shadows_may_move_by_one_texel_but_not_by_more() {
    let scene = Scene::named("woodland");
    let views = [View::First];
    let still = Stage::new(&scene, |_| {}).pictures(&views);
    let ranges = Range::of_shadows(&scene, |_| {}, &views);
    for (texels, allowed) in [
        ([0.6, -0.4], true),
        ([0.3, 0.8], true),
        ([-0.75, -0.25], true),
        ([-0.25, 0.75], true),
        ([0.8, -0.9], true),
        ([-0.35, -0.65], true),
        ([0.75, 0.25], true),
        ([-1.0, 1.0], true),
        ([2.0, 0.0], false),
    ] {
        let moved = Stage::new(&scene, beside(|_| {}, texels)).pictures(&views);
        // Only the turns: a dwarf in the picture is too fine for the ranges to be this exact.
        let turns = still.iter().zip(&ranges).zip(&moved).take(views.len() * 2);
        for ((still, range), moved) in turns {
            let found = |range: Option<&Range>| {
                Difference::between(&still.pixels, range, &moved.pixels, SIZE[0])
            };
            let strict = found(None).expect("other shadows");
            let left = found(Some(range));
            println!("{} beside by {texels:?}: {strict}", still.name);
            println!(
                "  beyond one texel: {}",
                left.as_ref().map_or("none".into(), |d| d.to_string())
            );
            assert_eq!(left.is_none(), allowed);
        }
    }
}

#[test]
fn a_difference_tells_how_many_pixels_and_where() {
    let expected = [[10; 3]; 12];
    let mut actual = expected;
    assert_eq!(Difference::between(&expected, None, &actual, 4), None);
    actual[5] = [10, 11, 10];
    actual[10] = [200, 10, 10];
    let found = Difference::between(&expected, None, &actual, 4).unwrap();
    assert_eq!(
        found.to_string(),
        "2 pixels differ, from (1, 1) to (2, 2), most at (2, 2): [10, 10, 10] became [200, 10, 10]"
    );
    let marked = found.marked(&expected);
    assert_eq!(
        [marked[4], marked[5], marked[10]],
        [[5; 3], [255, 0, 0], [255, 0, 0]]
    );
}

#[test]
fn a_pixel_may_only_change_within_its_range() {
    let expected = [[50; 3]; 2];
    let range = Range([vec![[50; 3], [40, 50, 50]], vec![[50; 3], [50, 50, 60]]]);
    let differs = |actual: [[u8; 3]; 2]| Difference::between(&expected, Some(&range), &actual, 2);
    assert_eq!(differs([[50; 3], [37, 51, 63]]), None);
    assert_eq!(differs([[50; 3], [36, 50, 50]]).unwrap().pixels, [1]);
    assert_eq!(differs([[50, 52, 50], [45, 50, 55]]).unwrap().pixels, [0]);
}
