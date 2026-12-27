//! Pictures of characters in motion, drawn from the vertices the client would send to the
//! graphics card. Each animation becomes one PNG per model: frames from left to right, seen
//! from the side, from the front corner, the front, the back and above, and the legs alone from
//! above. So does each pose that a plugin defines, and each change from one move to another. See
//! `docs/testing.md`.
use crate::animation::Animator;
use crate::posed::Poses;
use crate::replica::Snapshot;
use crate::rig::{self, Catalog, Cuboid, Rig};
use crate::world::Vertex;
use glam::{Mat4, Vec2, Vec3};
use serde_json::{Value, json};
use std::sync::Arc;

const TILE: [usize; 2] = [150, 170];
const FRAMES: usize = 10;
/// Pixels per block of a dwarf.
const ZOOM: f32 = 92.;
const SKY: [u8; 3] = [169, 188, 203];

/// The name, the seconds between two frames, and what the engine would report.
fn animations() -> Vec<(&'static str, f32, Value)> {
    let moving =
        |mode, posture, speed: [f32; 3]| json!({"mode":mode,"posture":posture,"velocity":speed});
    let mut all = vec![
        ("idle", 0.32, moving("idle", "stand", [0., 0., 0.])),
        ("look-up", 0.32, json!({"pitch": 1.2})),
        ("look-down", 0.32, json!({"pitch": -1.2})),
        ("walk", 0.022, moving("walk", "stand", [0., 0., -5.])),
        ("walk-3", 0.03, moving("walk", "stand", [0., 0., -3.2])),
        ("walk-slow", 0.04, moving("walk", "stand", [0., 0., -1.5])),
        ("walk-back", 0.022, moving("walk", "stand", [0., 0., 5.])),
        ("walk-side", 0.022, moving("walk", "stand", [5., 0., 0.])),
        ("walk-side-3", 0.03, moving("walk", "stand", [3.2, 0., 0.])),
        (
            "walk-side-slow",
            0.04,
            moving("walk", "stand", [1.5, 0., 0.]),
        ),
        (
            "walk-side-left",
            0.022,
            moving("walk", "stand", [-5., 0., 0.]),
        ),
        (
            "walk-diagonal",
            0.022,
            moving("walk", "stand", [3.5, 0., -3.5]),
        ),
        (
            "walk-diagonal-back",
            0.022,
            moving("walk", "stand", [3.5, 0., 3.5]),
        ),
        ("run", 0.024, moving("run", "stand", [0., 0., -10.])),
        ("run-6", 0.024, moving("run", "stand", [0., 0., -6.5])),
        ("run-back", 0.024, moving("run", "stand", [0., 0., 10.])),
        ("run-side", 0.024, moving("run", "stand", [10., 0., 0.])),
        (
            "run-diagonal-back",
            0.024,
            moving("run", "stand", [7., 0., 7.]),
        ),
        ("run-15", 0.024, moving("run", "stand", [0., 0., -15.])),
        ("run-25", 0.024, moving("run", "stand", [0., 0., -25.])),
        (
            "run-diagonal",
            0.024,
            moving("run", "stand", [6.4, 0., -6.4]),
        ),
        ("sneak", 0.035, moving("sneak", "crouch", [0., 0., -2.])),
        (
            "sneak-still",
            0.035,
            moving("sneak", "crouch", [0., 0., 0.]),
        ),
        ("sneak-back", 0.035, moving("sneak", "crouch", [0., 0., 2.])),
        ("sneak-side", 0.035, moving("sneak", "crouch", [2., 0., 0.])),
        (
            "sneak-diagonal",
            0.035,
            moving("sneak", "crouch", [1.4, 0., -1.4]),
        ),
        ("crawl", 0.1, moving("crawl", "prone", [0., 0., -0.65])),
        ("crawl-back", 0.1, moving("crawl", "prone", [0., 0., 0.65])),
        ("crawl-side", 0.1, moving("crawl", "prone", [0.65, 0., 0.])),
        ("crawl-still", 0.1, moving("crawl", "prone", [0., 0., 0.])),
        (
            "jump",
            0.03,
            json!({"grounded":false,"velocity":[0.,5.,-5.]}),
        ),
        (
            "fall",
            0.03,
            json!({"grounded":false,"velocity":[0.,-5.,-5.]}),
        ),
        (
            "fall-long",
            0.08,
            json!({"grounded":false,"velocity":[0.,-20.,-5.]}),
        ),
        ("landing", 0.03, json!({"transition":"landing"})),
        (
            "hang",
            0.03,
            json!({"grounded":false,"action":{"kind":"hang","phase":"rise"}}),
        ),
        (
            "slide",
            0.03,
            json!({"posture":"crouch","velocity":[0.,0.,-7.],"action":{"kind":"slide","phase":"active"}}),
        ),
        (
            "slide-back",
            0.03,
            json!({"posture":"crouch","velocity":[0.,0.,7.],"action":{"kind":"slide","phase":"active"}}),
        ),
        (
            "slide-side",
            0.03,
            json!({"posture":"crouch","velocity":[7.,0.,0.],"action":{"kind":"slide","phase":"active"}}),
        ),
        (
            "wall-slide",
            0.06,
            json!({"grounded":false,"velocity":[0.,-2.,0.],"action":{"kind":"wall_slide","phase":"active"}}),
        ),
    ];
    all.extend(changes());
    for (name, direction) in [
        ("roll-forward", "forward"),
        ("roll-back", "back"),
        ("roll-left", "left"),
        ("roll-right", "right"),
    ] {
        all.push((name, 0.035, json!({"posture":"prone","action":{"kind":"roll","phase":"active","duration":0.35,"local_direction":direction}})));
    }
    all
}

