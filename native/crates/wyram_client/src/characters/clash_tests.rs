//! Whether arms and weapons go through the body, in the pictures between two poses too.
use super::*;
use serde_json::{Value, json};

const PIXEL: f32 = 0.125;

/// How deep two boxes are in each other, in pixels: the least way that would part them.
fn depth(a: &Mat4, b: &Mat4) -> f32 {
    let axes = |at: &Mat4| [at.x_axis, at.y_axis, at.z_axis].map(|axis| axis.truncate());
    let (ours, theirs) = (axes(a), axes(b));
    let between = (b.w_axis - a.w_axis).truncate();
    let crossed = ours.iter().flat_map(|x| theirs.iter().map(|y| x.cross(*y)));
    let mut least = f32::INFINITY;
    for axis in ours.into_iter().chain(theirs).chain(crossed) {
        let Some(axis) = axis.try_normalize() else {
            continue;
        };
        let reach = |all: &[Vec3; 3]| all.iter().map(|half| half.dot(axis).abs()).sum::<f32>();
        least = least.min(reach(&ours) + reach(&theirs) - between.dot(axis).abs());
        if least <= 0. {
            return 0.;
        }
    }
    least / PIXEL
}

/// What touches what: an arm the head, an arm the chest, the weapon the head, chest or legs, the shield the
/// same, and the weapon the shield.
fn clashes(solids: &[(String, Mat4)]) -> [f32; 9] {
    let mut worst = [0.; 9];
    let is = |name: &str, all: &[&str]| all.contains(&name);
    for (moving, a) in solids {
        let arm = is(moving, &["left_lower_arm", "right_lower_arm"]);
        let shield = moving == "shield";
        if !arm && !shield && moving != "weapon" {
            continue;
        }
        for (still, b) in solids {
            let kind = match still.as_str() {
                "head" => 0,
                "torso" | "hips" => 1,
                name if name.contains("leg") => 2,
                "shield" if moving == "weapon" => 6,
                _ => continue,
            };
            if arm && kind == 2 {
                continue;
            }
            let kind = kind
                + match (arm, shield) {
                    (true, _) => 0,
                    (_, true) => 5,
                    _ => 2,
                };
            worst[kind] = depth(a, b).max(worst[kind]);
        }
    }
    worst
}
/// Both hands as the chest sees them.
fn hands(solids: &[(String, Mat4)]) -> [Vec3; 2] {
    let chest = &solids.iter().find(|(name, _)| name == "torso").unwrap().1;
    let turn = chest.to_scale_rotation_translation().1;
    let chest = Mat4::from_rotation_translation(turn, chest.w_axis.truncate()).inverse();
    ["left_lower_arm", "right_lower_arm"].map(|side| {
        let hand = solids.iter().rfind(|(name, _)| name == side).unwrap();
        chest.transform_point3(hand.1.w_axis.truncate())
    })
}
const NAMES: [&str; 9] = [
    "arm in head",
    "arm in chest",
    "weapon in head",
    "weapon in chest",
    "weapon in legs",
    "shield in head",
    "shield in chest",
    "shield in legs",
    "weapon in shield",
];

fn weapon(kind: &str) -> rig::Weapon {
    let whole = json!({"id": "bow", "projectile": null, "carried": null,
        "string": {"rest": [0., 0.0875, 0.14375], "color": [1, 1, 1], "drawn": [0., 0.0875, 0.7],
            "ends": [[0., 0.575, 0.14375], [0., -0.55, 0.14375]]},
        "boxes": [{"size": [0.06, 1.1, 0.07], "color": [1, 1, 1], "center": [0., 0., 0.03]}],
        "second_grip": null});
    let mut whole = whole;
    if kind == "hammer" {
        whole["id"] = json!("hammer");
        whole["string"] = Value::Null;
        whole["second_grip"] = json!([0., -0.1625, 0.]);
        whole["boxes"] = json!([
            {"size": [0.06, 1., 0.06], "color": [1, 1, 1], "center": [0., 0.2, 0.]}]);
    }
    serde_json::from_value(whole).unwrap()
}

