//! What a player sees of poses that plugins define: every check reads drawn vertices.
use super::*;
use crate::animation::Animator;
use crate::rig::{Catalog, Cuboid, Held};
use glam::Mat4;
use serde_json::{Value, json};

const FRAME: f32 = 0.005;
const FORWARD: Vec3 = Vec3::NEG_Z;

fn dwarf() -> Rig {
    without(&[])
}
/// The player's body after taking these roles away; the bones stay.
fn without(roles: &[&str]) -> Rig {
    let text = include_str!("fixtures/dwarves.json");
    let mut source = serde_json::from_str::<Catalog>(text)
        .unwrap()
        .models
        .remove(0);
    for bone in &mut source.bones {
        if roles.contains(&bone.role.as_str()) {
            bone.role.clear();
        }
    }
    Rig::import(source).unwrap()
}
const BENDS: [&str; 6] = [
    "left_lower_arm",
    "right_lower_arm",
    "left_lower_leg",
    "right_lower_leg",
    "left_foot",
    "right_foot",
];
/// A pose with everything a plugin would leave out filled in, as the engine sends it.
fn source(id: &str, changes: Value) -> Value {
    let mut pose = json!({"id":id,"loop":null,"length":1.0,"touching":"ground","look":"head",
        "blend":0.12,"frames":[{"at":0.0,"joints":{"head":[0,0,0]}}]});
    for (key, value) in changes.as_object().unwrap() {
        pose[key] = value.clone();
    }
    pose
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

/// A character that the client draws while the engine names its pose.
struct Actor<'a> {
    rig: &'a Rig,
    poses: Poses,
    animator: Animator,
    state: Snapshot,
    time: f32,
    feet: Vec3,
    /// When the pose began.
    since: f32,
}
impl<'a> Actor<'a> {
    fn new(rig: &'a Rig, poses: Vec<Value>) -> Self {
        Self {
            rig,
            poses: Poses::import(poses),
            animator: Animator::default(),
            state: standing(),
            time: 0.,
            feet: Vec3::ZERO,
            since: 0.,
        }
    }
    fn show(&mut self, id: &str, seconds: Option<f32>) {
        self.since = self.time;
        self.state.pose = Some(crate::replica::ShownPose {
            id: id.into(),
            elapsed: 0.,
            seconds,
            part: None,
        });
    }
    /// The corners of every box after one more frame.
    fn frame(&mut self) -> Vec<Vec3> {
        self.time += FRAME;
        self.feet += Vec3::from_array(self.state.velocity) * FRAME;
        self.state.sequence = (self.time / 0.02) as u64;
        let sent = self.state.sequence as f32 * 0.02;
        if let Some(pose) = &mut self.state.pose {
            pose.elapsed = (sent - self.since).max(0.);
        }
        let (rig, state) = (self.rig, &self.state);
        let height = state.standing_height.unwrap();
        let pose = self
            .animator
            .sample(rig, &self.poses, state, FRAME, self.time - sent);
        rig.vertices(self.feet, self.animator.yaw(), height, &pose)
            .iter()
            .map(|v| Vec3::from_array(v.position))
            .collect()
    }
    fn after(&mut self, seconds: f32) -> Vec<Vec3> {
        let frames = (seconds / FRAME).round() as usize;
        (0..frames).map(|_| self.frame()).last().unwrap()
    }
}
/// The vertices of the first box of the bone with this role, or this name.
fn part<'a>(rig: &Rig, role: &str, vertices: &'a [Vec3]) -> &'a [Vec3] {
    let mut bones = rig.source.bones.iter();
    let bone = bones
        .position(|b| b.role == role || b.name == role)
        .unwrap();
    let before: usize = rig.source.bones[..bone].iter().map(|b| b.boxes.len()).sum();
    &vertices[before * 36..][..36]
}
/// Which way a box points from its top to its bottom.
fn down(part: &[Vec3]) -> Vec3 {
    (part[0] - part[1]).normalize()
}
fn middle(part: &[Vec3]) -> Vec3 {
    part.iter().sum::<Vec3>() / part.len() as f32
}
fn low(vertices: &[Vec3]) -> f32 {
    vertices.iter().map(|v| v.y).fold(f32::INFINITY, f32::min)
}
fn high(vertices: &[Vec3]) -> f32 {
    -vertices.iter().map(|v| -v.y).fold(f32::INFINITY, f32::min)
}
fn apart(a: &[Vec3], b: &[Vec3]) -> f32 {
    a.iter()
        .zip(b)
        .map(|(a, b)| a.distance(*b))
        .fold(0., f32::max)
}

#[test]
fn a_held_pose_turns_each_joint_the_way_the_guide_says() {
    let rig = dwarf();
    let pose = source(
        "game:point",
        json!({"frames":[{"at":0.0,"joints":{"left_arm":[90,0,0],"left_lower_arm":[45,0,0],
            "right_arm":[0,60,0],"right_leg":[30,0,0],"right_lower_leg":[-90,0,0],
            "right_foot":[0,0,40],"torso":[20,0,0],"head":[-20,30,0]}}]}),
    );
    let mut actor = Actor::new(&rig, vec![pose]);
    actor.show("game:point", None);
    let vertices = actor.after(0.3);
    let points = |role| down(part(&rig, role, &vertices));
    let near =
        |a: Vec3, b: [f32; 3]| assert!(a.abs_diff_eq(Vec3::from_array(b), 0.02), "{a} {b:?}");
    // Leaning forward by 20 degrees takes the arms along, which hang from the torso.
    near(points("torso"), [0., -0.94, 0.34]);
    near(points("left_arm"), [0., -0.34, -0.94]);
    near(points("left_lower_arm"), [0., 0.42, -0.91]);
    // The character looks toward negative Z, so its right is positive X.
    near(points("right_arm"), [0.87, -0.47, 0.17]);
    near(points("right_leg"), [0., -0.87, -0.5]);
    near(points("right_lower_leg"), [0., -0.5, 0.87]);
    // The head is upright again and leans to its right.
    near(points("head"), [-0.5, -0.87, 0.]);
    // Nobody lists the left leg, so it rests.
    near(points("left_lower_leg"), [0., -1., 0.]);
}

#[test]
fn a_pose_that_plays_once_goes_through_its_frames_and_holds_the_end() {
    let rig = dwarf();
    let pose = || {
        source(
            "game:raise",
            json!({"length":0.4,"frames":[{"at":0.0,"joints":{"left_arm":[0,0,0]}},
            {"at":0.5,"joints":{"left_arm":[90,0,0]}},{"at":1.0,"joints":{"left_arm":[150,0,0]}}]}),
        )
    };
    let angle = |vertices: &[Vec3]| {
        let arm = down(part(&rig, "left_arm", vertices));
        (-arm.z).atan2(-arm.y).to_degrees()
    };
    for (seconds, length) in [(None, 0.4), (Some(0.8), 0.8)] {
        let mut actor = Actor::new(&rig, vec![pose()]);
        actor.frame();
        actor.show("game:raise", seconds);
        let half = angle(&actor.after(length * 0.5));
        assert!((half - 90.).abs() < 8., "{half}");
        let angles: Vec<_> = (0..100).map(|_| angle(&actor.frame())).collect();
        assert!(angles.is_sorted(), "it never goes back or past the end");
        assert!((angles[99] - 150.).abs() < 0.1, "{}", angles[99]);
        // The same pose begins again.
        actor.show("game:raise", seconds);
        let again = angle(&actor.after(length * 0.5));
        assert!((again - 90.).abs() < 8., "{again}");
    }
}

