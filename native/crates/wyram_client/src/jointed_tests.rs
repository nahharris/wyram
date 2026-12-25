//! What a player sees of the shipped dwarves: every check reads their drawn vertices.
use crate::animation::Animator;
use crate::posed::Poses;
use crate::replica::Snapshot;
use crate::rig::{Catalog, Rig, Source};
use glam::{Quat, Vec3};
use serde_json::json;

/// A design pixel, in blocks.
const PIXEL: f32 = 0.125;
const FRAME: f32 = 0.005;

pub fn sources() -> Vec<Source> {
    serde_json::from_str::<Catalog>(include_str!("fixtures/dwarves.json"))
        .unwrap()
        .models
}
fn dwarves() -> Vec<Rig> {
    sources()
        .into_iter()
        .map(|s| Rig::import(s).unwrap())
        .collect()
}
fn standing() -> Snapshot {
    serde_json::from_value(
        json!({"id":"player","x":0.,"y":1.125,"z":0.,"feet":[0.,0.,0.],
        "velocity":[0.,0.,0.],"radius":0.375,"height":1.375,"standing_height":1.375,
        "eye_height":1.125,"yaw":0.,"pitch":0.,"sequence":0,"epoch":1,"unavailable":false,
        "grounded":true,"mode":"idle","posture":"stand"}),
    )
    .unwrap()
}
fn moving(mode: &str, velocity: Vec3) -> Snapshot {
    let mut s = standing();
    s.mode = mode.into();
    s.posture = match mode {
        "sneak" => "crouch",
        "crawl" => "prone",
        _ => "stand",
    }
    .into();
    s.velocity = velocity.to_array();
    s
}
fn acting(kind: &str, elapsed: f32, direction: &str) -> Snapshot {
    let mut s = standing();
    s.action = Some(
        serde_json::from_value(json!({"kind":kind,"phase":"active","elapsed":elapsed,
        "duration":0.35,"local_direction":direction}))
        .unwrap(),
    );
    s
}

/// A character that walks through the world as the client draws it.
struct Actor<'a> {
    rig: &'a Rig,
    animator: Animator,
    time: f32,
    feet: Vec3,
}
impl<'a> Actor<'a> {
    fn new(rig: &'a Rig) -> Self {
        Self {
            rig,
            animator: Animator::default(),
            time: 0.,
            feet: Vec3::ZERO,
        }
    }
    /// The corners of every box after one more frame in this state.
    fn frame(&mut self, state: &mut Snapshot) -> Vec<Vec3> {
        self.time += FRAME;
        self.feet += Vec3::from_array(state.velocity) * FRAME;
        state.sequence = (self.time / 0.02) as u64;
        let age = self.time - state.sequence as f32 * 0.02;
        let pose = self
            .animator
            .sample(self.rig, &Poses::default(), state, FRAME, age);
        self.rig
            .vertices(self.feet, state.yaw, 1.375, &pose)
            .iter()
            .map(|v| Vec3::from_array(v.position))
            .collect()
    }
}
/// The vertices of the first box of the bone with this role.
fn part<'a>(rig: &Rig, role: &str, vertices: &'a [Vec3]) -> &'a [Vec3] {
    let bone = rig.role(role).unwrap();
    let before: usize = rig.source.bones[..bone].iter().map(|b| b.boxes.len()).sum();
    &vertices[before * 36..][..36]
}
/// Which way a box points from its top to its bottom.
fn down(part: &[Vec3]) -> Vec3 {
    // The second and first corner of the front face.
    (part[0] - part[1]).normalize()
}
fn low(vertices: &[Vec3]) -> f32 {
    vertices.iter().map(|v| v.y).fold(f32::INFINITY, f32::min)
}
fn high(vertices: &[Vec3]) -> f32 {
    vertices
        .iter()
        .map(|v| v.y)
        .fold(f32::NEG_INFINITY, f32::max)
}

const FEET: [&str; 2] = ["left_foot", "right_foot"];
const ROLLS: [&str; 4] = ["forward", "back", "left", "right"];
const FORWARD: Vec3 = Vec3::NEG_Z;