/// Every pose of an arm, from standing into it and back, with the head level and turned up and down.
/// The bow goes on from the draw to the shot.
#[test]
fn no_hand_goes_through_the_head_and_none_snaps_out_of_it() {
    let catalog: Value = serde_json::from_str(include_str!("../fixtures/dwarves.json")).unwrap();
    let mut scene = Scene::default();
    let poses: Vec<Value> = serde_json::from_value(catalog["poses"].clone()).unwrap();
    let models = serde_json::from_value(catalog["models"].clone()).unwrap();
    scene.models(models, poses.clone());
    for kind in ["bow", "hammer"] {
        scene.weapons.insert(kind.into(), weapon(kind));
    }
    let world = VoxelWorld::default();
    let (mut tried, mut wrong) = (0, vec![]);
    for pose in &poses {
        let parts = pose["own_view"]["parts"].as_array();
        let arms = parts.map_or(0, |all| {
            let arm = |part: &&Value| part.as_str().unwrap().ends_with("_arm");
            all.iter().filter(arm).count()
        });
        let id = pose["id"].as_str().unwrap();
        let bow = id.contains("bow_") && !id.contains("crossbow");
        if arms == 0 || bow && !id.contains("_draw") {
            continue;
        }
        scene.left_handed = id.ends_with("_left");
        let kind = match arms {
            2 if !["kick", "stomp", "throw"]
                .iter()
                .any(|one| id.contains(one)) =>
            {
                Some("hammer")
            }
            _ => bow.then_some("bow"),
        };
        let long = pose["length"].as_f64().unwrap().min(1.);
        for pitch in [-1., 0., 1.] {
            tried += 1;
            scene.animators.clear();
            scene.hands.clear();
            scene.ready.clear();
            scene.clearances.clear();
            let mut player = Replica::default();
            let mut before: Option<[Vec3; 2]> = None;
            let mut touched = false;
            let last = if bow { long * 2. } else { long };
            for step in 0..(last / 0.02) as usize + 20 {
                let at = step as f64 * 0.02 - 0.1;
                let shown = if at < 0. || at > last {
                    Value::Null
                } else if at > long {
                    json!({"id": id.replace("_draw", "_shot"), "elapsed": at - long, "part": null})
                } else {
                    json!({"id": id, "elapsed": at, "part": (at / long).min(1.)})
                };
                let part = if at <= long { (at / long).max(0.) } else { 0. };
                let draw = json!([{"kind": "draw",
                    "data": {"part": part, "away": false, "pulls": part > 0.}}]);
                player.accept(
                    serde_json::from_value(json!({
                        "id": "player", "model": "wyram:player", "weapon": kind, "mode": "walk",
                        "posture": "stand", "transition": "idle", "action": null, "facing": null,
                        "unavailable": false, "grounded": true, "epoch": 0, "sequence": step,
                        "x": 0., "y": 1.125, "z": 0., "feet": [0., 0., 0.], "velocity": [0., 0., 0.],
                        "yaw": 0., "pitch": pitch, "radius": 0.375, "height": 1.375,
                        "standing_height": 1.375, "eye_height": 1.125, "pose": shown,
                        "shown": if bow { draw } else { json!([]) },
                    }))
                    .unwrap(),
                );
                let view = View {
                    position: Vec3::ZERO,
                    direction: Vec3::NEG_Z,
                    show_player: true,
                };
                scene.vertices(&player, &world, &view, 70., 0.02);
                let now = hands(&scene.solids);
                let deep = clashes(&scene.solids)[0];
                let far = before.filter(|_| step > 1).map_or(0., |before| {
                    before[0].distance(now[0]).max(before[1].distance(now[1])) / PIXEL
                });
                // A fast lift may brush the head for a single step.
                let brushes = std::mem::replace(&mut touched, deep > 1.2);
                if deep > 1.2 && brushes || far > 4.5 {
                    wrong.push(format!(
                        "{id} at {at:.2} looking {pitch}: {deep:.2} pixels in the head, {far:.2} in one step"
                    ));
                }
                before = Some(now);
            }
        }
    }
    assert!(tried > 400, "only {tried}");
    assert!(wrong.is_empty(), "{}", wrong.join("\n"));
}