#[test]
fn a_pose_can_leave_the_joints_it_does_not_list_to_the_standard_one() {
    let rig = dwarf();
    let raise = |others: &str| {
        let frames = json!([{"at":0.0,"joints":{"right_arm":[90,0,0],"right_lower_arm":[0,0,0]}}]);
        source("game:raise", json!({"others":others,"frames":frames}))
    };
    let run = |others: Option<&str>| {
        let mut actor = Actor::new(&rig, vec![raise(others.unwrap_or("rest"))]);
        actor.state.mode = "run".into();
        actor.state.velocity = [0., 0., -9.];
        actor.after(0.5);
        if others.is_some() {
            actor.show("game:raise", None);
        }
        // The change into the pose takes a moment.
        actor.after(0.15);
        (0..60).map(|_| actor.frame()).collect::<Vec<_>>()
    };
    let (standard, moving, resting) = (run(None), run(Some("move")), run(Some("rest")));
    for role in ["left_arm", "left_leg", "right_lower_leg", "head"] {
        let same = |a: &[Vec<Vec3>], b: &[Vec<Vec3>]| {
            let gaps = a.iter().zip(b);
            gaps.map(|(a, b)| apart(part(&rig, role, a), part(&rig, role, b)))
                .fold(0., f32::max)
        };
        assert!(same(&moving, &standard) < 0.01, "{role}");
        assert!(role == "head" || same(&resting, &standard) > 0.1, "{role}");
    }
    let arm = |frames: &[Vec<Vec3>]| down(part(&rig, "right_arm", &frames[59]));
    // The body leans into the run, and the arm goes with it.
    assert!(arm(&moving).z < -0.9, "{}", arm(&moving));
}

#[test]
fn a_pose_nobody_knows_or_a_body_can_not_show_leaves_the_standard_one() {
    let poses = || {
        vec![source(
            "game:wave",
            json!({"frames":[{"at":0.0,"joints":{"left_foot":[40,0,0]}}]}),
        )]
    };
    let rig = without(&["left_foot"]);
    for id in ["", "game:nothing", "game:wave"] {
        for (mode, speed) in [("idle", 0.), ("run", 9.)] {
            let run = |id: Option<&str>| {
                let mut actor = Actor::new(&rig, poses());
                actor.state.mode = mode.into();
                actor.state.velocity = [0., 0., -speed];
                if let Some(id) = id {
                    actor.show(id, None);
                }
                actor.after(0.5)
            };
            assert_eq!(run(Some(id)), run(None), "{id} {mode}");
        }
    }
}

/// The creature of the packaged test plugin, and its pose below a ceiling.
fn gecko() -> (Rig, Vec<Value>) {
    let text = include_str!("fixtures/gecko.json");
    let mut catalog: Catalog = serde_json::from_str(text).unwrap();
    let rig = Rig::import(catalog.models.remove(0)).unwrap();
    (rig, catalog.poses)
}
const PAWS: [&str; 4] = ["left_arm", "right_arm", "left_leg", "right_leg"];

#[test]
fn a_gecko_below_a_ceiling_walks_on_it_without_slipping() {
    let (rig, poses) = gecko();
    let mut actor = Actor::new(&rig, poses);
    actor.state.height = 0.6;
    actor.state.standing_height = Some(0.6);
    actor.state.grounded = false;
    actor.state.yaw = 0.7;
    let ahead = glam::Quat::from_rotation_y(-0.7) * FORWARD;
    actor.state.velocity = (ahead * 2.).to_array();
    actor.show("test_creature:cling", None);
    let mut before = actor.after(0.5);
    // Upside down, with its head in front.
    let back = down(part(&rig, "torso", &before));
    assert!(back.y > 0.9, "{back}");
    let head = middle(part(&rig, "head", &before)) - middle(part(&rig, "hips", &before));
    assert!(head.dot(ahead) > 0.3, "{head}");

    let (mut held, mut slips) = ([0; 4], Vec::new());
    for _ in 0..400 {
        let now = actor.frame();
        assert!((high(&now) - 0.6).abs() < 1e-3, "a paw is on the ceiling");
        for (i, paw) in PAWS.iter().enumerate() {
            let (old, new) = (part(&rig, paw, &before), part(&rig, paw, &now));
            // Below its highest corner is what the ceiling holds.
            let sole = |paw: &[Vec3]| middle(paw) + down(paw) * 0.17;
            if high(old) > 0.585 && high(new) > 0.585 {
                held[i] += 1;
                slips.push((sole(new) - sole(old)).dot(ahead));
            }
        }
        before = now;
    }
    assert!(held.iter().all(|frames| *frames > 160), "{held:?}");
    let slip = slips.iter().map(|s| s.abs()).sum::<f32>() / slips.len() as f32;
    // The body moves 0.01 blocks in a frame.
    assert!(slip < 0.0025, "{slip}");
}

#[test]
fn a_loop_over_distance_runs_with_the_body_and_backward_too() {
    let rig = dwarf();
    let shuffle = |way: &str| {
        let frames = json!([{"at":0.0,"joints":{"left_leg":[0,0,0]}},
            {"at":0.5,"joints":{"left_leg":[0,40,0]}}]);
        source(
            "game:shuffle",
            json!({"loop":way,"length":0.8,"frames":frames}),
        )
    };
    let wide = |vertices: &[Vec3]| {
        let leg = down(part(&rig, "left_leg", vertices));
        leg.dot(glam::Quat::from_rotation_y(-1.) * Vec3::NEG_X)
            .asin()
            .to_degrees()
    };
    let turned = |local: Vec3| (glam::Quat::from_rotation_y(-1.) * local).to_array();
    // The way it follows, and one along which it does not go on.
    for (way, along, across) in [
        ("blocks_right", Vec3::X, Some(Vec3::Z)),
        ("blocks_forward", FORWARD, Some(Vec3::X)),
        ("blocks", Vec3::X, None),
    ] {
        let mut actor = Actor::new(&rig, vec![shuffle(way)]);
        actor.state.yaw = 1.;
        actor.show("game:shuffle", None);
        actor.after(0.3);
        actor.state.velocity = turned(along * 2.);
        let half = wide(&actor.after(0.2));
        assert!((half - 40.).abs() < 1., "{way} {half}");
        if let Some(across) = across {
            actor.state.velocity = turned(across * 2.);
            let same = wide(&actor.after(0.2));
            assert!((same - half).abs() < 0.1, "{way} {same}");
        }
        actor.state.velocity = turned(along * 2.);
        let quarter = wide(&actor.after(0.05));
        actor.state.velocity = turned(along * -2.);
        let back = wide(&actor.after(0.05));
        assert!(quarter < 37., "{way} {quarter}");
        // Only a way with a direction leads back.
        let expected = if way == "blocks" { 20. } else { 40. };
        assert!((back - expected).abs() < 1., "{way} {back}");
        actor.state.velocity = [0.; 3];
        assert_eq!(wide(&actor.after(0.3)), wide(&actor.frame()), "{way}");
    }
}

