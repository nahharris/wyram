//! Original procedural poses. Approved snapshots choose clips; poses never move authority.
//! The poses here suit straight limbs. Bodies with knees take theirs from `jointed`.
use crate::{
    bearing::Bearing,
    jointed::{self, Body, Moment},
    posed::{Motion, Poses},
    replica::Snapshot,
    rig::{Pose, Rig},
};
use glam::{Quat, Vec3};
use std::f32::consts::{FRAC_PI_2, PI, TAU};

#[derive(Clone, Copy, Debug, PartialEq, Eq, Default)]
pub enum Clip {
    #[default]
    Idle,
    Walk,
    Run,
    Sneak,
    Crawl,
    Jump,
    Fall,
    Land,
    Hang,
    Slide,
    SlideBack,
    WallSlide,
    Roll,
}
impl Clip {
    fn select(s: &Snapshot) -> Self {
        if s.unavailable {
            return Self::Idle;
        }
        if let Some(action) = &s.action {
            match action.kind.as_str() {
                "hang" => return Self::Hang,
                "slide" => return Self::Slide,
                "wall_slide" => return Self::WallSlide,
                "roll" => return Self::Roll,
                "swim" if s.posture == "prone" => return Self::Crawl,
                "swim" if Vec3::from_array(s.velocity).length_squared() < 0.01 => {
                    return Self::Idle;
                }
                "swim" => return Self::Walk,
                _ => {}
            }
        }
        if s.transition == "landing" && s.grounded && s.posture != "prone" {
            return Self::Land;
        }
        if !s.grounded {
            return if s.velocity[1] > 0. {
                Self::Jump
            } else {
                Self::Fall
            };
        }
        if s.posture == "prone" {
            return Self::Crawl;
        }
        if s.posture == "crouch" {
            return Self::Sneak;
        }
        if Vec3::from_array(s.velocity).length_squared() < 0.01 {
            return Self::Idle;
        }
        match s.mode.as_str() {
            "walk" => Self::Walk,
            "run" => Self::Run,
            "sneak" => Self::Sneak,
            "crawl" => Self::Crawl,
            _ => Self::Idle,
        }
    }
}
#[derive(Default)]
pub struct Animator {
    epoch: Option<u64>,
    model: String,
    pose: Pose,
    /// The pose it is on its way to.
    aim: Pose,
    clip: Clip,
    phase: f32,
    landing: f32,
    /// How long the character has been coming down, in seconds.
    falling: f32,
    clock: f64,
    /// The pose from a plugin that is shown now.
    shown: Option<Shown>,
    /// How tall the space of the character is, in units of its model.
    space: f32,
    blend: Blend,
    through_rest: bool,
    heading: Heading,
    bearing: Bearing,
    /// Whether the arms of the pose change sides, now and in the picture before.
    pub mirrored: bool,
    was_mirrored: bool,
}
/// Where the body and the head turn. A body follows the look at once, and takes a moment only
/// where it starts or stops holding on to something.
#[derive(Default)]
struct Heading {
    facing: Option<f32>,
    yaw: f32,
    /// How far the body still has to turn.
    behind: f32,
    /// How far the head turns from the body.
    neck: f32,
}
impl Heading {
    fn follow(&mut self, state: &Snapshot, dt: f32) {
        if self.facing != state.facing {
            self.behind = around(self.yaw - state.heading());
            self.facing = state.facing;
        }
        let close = |value: &mut f32, to: f32, speed: f32| {
            *value = to + (*value - to) * (-speed * dt).exp();
            if (*value - to).abs() < 1e-3 {
                *value = to;
            }
        };
        close(&mut self.behind, 0., TURN);
        self.yaw = state.heading() + self.behind;
        close(
            &mut self.neck,
            around(state.yaw - self.yaw).clamp(-SHOULDER, SHOULDER),
            LOOK,
        );
        if self.facing.is_none() && self.behind == 0. {
            self.neck = 0.;
        }
    }
}
/// How fast a body and a head turn, as a part of the way per second.
const TURN: f32 = 18.;
const LOOK: f32 = 20.;
/// How far a head turns to the side, in radians.
const SHOULDER: f32 = 1.3;
/// The same angle within half a turn.
fn around(angle: f32) -> f32 {
    (angle + PI).rem_euclid(TAU) - PI
}
struct Shown {
    id: String,
    /// What the engine said last, and the time that is shown.
    reported: f32,
    time: f64,
    /// How much of a loop passed on the way.
    travelled: f32,
    blend: f32,
    /// Whether the pose decides about the legs too.
    whole: bool,
    progress: Option<Progress>,
}
/// How much of a pose is done, where the engine says that.
struct Progress {
    sequence: u64,
    reported: f32,
    /// How much more it is each second.
    speed: f32,
}
impl Progress {
    fn next(before: Option<Self>, part: Option<f32>, sequence: u64) -> Option<Self> {
        let reported = part?;
        let speed = match before {
            Some(before) if before.sequence == sequence => return Some(before),
            Some(before) => {
                let steps = sequence.saturating_sub(before.sequence).max(1);
                (reported - before.reported) / (steps as f32 * 0.02)
            }
            None => 0.,
        };
        Some(Self {
            sequence,
            reported,
            speed,
        })
    }
    /// The body goes on between two snapshots, and so does its pose.
    fn part(&self, age: f32) -> f32 {
        (self.reported + self.speed * age.clamp(0., 0.04)).clamp(0., 1.)
    }
}
/// A change from the pose that was drawn last. It never jumps, also when it is interrupted.
struct Blend {
    from: Pose,
    /// The turns it led to in the last frame, which keeps every joint on its way around.
    aims: Vec<Quat>,
    elapsed: f32,
    length: f32,
    /// The bones that take longer for a long way, and how long.
    slow: Vec<(usize, f32)>,
}
impl Default for Blend {
    fn default() -> Self {
        Self {
            from: Pose::default(),
            aims: Vec::new(),
            elapsed: 0.,
            length: BLEND,
            slow: Vec::new(),
        }
    }
}
impl Blend {
    /// The bones in `slow` turn no faster than `FASTEST` on their way.
    fn start(&mut self, from: Pose, length: f32, slow: impl Iterator<Item = usize>) {
        *self = Self {
            from,
            length,
            slow: slow.map(|bone| (bone, length)).collect(),
            ..Self::default()
        };
    }
    fn apply(&mut self, pose: &mut Pose, dt: f32, through_rest: bool) {
        self.elapsed += dt;
        let part = (self.elapsed / self.length).clamp(0., 1.);
        let longest = self.slow.iter().map(|slow| slow.1).fold(0., f32::max);
        if part >= 1. && self.elapsed >= longest || self.from.is_empty() {
            self.from = Pose::default();
            return;
        }
        let from = &self.from;
        if self.aims.is_empty() {
            let bones = from.iter().zip(pose.iter());
            self.aims = bones
                .map(|(from, to)| jointed::toward(from.rotation, to.rotation))
                .collect();
            for (bone, length) in &mut self.slow {
                let from = jointed::signed(from[*bone].rotation, Quat::IDENTITY);
                let far = 2. * from.dot(self.aims[*bone]).clamp(-1., 1.).acos();
                *length = length.max(far / FASTEST);
            }
        }
        let bones = pose.bones.iter_mut().zip(from.iter());
        for (at, ((new, old), aim)) in bones.zip(&mut self.aims).enumerate() {
            let slow = self.slow.iter().find(|slow| slow.0 == at);
            let part = slow.map_or(part, |slow| (self.elapsed / slow.1).min(1.));
            *aim = jointed::signed(new.rotation, *aim);
            new.rotation = if through_rest {
                jointed::turn(old.rotation, *aim, part)
            } else {
                old.rotation.slerp(new.rotation, part).normalize()
            };
            new.offset = old.offset.lerp(new.offset, part);
        }
        let target = pose.clone();
        (pose.lift, pose.room, pose.hold) = (from.lift, from.room, from.hold);
        pose.move_toward(&target, part);
    }
}
/// How fast a joint of an arm turns at most after a strike, in radians per second.
const FASTEST: f32 = 14.;
/// Seconds in which one pose changes into another.
const BLEND: f32 = 0.12;
/// The same to and from a pose close to the ground, which is a longer way.
const LOW_BLEND: f32 = 0.15;
impl Animator {
    fn leaps(&self) -> bool {
        matches!(self.clip, Clip::Jump | Clip::Fall)
    }
    /// The last pose as it is once the change to it is over.
    pub fn aim(&self) -> &Pose {
        &self.aim
    }
    /// Where the body faces in the pose that was drawn last.
    pub fn yaw(&self) -> f32 {
        self.heading.yaw
    }
    /// The part of its present stride that a character on foot made.
    pub fn stride(&self) -> Option<f32> {
        let walks = matches!(self.clip, Clip::Walk | Clip::Run)
            && self.shown.as_ref().is_none_or(|shown| !shown.whole);
        walks.then_some(self.phase / TAU)
    }
    pub fn sample(
        &mut self,
        rig: &Rig,
        poses: &Poses,
        state: &Snapshot,
        dt: f32,
        age: f32,
    ) -> Pose {
        let reset = self.epoch != Some(state.epoch) || self.model != rig.source.id;
        let dt = dt.clamp(0., 0.05);
        if reset {
            self.landing = 0.;
            self.falling = 0.;
            self.shown = None;
            self.heading = Heading {
                facing: state.facing,
                yaw: state.heading(),
                ..Heading::default()
            };
        }
        self.heading.follow(state, dt);
        let scale = jointed::scale(rig, state);
        if reset {
            self.bearing = Bearing::settled(state, scale, rig.source.base_height);
        }
        self.bearing
            .follow(state, scale, rig.source.base_height, dt);
        let body = Body::find(rig);
        let mut clip = Clip::select(state);
        if !reset && self.leaps() && state.grounded {
            self.landing = 0.12;
        }
        if self.landing > 0. && clip == Clip::Idle {
            clip = Clip::Land;
        }
        self.landing = (self.landing - dt).max(0.);
        if body.is_some() && rig.is_humanoid() {
            clip = Body::clip(clip, state, &self.bearing);
            if self.leaps() && !matches!(clip, Clip::Jump | Clip::Fall) {
                self.phase = Body::touchdown(self.phase);
            }
        }
        if clip != Clip::Fall {
            self.falling = 0.;
        }
        // Advance a continuous distance phase; speed changes never rephase the feet.
        let mut way = Vec3::ZERO;
        let clock = state.sequence as f64 * 0.02 + f64::from(age.clamp(0., 0.04));
        if reset {
            self.phase = 0.;
            self.clock = clock;
        } else if age <= 0.25 && !state.unavailable {
            let elapsed = (clock - self.clock).clamp(0., 0.05) as f32;
            self.falling += elapsed;
            let speed = Vec3::new(state.velocity[0], 0., state.velocity[2]).length();
            way = Vec3::from_array(state.velocity) * elapsed / scale;
            let stride = scale
                * match &body {
                    Some(body) => body.stride(clip, state, self.bearing.legs),
                    None => {
                        4. * rig.leg_length() * gait_amplitude(clip).sin() * gait_base(clip).cos()
                    }
                };
            self.phase = (self.phase + speed * elapsed / stride.max(0.01) * TAU).rem_euclid(TAU);
            self.clock = self.clock.max(clock);
        } else {
            self.clock = self.clock.max(clock);
        }
        let motion = state
            .pose
            .as_ref()
            .filter(|_| !state.unavailable)
            .and_then(|shown| poses.get(&shown.id))
            .filter(|motion| motion.suits(rig));
        let before = self.shown.as_ref().map(|shown| shown.blend);
        let begins = self.follow(state, motion, way, age);
        let standard = || match &body {
            Some(body) if rig.is_humanoid() => {
                let moment = Moment {
                    phase: self.phase,
                    time: self.clock,
                    falling: self.falling,
                    neck: self.heading.neck,
                    bearing: &self.bearing,
                };
                body.pose(state, clip, moment)
            }
            _ => pose(rig, state, clip, self.phase),
        };
        let mut target = match (motion, &self.shown) {
            (Some(motion), Some(shown)) => {
                let seconds = state.pose.as_ref().and_then(|pose| pose.seconds);
                let part = match &shown.progress {
                    Some(progress) => progress.part(age),
                    None => motion.part(shown.time, seconds, shown.travelled),
                };
                let pose = motion.pose(rig, [state.pitch, self.heading.neck], part);
                if motion.is_part() {
                    motion.over(rig, &pose, standard())
                } else {
                    pose
                }
            }
            _ => standard(),
        };
        if self.mirrored {
            rig.mirror_arms(&mut target);
        }
        let space = state.height / scale;
        target.room = space - rig.source.base_height;
        let moves = self.clip != clip || (body.is_some() && self.bearing.turned);
        let changes = match (before, motion) {
            (None, None) => moves,
            (Some(_), None) => true,
            (_, Some(motion)) => begins || self.space != space || motion.is_part() && moves,
        } || self.mirrored != self.was_mirrored;
        self.was_mirrored = self.mirrored;
        self.aim.clone_from(&target);
        if reset || self.pose.len() != target.len() {
            self.blend = Blend::default();
        } else {
            if changes {
                let after = motion.map(|motion| motion.blend);
                let length = before.unwrap_or(0.).max(after.unwrap_or(0.));
                let low = |clip| {
                    matches!(
                        clip,
                        Clip::Crawl | Clip::Slide | Clip::SlideBack | Clip::Roll
                    )
                };
                let length = match length > 0. {
                    true => length,
                    false if body.is_some() && (low(self.clip) || low(clip)) => LOW_BLEND,
                    false => BLEND,
                };
                // After a strike an arm can have a long way back. A strike itself is there at once.
                let ends = before.is_some()
                    && after.is_none_or(|_| motion.is_some_and(|m| m.own_view.is_none()));
                let arms = ["arm", "lower_arm", "hand"].into_iter().flat_map(|part| {
                    ["left", "right"].map(|side| rig.role(&format!("{side}_{part}")))
                });
                let slow = arms.flatten().filter(|_| ends);
                self.blend.start(self.pose.clone(), length, slow);
                self.through_rest = body.is_some() || before.is_some() || after.is_some();
            }
            self.blend.apply(&mut target, dt, self.through_rest);
        }
        self.pose = target;
        self.space = space;
        self.epoch = Some(state.epoch);
        self.model = rig.source.id.clone();
        self.clip = clip;
        self.pose.clone()
    }
    /// Keeps the time of the pose from a plugin, and says whether it begins now.
    fn follow(&mut self, state: &Snapshot, motion: Option<&Motion>, way: Vec3, age: f32) -> bool {
        let (Some(motion), Some(pose)) = (motion, &state.pose) else {
            self.shown = None;
            return false;
        };
        let time = f64::from(pose.elapsed) + f64::from(age.clamp(0., 0.04));
        if let Some(shown) = &mut self.shown
            && shown.id == pose.id
            && shown.reported <= pose.elapsed + 0.001
        {
            shown.reported = pose.elapsed;
            shown.progress = Progress::next(shown.progress.take(), pose.part, state.sequence);
            shown.time = shown.time.max(time);
            shown.travelled = (shown.travelled + motion.travel(state, way)).rem_euclid(1.);
            return false;
        }
        self.shown = Some(Shown {
            id: pose.id.clone(),
            reported: pose.elapsed,
            time,
            travelled: 0.,
            blend: motion.blend,
            whole: !motion.is_part(),
            progress: Progress::next(None, pose.part, state.sequence),
        });
        true
    }
}
fn gait_amplitude(clip: Clip) -> f32 {
    match clip {
        Clip::Run => 0.95,
        Clip::Sneak => 0.3,
        Clip::Land => 0.35,
        Clip::Crawl => 0.2,
        _ => 0.65,
    }
}
fn gait_base(clip: Clip) -> f32 {
    if clip == Clip::Sneak { 0.9 } else { 0. }
}
// The stance foot travels linearly backwards; the return stroke eases forwards.
fn leg_angle(phase: f32, amplitude: f32, base: f32) -> f32 {
    let cycle = phase.rem_euclid(TAU) / TAU;
    let travel = if cycle < 0.5 {
        1. - 4. * cycle
    } else {
        let t = (cycle - 0.5) * 2.;
        -1. + 2. * t * t * (3. - 2. * t)
    };
    (base.sin() + base.cos() * amplitude.sin() * travel)
        .clamp(-1., 1.)
        .asin()
}
/// Poses for bodies whose legs have no knees.
fn pose(rig: &Rig, s: &Snapshot, clip: Clip, phase: f32) -> Pose {
    let mut pose = Pose::resting(rig);
    let p = &mut pose.bones;
    if !rig.is_humanoid() {
        return pose;
    }
    let speed = Vec3::new(s.velocity[0], 0., s.velocity[2]).length();
    let swing = if speed < 0.1 { 0. } else { phase.sin() };
    let mut angles = [0.; 6]; // torso, head, right/left arms, right/left legs
    angles[1] = s.pitch;
    let mut root = Quat::IDENTITY;
    match clip {
        Clip::Idle => {}
        Clip::Walk | Clip::Run => {
            let a = gait_amplitude(clip);
            if speed >= 0.1 {
                angles[4] = leg_angle(phase, a, 0.);
                angles[5] = leg_angle(phase + PI, a, 0.);
                angles[2] = -angles[4] * 0.7;
                angles[3] = -angles[5] * 0.7;
            }
            angles[0] = if clip == Clip::Run { -0.12 } else { 0. };
        }
        Clip::Sneak => {
            angles[0] = -1.05;
            angles[1] = 1.05 + s.pitch.clamp(-0.1, 0.1);
            angles[4] = if speed >= 0.1 {
                leg_angle(phase, 0.3, 0.9)
            } else {
                0.9
            };
            angles[5] = if speed >= 0.1 {
                leg_angle(phase + PI, 0.3, 0.9)
            } else {
                0.9
            };
            angles[2] = 1.05 + swing * 0.1;
            angles[3] = 1.05 - swing * 0.1;
        }
        Clip::Land => {
            angles[0] = -0.3;
            angles[1] += 0.3;
            angles[4] = 0.6;
            angles[5] = 0.6;
            angles[2] = -0.3;
            angles[3] = -0.3;
        }
        Clip::Crawl => {
            root = Quat::from_rotation_x(-FRAC_PI_2);
            angles[1] = FRAC_PI_2 + s.pitch.clamp(-0.1, 0.1);
            angles[2] = PI + swing * 0.15;
            angles[3] = PI - swing * 0.15;
            angles[4] = swing * 0.2;
            angles[5] = -swing * 0.2;
        }
        Clip::Jump | Clip::Fall => {
            let a = if clip == Clip::Jump { -0.7 } else { -0.3 };
            angles[2] = a;
            angles[3] = a;
            angles[4] = 0.35;
            angles[5] = -0.2;
        }
        Clip::Hang => {
            angles[2] = PI * 0.65 + swing * 0.25;
            angles[3] = PI * 0.65 - swing * 0.25;
            angles[4] = 0.8;
            angles[5] = -0.3;
        }
        Clip::Slide | Clip::SlideBack => {
            root = Quat::from_rotation_x(0.65);
            angles[4] = -1.1;
            angles[5] = -1.1;
            angles[2] = -0.3;
            angles[3] = -0.3;
        }
        Clip::WallSlide => {
            angles[2] = FRAC_PI_2;
            angles[3] = FRAC_PI_2;
            angles[4] = 0.3;
            angles[5] = 0.3;
        }
        Clip::Roll => {
            if let Some(action) = &s.action {
                let t = (action.elapsed / action.duration.max(0.1)).clamp(0., 1.) * TAU;
                root = match action.local_direction.as_str() {
                    "back" | "backward" => Quat::from_rotation_x(t),
                    "left" => Quat::from_rotation_z(t),
                    "right" => Quat::from_rotation_z(-t),
                    _ => Quat::from_rotation_x(-t),
                };
                angles[4] = 1.;
                angles[5] = 1.;
                angles[2] = -1.;
                angles[3] = -1.;
            }
        }
    }
    if let Some(at) = rig.role("root") {
        p[at].rotation = root;
        // Tumble around the body, rather than orbiting the feet.
        let pivot = Vec3::Y * rig.source.base_height * 0.5;
        p[at].offset = pivot - root * pivot;
    }
    let local_velocity =
        Quat::from_rotation_y(s.heading()) * Vec3::new(s.velocity[0], 0., s.velocity[2]);
    let gait_axis = Vec3::new(-local_velocity.z, 0., local_velocity.x).normalize_or_zero();
    for (role, angle) in [
        "torso",
        "head",
        "right_arm",
        "left_arm",
        "right_leg",
        "left_leg",
    ]
    .into_iter()
    .zip(angles)
    {
        if let Some(at) = rig.role(role) {
            p[at].rotation = if matches!(clip, Clip::Walk | Clip::Run)
                && role.ends_with("leg")
                && speed >= 0.1
            {
                Quat::from_axis_angle(gait_axis, angle)
            } else {
                Quat::from_rotation_x(angle)
            };
        }
    }
    // These poses were made for straight limbs; elbows only soften them.
    let elbow = match clip {
        Clip::Run => 1.2,
        Clip::Crawl | Clip::Hang => 0.,
        _ => 0.35,
    };
    for role in ["left_lower_arm", "right_lower_arm"] {
        if let Some(at) = rig.role(role) {
            p[at].rotation = Quat::from_rotation_x(elbow);
        }
    }
    if clip == Clip::Crawl
        && let Some(head) = rig.role("head")
    {
        // Join the back of the upright skull to the horizontal chest.
        let depth = rig.source.bones[head]
            .boxes
            .first()
            .map_or(rig.source.base_height * 0.25, |part| part.size[2]);
        p[head].offset = Vec3::new(0., depth * 0.5, -rig.leg_length() * 0.7);
    }
    pose
}
#[cfg(test)]
#[path = "animation_tests.rs"]
mod tests;
