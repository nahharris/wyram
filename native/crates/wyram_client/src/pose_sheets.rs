//! Pictures of characters in motion, drawn from the vertices the client would send to the
//! graphics card. Each animation becomes one PNG per model: frames from left to right, seen
//! from the side and from the front corner. So does each pose that a plugin defines. See `docs/testing.md`.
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
        ("walk-slow", 0.04, moving("walk", "stand", [0., 0., -1.5])),
        ("walk-back", 0.022, moving("walk", "stand", [0., 0., 5.])),
        ("walk-side", 0.016, moving("walk", "stand", [5., 0., 0.])),
        (
            "walk-diagonal",
            0.022,
            moving("walk", "stand", [3.5, 0., -3.5]),
        ),
        ("run", 0.024, moving("run", "stand", [0., 0., -9.])),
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
        ("crawl", 0.05, moving("crawl", "prone", [0., 0., -0.65])),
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
        ("landing", 0.03, json!({"transition":"landing"})),
        (
            "climb",
            0.03,
            json!({"grounded":false,"action":{"kind":"climb","phase":"rise"}}),
        ),
        (
            "slide",
            0.03,
            json!({"posture":"crouch","velocity":[0.,0.,-7.],"action":{"kind":"slide","phase":"active"}}),
        ),
        (
            "wall-slide",
            0.03,
            json!({"grounded":false,"velocity":[0.,-2.,0.],"action":{"kind":"wall_slide","phase":"active"}}),
        ),
    ];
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
        action.elapsed = (time - WARM_UP).max(0.);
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
    /// Pixels per block.
    zoom: f32,
    pixels: Vec<[u8; 3]>,
    depth: Vec<f32>,
}
impl Picture {
    fn new(size: [usize; 2], zoom: f32) -> Self {
        let area = size[0] * size[1];
        Self {
            size,
            zoom,
            pixels: vec![SKY; area],
            depth: vec![f32::INFINITY; area],
        }
    }
    /// Draws into one tile; `view` turns the world so that the picture looks along -Z.
    fn draw(&mut self, tile: [usize; 2], view: Mat4, vertices: &[Vertex]) {
        let corner = Vec2::new((tile[0] * TILE[0]) as f32, (tile[1] * TILE[1]) as f32);
        for triangle in vertices.as_chunks::<3>().0 {
            let world = triangle.map(|v| Vec3::from_array(v.position));
            let normal = (world[1] - world[0])
                .cross(world[2] - world[0])
                .normalize_or_zero();
            let light = 0.68 + 0.4 * normal.dot(Vec3::new(0.35, 0.8, -0.5).normalize()).max(0.);
            let color: [u8; 4] = bytemuck::cast(triangle[0].paint);
            let [a, b, c] = world.map(|point| {
                let p = view.transform_point3(point) * self.zoom;
                Vec3::new(p.x + TILE[0] as f32 * 0.5, TILE[1] as f32 - 26. - p.y, -p.z)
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
                .min(Vec2::new(TILE[0] as f32, TILE[1] as f32) - 1.);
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
    if matches!(animation, "climb" | "wall-slide") {
        slab([0., 0.7, -0.435], [1.1, 1.4, 0.12], [128, 128, 122]);
    }
    vertices
}

/// Frames of one animation from left to right, one row for each view.
fn strip(rig: &Rig, sources: &[Value], name: &str, step: f32, changes: &Value) -> Picture {
    let height = rig.source.base_height;
    let shown = sources
        .iter()
        .find(|pose| pose["id"] == changes["pose"]["id"]);
    let touching = shown.map_or(&Value::Null, |pose| &pose["touching"]);
    let scenery = scenery(name, touching, height);
    // A wall would hide a climber from the front.
    let wall = scenery.len() > 36;
    let corner = if wall {
        0.7
    } else {
        std::f32::consts::PI - 0.7
    };
    // A ceiling would hide what holds on to it from above.
    let tilt = if touching == "ceiling" { -0.25 } else { 0.25 };
    let views = [
        Mat4::from_rotation_y(-std::f32::consts::FRAC_PI_2),
        Mat4::from_rotation_x(tilt) * Mat4::from_rotation_y(corner),
    ];
    // Long bodies fit too.
    let reach = rig
        .vertices(Vec3::ZERO, 0., height, &rig::Pose::default())
        .iter()
        .map(|vertex| vertex.position[0].hypot(vertex.position[2]))
        .fold(0., f32::max);
    let zoom = (ZOOM * TALL / height).min(TILE[0] as f32 * 0.48 / reach);
    let mut picture = Picture::new([TILE[0] * FRAMES, TILE[1] * views.len()], zoom);
    let poses = Poses::import(sources.to_vec());
    let mut animator = Animator::default();
    let mut time = 0.;
    for frame in 0..FRAMES {
        let end = WARM_UP + step * frame as f32;
        while time < end {
            time = (time + 0.005).min(end);
            let (state, age) = snapshot(changes, height, time);
            animator.sample(rig, &poses, &state, 0.005, age);
        }
        let (state, age) = snapshot(changes, height, time);
        let pose = animator.sample(rig, &poses, &state, 0., age);
        let mut vertices = rig.vertices(Vec3::ZERO, 0., height, &pose);
        vertices.extend(&scenery);
        for (row, view) in views.into_iter().enumerate() {
            picture.draw([frame, row], view, &vertices);
        }
    }
    picture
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
    let Catalog { models, poses } = serde_json::from_str(&models).unwrap();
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
    // A few threads, which leaves room for whatever else runs on the computer.
    let (folder, poses) = (&folder, &poses);
    std::thread::scope(|scope| {
        for jobs in jobs.chunks(jobs.len().div_ceil(6)) {
            scope.spawn(move || {
                for (rig, file, name, step, changes) in jobs {
                    let picture = strip(rig, poses, name, *step, changes);
                    std::fs::write(folder.join(format!("{file}.png")), picture.png()).unwrap();
                }
            });
        }
    });
}