#[test]
fn a_loop_over_time_goes_around_smoothly() {
    let rig = dwarf();
    let pose = source(
        "game:stroke",
        json!({"loop":"seconds","length":0.8,"touching":"nothing","frames":[
            {"at":0.1,"joints":{"right_arm":[0,20,0]}},{"at":0.4,"joints":{"right_arm":[120,40,0]}},
            {"at":0.7,"joints":{"right_arm":[60,80,0]}}]}),
    );
    let mut actor = Actor::new(&rig, vec![pose]);
    actor.show("game:stroke", None);
    actor.after(0.3);
    let hand = |vertices: &[Vec3]| down(part(&rig, "right_arm", vertices));
    let hands: Vec<_> = (0..480).map(|_| hand(&actor.frame())).collect();
    let steps: Vec<_> = hands.windows(2).map(|h| h[1] - h[0]).collect();
    assert!(steps.iter().all(|step| step.length() < 0.06));
    for step in steps.windows(2) {
        assert!((step[1] - step[0]).length() < 0.012, "{step:?}");
    }
    // 160 frames are one round.
    assert!(apart(&hands[..320], &hands[160..]) < 0.01);
}

#[test]
fn a_landing_bends_the_knees_and_leaves_the_feet_where_they_are() {
    let rig = dwarf();
    let pose = source(
        "game:land",
        json!({"length":0.5,"touching":"feet","frames":[
            {"at":0.0,"joints":{"left_leg":[0,0,0],"left_lower_leg":[0,0,0],"left_foot":[0,0,0],
                "right_leg":[0,0,0],"right_lower_leg":[0,0,0],"right_foot":[0,0,0]}},
            {"at":0.3,"joints":{"left_leg":[70,0,0],"left_lower_leg":[-110,0,0],"left_foot":[40,0,0],
                "right_leg":[70,0,0],"right_lower_leg":[-110,0,0],"right_foot":[40,0,0],"torso":[35,0,0]}},
            {"at":1.0,"joints":{"left_leg":[0,0,0],"left_lower_leg":[0,0,0],"left_foot":[0,0,0],
                "right_leg":[0,0,0],"right_lower_leg":[0,0,0],"right_foot":[0,0,0],"torso":[0,0,0]}}]}),
    );
    let mut actor = Actor::new(&rig, vec![pose]);
    let start = actor.after(0.2);
    actor.show("game:land", None);
    let mut lowest = f32::INFINITY;
    for _ in 0..110 {
        let now = actor.frame();
        for foot in ["left_foot", "right_foot"] {
            let moved = apart(part(&rig, foot, &start), part(&rig, foot, &now));
            assert!(moved < 0.06, "{foot} {moved}");
        }
        assert!(low(&now).abs() < 1e-3);
        lowest = lowest.min(middle(part(&rig, "hips", &now)).y);
    }
    let hips = middle(part(&rig, "hips", &start)).y;
    assert!(lowest < hips - 0.12, "{lowest} {hips}");
}

#[test]
fn a_dive_points_the_whole_body_along_the_look() {
    let rig = dwarf();
    let pose = source(
        "game:dive",
        json!({"look":"body","touching":"nothing","frames":[{"at":0.0,
            "joints":{"root":[90,0,0],"left_arm":[175,0,0],"right_arm":[175,0,0]}}]}),
    );
    for pitch in [-1.2_f32, -0.4, 0., 0.8] {
        let mut actor = Actor::new(&rig, vec![pose.clone()]);
        actor.state.pitch = pitch;
        actor.state.grounded = false;
        actor.show("game:dive", None);
        let vertices = actor.after(0.4);
        let look = Vec3::new(0., pitch.sin(), -pitch.cos());
        for role in ["torso", "left_leg", "right_lower_leg"] {
            let up = -down(part(&rig, role, &vertices));
            assert!(up.dot(look) > 0.999, "{role} {pitch} {up}");
        }
        assert!(down(part(&rig, "left_lower_arm", &vertices)).dot(look) > 0.99);
        // It turns around its middle, which stays in the middle of its box.
        let hips = middle(part(&rig, "hips", &vertices));
        assert!(hips.distance(Vec3::Y * 0.6875) < 0.35, "{hips}");
    }
}

#[test]
fn a_head_follows_the_look_only_as_far_as_the_neck_turns() {
    let rig = dwarf();
    // Lying on its front, with the head back so that it looks ahead.
    let pose = |look: &str| {
        let joints = json!({"root":[95,0,0],"head":[-95,0,0]});
        source(
            "game:flat",
            json!({"look":look,"frames":[{"at":0.0,"joints":joints}]}),
        )
    };
    let mut actor = Actor::new(&rig, vec![pose("head")]);
    actor.show("game:flat", None);
    let mut face = |pitch: f32, seconds: f32| {
        actor.state.pitch = pitch;
        let vertices = actor.after(seconds);
        let up = -down(part(&rig, "head", &vertices));
        // The face is a quarter turn in front of the crown.
        up.z.atan2(up.y)
    };
    for pitch in [0., -1.] {
        let face = face(pitch, 0.4);
        assert!((face - pitch).abs() < 0.01, "{face} {pitch}");
    }
    // All the way up is too far, and it does not flip over there.
    let mut last = face(0., 0.4);
    for pitch in 0..155 {
        let next = face(pitch as f32 * 0.01, FRAME);
        assert!(
            (-0.001..0.011).contains(&(next - last)),
            "{pitch}: {last} {next}"
        );
        last = next;
    }
    assert!((0.05..0.3).contains(&last), "{last}");

    let mut actor = Actor::new(&rig, vec![pose("none")]);
    actor.state.pitch = 1.;
    actor.show("game:flat", None);
    let head = down(part(&rig, "head", &actor.after(0.4)));
    assert!(head.abs_diff_eq(Vec3::NEG_Y, 0.01), "{head}");
}