/// One move after another: each part lists the seconds after the first frame where it begins.
fn changes() -> Vec<(&'static str, f32, Value)> {
    let moving =
        |mode, posture, speed: [f32; 3]| json!({"mode":mode,"posture":posture,"velocity":speed});
    let idle = || moving("idle", "stand", [0., 0., 0.]);
    let walk = |x: f32, z: f32| moving("walk", "stand", [x, 0., z]);
    let run = |x: f32, z: f32| moving("run", "stand", [x, 0., z]);
    let sneak = |x: f32, z: f32| moving("sneak", "crouch", [x, 0., z]);
    let crawl = |z: f32| moving("crawl", "prone", [0., 0., z]);
    let air = |x: f32, y: f32, z: f32| json!({"mode":"run","grounded":false,"velocity":[x,y,z]});
    let slide = |z: f32| json!({"posture":"crouch","velocity":[0.,0.,z],"action":{"kind":"slide","phase":"active"}});
    let roll = json!({"posture":"prone","velocity":[0.,0.,-8.6],"action":{"kind":"roll","phase":"active","duration":0.35,"local_direction":"forward"}});
    let wall = json!({"grounded":false,"velocity":[0.,-2.,0.],"action":{"kind":"wall_slide","phase":"active"}});
    // A jump as the engine reports it, in steps of 60 milliseconds.
    let jump = |x: f32, z: f32, before: Value, after: Value| {
        let mut parts = vec![json!([0., before])];
        for step in 0..12 {
            let time = 0.02 + step as f32 * 0.06;
            parts.push(json!([time, air(x, 10.6 - 29.5 * step as f32 * 0.06, z)]));
        }
        parts.push(json!([0.74, after]));
        Value::Array(parts)
    };
    vec![
        (
            "change-idle-side",
            0.03,
            json!([[0., idle()], [0.02, walk(5., 0.)]]),
        ),
        (
            "change-side-idle",
            0.03,
            json!([[0., walk(5., 0.)], [0.02, idle()]]),
        ),
        (
            "change-side-side",
            0.03,
            json!([[0., walk(5., 0.)], [0.02, walk(-5., 0.)]]),
        ),
        (
            "change-side-back",
            0.03,
            json!([[0., walk(5., 0.)], [0.02, walk(3.5, 3.5)]]),
        ),
        (
            "change-forward-side",
            0.03,
            json!([[0., walk(0., -5.)], [0.02, walk(5., 0.)]]),
        ),
        (
            "change-walk-run",
            0.03,
            json!([
                [0., walk(0., -5.)],
                [0.02, run(0., -7.)],
                [0.12, run(0., -9.)]
            ]),
        ),
        (
            "change-run-idle",
            0.03,
            json!([[0., run(0., -10.)], [0.02, run(0., -5.)], [0.05, idle()]]),
        ),
        (
            "change-walk-sneak",
            0.03,
            json!([[0., walk(0., -5.)], [0.02, sneak(0., -2.)]]),
        ),
        (
            "change-sneak-crawl",
            0.03,
            json!([[0., sneak(0., -2.)], [0.02, crawl(-0.65)]]),
        ),
        (
            "change-crawl-walk",
            0.03,
            json!([[0., crawl(-0.65)], [0.02, walk(0., -5.)]]),
        ),
        (
            "change-run-slide",
            0.03,
            json!([[0., run(0., -10.)], [0.02, slide(-9.)]]),
        ),
        (
            "change-slide-run",
            0.03,
            json!([[0., slide(-7.)], [0.02, run(0., -7.)]]),
        ),
        (
            "change-run-roll",
            0.045,
            json!([[0., run(0., -10.)], [0.02, roll], [0.37, run(0., -10.)]]),
        ),
        (
            "change-fall-wall",
            0.03,
            json!([[0., air(0., -9., -1.)], [0.02, wall]]),
        ),
        ("jump-still", 0.09, jump(0., 0., idle(), idle())),
        (
            "jump-running",
            0.09,
            jump(0., -10., run(0., -10.), run(0., -10.)),
        ),
        ("jump-side", 0.09, jump(5., 0., walk(5., 0.), walk(5., 0.))),
    ]
}
/// What the engine reports at a time, and since when it does.
fn at(changes: &Value, time: f32) -> (&Value, f32) {
    let Some(parts) = changes.as_array() else {
        return (changes, 0.);
    };
    let begins = |part: &Value| part[0].as_f64().unwrap() as f32;
    let now = parts.iter().rfind(|part| begins(part) <= time.max(0.));
    now.map(|part| (&part[1], begins(part))).unwrap()
}