#[test]
fn left_parts_and_hands_are_on_the_left_of_a_dwarf() {
    // A dwarf looks toward negative Z, so its right hand is toward positive X.
    for rig in &dwarves() {
        let middle = |bone| rig.origin(bone).x;
        for (side, sign) in [("left", -1.), ("right", 1.)] {
            for part in ["arm", "lower_arm", "leg", "lower_leg", "foot"] {
                let bone = rig.role(&format!("{side}_{part}")).unwrap();
                assert!(middle(bone) * sign > 0.1, "{side}_{part}");
            }
            let hand = &rig.source.attachments[&format!("{side}_hand")];
            let bone = rig.source.bones.iter().position(|b| b.name == *hand);
            assert!(middle(bone.unwrap()) * sign > 0.1, "{side}_hand");
        }
    }
}

#[test]
fn feet_on_the_ground_do_not_slide_in_any_direction() {
    for rig in &dwarves() {
        for (mode, speed) in [
            ("walk", 1.),
            ("walk", 3.2),
            ("walk", 5.),
            ("run", 6.5),
            ("run", 9.),
            ("run", 16.),
            ("sneak", 2.),
        ] {
            for turn in 0..8 {
                let way = Quat::from_rotation_y(turn as f32 * std::f32::consts::FRAC_PI_4);
                let mut state = moving(mode, way * FORWARD * speed);
                state.yaw = speed;
                let mut actor = Actor::new(rig);
                let mut last = actor.frame(&mut state);
                let mut planted = 0;
                for _ in 0..200 {
                    let next = actor.frame(&mut state);
                    for role in FEET {
                        let (a, b) = (part(rig, role, &last), part(rig, role, &next));
                        for (a, b) in a.iter().zip(b) {
                            if a.y.max(b.y) < 1e-4 {
                                planted += 1;
                                // A part of the way the body went; a little is lost as a foot lands.
                                let slip = a.distance(*b) / (speed * FRAME);
                                assert!(slip < 0.04, "{mode} {speed} {turn}: {slip}");
                            }
                        }
                    }
                    last = next;
                }
                assert!(
                    planted > 0,
                    "{mode} {speed} {turn} never touches the ground"
                );
            }
        }
    }
}

#[test]
fn a_walk_always_has_a_foot_on_the_ground_and_a_run_leaps_between_flat_steps() {
    for rig in &dwarves() {
        for (mode, speed, leaps) in [("walk", 5., false), ("run", 9., true), ("sneak", 2., false)] {
            let mut state = moving(mode, FORWARD * speed);
            let mut actor = Actor::new(rig);
            let (mut contact, mut flat, mut airborne) = (0, 0, 0);
            for _ in 0..400 {
                let vertices = actor.frame(&mut state);
                assert!(low(&vertices) > -1e-4, "{mode} sinks");
                airborne += usize::from(low(&vertices) > 0.1 * PIXEL);
                for role in FEET {
                    let foot = part(rig, role, &vertices);
                    contact += usize::from(low(foot) < 1e-4);
                    flat += usize::from(low(foot) < 1e-4 && down(foot).y < -0.999);
                }
            }
            assert_eq!(airborne > 40, leaps, "{mode}: {airborne} frames in the air");
            assert!(airborne < 200, "{mode} floats");
            assert!(
                flat * 2 > contact,
                "{mode}: {flat} of {contact} steps are flat"
            );
        }
    }
}

/// How often one foot comes down in a second, the part of the time with both in the air, and
/// how far the body leans at most.
fn steps(rig: &Rig, speed: f32) -> (f32, f32, f32) {
    let mut state = moving("run", FORWARD * speed);
    let mut actor = Actor::new(rig);
    let (mut landings, mut airborne, mut standing, mut lean) = (0, 0, true, 0_f32);
    for _ in 0..1000 {
        let vertices = actor.frame(&mut state);
        airborne += usize::from(low(&vertices) > 0.1 * PIXEL);
        let stands = low(part(rig, FEET[0], &vertices)) < 0.1 * PIXEL;
        landings += usize::from(stands && !standing);
        let torso = down(part(rig, "torso", &vertices));
        lean = lean.max(torso.angle_between(Vec3::NEG_Y));
        standing = stands;
    }
    (
        landings as f32 / (1000. * FRAME),
        airborne as f32 / 1000.,
        lean,
    )
}
#[test]
fn beyond_a_full_run_the_leaps_grow_and_the_legs_do_not_spin() {
    for rig in &dwarves() {
        let [run, fast, fastest] = [10., 15., 25.].map(|speed| steps(rig, speed));
        assert!(fast.0 < 1.15 * run.0 && fastest.0 < 1.3 * run.0);
        assert!(fast.1 > run.1 && fastest.1 > fast.1);
        assert!(fast.2 > run.2 + 0.04 && fastest.2 > fast.2 + 0.03 && fastest.2 < 0.6);
    }
}