/// Poses that are as different as can be.
fn wild() -> Vec<Value> {
    vec![
        source(
            "game:over",
            json!({"touching":"ceiling","blend":0.3,"look":"none","frames":[
            {"at":0.0,"joints":{"root":[0,180,0],"left_arm":[170,0,0],"right_leg":[-30,20,0]}}]}),
        ),
        source(
            "game:flip",
            json!({"length":0.4,"touching":"nothing","look":"none","frames":[
            {"at":0.0,"joints":{"root":[0,0,0],"left_leg":[0,0,0],"left_lower_leg":[0,0,0]}},
            {"at":0.5,"joints":{"left_leg":[120,0,0],"left_lower_leg":[-130,0,0]}},
            {"at":1.0,"joints":{"root":[360,0,0],"left_leg":[0,0,0],"left_lower_leg":[0,0,0]}}]}),
        ),
        source(
            "game:hang",
            json!({"touching":"nothing","frames":[
            {"at":0.0,"joints":{"left_arm":[179,0,0],"right_arm":[181,0,0],"torso":[-5,0,0]}}]}),
        ),
        source(
            "game:dive",
            json!({"look":"body","touching":"nothing","frames":[
            {"at":0.0,"joints":{"root":[90,0,0],"left_arm":[175,0,0],"right_arm":[185,0,0]}}]}),
        ),
        source(
            "game:swim",
            json!({"loop":"blocks","length":1.2,"touching":"nothing","frames":[
            {"at":0.0,"joints":{"root":[80,0,0],"left_arm":[170,0,0],"left_leg":[20,0,0]}},
            {"at":0.5,"joints":{"left_arm":[10,40,0],"left_leg":[-20,0,0]}}]}),
        ),
    ]
}

#[test]
fn no_change_from_or_to_a_pose_ever_snaps() {
    let whole = dwarf();
    let straight = without(&BENDS);
    let ids = ["", "over", "flip", "hang", "dive", "swim"];
    for rig in [&whole, &straight] {
        // The long wait lets a change finish; the short ones interrupt it.
        for wait in [0.03, 0.07, 0.5] {
            let mut actor = Actor::new(rig, wild());
            actor.state.pitch = 0.6;
            let mut before = actor.after(0.3);
            for (step, at) in (0..ids.len() * ids.len()).enumerate() {
                // Every pose follows every other one, and itself.
                let [from, to] = [at / ids.len(), at % ids.len()];
                for (turn, id) in [ids[from], ids[to]].into_iter().enumerate() {
                    if id.is_empty() {
                        actor.state.pose = None;
                    } else {
                        actor.show(&format!("game:{id}"), None);
                    }
                    let moving = (step + turn) % 2 == 0;
                    actor.state.mode = if moving { "run" } else { "idle" }.into();
                    actor.state.velocity = [0., 0., if moving { -6. } else { 0. }];
                    actor.state.height = if moving { 1.375 } else { 0.75 };
                    for _ in 0..(wait / FRAME) as usize {
                        let now = actor.frame();
                        let far = apart(&before, &now);
                        assert!(
                            far < 0.33,
                            "{} to {} after {wait}: {far}",
                            ids[from],
                            ids[to]
                        );
                        before = now;
                    }
                }
            }
        }
    }
}

#[test]
fn bodies_without_elbows_and_knees_point_their_limbs_to_the_same_places() {
    let crouch = source(
        "game:crouch",
        json!({"frames":[{"at":0.0,"joints":{"left_leg":[80,0,0],"left_lower_leg":[-120,0,0],
            "right_leg":[80,0,0],"right_lower_leg":[-120,0,0],
            "left_arm":[40,0,0],"left_lower_arm":[60,0,0]}}]}),
    );
    let pointing = |rig: &Rig, role| {
        let mut actor = Actor::new(rig, vec![crouch.clone()]);
        actor.show("game:crouch", None);
        let vertices = actor.after(0.4);
        assert!(low(&vertices).abs() < 1e-3);
        let way = down(part(rig, role, &vertices));
        (-way.z).atan2(-way.y).to_degrees()
    };
    let straight = without(&BENDS);
    // Halfway between the upper and the lower part, where a foot or a hand would be.
    assert!((pointing(&straight, "right_leg") - 20.).abs() < 0.1);
    assert!((pointing(&straight, "left_arm") - 70.).abs() < 0.1);
    assert!((pointing(&dwarf(), "right_leg") - 80.).abs() < 0.1);
    // Without hips and a torso the limbs still turn as if they were there.
    let loose = without(&["hips", "torso"]);
    assert!((pointing(&loose, "right_leg") - 80.).abs() < 0.1);
}

#[test]
fn a_wrong_pose_is_left_out_with_a_reason_and_the_others_stay() {
    let frames = |at: &[f32]| {
        let frames = at
            .iter()
            .map(|at| json!({"at":at,"joints":{"head":[0,0,0]}}));
        Value::from(frames.collect::<Vec<_>>())
    };
    let many: Vec<_> = (0..25).map(|i| i as f32 / 25.).collect();
    for (changes, reason) in [
        (json!({"id":""}), "invalid id"),
        (json!({"id":"x".repeat(65)}), "invalid id"),
        (json!({"length":0.0}), "invalid length"),
        (json!({"length":61.0}), "invalid length"),
        (json!({"blend":0.0}), "invalid length or blend"),
        (json!({"loop":"often"}), "unknown variant `often`"),
        (json!({"touching":"walls"}), "unknown variant `walls`"),
        (json!({"look":"away"}), "unknown variant `away`"),
        (json!({"speed":1.0}), "unknown field `speed`"),
        (json!({"frames":[]}), "invalid number of frames"),
        (json!({"frames":frames(&many)}), "invalid number of frames"),
        (json!({"frames":frames(&[0.5, 0.5])}), "invalid time"),
        (json!({"frames":frames(&[-0.1])}), "invalid time"),
        (
            json!({"loop":"seconds","frames":frames(&[0., 1.])}),
            "invalid time",
        ),
        (json!({"frames":[{"at":0.0,"joints":{}}]}), "no joints"),
        (
            json!({"frames":[{"at":0.0,"joints":{"tail":[0,0,0]}}]}),
            "unknown joint",
        ),
        (
            json!({"frames":[{"at":0.0,"joints":{"head":[361,0,0]}}]}),
            "invalid angle",
        ),
        (
            json!({"frames":[{"at":0.0,"joints":{"head":[0,0]}}]}),
            "invalid length 2",
        ),
    ] {
        let bad = source("game:bad", changes);
        let error = validate(vec![bad.clone()]).unwrap_err();
        assert!(error.contains(reason), "{error}, not {reason}");
        let poses = Poses::import(vec![bad, source("game:good", json!({}))]);
        assert!(poses.get("game:bad").is_none() && poses.get("game:good").is_some());
    }
    let good = || source("game:good", json!({}));
    assert_eq!(validate(vec![good()]), Ok(1));
    assert!(
        validate(vec![good(), good()])
            .unwrap_err()
            .contains("duplicate")
    );
    assert!(
        validate(vec![good(); 513])
            .unwrap_err()
            .contains("too many")
    );
}

/// Which way a box looks, as a yaw. Its corners say where its front is.
fn yaw(part: &[Vec3]) -> f32 {
    let front = part[..6].iter().sum::<Vec3>() / 6. - middle(part);
    front.x.atan2(-front.z)
}