/// The same for a pose that a plugin defines. One that plays once starts from standing. A loop
/// goes around once, on a creature that moves as the loop needs it.
fn drawings(pose: &Value) -> Vec<(String, f32, Value)> {
    let id = pose["id"].as_str().unwrap();
    let length = pose["length"].as_f64().unwrap() as f32;
    let (since, velocity) = match pose["loop"].as_str() {
        None => (WARM_UP, [0., 0., 0.]),
        Some("seconds") => (0., [0., 0., 0.]),
        Some("blocks_right") => (0., [SPEED, 0., 0.]),
        Some(_) => (0., [0., 0., -SPEED]),
    };
    let step = match velocity {
        [0., _, 0.] if since > 0. => length / (FRAMES - 1) as f32,
        [0., _, 0.] => length / FRAMES as f32,
        _ => length / SPEED / FRAMES as f32,
    };
    let looks = [("", 0.), ("-up", 1.), ("-down", -1.)];
    let looks = &looks[..if pose["look"] == "body" { 3 } else { 1 }];
    let name = id.replace(':', "-");
    let drawing = |(look, pitch): &(&str, f64)| {
        let changes = json!({"pose":{"id":id,"elapsed":since},"velocity":velocity,"pitch":pitch,
            "grounded":pose["touching"] == "ground" || pose["touching"] == "feet"});
        (format!("{name}{look}"), step, changes)
    };
    looks.iter().map(drawing).collect()
}
/// Blocks per second in the pictures of poses that follow the way.
const SPEED: f32 = 2.;
/// How tall a dwarf is. Other creatures are drawn as large.
const TALL: f32 = 1.375;