/// The least and greatest angle between two boxes while a character moves for a second.
fn bend(rig: &Rig, mut state: Snapshot, above: &str, below: &str) -> [f32; 2] {
    let mut actor = Actor::new(rig);
    (0..200).fold([f32::MAX, 0.], |[least, most], _| {
        let vertices = actor.frame(&mut state);
        let angle =
            down(part(rig, above, &vertices)).angle_between(down(part(rig, below, &vertices)));
        [least.min(angle), most.max(angle)]
    })
}

#[test]
fn knees_and_elbows_bend_while_moving_and_rest_slightly_bent() {
    for rig in &dwarves() {
        for side in ["left", "right"] {
            let limb = |state, part: &str| {
                let lower = format!("{side}_lower_{part}");
                bend(rig, state, &format!("{side}_{part}"), &lower)
            };
            for (mode, speed, knee, elbow) in [("walk", 5., 1., 0.5), ("run", 9., 1.5, 1.5)] {
                let state = || moving(mode, FORWARD * speed);
                let [least, most] = limb(state(), "leg");
                assert!(least < 0.6 && most > knee, "{mode} knee {least} to {most}");
                let [_, most] = limb(state(), "arm");
                assert!(most > elbow, "{mode} elbow {most}");
            }
            let [least, most] = limb(standing(), "leg");
            assert!(least > 0.05 && most < 0.8, "knee {least} to {most}");
            let [least, most] = limb(standing(), "arm");
            assert!(least > 0.05 && most < 0.5, "elbow {least} to {most}");
        }
    }
}

/// Every state the engine reports, by name.
fn moves() -> Vec<(&'static str, Snapshot)> {
    let airborne = |mut state: Snapshot, rise: f32| {
        state.grounded = false;
        state.velocity[1] = rise;
        state
    };
    let sliding = |way: Vec3| {
        let mut state = acting("slide", 0., "");
        state.velocity = (way * 7.).to_array();
        state
    };
    let mut landing = standing();
    landing.transition = "landing".into();
    let mut all = vec![
        ("idle", standing()),
        ("walk", moving("walk", FORWARD * 5.)),
        ("run", moving("run", FORWARD * 9.)),
        ("sneak", moving("sneak", FORWARD * 2.)),
        ("crawl", moving("crawl", FORWARD * 0.65)),
        ("walk right", moving("walk", Vec3::X * 5.)),
        ("walk left", moving("walk", Vec3::NEG_X * 5.)),
        ("walk back", moving("walk", Vec3::new(3.5, 0., 3.5))),
        ("run right", moving("run", Vec3::X * 9.)),
        ("sneak right", moving("sneak", Vec3::X * 2.)),
        ("crawl right", moving("crawl", Vec3::X * 0.65)),
        ("jump", airborne(standing(), 5.)),
        ("fall", airborne(standing(), -5.)),
        ("landing", landing),
        ("hang", acting("hang", 0., "")),
        ("leap", airborne(moving("run", FORWARD * 10.), 8.)),
        ("leap right", airborne(moving("run", Vec3::X * 10.), 8.)),
        ("plunge", airborne(standing(), -20.)),
        ("slide", sliding(FORWARD)),
        ("slide back", sliding(Vec3::Z)),
        ("slide right", sliding(Vec3::X)),
        ("wall slide", acting("wall_slide", 0., "")),
    ];
    for direction in ROLLS {
        all.push((direction, acting("roll", 0., direction)));
    }
    all
}
/// Lets an action go on for one frame.
fn advance(state: &mut Snapshot) {
    if let Some(action) = &mut state.action {
        action.elapsed += FRAME;
    }
}