#[test]
fn a_body_that_holds_on_to_something_turns_only_its_head_with_the_look() {
    let rig = dwarf();
    let pose = source(
        "game:hang",
        json!({"touching":"nothing","frames":[{"at":0.0,"joints":{"left_arm":[150,0,0]}}]}),
    );
    let mut actor = Actor::new(&rig, vec![pose]);
    actor.show("game:hang", None);
    actor.state.facing = Some(0.);
    let mut look = |yaw_of: f32, facing: Option<f32>, seconds: f32| {
        actor.state.yaw = yaw_of;
        actor.state.facing = facing;
        let vertices = actor.after(seconds);
        [
            yaw(part(&rig, "torso", &vertices)),
            yaw(part(&rig, "head", &vertices)),
        ]
    };
    for turn in [0., 0.8, -0.8] {
        let [torso, head] = look(turn, Some(0.), 0.5);
        assert!(torso.abs() < 0.01, "{torso}");
        assert!((head - turn).abs() < 0.01, "{head} {turn}");
    }
    // The neck doesn't turn all the way to the back, and doesn't flip over there.
    let [torso, head] = look(3., Some(0.), 0.5);
    assert!(torso.abs() < 0.01 && (1.0..1.5).contains(&head), "{head}");
    let mut last = head;
    for _ in 0..100 {
        let [_, head] = look(-3., Some(0.), FRAME);
        assert!((head - last).abs() < 0.3, "{last} {head}");
        last = head;
    }
    assert!((-1.5..-1.0).contains(&last), "{last}");

    // It lets go: the body turns to the look quickly, but never at once.
    let mut last = 0.;
    for _ in 0..100 {
        let [torso, _] = look(-3., None, FRAME);
        assert!((torso - last).abs() < 0.35, "{last} {torso}");
        last = torso;
    }
    assert!((last + 3.).abs() < 0.01, "{last}");
    // From then on it follows the look at once, as before.
    let [torso, head] = look(-2., None, FRAME);
    assert!((torso + 2.).abs() < 0.01 && (head + 2.).abs() < 0.01);
}

#[test]
fn a_pose_goes_as_far_as_the_engine_says_and_goes_on_between_two_reports() {
    let rig = dwarf();
    let frames = json!([{"at":0.0,"joints":{"left_arm":[0,0,0]}},
        {"at":0.9,"joints":{"left_arm":[90,0,0]}},
        {"at":1.0,"joints":{"left_arm":[100,0,0]}}]);
    let pose = source("game:pull", json!({"length":0.02,"frames":frames}));
    let mut actor = Actor::new(&rig, vec![pose]);
    actor.show("game:pull", None);
    let mut angle = |part_of: &dyn Fn(f32) -> f32| {
        let time = actor.time + FRAME;
        let sent = ((time / 0.02) as u64) as f32 * 0.02;
        actor.state.pose.as_mut().unwrap().part = Some(part_of(sent));
        let arm = down(part(&rig, "left_arm", &actor.frame()));
        (time, (-arm.z).atan2(-arm.y).to_degrees())
    };
    // However long it lasts, a part that stays holds the pose still.
    for _ in 0..100 {
        angle(&|_| 0.25);
    }
    let held = angle(&|_| 0.25).1;
    assert!((held - 25.).abs() < 0.1, "{held}");
    let start = angle(&|_| 0.25).0;
    let rising = |time: f32| (0.25 + (time - start) * 2.).clamp(0., 1.);
    for frame in 0..60 {
        let (time, shown) = angle(&rising);
        // The first report doesn't tell yet how fast it goes.
        if frame > 8 {
            let wanted = rising(time) * 100.;
            assert!((shown - wanted).abs() < 0.5, "{frame}: {shown} {wanted}");
        }
    }
    assert!((angle(&rising).1 - 85.).abs() < 1.);
}

/// Where a dwarf hangs: one block fills everything below y 0 on the far side of z 0.
struct Edge<'a> {
    actor: Actor<'a>,
}
impl<'a> Edge<'a> {
    fn new(rig: &'a Rig, pose: &str, below: f32) -> Self {
        let text = include_str!("fixtures/dwarves.json");
        let poses = serde_json::from_str::<Catalog>(text).unwrap().poses;
        let mut actor = Actor::new(rig, poses);
        actor.feet = Vec3::new(0., -below, 0.375);
        actor.state.facing = Some(0.);
        actor.state.grounded = false;
        actor.show(pose, None);
        Self { actor }
    }
    /// How far the edge is from the surface of a hand. It is negative inside the hand.
    fn gap(hand: &[Vec3]) -> f32 {
        let edge = Vec3::X * middle(hand).x;
        let faces = hand.as_chunks::<6>().0.iter().map(|face| {
            let normal = (face[1] - face[0]).cross(face[2] - face[0]).normalize();
            normal.dot(edge - face[0])
        });
        faces.fold(f32::NEG_INFINITY, f32::max)
    }
    /// How deep a part is in the block.
    fn depth(vertices: &[Vec3]) -> f32 {
        let deep = |v: &Vec3| (-v.y).min(-v.z);
        vertices.iter().map(deep).fold(f32::NEG_INFINITY, f32::max)
    }
}
/// The hands are the second boxes of the lower arms.
fn hands<'a>(rig: &Rig, vertices: &'a [Vec3]) -> [&'a [Vec3]; 2] {
    ["left_lower_arm", "right_lower_arm"].map(|role| {
        let start = part(rig, role, vertices).as_ptr_range().start;
        let at = (start as usize - vertices.as_ptr() as usize) / size_of::<Vec3>();
        &vertices[at + 36..][..36]
    })
}
/// How far the edge is above the feet of a hanging dwarf: 0.95 of the height of its eyes.
const HANGING: f32 = 0.95 * 1.125;
/// And where the pull up begins: 1.05 of its height.
const REACH: f32 = 1.05 * 1.375;

#[test]
fn a_resting_diver_fits_under_a_one_block_ceiling() {
    let rig = dwarf();
    let mut actor = Edge::new(&rig, "wyram:hover", 0.).actor;
    actor.state.height = 0.875;
    actor.state.eye_height = 0.5;
    actor.state.posture = "prone".into();
    actor.after(0.5);
    for step in 0..640 {
        actor.state.pitch = 1.55 * (step as f32 * 0.04).sin();
        let vertices = actor.frame();
        // Buoyancy can raise the feet 0.125 blocks off the floor of the gap.
        assert!(
            high(&vertices) <= actor.state.height,
            "top at {}",
            high(&vertices)
        );
        assert!(low(&vertices) >= 0., "bottom at {}", low(&vertices));
    }
}

#[test]
fn the_belt_follows_the_chest_in_a_heavy_landing() {
    let rig = dwarf();
    let mut actor = Edge::new(&rig, "wyram:heavy_landing", 0.).actor;
    actor.state.grounded = true;
    actor.show("wyram:heavy_landing", Some(0.5));
    for _ in 0..100 {
        let vertices = actor.frame();
        // The upper face of the belt and the lower face of the shirt meet at all four corners.
        let belt = &part(&rig, "hips", &vertices)[30..36];
        let shirt = &part(&rig, "torso", &vertices)[24..30];
        for corner in belt {
            assert!(
                shirt.iter().any(|v| v.distance(*corner) < 0.001),
                "{corner}"
            );
        }
    }
}

