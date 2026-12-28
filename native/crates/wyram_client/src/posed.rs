//! Poses that plugins define as data: the angles of joints over time. `Wyram.Character.Pose`
//! says what the fields mean to an author. The poses here only draw what snapshots name.
use crate::replica::Snapshot;
use crate::rig::{Hold, Pose, Rig};
use glam::{Quat, Vec3};
use serde::Deserialize;
use std::collections::HashMap;

/// Every joint and the one it hangs from, which comes first.
const JOINTS: [(&str, usize); 16] = [
    ("root", 0),
    ("hips", 0),
    ("torso", 1),
    ("head", 2),
    ("left_arm", 2),
    ("left_lower_arm", 4),
    ("right_arm", 2),
    ("right_lower_arm", 6),
    ("left_leg", 1),
    ("left_lower_leg", 8),
    ("left_foot", 9),
    ("right_leg", 1),
    ("right_lower_leg", 11),
    ("right_foot", 12),
    ("left_hand", 5),
    ("right_hand", 7),
];
const ROOT: usize = 0;
const TORSO: usize = 2;
const HEAD: usize = 3;
/// The upper and lower part of each limb.
const LIMBS: [[usize; 2]; 4] = [[4, 5], [6, 7], [8, 9], [11, 12]];
const MAX_POSES: usize = 1024;
const MAX_FRAMES: usize = 24;
/// How far a head turns on its neck when it follows the look, in radians.
const NECK: f32 = 1.75;

#[derive(Debug, Deserialize)]
#[serde(deny_unknown_fields)]
struct Source {
    id: String,
    #[serde(rename = "loop")]
    repeat: Option<Loop>,
    length: f32,
    touching: Touching,
    look: Look,
    #[serde(default)]
    others: Others,
    blend: f32,
    #[serde(default)]
    own_view: Option<OwnView>,
    frames: Vec<Frame>,
}
/// What players see of a pose on their own body while they look through its eyes.
#[derive(Debug, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct OwnView {
    /// Roles of bones, each with everything that hangs from it.
    pub parts: Vec<String>,
    /// How far they turn up around the eyes, in degrees.
    pub raise: f32,
}
#[derive(Debug, Deserialize)]
#[serde(deny_unknown_fields)]
struct Frame {
    at: f32,
    joints: HashMap<String, [f32; 3]>,
}
#[derive(Clone, Copy, Debug, PartialEq, Deserialize)]
#[serde(rename_all = "snake_case")]
enum Loop {
    Seconds,
    Blocks,
    BlocksForward,
    BlocksRight,
}
#[derive(Clone, Copy, Debug, PartialEq, Deserialize)]
#[serde(rename_all = "snake_case")]
enum Touching {
    Ground,
    Feet,
    Ceiling,
    Nothing,
}
#[derive(Clone, Copy, Debug, PartialEq, Deserialize)]
#[serde(rename_all = "snake_case")]
enum Look {
    Head,
    Body,
    None,
}

/// What the joints do that a pose does not list.
#[derive(Clone, Copy, Debug, Default, PartialEq, Deserialize)]
#[serde(rename_all = "snake_case")]
enum Others {
    #[default]
    Rest,
    Move,
}