#[test]
fn low_postures_fit_under_their_ceilings_wherever_the_character_looks() {
    for rig in &dwarves() {
        for (mode, speed, ceiling) in [("sneak", 2., 10.), ("crawl", 0.65, 7.)] {
            for speed in [0., speed] {
                for look in [-1.5, -0.8, 0., 0.5, 1.5] {
                    let mut state = moving(mode, FORWARD * speed);
                    state.pitch = look;
                    let mut actor = Actor::new(rig);
                    for _ in 0..200 {
                        let top = high(&actor.frame(&mut state)) / PIXEL;
                        assert!(top <= ceiling, "{mode} {speed} {look}: {top} pixels");
                    }
                }
            }
        }
        // A roll fits through a tunnel of one block.
        for direction in ROLLS {
            let mut state = acting("roll", 0., direction);
            let mut actor = Actor::new(rig);
            for _ in 0..70 {
                let top = high(&actor.frame(&mut state)) / PIXEL;
                assert!(
                    top <= 8.25,
                    "roll {direction} {:?}: {top} pixels",
                    state.action
                );
                advance(&mut state);
            }
        }
    }
}

#[test]
fn a_crawl_rests_on_knees_and_hands() {
    for rig in &dwarves() {
        let mut state = moving("crawl", FORWARD * 0.65);
        let mut actor = Actor::new(rig);
        for _ in 0..200 {
            let vertices = actor.frame(&mut state);
            for limb in ["leg", "arm"] {
                let sides = ["left", "right"].map(|side| {
                    let role = format!("{side}_lower_{limb}");
                    let bone = rig.role(&role).unwrap();
                    let boxes = |bones: &[crate::rig::Bone]| {
                        bones.iter().map(|b| b.boxes.len()).sum::<usize>() * 36
                    };
                    let bones = &rig.source.bones;
                    low(&vertices[boxes(&bones[..bone])..boxes(&bones[..=bone])])
                });
                let gap = sides[0].min(sides[1]) / PIXEL;
                assert!(gap < 0.35, "{limb} floats {gap} pixels");
            }
        }
    }
}

#[test]
fn changing_between_any_two_moves_never_snaps_or_sinks() {
    // Both dwarves have the same shape, and there are many pairs.
    let rig = &dwarves()[0];
    std::thread::scope(|scope| {
        for (from, _) in moves() {
            scope.spawn(move || {
                for (to, mut next) in moves() {
                    // A roll has to end before another begins.
                    if ROLLS.contains(&from) && ROLLS.contains(&to) {
                        continue;
                    }
                    let mut state = moves()
                        .into_iter()
                        .find(|(name, _)| *name == from)
                        .unwrap()
                        .1;
                    let mut actor = Actor::new(rig);
                    let mut last: Option<Vec<Vec3>> = None;
                    for frame in 0..80 {
                        let state = if frame < 40 { &mut state } else { &mut next };
                        advance(state);
                        let vertices = actor.frame(state);
                        let hover = (low(&vertices) - actor.feet.y) / PIXEL;
                        assert!(hover < 0.8, "{from} to {to} is {hover} pixels up");
                        assert!(low(&vertices) > actor.feet.y - 1e-3);
                        // The body itself moves; only its shape may not jump.
                        let shape: Vec<_> = vertices.iter().map(|v| *v - actor.feet).collect();
                        if let Some(last) = last.replace(shape.clone()) {
                            let step = last.iter().zip(&shape).map(|(a, b)| a.distance(*b));
                            let step = step.fold(0., f32::max) / PIXEL;
                            assert!(
                                step < 2.,
                                "{from} to {to} jumps {step} pixels in frame {frame} at {}",
                                {
                                    let far: Vec<_> = last
                                        .iter()
                                        .zip(&shape)
                                        .map(|(a, b)| a.distance(*b))
                                        .collect();
                                    let at = far
                                        .iter()
                                        .enumerate()
                                        .max_by(|a, b| a.1.total_cmp(b.1))
                                        .unwrap()
                                        .0;
                                    let mut from = 0;
                                    rig.source
                                        .bones
                                        .iter()
                                        .find(|b| {
                                            from += b.boxes.len() * 36;
                                            from > at
                                        })
                                        .unwrap()
                                        .name
                                        .clone()
                                }
                            );
                        }
                    }
                }
            });
        }
    });
}