#[test]
#[ignore = "reads what scripts/export-transitions.exs wrote"]
fn list_every_clash() {
    let read = |name: &str| std::env::var(name).unwrap_or_else(|_| panic!("set {name}"));
    let catalog = std::fs::read_to_string(read("WYRAM_POSE_MODELS")).unwrap();
    let catalog: Value = serde_json::from_str(&catalog).unwrap();
    let only = std::env::var("WYRAM_ONLY").unwrap_or_default();
    std::thread::scope(|threads| {
        for file in std::fs::read_dir(read("WYRAM_TRANSITIONS")).unwrap() {
            let path = file.unwrap().path();
            let weapon = path.file_stem().unwrap().to_str().unwrap().to_owned();
            if path.extension().is_none_or(|kind| kind != "jsonl") || !weapon.contains(&only) {
                continue;
            }
            let catalog = &catalog;
            threads.spawn(move || {
                let part = |name: &str| catalog[name].clone();
                let mut scene = Scene::default();
                let list = |name| serde_json::from_value::<Vec<Value>>(part(name)).unwrap();
                scene.models(
                    serde_json::from_value(part("models")).unwrap(),
                    list("poses"),
                );
                let weapons: Vec<rig::Weapon> = serde_json::from_value(part("weapons")).unwrap();
                scene.weapons = weapons.into_iter().map(|w| (w.id.clone(), w)).collect();
                let gadgets: Vec<rig::Gadget> = serde_json::from_value(part("gadgets")).unwrap();
                scene.gadgets = gadgets.into_iter().map(|g| (g.id.clone(), g)).collect();
                let world = VoxelWorld::default();
                let mut out = String::new();
                let (mut pictures, mut deep_in_head) = (0, 0);
                for line in std::fs::read_to_string(&path).unwrap().lines() {
                    let shown: Value = serde_json::from_str(line).unwrap();
                    let name = shown["name"].as_str().unwrap();
                    scene.animators.clear();
                    scene.hands.clear();
                    scene.ready.clear();
                    scene.shields.clear();
                    scene.clearances.clear();
                    let mut player = Replica::default();
                    let mut before: Option<[Vec3; 2]> = None;
                    for (at, state) in shown["snapshots"].as_array().unwrap().iter().enumerate() {
                        let pose = state["pose"]["id"].as_str().unwrap_or("-").to_owned();
                        player.accept(serde_json::from_value(state.clone()).unwrap());
                        let view = View {
                            position: Vec3::ZERO,
                            direction: Vec3::NEG_Z,
                            show_player: true,
                        };
                        scene.vertices(&player, &world, &view, 70., 0.02);
                        let clash = clashes(&scene.solids);
                        pictures += 1;
                        deep_in_head += usize::from(clash[0].max(clash[2]).max(clash[5]) > 1.);
                        for (kind, deep) in NAMES.iter().zip(clash) {
                            if deep > 0.3 {
                                out +=
                                    &format!("{weapon}\t{kind}\t{deep:.2}\t{name}\t{at}\t{pose}\n");
                            }
                        }
                        let now = hands(&scene.solids);
                        if let Some(before) = before.filter(|_| at > 1) {
                            let far = before[0].distance(now[0]).max(before[1].distance(now[1]));
                            let far = far / PIXEL;
                            if far > 1.5 {
                                out += &format!("{weapon}\tjump\t{far:.2}\t{name}\t{at}\t{pose}\n");
                            }
                        }
                        before = Some(now);
                    }
                }
                std::fs::write(path.with_extension("tsv"), out).unwrap();
                println!("{weapon}: {deep_in_head} of {pictures} pictures with something in the head");
                assert!(pictures > 10_000, "{weapon} has only {pictures} pictures");
                assert!(
                    deep_in_head * 2000 <= pictures,
                    "{weapon}: something is over a pixel deep in the head in {deep_in_head} of {pictures} pictures"
                );
            });
        }
    });
}

/// Its player sees the weapon go from between two strikes into every charge without a jump.
#[test]
fn a_weapon_goes_into_every_charge_in_the_view_of_its_player() {
    let catalog: Value = serde_json::from_str(include_str!("../fixtures/dwarves.json")).unwrap();
    let mut scene = Scene::default();
    let poses: Vec<Value> = serde_json::from_value(catalog["poses"].clone()).unwrap();
    let models = serde_json::from_value(catalog["models"].clone()).unwrap();
    scene.models(models, poses.clone());
    let mut club = weapon("hammer");
    club.second_grip = None;
    scene.weapons.insert("club".into(), club);
    let world = VoxelWorld::default();
    let view = View {
        position: Vec3::ZERO,
        direction: Vec3::NEG_Z,
        show_player: false,
    };
    let (mut tried, mut wrong) = (0, vec![]);
    for pose in &poses {
        let id = pose["id"].as_str().unwrap();
        if !id.ends_with("_charge") || pose["own_view"]["parts"] != json!(["right_arm"]) {
            continue;
        }
        tried += 1;
        scene.animators.clear();
        scene.ready.clear();
        scene.clearances.clear();
        scene.own_arms = Default::default();
        let mut player = Replica::default();
        let mut before: Option<Quat> = None;
        for step in 0..40 {
            let at = (step as f64 - 10.) * 0.02;
            let shown = json!({"id": id, "elapsed": at, "part": (at / 0.8).min(1.)});
            player.accept(
                serde_json::from_value(json!({
                    "id": "player", "model": "wyram:player", "weapon": "club", "mode": "walk",
                    "posture": "stand", "transition": "idle", "action": null, "facing": null,
                    "unavailable": false, "grounded": true, "epoch": 0, "sequence": step,
                    "x": 0., "y": 1.125, "z": 0., "feet": [0., 0., 0.], "velocity": [0., 0., 0.],
                    "yaw": 0., "pitch": 0., "radius": 0.375, "height": 1.375,
                    "standing_height": 1.375, "eye_height": 1.125,
                    "pose": if at < 0. { Value::Null } else { shown }, "shown": [],
                }))
                .unwrap(),
            );
            scene.vertices(&player, &world, &view, 70., 0.02);
            let now = scene
                .own_arms
                .weapon(&scene.models["wyram:player"])
                .unwrap();
            let far = before.map_or(0., |before| now.angle_between(before).to_degrees());
            if far > 35. {
                wrong.push(format!("{id} at {at:.2}: {far:.0} degrees in one step"));
            }
            before = Some(now);
        }
    }
    assert!(tried > 15, "only {tried}");
    assert!(wrong.is_empty(), "{}", wrong.join("\n"));
}