/// The angles of one joint in the frames that list it, in degrees.
struct Track {
    joint: usize,
    keys: Vec<Key>,
}
#[derive(Clone, Copy)]
struct Key {
    at: f32,
    angles: Vec3,
    /// How fast the angles change there.
    slope: Vec3,
}
impl Track {
    fn new(joint: usize, mut keys: Vec<Key>, repeats: bool) -> Self {
        let last = keys.len() - 1;
        let points = keys.clone();
        for (i, key) in keys.iter_mut().enumerate() {
            let mut before = points[if i == 0 { last } else { i - 1 }];
            let mut after = points[if i == last { 0 } else { i + 1 }];
            before.at -= f32::from(i == 0);
            after.at += f32::from(i == last);
            let (back, ahead) = (key.at - before.at, after.at - key.at);
            if last == 0 || (!repeats && i == last) {
                continue;
            }
            let next = (after.angles - key.angles) / ahead;
            if !repeats && i == 0 {
                // A joint that rests until its first frame starts gently.
                key.slope = if key.at > 0. { Vec3::ZERO } else { next };
                continue;
            }
            let past = (key.angles - before.angles) / back;
            // The weighted harmonic mean, which never goes past an angle the author wrote.
            key.slope = Vec3::from_array([0, 1, 2].map(|axis| {
                let (past, next) = (past[axis], next[axis]);
                if past * next <= 0. {
                    return 0.;
                }
                let (a, b) = (2. * ahead + back, ahead + 2. * back);
                (a + b) / (a / past + b / next)
            }));
        }
        Self { joint, keys }
    }
    fn angles(&self, part: f32, repeats: bool) -> Vec3 {
        let last = self.keys.len() - 1;
        let next = self.keys.partition_point(|key| key.at <= part);
        if last == 0 || (!repeats && next == 0) {
            return self.keys[0].angles;
        }
        if !repeats && next > last {
            return self.keys[last].angles;
        }
        let mut a = self.keys[if next == 0 { last } else { next - 1 }];
        let mut b = self.keys[if next > last { 0 } else { next }];
        a.at -= f32::from(next == 0);
        b.at += f32::from(next > last);
        let width = b.at - a.at;
        let t = (part - a.at) / width;
        let (t2, t3) = (t * t, t * t * t);
        a.angles * (2. * t3 - 3. * t2 + 1.)
            + a.slope * width * (t3 - 2. * t2 + t)
            + b.angles * (3. * t2 - 2. * t3)
            + b.slope * width * (t3 - t2)
    }
}