fn snapshot(changes: &Value, height: f32, time: f32) -> (Snapshot, f32) {
    let (changes, since) = at(changes, time - WARM_UP + 1e-4);
    let mut state = json!({"id":"player","x":0.,"y":1.125,"z":0.,"feet":[0.,0.,0.],"velocity":[0.,0.,0.],
        "radius":0.375,"height":height,"standing_height":height,"eye_height":1.125,"yaw":0.,"pitch":0.,
        "epoch":1,"unavailable":false,"grounded":true,"mode":"walk","posture":"stand"});
    for (key, value) in changes.as_object().unwrap() {
        state[key] = value.clone();
    }
    let sequence = (time / 0.02) as u64;
    state["sequence"] = json!(sequence);
    let mut state: Snapshot = serde_json::from_value(state).unwrap();
    if let Some(action) = &mut state.action {
        action.elapsed = (time - WARM_UP - since).max(0.);
    }
    // What the drawing says is when its pose starts.
    let started = sequence as f32 * 0.02 + 0.001;
    state.pose = state.pose.take().filter(|pose| pose.elapsed <= started);
    if let Some(pose) = &mut state.pose {
        pose.elapsed = started - pose.elapsed;
    }
    (state, time - sequence as f32 * 0.02)
}
/// Long enough to settle into an animation.
const WARM_UP: f32 = 0.4;

struct Picture {
    size: [usize; 2],
    tile: [usize; 2],
    /// Pixels per block.
    zoom: f32,
    pixels: Vec<[u8; 3]>,
    depth: Vec<f32>,
}
impl Picture {
    fn new(tiles: [usize; 2], tile: [usize; 2], zoom: f32) -> Self {
        let size = [tiles[0] * tile[0], tiles[1] * tile[1]];
        let area = size[0] * size[1];
        Self {
            size,
            tile,
            zoom,
            pixels: vec![SKY; area],
            depth: vec![f32::INFINITY; area],
        }
    }
    /// Draws into one tile; `view` turns the world so that the picture looks along -Z.
    fn draw(&mut self, tile: [usize; 2], view: Mat4, vertices: &[Vertex]) {
        let size = self.tile;
        let corner = Vec2::new((tile[0] * size[0]) as f32, (tile[1] * size[1]) as f32);
        for triangle in vertices.as_chunks::<3>().0 {
            let world = triangle.map(|v| Vec3::from_array(v.position));
            let normal = (world[1] - world[0])
                .cross(world[2] - world[0])
                .normalize_or_zero();
            let light = 0.68 + 0.4 * normal.dot(Vec3::new(0.35, 0.8, -0.5).normalize()).max(0.);
            let color: [u8; 4] = bytemuck::cast(triangle[0].paint);
            let [a, b, c] = world.map(|point| {
                let p = view.transform_point3(point) * self.zoom;
                Vec3::new(p.x + size[0] as f32 * 0.5, size[1] as f32 - 26. - p.y, -p.z)
            });
            let area = (b - a).truncate().perp_dot((c - a).truncate());
            if area.abs() < 1e-3 {
                continue;
            }
            let low = a.min(b).min(c).truncate().max(Vec2::ZERO).as_uvec2();
            let high = a
                .max(b)
                .max(c)
                .truncate()
                .min(Vec2::new(size[0] as f32, size[1] as f32) - 1.);
            for y in low.y..=high.y.max(0.) as u32 {
                for x in low.x..=high.x.max(0.) as u32 {
                    let p = Vec2::new(x as f32 + 0.5, y as f32 + 0.5) - a.truncate();
                    let u = p.perp_dot((c - a).truncate()) / area;
                    let v = (b - a).truncate().perp_dot(p) / area;
                    let at = (corner.y as usize + y as usize) * self.size[0]
                        + corner.x as usize
                        + x as usize;
                    let depth = a.z + u * (b.z - a.z) + v * (c.z - a.z);
                    if u >= 0. && v >= 0. && u + v <= 1. && depth < self.depth[at] {
                        self.depth[at] = depth;
                        self.pixels[at] = [0, 1, 2].map(|i| (f32::from(color[i]) * light) as u8);
                    }
                }
            }
        }
    }
    fn png(&self) -> Vec<u8> {
        png(self.size, &self.pixels)
    }
}