const JOINTS: [&str; 6] = [
    "left_lower_arm",
    "right_lower_arm",
    "left_lower_leg",
    "right_lower_leg",
    "left_foot",
    "right_foot",
];
/// The player's body after taking these roles away; the bones stay.
fn without(roles: &[&str]) -> Rig {
    let mut source = sources().remove(0);
    for bone in &mut source.bones {
        if roles.contains(&bone.role.as_str()) {
            bone.role.clear();
        }
    }
    Rig::import(source).unwrap()
}

#[test]
fn a_body_without_some_roles_still_stands_on_the_ground_in_every_move() {
    let some = (0..64).map(|set| {
        (0..6)
            .filter(|i| set >> i & 1 == 1)
            .map(|i| JOINTS[i])
            .collect()
    });
    let others = ["root", "hips", "torso", "head", "left_arm", "right_leg"].map(|role| vec![role]);
    let limbs = vec!["left_arm", "right_arm", "left_leg", "right_leg"];
    for roles in some.chain(others).chain([limbs]) {
        let rig = without(&roles);
        for (name, mut state) in moves() {
            let mut actor = Actor::new(&rig);
            for _ in 0..12 {
                advance(&mut state);
                let vertices = actor.frame(&mut state);
                let hover = (low(&vertices) - actor.feet.y) / PIXEL;
                assert!(vertices.iter().all(|v| v.is_finite()), "{name} {roles:?}");
                assert!((-0.01..6.).contains(&hover), "{name} {roles:?}: {hover}");
            }
        }
    }
}

#[test]
fn a_body_with_straight_legs_steps_as_ever_and_may_still_bend_its_elbows() {
    let straight = without(&JOINTS);
    let elbows = without(&JOINTS[2..]);
    for (mode, speed) in [("walk", 5.), ("run", 9.)] {
        let run = |rig| {
            let mut state = moving(mode, FORWARD * speed);
            let mut actor = Actor::new(rig);
            (0..40).map(|_| actor.frame(&mut state)).last().unwrap()
        };
        let (plain, bent) = (run(&straight), run(&elbows));
        let bone = |name: &str| {
            elbows
                .source
                .bones
                .iter()
                .position(|b| b.name == name)
                .unwrap()
        };
        let at = |name| {
            let before = &elbows.source.bones[..bone(name)];
            before.iter().map(|b| b.boxes.len()).sum::<usize>() * 36
        };
        // Straight legs swing as one piece, down to the boots.
        let legs = at("hero_leg_l")..;
        assert_eq!(plain[legs.clone()], bent[legs]);
        let box_at = |vertices: &[Vec3], name| down(&vertices[at(name)..][..36]);
        let boot = box_at(&plain, "hero_foot_l").angle_between(box_at(&plain, "hero_leg_l"));
        assert!(boot < 1e-3);
        for (vertices, bends) in [(&plain, false), (&bent, true)] {
            let elbow =
                box_at(vertices, "hero_arm_l").angle_between(box_at(vertices, "hero_forearm_l"));
            assert_eq!(elbow > 0.2, bends, "{mode}: {elbow}");
        }
    }
}

#[test]
fn a_leg_of_any_proportions_gives_a_finite_pose() {
    for (thigh, shin) in [
        (0.0011, 0.35),
        (0.27, 0.0011),
        (0.0011, 0.0011),
        (0.01, 0.2),
    ] {
        let mut source = sources().remove(0);
        for bone in &mut source.bones {
            if bone.role.ends_with("lower_leg") {
                bone.pivot[1] = -thigh;
            } else if bone.role.ends_with("foot") {
                bone.pivot[1] = -shin;
            }
        }
        let rig = Rig::import(source).unwrap();
        for (name, mut state) in moves() {
            let mut actor = Actor::new(&rig);
            for _ in 0..20 {
                let vertices = actor.frame(&mut state);
                assert!(
                    vertices.iter().all(|v| v.is_finite()),
                    "{name} {thigh} {shin}"
                );
            }
        }
    }
}