pub struct Motion {
    repeat: Option<Loop>,
    length: f32,
    touching: Touching,
    look: Look,
    others: Others,
    /// Seconds in which another pose changes into this one.
    pub blend: f32,
    pub own_view: Option<OwnView>,
    tracks: Vec<Track>,
}
impl Motion {
    fn import(source: Source) -> Result<(String, Self), String> {
        let id = source.id;
        let wrong = |what: &str| Err(format!("{id}: {what}"));
        if id.is_empty() || id.len() > 64 {
            return wrong("invalid id");
        }
        if !(0.02..=60.).contains(&source.length) || !(0.05..=2.).contains(&source.blend) {
            return wrong("invalid length or blend");
        }
        if source.frames.is_empty() || source.frames.len() > MAX_FRAMES {
            return wrong("invalid number of frames");
        }
        if let Some(view) = &source.own_view {
            let known = |part: &String| JOINTS.iter().any(|(joint, _)| joint == part);
            if view.raise.abs() > 90. || !view.parts.iter().all(known) {
                return wrong("invalid own view");
            }
        }
        let repeats = source.repeat.is_some();
        let mut keys: Vec<Vec<Key>> = vec![Vec::new(); JOINTS.len()];
        let mut last = -1.;
        for frame in &source.frames {
            let end = frame.at == 1. && repeats;
            if !(0. ..=1.).contains(&frame.at) || frame.at <= last || end {
                return wrong("invalid time of a frame");
            }
            last = frame.at;
            for (name, angles) in &frame.joints {
                let Some(joint) = JOINTS.iter().position(|(joint, _)| joint == name) else {
                    return wrong("unknown joint");
                };
                if !angles.iter().all(|angle| angle.abs() <= 360.) {
                    return wrong("invalid angle");
                }
                keys[joint].push(Key {
                    at: frame.at,
                    angles: Vec3::from_array(*angles),
                    slope: Vec3::ZERO,
                });
            }
        }
        let keys = keys.into_iter().enumerate();
        let tracks: Vec<_> = keys
            .filter(|(_, keys)| !keys.is_empty())
            .map(|(joint, keys)| Track::new(joint, keys, repeats))
            .collect();
        if tracks.is_empty() {
            return wrong("no joints");
        }
        let motion = Self {
            repeat: source.repeat,
            length: source.length,
            touching: source.touching,
            look: source.look,
            others: source.others,
            blend: source.blend,
            own_view: source.own_view,
            tracks,
        };
        Ok((id, motion))
    }
    /// Whether this body has any part that the pose moves.
    pub fn suits(&self, rig: &Rig) -> bool {
        let mut joints = self.tracks.iter().map(|track| JOINTS[track.joint].0);
        joints.any(|joint| rig.role(joint).is_some())
    }
    /// Whether the body goes on with its standard pose, apart from the joints of this one.
    pub fn is_part(&self) -> bool {
        self.others == Others::Move
    }
    /// Whether it says where this joint goes.
    pub fn moves(&self, joint: &str) -> bool {
        !self.is_part()
            || self
                .tracks
                .iter()
                .any(|track| JOINTS[track.joint].0 == joint)
    }
    /// This pose on top of the standard one.
    pub fn over(&self, rig: &Rig, pose: &Pose, mut standard: Pose) -> Pose {
        for track in &self.tracks {
            if let Some(bone) = rig.role(JOINTS[track.joint].0) {
                standard.bones[bone] = pose.bones[bone];
            }
        }
        standard
    }
    /// How much of the pose passes while the creature moves this far, in units of its model.
    pub fn travel(&self, state: &Snapshot, way: Vec3) -> f32 {
        let local = Quat::from_rotation_y(state.heading()) * way;
        let blocks = match self.repeat {
            Some(Loop::Blocks) => way.length(),
            Some(Loop::BlocksForward) => -local.z,
            Some(Loop::BlocksRight) => local.x,
            None | Some(Loop::Seconds) => 0.,
        };
        blocks / self.length
    }
    /// How far through the pose the creature is, from 0 to 1.
    pub fn part(&self, seconds: f64, stretched: Option<f32>, travelled: f32) -> f32 {
        let length = f64::from(self.length);
        match self.repeat {
            None => (seconds / stretched.map_or(length, f64::from).max(0.02)).min(1.) as f32,
            Some(Loop::Seconds) => (seconds / length).rem_euclid(1.) as f32,
            Some(_) => travelled.rem_euclid(1.),
        }
    }
    /// How far the body has turned in a pose that takes it once around, in radians to the left.
    pub fn spin(&self, part: f32) -> Option<f32> {
        let track = self.tracks.iter().find(|track| track.joint == ROOT)?;
        let turn = |key: Option<&Key>| key.map_or(0., |key| key.angles.z);
        let whole = turn(track.keys.last()) - turn(track.keys.first());
        (whole.abs() > 359.).then(|| -track.angles(part, self.repeat.is_some()).z.to_radians())
    }
    /// The look goes up by `pitch`, and to the right of the body by `neck`.
    pub fn pose(&self, rig: &Rig, [pitch, neck]: [f32; 2], part: f32) -> Pose {
        let mut turns = [Quat::IDENTITY; JOINTS.len()];
        for track in &self.tracks {
            let angles = track.angles(part, self.repeat.is_some());
            turns[track.joint] = turn(rig, track.joint, angles);
        }
        // From here on as seen from the feet, not from the joint above.
        if self.look == Look::Body {
            turns[ROOT] = Quat::from_rotation_x(pitch) * turns[ROOT];
        }
        for (joint, (_, above)) in JOINTS.iter().enumerate().skip(1) {
            turns[joint] = turns[*above] * turns[joint];
        }
        if self.look == Look::Head {
            let up = Quat::from_rotation_x(seen(turns[TORSO], turns[HEAD], pitch));
            turns[HEAD] = Quat::from_rotation_y(-neck) * up * turns[HEAD];
        }
        for [upper, lower] in LIMBS {
            // A limb in one piece points to where the hand or foot would be.
            let bends = rig
                .role(JOINTS[upper].0)
                .and_then(|bone| rig.below(bone, JOINTS[lower].0));
            if bends.is_none() {
                turns[upper] = turns[upper].slerp(turns[lower], 0.5);
            }
        }
        let mut bones = vec![None; rig.source.bones.len()];
        for ((joint, _), turn) in JOINTS.iter().zip(turns) {
            if let Some(bone) = rig.role(joint) {
                bones[bone] = Some(turn);
            }
        }
        let (mut pose, _) = Pose::turned(rig, &bones);
        if let Some(root) = rig.role("root") {
            let middle = Vec3::Y * rig.source.base_height * 0.5;
            pose.bones[root].offset = middle - turns[ROOT] * middle;
        }
        pose.hold = match self.touching {
            Touching::Ground => Hold::GROUND,
            Touching::Feet => Hold::FEET,
            Touching::Ceiling => Hold::CEILING,
            Touching::Nothing => Hold::NOTHING,
        };
        pose
    }
}