/// A PNG without compression, which needs no library.
pub fn png(size: [usize; 2], pixels: &[[u8; 3]]) -> Vec<u8> {
    let mut raw = Vec::new();
    for row in pixels.chunks(size[0]) {
        raw.push(0);
        raw.extend(row.as_flattened());
    }
    let mut data = vec![0x78, 1];
    let mut blocks = raw.chunks(65535).peekable();
    while let Some(block) = blocks.next() {
        let length = block.len() as u16;
        data.push(u8::from(blocks.peek().is_none()));
        data.extend(length.to_le_bytes());
        data.extend((!length).to_le_bytes());
        data.extend(block);
    }
    let (a, b) = raw.iter().fold((1, 0), |(a, b), byte| {
        let a = (a + u32::from(*byte)) % 65521;
        (a, (b + a) % 65521)
    });
    data.extend((b << 16 | a).to_be_bytes());
    let mut header = Vec::new();
    header.extend(size.iter().flat_map(|side| (*side as u32).to_be_bytes()));
    header.extend([8, 2, 0, 0, 0]);
    let mut file = b"\x89PNG\r\n\x1a\n".to_vec();
    for (name, body) in [(b"IHDR", header), (b"IDAT", data), (b"IEND", vec![])] {
        file.extend((body.len() as u32).to_be_bytes());
        let start = file.len();
        file.extend(name);
        file.extend(body);
        let sum = file[start..].iter().fold(!0_u32, |sum, byte| {
            (0..8).fold(sum ^ u32::from(*byte), |sum, _| {
                sum >> 1 ^ (0xedb8_8320 * (sum & 1))
            })
        });
        file.extend((!sum).to_be_bytes());
    }
    file
}

fn scenery(animation: &str, touching: &Value, height: f32) -> Vec<Vertex> {
    let mut vertices = Vec::new();
    let mut slab = |center, size, color| {
        let part = Cuboid {
            center,
            size,
            color,
        };
        rig::cuboid(&mut vertices, &part, Mat4::IDENTITY);
    };
    if touching != "ceiling" && touching != "nothing" {
        slab([0., -0.03, 0.], [1.5, 0.06, 1.5], [104, 142, 78]);
    }
    if touching == "ceiling" {
        slab([0., height + 0.03, 0.], [1.5, 0.06, 1.5], [128, 128, 122]);
    }
    if matches!(animation, "hang" | "wall-slide") {
        slab([0., 0.7, -0.435], [1.1, 1.4, 0.12], [128, 128, 122]);
    }
    vertices
}

/// Marks on the ground that pass below a character that moves.
fn marks(way: Vec3) -> Vec<Vertex> {
    let mut vertices = Vec::new();
    let near = |at: i32, way: f32| (at as f32 * 0.5 - way + 0.75).rem_euclid(1.5) - 0.75;
    for at in 0..9 {
        let part = Cuboid {
            center: [near(at / 3, way.x), 0., near(at % 3, way.z)],
            size: [0.1, 0.004, 0.1],
            color: [74, 104, 56],
        };
        rig::cuboid(&mut vertices, &part, Mat4::IDENTITY);
    }
    vertices
}
/// The vertices of both legs.
fn legs(rig: &Rig, vertices: &[Vertex]) -> Vec<Vertex> {
    let mut seen = Vec::new();
    let mut from = 0;
    for bone in &rig.source.bones {
        let to = from + bone.boxes.len() * 36;
        if bone.role.contains("leg") || bone.role.ends_with("foot") {
            seen.extend(&vertices[from..to]);
        }
        from = to;
    }
    seen
}