#[test]
fn a_hanging_dwarf_has_both_hands_at_the_edge_and_nothing_in_the_wall() {
    let rig = dwarf();
    let mut edge = Edge::new(&rig, "wyram:hang", HANGING);
    let vertices = edge.actor.after(0.5);
    for hand in hands(&rig, &vertices) {
        assert!(Edge::gap(hand).abs() < 0.02, "{}", Edge::gap(hand));
    }
    assert!(Edge::depth(&vertices) < 0.01, "{}", Edge::depth(&vertices));
    // The face is above the edge.
    assert!(low(part(&rig, "head", &vertices)) > -0.2);
}

#[test]
fn hands_stay_where_they_are_while_a_dwarf_moves_along_the_edge() {
    let rig = dwarf();
    for speed in [1.8, -1.8] {
        let mut edge = Edge::new(&rig, "wyram:hang_side", HANGING);
        edge.actor.state.velocity = [speed, 0., 0.];
        edge.actor.after(0.3);
        let mut before = edge.actor.frame();
        let mut moved = [0.; 2];
        for _ in 0..200 {
            let now = edge.actor.frame();
            assert!(Edge::depth(&now) < 0.02, "{}", Edge::depth(&now));
            let mut held = 0;
            for (side, (old, new)) in hands(&rig, &before)
                .into_iter()
                .zip(hands(&rig, &now))
                .enumerate()
            {
                let step = (middle(new) - middle(old)).x;
                // A hand that goes ahead is lifted.
                if middle(old).y.max(middle(new).y) < -0.015 {
                    held += 1;
                    assert!(Edge::gap(new).abs() < 0.02, "{}", Edge::gap(new));
                    // The body moves 0.009 blocks in a frame.
                    assert!(step.abs() < 0.006, "{step}");
                    moved[side] += step;
                    assert!(moved[side].abs() < 0.03, "{moved:?}");
                } else {
                    moved[side] = 0.;
                }
            }
            assert!(held > 0, "a hand is always on the edge");
            before = now;
        }
    }
}

#[test]
fn hands_stay_on_the_edge_while_a_dwarf_pulls_itself_up() {
    let rig = dwarf();
    for speed in [4., 6.] {
        let mut edge = Edge::new(&rig, "wyram:pull_up", HANGING);
        let part_at = |feet: f32| Some((1. + feet / REACH).clamp(0., 1.));
        let set = |actor: &mut Actor, part: Option<f32>| {
            actor.state.pose.as_mut().unwrap().part = part;
        };
        set(&mut edge.actor, part_at(-HANGING));
        edge.actor.after(0.3);
        edge.actor.state.velocity = [0., speed, 0.];
        while edge.actor.feet.y < -0.03 {
            // The engine says where the feet were in the last snapshot.
            let time = edge.actor.time + FRAME;
            let age = time - ((time / 0.02) as u64) as f32 * 0.02;
            let feet = edge.actor.feet.y + (FRAME - age) * speed;
            set(&mut edge.actor, part_at(feet.max(-HANGING)));
            let vertices = edge.actor.frame();
            let below = -edge.actor.feet.y;
            assert!(
                Edge::depth(&vertices) < 0.05,
                "{below}: {}",
                Edge::depth(&vertices)
            );
            for hand in hands(&rig, &vertices) {
                assert!(
                    Edge::gap(hand) < 0.08 && Edge::depth(hand) < 0.05,
                    "{below}: {} {}",
                    Edge::gap(hand),
                    Edge::depth(hand)
                );
            }
        }
    }
}

#[test]
fn a_scrambling_dwarf_kicks_the_wall_with_both_feet_and_reaches_up_with_both_hands() {
    let rig = dwarf();
    let mut edge = Edge::new(&rig, "wyram:scramble", 0.);
    edge.actor.state.velocity = [0., 5., 0.];
    edge.actor.after(0.2);
    // Up to this place there is a wall.
    let reach = |part: &[Vec3]| part.iter().map(|v| v.z).fold(f32::INFINITY, f32::min);
    let height = |vertices: &[Vec3], part: &[Vec3]| middle(part).y - low(vertices);
    let frames: Vec<_> = (0..80).map(|_| edge.actor.frame()).collect();
    let mut on_wall = 0;
    for vertices in &frames {
        assert!(reach(vertices) > -0.03, "{}", reach(vertices));
        let feet = ["left_foot", "right_foot"].map(|role| reach(part(&rig, role, vertices)));
        on_wall += usize::from(feet[0].min(feet[1]) < 0.04);
        // A palm is always at the wall, or close.
        let hands = hands(&rig, vertices).map(reach);
        assert!(hands[0].min(hands[1]) < 0.06, "{hands:?}");
    }
    assert!(
        on_wall > 50,
        "the feet are at the wall in {on_wall} of 80 frames"
    );

    // Two loops hold two kicks of each foot, and each hand reaches past the eyes and comes back.
    let span = |of: &dyn Fn(&[Vec3]) -> f32| {
        let all = frames.iter().map(|vertices| of(vertices));
        let highest = all.clone().fold(f32::NEG_INFINITY, f32::max);
        [all.fold(f32::INFINITY, f32::min), highest]
    };
    for role in ["left_foot", "right_foot"] {
        let head = |vertices: &[Vec3]| middle(part(&rig, "head", vertices)).y;
        let [low, high] = span(&|v| middle(part(&rig, role, v)).y - head(v));
        assert!(high - low > 0.15, "{role}: {low} to {high}");
    }
    for side in 0..2 {
        let [low, high] =
            span(&|v| height(v, hands(&rig, v)[side]) - height(v, part(&rig, "head", v)));
        assert!(low < 0. && high > 0.05, "hand {side}: {low} to {high}");
    }
}

#[test]
fn a_dwarf_goes_over_an_edge_without_going_through_it() {
    let rig = dwarf();
    let mut edge = Edge::new(&rig, "wyram:go_over", 0.);
    let mut last = 0.;
    for step in 0..=100 {
        let part = step as f32 / 100.;
        edge.actor.feet.z = 0.375 - 0.75 * part;
        edge.actor.state.pose.as_mut().unwrap().part = Some(part);
        // Long enough for the pose to be exactly this one.
        let vertices = edge.actor.after(if step == 0 { 0.3 } else { 0.02 });
        assert!(
            Edge::depth(&vertices) < 0.04,
            "{part}: {}",
            Edge::depth(&vertices)
        );
        last = low(&vertices);
    }
    assert!(last.abs() < 0.04, "the feet stand on the block: {last}");
}