#[test]
fn a_character_breathes_while_its_feet_stay_put() {
    for rig in &dwarves() {
        let mut actor = Actor::new(rig);
        let first = actor.frame(&mut standing());
        let mut most: f32 = 0.;
        for _ in 0..600 {
            let next = actor.frame(&mut standing());
            for role in FEET {
                for (a, b) in part(rig, role, &first).iter().zip(part(rig, role, &next)) {
                    assert!(a.distance(*b) < 0.01 * PIXEL);
                }
            }
            most = most.max((high(&next) - high(&first)).abs() / PIXEL);
        }
        assert!((0.02..0.2).contains(&most), "{most} pixels");
    }
}

#[test]
fn arms_open_only_in_a_fall_that_lasts_longer_than_a_jump() {
    for rig in &dwarves() {
        let width = |vertices: &[Vec3]| {
            let hand = part(rig, "left_lower_arm", vertices);
            hand.iter().map(|v| v.x.abs()).fold(0., f32::max) / PIXEL
        };
        let mut actor = Actor::new(rig);
        for _ in 0..40 {
            actor.frame(&mut standing());
        }
        let mut air = |rise: f32, seconds: f32| {
            let mut state = standing();
            state.grounded = false;
            state.velocity[1] = rise;
            (0..(seconds / FRAME) as usize)
                .map(|_| width(&actor.frame(&mut state)))
                .fold(0., f32::max)
        };
        let up = air(5., 0.35);
        let down = air(-5., 0.4);
        assert!(down < 4.8, "a jump opens the arms to {down} pixels ({up})");
        let long = air(-15., 0.6);
        assert!(long > 5.5, "a long fall opens the arms to {long} pixels");
        // The next fall starts over.
        air(5., 0.35);
        let again = air(-5., 0.4);
        assert!(again < 4.8, "the next jump opens the arms to {again}");
    }
}

/// Every way to go that keys allow, from ahead over the right to the back and the left.
fn ways() -> impl Iterator<Item = Vec3> {
    (0..8).map(|turn| Quat::from_rotation_y(-turn as f32 * std::f32::consts::FRAC_PI_4) * FORWARD)
}
/// How deep two boxes are inside each other, in pixels, or how far apart they are if negative.
fn inside(a: &[Vec3], b: &[Vec3]) -> f32 {
    let edges = |part: &[Vec3]| [part[1] - part[0], part[2] - part[1], part[6] - part[0]];
    let (a_edges, b_edges) = (edges(a), edges(b));
    let mut axes: Vec<Vec3> = a_edges.iter().chain(&b_edges).copied().collect();
    for a in a_edges {
        axes.extend(b_edges.map(|b| a.cross(b)));
    }
    let mut least = f32::INFINITY;
    for axis in axes.iter().filter_map(|axis| axis.try_normalize()) {
        let span = |part: &[Vec3]| {
            part.iter().fold([f32::MAX, f32::MIN], |[low, high], v| {
                let at = v.dot(axis);
                [low.min(at), high.max(at)]
            })
        };
        let ([a_low, a_high], [b_low, b_high]) = (span(a), span(b));
        least = least.min((a_high - b_low).min(b_high - a_low));
    }
    least / PIXEL
}

#[test]
fn boots_never_pass_through_each_other_whichever_way_a_character_goes() {
    for rig in &dwarves() {
        for (mode, speeds) in [
            ("walk", &[1., 3.2, 5.][..]),
            ("run", &[6.5, 10., 16.]),
            ("sneak", &[1., 2.]),
        ] {
            for speed in speeds {
                for way in ways() {
                    let mut state = moving(mode, way * *speed);
                    let mut actor = Actor::new(rig);
                    for _ in 0..200 {
                        let vertices = actor.frame(&mut state);
                        let [left, right] = FEET.map(|role| part(rig, role, &vertices));
                        let deep = inside(left, right);
                        assert!(deep < 0.02, "{mode} {speed} {way}: {deep} pixels");
                    }
                }
            }
        }
    }
}