/// Frames of one animation from left to right, one row for each view.
fn strip(rig: &Rig, sources: &[Value], name: &str, step: f32, changes: &Value) -> Picture {
    let height = rig.source.base_height;
    let shown = sources
        .iter()
        .find(|pose| pose["id"] == changes["pose"]["id"]);
    let touching = shown.map_or(&Value::Null, |pose| &pose["touching"]);
    let scenery = scenery(name, touching, height);
    // A wall would hide who holds on to it from the front.
    let wall = scenery.len() > 36;
    let corner = if wall {
        0.7
    } else {
        std::f32::consts::PI - 0.7
    };
    // A ceiling would hide what holds on to it from above.
    let tilt = if touching == "ceiling" { -0.25 } else { 0.25 };
    let above =
        Mat4::from_translation(Vec3::Y * 0.65) * Mat4::from_rotation_x(std::f32::consts::FRAC_PI_2);
    let views = [
        Mat4::from_rotation_y(-std::f32::consts::FRAC_PI_2),
        Mat4::from_rotation_x(tilt) * Mat4::from_rotation_y(corner),
        Mat4::from_rotation_y(std::f32::consts::PI),
        Mat4::IDENTITY,
        above,
        above,
    ];
    // Long bodies fit too.
    let reach = rig
        .vertices(Vec3::ZERO, 0., height, &rig::Pose::default())
        .iter()
        .map(|vertex| vertex.position[0].hypot(vertex.position[2]))
        .fold(0., f32::max);
    let zoom = (ZOOM * TALL / height).min(TILE[0] as f32 * 0.48 / reach);
    let mut picture = Picture::new([FRAMES, views.len()], TILE, zoom);
    let poses = Poses::import(sources.to_vec());
    let mut animator = Animator::default();
    let mut time = 0.;
    let mut way = Vec3::ZERO;
    for frame in 0..FRAMES {
        let end = WARM_UP + step * frame as f32;
        while time < end {
            let before = time;
            time = (time + 0.005).min(end);
            let (state, age) = snapshot(changes, height, time);
            way += Vec3::from_array(state.velocity) * (time - before);
            animator.sample(rig, &poses, &state, 0.005, age);
        }
        let (state, age) = snapshot(changes, height, time);
        let pose = animator.sample(rig, &poses, &state, 0., age);
        let body = rig.vertices(Vec3::ZERO, animator.yaw(), height, &pose);
        for (row, view) in views.into_iter().enumerate() {
            let mut vertices = if row == 5 {
                legs(rig, &body)
            } else {
                body.clone()
            };
            // A wall would hide the front.
            vertices.extend(
                &scenery[..if row == 2 {
                    36.min(scenery.len())
                } else {
                    scenery.len()
                }],
            );
            if state.grounded {
                vertices.extend(marks(way));
            }
            picture.draw([frame, row], view, &vertices);
        }
    }
    picture
}