/// How much of the look the head can follow before its neck is turned too far.
fn seen(torso: Quat, head: Quat, pitch: f32) -> f32 {
    use std::f32::consts::{PI, TAU};
    let neck = torso.inverse() * head;
    let back = (2. * neck.x.atan2(neck.w) + PI).rem_euclid(TAU) - PI;
    // Upside down, up is the other way.
    let back = if (torso * Vec3::X).x < 0. {
        -back
    } else {
        back
    };
    pitch.clamp((-NECK - back).min(0.), (NECK - back).max(0.))
}

/// The turn of a joint from `{forward, out, turn}` in degrees.
fn turn(rig: &Rig, joint: usize, angles: Vec3) -> Quat {
    let name = JOINTS[joint].0;
    let [forward, out, turn] = (angles * std::f32::consts::PI / 180.).to_array();
    // Limbs hang down and turn away from their side of the body. The others point up.
    let (up, side) = match name.split_once('_') {
        Some((side, _)) => {
            let x = rig.role(name).map_or(0., |bone| rig.origin(bone).x);
            let named = if side == "left" { -1. } else { 1. };
            (1., if x == 0. { named } else { x.signum() })
        }
        None => (-1., -1.),
    };
    let twist = if up > 0. { -side } else { -1. };
    Quat::from_rotation_x(forward * up)
        * Quat::from_rotation_z(out * side)
        * Quat::from_rotation_y(turn * twist)
}

/// The poses of the game by their ID.
#[derive(Default)]
pub struct Poses(HashMap<String, Motion>);
impl Poses {
    /// A pose that is wrong is left out, and creatures show a standard one instead.
    pub fn import(sources: Vec<serde_json::Value>) -> Self {
        let mut poses = HashMap::new();
        for source in sources.into_iter().take(MAX_POSES) {
            match read(source) {
                Ok((id, motion)) => {
                    poses.insert(id, motion);
                }
                Err(reason) => eprintln!("pose rejected: {reason}"),
            }
        }
        Self(poses)
    }
    pub fn get(&self, id: &str) -> Option<&Motion> {
        self.0.get(id)
    }
}
fn read(source: serde_json::Value) -> Result<(String, Motion), String> {
    let source: Source = serde_json::from_value(source).map_err(|error| error.to_string())?;
    Motion::import(source)
}
#[cfg(any(test, diagnostics))]
pub fn validate(sources: Vec<serde_json::Value>) -> Result<usize, String> {
    let count = sources.len();
    if count > MAX_POSES {
        return Err("too many poses".into());
    }
    let mut ids = std::collections::HashSet::new();
    for source in sources {
        let (id, _) = read(source)?;
        if !ids.insert(id) {
            return Err("duplicate pose id".into());
        }
    }
    Ok(count)
}

#[cfg(test)]
#[path = "posed_tests.rs"]
mod tests;