#[test]
fn legs_point_along_the_way_while_the_head_looks_ahead() {
    for rig in &dwarves() {
        for (mode, speed) in [("walk", 5.), ("run", 10.), ("sneak", 2.)] {
            for way in ways() {
                let mut state = moving(mode, way * speed);
                let mut actor = Actor::new(rig);
                for _ in 0..200 {
                    let vertices = actor.frame(&mut state);
                    // The toes point along the way, or against it on the way back.
                    let front = |role| {
                        let boxed = part(rig, role, &vertices);
                        (boxed[0] - boxed[6]).with_y(0.).normalize()
                    };
                    let head = front("head");
                    assert!(
                        head.angle_between(FORWARD) < 0.15,
                        "{mode} {way}: head {head}"
                    );
                    let belt = front("hips");
                    let ahead = if way.z > 0.1 { -way } else { way };
                    for role in FEET {
                        let off = front(role).angle_between(ahead);
                        assert!(off < 0.35, "{mode} {way}: {role} {off} off");
                    }
                    // The spine shares the turn, so that nothing is wrung around.
                    let chest = front("torso");
                    assert!(chest.angle_between(belt) < 1.1 && chest.angle_between(head) < 1.1);
                }
            }
        }
    }
}

#[test]
fn knees_and_hands_on_the_ground_do_not_slide_in_a_crawl() {
    for rig in &dwarves() {
        for way in ways() {
            let mut state = moving("crawl", way * 0.65);
            let mut actor = Actor::new(rig);
            let mut last = actor.frame(&mut state);
            let mut moved = [0.; 4];
            let mut held = [0; 4];
            for _ in 0..400 {
                let next = actor.frame(&mut state);
                let limbs = [
                    "left_lower_leg",
                    "right_lower_leg",
                    "left_lower_arm",
                    "right_lower_arm",
                ];
                for (i, role) in limbs.into_iter().enumerate() {
                    // The palm is the second box of a forearm.
                    let limb = |vertices: &[Vec3]| {
                        let bone = rig.role(role).unwrap();
                        let before = rig.source.bones[..bone].iter().map(|b| b.boxes.len());
                        let own = rig.source.bones[bone].boxes.len();
                        let from = before.sum::<usize>() + own - 1;
                        vertices[from * 36..][..36].to_vec()
                    };
                    let (a, b) = (limb(&last), limb(&next));
                    for (a, b) in a.iter().zip(&b) {
                        if a.y.max(b.y) < 0.02 * PIXEL {
                            held[i] += 1;
                            moved[i] += a.distance(*b) / (0.65 * FRAME);
                        }
                    }
                }
                last = next;
            }
            for (moved, held) in moved.into_iter().zip(held) {
                assert!(held > 100, "{way}: a limb never holds on to the ground");
                let slip = moved / held as f32;
                assert!(slip < 0.2, "{way}: {slip} of the way");
            }
        }
    }
}

#[test]
fn a_landing_bends_the_knees_and_a_runner_keeps_running() {
    for rig in &dwarves() {
        let drop = |velocity: Vec3| {
            let mut actor = Actor::new(rig);
            let mut air = moving(
                if velocity == Vec3::ZERO {
                    "walk"
                } else {
                    "run"
                },
                velocity,
            );
            air.grounded = false;
            air.velocity[1] = -10.;
            for _ in 0..60 {
                actor.frame(&mut air);
            }
            let mut ground = moving("run", velocity);
            ground.transition = "landing".into();
            let mut strides = 0;
            let mut stood = [true; 2];
            let tops: Vec<_> = (0..100)
                .map(|frame| {
                    if frame == 16 {
                        ground.transition = "move".into();
                    }
                    let vertices = actor.frame(&mut ground);
                    for (role, stood) in FEET.into_iter().zip(&mut stood) {
                        let stands = low(part(rig, role, &vertices)) - actor.feet.y < 0.1 * PIXEL;
                        strides += usize::from(stands && !*stood);
                        *stood = stands;
                    }
                    (high(&vertices) - actor.feet.y) / PIXEL
                })
                .collect();
            (
                tops[10..40].iter().copied().fold(f32::MAX, f32::min),
                tops[99],
                strides,
            )
        };
        let (lowest, end, _) = drop(Vec3::ZERO);
        assert!(end - lowest > 0.5, "sinks {} pixels", end - lowest);
        let (_, _, strides) = drop(FORWARD * 10.);
        assert!(
            strides >= 2,
            "the legs stop after a landing: {strides} steps"
        );
    }
}