/// What the engine reported while a character moved around these blocks, from
/// `scripts/export-moves.exs`.
#[derive(serde::Deserialize)]
pub struct Move {
    pub name: String,
    /// The low and the high corner of each box of blocks.
    pub boxes: Vec<[[f32; 3]; 2]>,
    /// The same for the water, wherever there are no blocks.
    pub water: Option<[[f32; 3]; 2]>,
    pub snapshots: Vec<Value>,
}
const STEPS: usize = 8;
/// Frames of a real move from left to right, seen from the side, from behind and from above the
/// edge. The character stays in the middle, and the blocks go past.
fn film(rig: &Rig, sources: &[Value], weapons: &[rig::Weapon], shown: &Move) -> Picture {
    let height = rig.source.base_height;
    let side = Mat4::from_rotation_y(-std::f32::consts::FRAC_PI_2);
    let behind = Mat4::from_rotation_x(0.35) * Mat4::from_rotation_y(0.75);
    let above = Mat4::from_rotation_x(0.95) * Mat4::from_rotation_y(-2.4);
    let views = [side, behind, above];
    let mut picture = Picture::new([STEPS, views.len()], [190, 200], 100.);
    let poses = Poses::import(sources.to_vec());
    let mut animator = Animator::default();
    let last = shown.snapshots.len() - 1;
    let mut frame = 0;
    for (at, value) in shown.snapshots.iter().enumerate() {
        let mut state: Snapshot = serde_json::from_value(value.clone()).unwrap();
        state.model = rig.source.id.clone();
        let steps = if at == 0 { 80 } else { 4 };
        let mut pose = rig::Pose::default();
        for step in 0..steps {
            let age = if at == 0 { 0. } else { step as f32 * 0.005 };
            pose = animator.sample(rig, &poses, &state, 0.005, age);
        }
        if at < frame * last / (STEPS - 1) {
            continue;
        }
        // What the snapshot says is drawn as it arrives.
        let feet = Vec3::from_array(state.feet);
        let weapon = weapons
            .iter()
            .find(|w| Some(&w.id) == state.weapon.as_ref());
        let held = rig::Held {
            boxes: weapon.map_or(&[], |weapon| &weapon.boxes[..]),
            moving: vec![],
            left: false,
            both: false,
            beside: false,
        };
        let yaw = animator.yaw();
        let (mut vertices, _, _) = rig.drawn(Vec3::ZERO, yaw, height, &pose, &held);
        for [low, high] in &shown.boxes {
            let (low, high) = (Vec3::from_array(*low), Vec3::from_array(*high));
            for x in low.x as i32..high.x as i32 {
                for y in low.y as i32..high.y as i32 {
                    for z in low.z as i32..high.z as i32 {
                        let center = Vec3::new(x as f32, y as f32, z as f32) + 0.5 - feet;
                        let dark = if (x + y + z) % 2 == 0 { 0 } else { 14 };
                        if center.length() < 2.4 {
                            let part = Cuboid {
                                center: center.to_array(),
                                size: [1.; 3],
                                color: [128 - dark, 128 - dark, 122 - dark],
                            };
                            rig::cuboid(&mut vertices, &part, Mat4::IDENTITY);
                        }
                    }
                }
            }
        }
        // Only the surface of the water, as a thin sheet beside the character.
        if let Some([low, high]) = shown.water {
            let ahead = (low[2] - feet.z).max(-1.6)..(high[2] - feet.z).min(1.6);
            let up = high[1] - feet.y;
            if ahead.start < ahead.end && up.abs() < 2.4 {
                let part = Cuboid {
                    center: [-0.9, up - 0.02, (ahead.start + ahead.end) * 0.5],
                    size: [0.9, 0.04, ahead.end - ahead.start],
                    color: [64, 144, 180],
                };
                rig::cuboid(&mut vertices, &part, Mat4::IDENTITY);
            }
        }
        // The side view cuts the blocks in front of the character away.
        let cut = |x: f32| {
            vertices
                .as_chunks::<3>()
                .0
                .iter()
                .filter(|corners| corners.iter().all(|v| v.position[0] < x))
                .flatten()
                .copied()
                .collect::<Vec<_>>()
        };
        for (row, view) in views.into_iter().enumerate() {
            let seen = if row == 0 { cut(0.6) } else { vertices.clone() };
            picture.draw([frame, row], view, &seen);
        }
        frame += 1;
    }
    picture
}