/// How far the weapon and the main lower arm turn in each step of every filmed move, for their player and for
/// others. A single step that is much larger than those around it looks like a missing picture.
#[test]
#[ignore = "reads what scripts/export-characters.exs and scripts/export-moves.exs wrote"]
fn list_every_snap() {
    let read = |name: &str| -> Value {
        let path = std::env::var(name).unwrap_or_else(|_| panic!("set {name}"));
        serde_json::from_str(&std::fs::read_to_string(path).unwrap()).unwrap()
    };
    let catalog = read("WYRAM_POSE_MODELS");
    let mut scene = Scene::default();
    scene.models(
        serde_json::from_value(catalog["models"].clone()).unwrap(),
        serde_json::from_value(catalog["poses"].clone()).unwrap(),
    );
    let weapons: Vec<rig::Weapon> = serde_json::from_value(catalog["weapons"].clone()).unwrap();
    scene.weapons = weapons.into_iter().map(|w| (w.id.clone(), w)).collect();
    let world = VoxelWorld::default();
    for shown in read("WYRAM_POSE_MOVES").as_array().unwrap() {
        let mut steps = shown["snapshots"].as_array().unwrap().clone();
        if steps[0]["weapon"].is_null() || steps[0]["id"] != "player" {
            continue;
        }
        // The first steps are there without the strike, to see how it begins.
        let still = steps[0]["velocity"] == json!([0., 0., 0.]);
        let mut rest = steps[0].clone();
        rest["pose"] = Value::Null;
        let lead = if still { 10 } else { 0 };
        steps.splice(0..0, std::iter::repeat_n(rest, lead));
        scene.animators.clear();
        scene.hands.clear();
        scene.ready.clear();
        scene.clearances.clear();
        scene.own_arms = Default::default();
        let mut player = Replica::default();
        let mut turns: Vec<[Quat; 2]> = vec![];
        for (at, state) in steps.iter_mut().enumerate() {
            state["sequence"] = json!(1000 + at);
            player.accept(serde_json::from_value(state.clone()).unwrap());
            let view = View {
                position: Vec3::ZERO,
                direction: Vec3::NEG_Z,
                show_player: false,
            };
            scene.spin(&player, true, 0.02);
            scene.vertices(&player, &world, &view, 70., 0.02);
            let model = &scene.models["wyram:player"];
            let own = scene.own_arms.weapon(model).unwrap_or_default();
            let arm = scene.solids.iter().find(|(role, _)| role == "weapon");
            let arm = arm.map_or(Quat::IDENTITY, |(_, place)| {
                place.to_scale_rotation_translation().1
            });
            turns.push([own, arm]);
        }
        for (who, name) in ["own", "others"].iter().enumerate() {
            let far = |at: usize| {
                let [a, b] = [turns[at - 1][who], turns[at][who]];
                2. * a.dot(b).abs().min(1.).acos().to_degrees()
            };
            for (at, step) in steps.iter().enumerate().take(turns.len() - 1).skip(2) {
                let (before, now, after) = (far(at - 1), far(at), far(at + 1));
                if now > 30. && now > 2.2 * before.max(after) {
                    let pose = step["pose"]["id"].as_str().unwrap_or("-");
                    println!(
                        "snap {now:5.0} {name:6} {} {} {pose} ({before:.0} {now:.0} {after:.0})",
                        shown["name"].as_str().unwrap(),
                        at as i64 - lead as i64
                    );
                }
            }
        }
    }
}