/// What the player sees of its own body in the shipped pose with this ID, this far through it.
fn own(id: &str, seconds: f32) -> Vec<Vec3> {
    let text = include_str!("fixtures/dwarves.json");
    let poses = serde_json::from_str::<Catalog>(text).unwrap().poses;
    let rig = dwarf();
    let mut actor = Actor::new(&rig, poses);
    actor.show(id, None);
    actor.after(seconds);
    let pose = actor
        .animator
        .sample(&rig, &actor.poses, &actor.state, 0., 0.);
    let view = actor.poses.get(id).unwrap().own_view.as_ref().unwrap();
    rig.own(view, Mat4::IDENTITY, [1.375, 1.125], &pose, None)
        .iter()
        .map(|v| Vec3::from_array(v.position))
        .collect()
}

#[test]
fn a_strike_reaches_into_the_view_of_its_own_player_from_its_side() {
    // How far the tip is from the middle of the view to the right and up, as tangents.
    let tip = |vertices: &[Vec3]| {
        let far = |a: &&Vec3, b: &&Vec3| b.z.total_cmp(&a.z);
        let tip = vertices.iter().max_by(far).unwrap();
        assert!(tip.z < -0.3, "{tip}");
        Vec3::new(tip.x, tip.y, 0.) / -tip.z
    };
    // Both feet, or one, right where the player looks.
    for id in ["stomp", "two_foot_kick", "swing_kick"] {
        let middle = tip(&own(&format!("wyram:{id}"), 0.15));
        assert!(
            middle.x.abs() < 0.2 && (-0.65..0.3).contains(&middle.y),
            "{id}: {middle}"
        );
    }
    let mirrored = [
        ("punch", 0.1),
        ("kick", 0.15),
        ("flying_kick", 0.15),
        ("air_kick", 0.1),
        ("rising_kick", 0.15),
        ("rope_kick", 0.1),
    ];
    for (id, seconds) in mirrored {
        let right = tip(&own(&format!("wyram:{id}"), seconds));
        let left = tip(&own(&format!("wyram:{id}_left"), seconds));
        // The field of view reaches about 0.7 up and down.
        assert!((-0.65..0.3).contains(&right.y), "{id}: {right}");
        assert!(
            right.x > left.x && right.x.abs() < 0.7,
            "{id}: {right} {left}"
        );
        assert!((right.y - left.y).abs() < 0.05, "{id}: {right} {left}");
    }
    let boxes = |vertices: Vec<Vec3>| vertices.len() / 36;
    let body = dwarf().source.bones.iter().map(|b| b.boxes.len()).sum();
    assert!((1..body).contains(&boxes(own("wyram:kick", 0.1))));
}

#[test]
fn an_own_view_of_unknown_parts_is_wrong() {
    let view = |parts: Value, raise: f32| {
        source("a", json!({"own_view": {"parts": parts, "raise": raise}}))
    };
    assert_eq!(validate(vec![view(json!(["right_arm"]), 10.)]), Ok(1));
    assert!(validate(vec![view(json!(["tail"]), 10.)]).is_err());
    assert!(validate(vec![view(json!(["right_arm"]), 91.)]).is_err());
}

#[test]
fn a_player_never_sees_where_its_own_limbs_end_at_the_body() {
    let text = include_str!("fixtures/dwarves.json");
    let rig = dwarf();
    let poses = serde_json::from_str::<Catalog>(text).unwrap().poses;
    // The widest view of the settings with the most that speed adds, on a very wide screen.
    let up = (120_f32.to_radians() / 2.).tan();
    let side = up * 32. / 9.;
    let mut ends = 0;
    for pose in poses.iter().filter(|pose| !pose["own_view"].is_null()) {
        let id = pose["id"].as_str().unwrap();
        let mut actor = Actor::new(&rig, poses.clone());
        actor.show(id, None);
        for step in 0..12 {
            let shown = actor
                .animator
                .sample(&rig, &actor.poses, &actor.state, 0.05, 0.);
            let view = actor.poses.get(id).unwrap().own_view.as_ref().unwrap();
            for eye_height in [1.125, 0.4375, 0.25] {
                let vertices = rig.own(view, Mat4::IDENTITY, [1.375, eye_height], &shown, None);
                for part in &view.parts {
                    // The first box of a limb begins at the body. Find its corners there.
                    let bone = rig.role(part).unwrap();
                    let before: usize = (0..bone)
                        .filter(|&other| {
                            let mut at = Some(other);
                            while let Some(bone) = at {
                                if view.parts.iter().any(|part| rig.role(part) == Some(bone)) {
                                    return true;
                                }
                                at = rig.parent(bone);
                            }
                            false
                        })
                        .map(|bone| rig.source.bones[bone].boxes.len())
                        .sum();
                    let mut plain = Vec::new();
                    crate::rig::cuboid(
                        &mut plain,
                        &rig.source.bones[bone].boxes[0],
                        Mat4::IDENTITY,
                    );
                    let top = plain.iter().map(|v| v.position[1]).fold(f32::MIN, f32::max);
                    for (corner, seen) in plain.iter().zip(&vertices[before * 36..]) {
                        if corner.position[1] == top {
                            let [x, y, z] = seen.position;
                            let visible = z < 0. && x.abs() < -z * side && y.abs() < -z * up;
                            assert!(!visible, "{id} {step} {part}: {:?}", seen.position);
                            ends += 1;
                        }
                    }
                }
            }
        }
    }
    assert!(ends > 1000, "{ends}");
}

#[test]
fn a_hand_turns_what_it_holds_and_leaves_the_arm_alone() {
    let rig = dwarf();
    let part: Cuboid =
        serde_json::from_value(json!({"center":[0.,0.5,0.],"size":[0.01,1.,0.01],"color":[1,2,3]}))
            .unwrap();
    for (side, left) in [("left", true), ("right", false)] {
        let drawn = |hand: [f32; 3]| {
            let mut joints = json!({});
            joints[format!("{side}_arm")] = json!([70, 0, 0]);
            joints[format!("{side}_hand")] = json!(hand);
            let frames = json!([{"at":0.0,"joints":joints}]);
            let poses = Poses::import(vec![source("hold", json!({"frames":frames}))]);
            let pose = poses.get("hold").unwrap().pose(&rig, [0.; 2], 0.);
            let held = Held {
                boxes: std::slice::from_ref(&part),
                moving: vec![],
                left,
                both: false,
                beside: false,
            };
            let (vertices, _, _) = rig.drawn(Vec3::ZERO, 0., 1.375, &pose, &held);
            let points = vertices.iter().map(|v| Vec3::from_array(v.position));
            points.collect::<Vec<_>>()
        };
        let (still, turned) = (drawn([0.; 3]), drawn([90., 0., 0.]));
        let (body, held) = still.split_at(still.len() - 36);
        let (same, moved) = turned.split_at(turned.len() - 36);
        assert_eq!(body, same);
        // The longest line along the thin box.
        let way = |points: &[Vec3]| {
            let lines = points.iter().map(|&point| point - points[0]);
            lines
                .max_by(|a, b| a.length().total_cmp(&b.length()))
                .unwrap()
        };
        let turn = way(held).normalize().dot(way(moved).normalize());
        assert!(turn.abs() < 0.03, "{side}: {turn}");
    }
}