/// Draws the moves in `WYRAM_POSE_MOVES` with the models and poses in `WYRAM_POSE_MODELS` into
/// the folder `WYRAM_POSE_OUTPUT`.
#[test]
#[ignore = "draws pictures for people to look at"]
fn draw_every_move() {
    let read = |name: &str| {
        let path = std::env::var(name).unwrap_or_else(|_| panic!("set {name}"));
        std::fs::read_to_string(path).unwrap()
    };
    let folder = std::env::var("WYRAM_POSE_OUTPUT").expect("set WYRAM_POSE_OUTPUT");
    let Catalog {
        models,
        poses,
        weapons,
    } = serde_json::from_str(&read("WYRAM_POSE_MODELS")).unwrap();
    let moves: Vec<Move> = serde_json::from_str(&read("WYRAM_POSE_MOVES")).unwrap();
    for source in models {
        let model = source.id.replace(':', "-");
        let rig = Rig::import(source).unwrap();
        let (rig, poses, weapons) = (&rig, &poses, &weapons);
        let (folder, model) = (&folder, &model);
        std::thread::scope(|scope| {
            for part in moves.chunks(moves.len().div_ceil(6)) {
                scope.spawn(move || {
                    for shown in part {
                        let file = format!("{folder}/{model}-move-{}.png", shown.name);
                        std::fs::write(file, film(rig, poses, weapons, shown).png()).unwrap();
                    }
                });
            }
        });
    }
}

/// Draws the models and poses in `WYRAM_POSE_MODELS`, or the dwarves, into the folder `WYRAM_POSE_OUTPUT`.
#[test]
#[ignore = "draws pictures for people to look at"]
fn draw_every_animation() {
    let folder = std::path::PathBuf::from(
        std::env::var("WYRAM_POSE_OUTPUT").expect("set WYRAM_POSE_OUTPUT"),
    );
    std::fs::create_dir_all(&folder).unwrap();
    let models = std::env::var("WYRAM_POSE_MODELS").map_or_else(
        |_| include_str!("fixtures/dwarves.json").into(),
        |path| std::fs::read_to_string(path).unwrap(),
    );
    let Catalog { models, poses, .. } = serde_json::from_str(&models).unwrap();
    let mut jobs = Vec::new();
    for source in models {
        let model = source.id.replace(':', "-");
        // Each pose also on the same body without elbows, knees and ankles.
        let bends = |role: &str| role.contains("_lower_") || role.ends_with("_foot");
        let straight = source.bones.iter().any(|bone| bends(&bone.role)).then(|| {
            let mut straight = source.clone();
            for bone in &mut straight.bones {
                if bends(&bone.role) {
                    bone.role.clear();
                }
            }
            (Arc::new(Rig::import(straight).unwrap()), "-straight")
        });
        let rig = Arc::new(Rig::import(source).unwrap());
        for (name, step, changes) in animations() {
            let file = format!("{model}-{name}");
            jobs.push((rig.clone(), file, name.to_string(), step, changes));
        }
        for (name, step, changes) in poses.iter().flat_map(drawings) {
            for (rig, body) in [Some((rig.clone(), "")), straight.clone()]
                .into_iter()
                .flatten()
            {
                let file = format!("{model}-{name}{body}");
                jobs.push((rig, file, name.clone(), step, changes.clone()));
            }
        }
    }
    if let Ok(only) = std::env::var("WYRAM_POSE_ONLY") {
        jobs.retain(|(_, file, ..)| only.split(',').any(|part| file.contains(part)));
    }
    // A few threads, which leaves room for whatever else runs on the computer.
    let (folder, poses, jobs) = (&folder, &poses, &jobs);
    let next = &std::sync::atomic::AtomicUsize::new(0);
    std::thread::scope(|scope| {
        for _ in 0..8 {
            scope.spawn(move || {
                let next = || next.fetch_add(1, std::sync::atomic::Ordering::Relaxed);
                while let Some((rig, file, name, step, changes)) = jobs.get(next()) {
                    let picture = strip(rig, poses, name, *step, changes);
                    std::fs::write(folder.join(format!("{file}.png")), picture.png()).unwrap();
                }
            });
        }
    });
}