/// The string of the bow goes from 1.15 to 5.6 pixels behind the grip.
#[test]
fn the_other_hand_stays_at_the_string_through_every_draw() {
    let rig = dwarf();
    let Catalog { poses, .. } =
        serde_json::from_str(include_str!("fixtures/dwarves.json")).unwrap();
    let poses = Poses::import(poses);
    let string: crate::rig::Bowstring = serde_json::from_value(json!({
        "ends": [[0., 0.575, 0.14375], [0., -0.55, 0.14375]], "rest": [0., 0.0875, 0.14375],
        "drawn": [0., 0.0875, 0.7], "color": [1, 2, 3]}))
    .unwrap();
    for draw in [
        "bow",
        "running_bow",
        "falling_bow",
        "sliding_bow",
        "rising_bow",
        "rope_bow",
    ] {
        for (left, side) in [(false, ""), (true, "_left")] {
            let motion = poses.get(&format!("wyram:{draw}_draw{side}")).expect(draw);
            for step in 0..=100 {
                let part = step as f32 / 100.;
                let at = string.middle(part);
                let mut pose = motion.pose(&rig, [0.; 2], part);
                let before = rig.palms(&pose, left, at);
                rig.grasp(&mut pose, left, at, 1.);
                let [main, wanted, other] = rig.palms(&pose, left, at);
                assert!(main.distance(before[0]) < 1e-4, "the bow stays in its hand");
                let miss = other.distance(wanted) * 8.;
                assert!(miss < 0.6, "{draw}{side} at {step}: {miss} pixels");
            }
        }
    }
    // Both halves meet where the hand is.
    for part in [0., 0.5, 1.] {
        for ((half, place), end) in string.halves(part).iter().zip(string.ends) {
            let reach = half.size[1] * 0.5;
            let tips = [-reach, reach].map(|y| place.transform_point3(Vec3::Y * y));
            assert!(tips[0].distance(string.middle(part)) < 0.02);
            assert!(tips[1].distance(Vec3::from_array(end)) < 0.02);
        }
    }
}

/// The other hand of a crossbow is at the string while it loads and at the stock for a shot, except on a rope.
#[test]
fn the_other_hand_reaches_the_string_and_the_stock_of_a_crossbow() {
    let rig = dwarf();
    let Catalog { poses, .. } =
        serde_json::from_str(include_str!("fixtures/dwarves.json")).unwrap();
    let poses = Poses::import(poses);
    let pixels = |x: f32, y: f32, z: f32| Vec3::new(x, y, z) * 0.125;
    for body in ["", "running_", "falling_", "sliding_", "rising_", "rope_"] {
        for (left, side) in [(false, ""), (true, "_left")] {
            for kind in ["load", "aim", "shot"] {
                // A run has the same aim as standing.
                if body == "rope_" && kind != "load" || (body, kind) == ("running_", "aim") {
                    continue;
                }
                let id = format!("wyram:{body}crossbow_{kind}{side}");
                let motion = poses.get(&id).expect(&id);
                for step in 0..=100 {
                    let part = step as f32 / 100.;
                    let at = match kind {
                        "load" => pixels(0., 1.5, -2.5 + 2. * part),
                        _ => pixels(0., 0.4, -1.7),
                    };
                    let mut pose = motion.pose(&rig, [0.; 2], part);
                    rig.grasp(&mut pose, left, at, 1.);
                    let [_, wanted, other] = rig.palms(&pose, left, at);
                    let miss = other.distance(wanted) * 8.;
                    assert!(miss < 0.6, "{id} at {step}: {miss} pixels");
                }
            }
        }
    }
}

/// The string of a crossbow that is ready to shoot goes past the other arm, not through it.
#[test]
fn the_string_of_a_crossbow_never_crosses_the_other_arm() {
    let rig = dwarf();
    let Catalog { poses, .. } =
        serde_json::from_str(include_str!("fixtures/dwarves.json")).unwrap();
    let poses = Poses::import(poses);
    let pixels = |x: f32, y: f32, z: f32| Vec3::new(x, y, z) * 0.125;
    let grip = pixels(0., 0.4, -1.7);
    for body in ["", "running_", "falling_", "sliding_", "rising_"] {
        for (left, side) in [(false, ""), (true, "_left")] {
            for (kind, steps) in [("aim", 0..=100), ("shot", 0..=0), ("shot", 1..=100)] {
                if (body, kind) == ("running_", "aim") {
                    continue;
                }
                let id = format!("wyram:{body}crossbow_{kind}{side}");
                let motion = poses.get(&id).expect(&id);
                // The shot lets go of the string.
                let middle = if steps == (1..=100) { -2.5 } else { -0.5 };
                let middle = pixels(0., 1.5, middle);
                for step in steps {
                    let mut pose = motion.pose(&rig, [0.; 2], step as f32 / 100.);
                    rig.grasp(&mut pose, left, grip, 1.);
                    for end in [3.5, -3.5].map(|x| pixels(x, 1.5, -2.65)) {
                        for part in 0..=40 {
                            let at = middle.lerp(end, part as f32 / 40.);
                            let inside = rig.in_other_arm(&pose, left, at);
                            assert!(!inside, "{id} at {step}%: {at} is in the arm");
                        }
                    }
                }
            }
        }
    }
}

/// The hammer of the dwarves is held 1.3 pixels further down by the other hand.
#[test]
fn both_hands_stay_on_the_haft_through_every_blow_with_a_hammer() {
    let rig = dwarf();
    let Catalog { poses, .. } =
        serde_json::from_str(include_str!("fixtures/dwarves.json")).unwrap();
    let poses = Poses::import(poses);
    let at = Vec3::new(0., -1.3 * 0.125, 0.);
    for blow in [
        "hammer_swing",
        "hammer_swing_back",
        "hammer_charge",
        "overhead_smash",
        "running_swing",
        "ram_charge",
        "ram",
        "hammer_chop",
        "ground_smash_charge",
        "ground_smash",
        "hammer_sweep",
        "sliding_windup",
        "upward_swing",
        "hammer_jab",
        "low_windup",
        "rising_swing",
    ] {
        for (left, side) in [(false, ""), (true, "_left")] {
            let motion = poses.get(&format!("wyram:{blow}{side}")).expect(blow);
            for step in 0..=100 {
                let mut pose = motion.pose(&rig, [0.; 2], step as f32 / 100.);
                let before = rig.palms(&pose, left, at);
                rig.grasp(&mut pose, left, at, 1.);
                let [main, haft, other] = rig.palms(&pose, left, at);
                assert!(main.distance(before[0]) < 1e-5 && haft.distance(before[1]) < 1e-5);
                let gap = other.distance(haft) / 0.125;
                assert!(gap < 0.35, "{blow}{side} at {step}%: {gap} pixels off");
            }
        }
    }
}
