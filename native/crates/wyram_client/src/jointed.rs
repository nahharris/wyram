//! Poses for bodies with knees and elbows. Angles turn around the axis to the right of the
//! character: positive swings a limb forward from hanging down, and tips the body back.
use crate::animation::Clip;
use crate::bearing::Bearing;
use crate::replica::Snapshot;
use crate::rig::{Pose, Rig};
use glam::{Quat, Vec3};
use std::f32::consts::{FRAC_PI_2, PI, TAU};

/// How a character moves its legs. Lengths are parts of the leg from hip to ankle.
struct Gait {
    /// The part of a cycle that each foot stands on the ground. Below a half, it leaps.
    duty: f32,
    /// How far the hips sink, and how much they rise and fall in a step.
    sink: f32,
    bounce: f32,
    /// How far the hips sit behind the feet, which keeps the shins upright in a crouch.
    seat: f32,
    /// How far a foot may stand in front of the hips, and behind them.
    front: f32,
    back: f32,
    /// How far the heel lifts before the toes leave the ground, in radians.
    heel: f32,
    /// How high a foot is carried forward.
    lift: f32,
    /// Below this many cycles a second, a slower character takes shorter steps instead.
    cadence: f32,
    /// Above this many, a faster character leaps farther instead of moving its legs faster.
    quickest: f32,
    /// How far the body leans over the foot that stands.
    roll: f32,
    /// How far the body bends forward, leans toward the way, and turns with the arms.
    hunch: f32,
    lean: f32,
    twist: f32,
    /// Where the arms hang, how far they swing and how far the elbows bend.
    arm: f32,
    swing: f32,
    elbow: f32,
}
const WALK: Gait = Gait {
    duty: 0.5,
    sink: 0.12,
    bounce: 0.03,
    seat: 0.,
    front: 0.5,
    back: 1.3,
    heel: 0.75,
    lift: 0.3,
    cadence: 2.5,
    quickest: 4.4,
    roll: 0.045,
    hunch: 0.,
    lean: 0.08,
    twist: 0.1,
    arm: 0.05,
    swing: 0.6,
    elbow: 0.45,
};
const RUN: Gait = Gait {
    duty: 0.3,
    sink: 0.16,
    bounce: 0.08,
    seat: 0.,
    front: 0.55,
    back: 1.3,
    heel: 0.95,
    lift: 0.6,
    cadence: 2.5,
    quickest: 4.4,
    roll: 0.03,
    hunch: 0.,
    lean: 0.26,
    twist: 0.16,
    arm: -0.1,
    swing: 0.95,
    elbow: 1.4,
};
const SNEAK: Gait = Gait {
    duty: 0.6,
    sink: 0.4,
    bounce: 0.02,
    seat: 0.3,
    front: 0.5,
    back: 0.75,
    heel: 0.6,
    lift: 0.4,
    cadence: 1.6,
    quickest: 4.4,
    roll: 0.06,
    hunch: 0.5,
    lean: 0.,
    twist: 0.1,
    arm: 0.15,
    swing: 0.3,
    elbow: 1.05,
};
/// A leg never stretches fully, or its knee would snap straight.
const STRETCH: f32 = 0.985;
/// How much of the turn of the legs the chest and the belt take. The head keeps looking ahead.
const CHEST: f32 = 0.58;
const BELT: f32 = 0.8;
/// How far a knee swings to each side of the hip in a crawl, in radians, the part of a cycle that
/// it stands on the ground, and how far the chest tips.
const CRAWL: f32 = 0.55;
const CRAWL_DUTY: f32 = 0.55;
const CRAWL_CHEST: f32 = -1.4;
/// How far the trunk leans for each block per second squared, and at most, in radians.
const SWAY: f32 = 0.011;
const MOST_SWAY: f32 = 0.18;
/// How far the hips drop after the hardest ordinary landing, as a part of the leg, and the seconds
/// until they are lowest.
const DIP: f32 = 0.38;
const RUNNING_DIP: f32 = 0.24;
const DIP_TIME: f32 = 0.08;
/// The speed up at which a jump looks as if it just began, and the speed ahead of a full leap, in
/// blocks per second. How far the feet come up below the body in it, as a part of the leg.
const LEAP_SPEED: f32 = 8.;
const TUCK: f32 = 0.25;
/// A forearm turns a little, or two sides of a bent arm would lie in the same plane.
const TWIST: f32 = 0.06;
/// Seconds of one breath.
const BREATH: f32 = 3.2;
/// Seconds of coming down before the arms open, longer than any jump on level ground, and seconds
/// until they are open.
const ARMS_WAIT: f32 = 0.45;
const ARMS_OPEN: f32 = 0.3;
/// The cosine of half the angle up to which a joint takes the short way.
const NEAR: f32 = 0.7;

const ARMS: [[&str; 2]; 2] = [
    ["right_arm", "right_lower_arm"],
    ["left_arm", "left_lower_arm"],
];
const LEGS: [[&str; 3]; 2] = [
    ["right_leg", "right_lower_leg", "right_foot"],
    ["left_leg", "left_lower_leg", "left_foot"],
];

/// How many blocks one unit of the model is.
pub fn scale(rig: &Rig, state: &Snapshot) -> f32 {
    state.standing_height.unwrap_or(rig.source.base_height) / rig.source.base_height
}
fn gait(clip: Clip) -> &'static Gait {
    match clip {
        Clip::Run => &RUN,
        Clip::Sneak => &SNEAK,
        _ => &WALK,
    }
}
fn smooth(t: f32) -> f32 {
    let t = t.clamp(0., 1.);
    t * t * (3. - 2. * t)
}
fn pitch(angle: f32) -> Quat {
    Quat::from_rotation_x(angle)
}
/// A turn to the right as seen from above.
fn right(angle: f32) -> Quat {
    Quat::from_rotation_y(-angle)
}
/// Leans what stands upright toward this direction, by its length in radians.
fn tip(way: Vec3) -> Quat {
    Quat::from_scaled_axis(Vec3::Y.cross(way))
}
/// The angle of a bone that rests along `offset`, measured from hanging down.
fn slant(offset: Vec3) -> f32 {
    (-offset.z).atan2(-offset.y)
}

/// The sign of the turn `to` that a joint takes on its way from another turn. It leads through
/// the resting pose, because the short way may bend a limb through the back, unless that is a
/// long way around for a small step.
pub fn toward(from: Quat, to: Quat) -> Quat {
    let direct = signed(to, Quat::IDENTITY);
    if signed(from, Quat::IDENTITY).dot(direct) < -NEAR {
        -direct
    } else {
        direct
    }
}
/// The same turn with the sign that is closer to another one.
pub fn signed(turn: Quat, near: Quat) -> Quat {
    if turn.dot(near) < 0. { -turn } else { turn }
}
/// Part of the way from one turn of a joint to another, whose sign says which way around.
pub fn turn(from: Quat, to: Quat, part: f32) -> Quat {
    let from = signed(from, Quat::IDENTITY);
    let angle = from.dot(to).clamp(-1., 1.).acos();
    if angle.sin() < 0.001 {
        return to;
    }
    (from * ((1. - part) * angle).sin() + to * (part * angle).sin()).normalize()
}

struct Leg {
    hip: Vec3,
    /// From the hip to the knee, and from the knee to the ankle.
    upper: Vec3,
    lower: Vec3,
    /// How far the foot reaches from the ankle: down, forward and back.
    sole: f32,
    toe: f32,
    heel: f32,
    /// Half the width of the foot, and half the depth of the shin.
    wide: f32,
    shin: f32,
}
/// A foot that is about to stand somewhere, as seen from the ground under the hip.
#[derive(Clone, Copy, Default)]
struct Step {
    /// How far the hip is behind that place.
    seat: f32,
    /// Where the flat foot stands along the path.
    along: f32,
    /// How far to the right of that.
    aside: f32,
    up: f32,
    /// How far the heel lifts; negative lifts the toes.
    heel: f32,
}
impl Leg {
    fn find(rig: &Rig, side: &str) -> Option<Self> {
        let hip = rig.role(&format!("{side}_leg"))?;
        let (knee, upper) = rig.below(hip, &format!("{side}_lower_leg"))?;
        let foot = rig.below(knee, &format!("{side}_foot"));
        let lower = foot.map_or(Vec3::NEG_Y * rig.depth(knee), |(_, offset)| offset);
        if upper.length() < 0.001 || lower.length() < 0.001 {
            return None;
        }
        let half = |bone: usize, axis: usize| {
            let sizes = rig.source.bones[bone].boxes.iter();
            sizes.map(|part| part.size[axis] * 0.5).fold(0., f32::max)
        };
        let mut leg = Self {
            hip: rig.origin(hip),
            wide: half(foot.map_or(knee, |(foot, _)| foot), 0),
            shin: half(knee, 2),
            upper,
            lower,
            sole: 0.,
            toe: 0.,
            heel: 0.,
        };
        if let Some((foot, _)) = foot {
            leg.sole = rig.depth(foot);
            for part in &rig.source.bones[foot].boxes {
                leg.toe = leg.toe.max(part.size[2] * 0.5 - part.center[2]);
                leg.heel = leg.heel.max(part.size[2] * 0.5 + part.center[2]);
            }
        }
        Some(leg)
    }
    fn length(&self) -> f32 {
        self.upper.length() + self.lower.length()
    }
    /// The ankle over a foot that rolls over its toes, or over its heel.
    fn ankle(&self, heel: f32) -> Vec3 {
        let edge = Vec3::Z * if heel > 0. { -self.toe } else { self.heel };
        edge + pitch(-heel) * (Vec3::Y * self.sole - edge)
    }
    /// How far from under the hip a stretched leg reaches when the ankle is this much lower.
    fn reach(&self, drop: f32) -> f32 {
        let length = self.length() * STRETCH;
        (length * length - drop * drop).max(0.).sqrt()
    }
    /// How far below the hip these angles of thigh, shin and foot reach.
    fn drop(&self, [thigh, shin, foot]: [f32; 3]) -> f32 {
        let (sine, cosine) = foot.sin_cos();
        self.upper.length() * thigh.cos()
            + self.lower.length() * shin.cos()
            + self.sole * cosine
            + (-self.toe * sine).max(self.heel * sine)
    }
    /// The turns of thigh, shin and foot that put the foot there. The knee points forward.
    fn stand(&self, height: f32, way: Vec3, step: Step) -> [Quat; 3] {
        let ankle = self.ankle(step.heel)
            + way * step.along
            + Vec3::new(step.aside, step.up - height, -step.seat);
        let (upper, lower) = (self.upper.length(), self.lower.length());
        let far = ankle
            .length()
            .max((upper - lower).abs() + 0.05 * upper.min(lower))
            .min(upper + lower - 1e-4);
        let corner = |a: f32, b: f32, c: f32| {
            let cosine = (a * a + b * b - c * c) / (2. * a * b);
            cosine.clamp(-1., 1.).acos()
        };
        let raise = corner(upper, far, lower);
        let bend = PI - corner(upper, lower, far);
        let swing = Quat::from_rotation_arc(Vec3::NEG_Y, ankle.normalize_or(Vec3::NEG_Y));
        [
            swing * pitch(raise - slant(self.upper)),
            swing * pitch(raise - bend - slant(self.lower)),
            pitch(-step.heel),
        ]
    }
}

/// How the legs move at one speed.
struct Pace {
    /// How far the body travels in one cycle, and how full its steps are.
    stride: f32,
    fullness: f32,
    /// As in `Gait`, for this speed.
    duty: f32,
    /// How many times as long its strides are as the legs alone could make them.
    leap: f32,
}

/// What a pose shows besides the snapshot.
#[derive(Clone, Copy)]
pub struct Moment<'a> {
    /// How far the legs are through their cycle, in radians.
    pub phase: f32,
    pub time: f64,
    /// Seconds of coming down.
    pub falling: f32,
    /// How far the head turns to the right of the body.
    pub neck: f32,
    pub bearing: &'a Bearing,
}

pub struct Body<'a> {
    rig: &'a Rig,
    legs: [Option<Leg>; 2],
}
impl<'a> Body<'a> {
    /// A body whose legs, if it has any, bend at the knee.
    pub fn find(rig: &'a Rig) -> Option<Self> {
        let sides = ["right", "left"];
        let legs = sides.map(|side| Leg::find(rig, side));
        let straight =
            |i: usize| legs[i].is_none() && rig.role(&format!("{}_leg", sides[i])).is_some();
        let elbow = |side: &str| {
            rig.role(&format!("{side}_arm"))
                .and_then(|arm| rig.below(arm, &format!("{side}_lower_arm")))
                .is_some()
        };
        let bends = legs.iter().any(Option::is_some) || sides.into_iter().any(elbow);
        (bends && !straight(0) && !straight(1)).then_some(Self { rig, legs })
    }
    fn leg_length(&self) -> f32 {
        let lengths = self.legs.iter().flatten().map(Leg::length);
        lengths
            .reduce(f32::min)
            .unwrap_or(self.rig.source.base_height * 0.25)
    }
    /// A landing only bends the knees of a character that goes on, and a slide depends on the way.
    pub fn clip(clip: Clip, state: &Snapshot, bearing: &Bearing) -> Clip {
        if clip == Clip::Slide && bearing.back {
            return Clip::SlideBack;
        }
        if clip != Clip::Land {
            return clip;
        }
        let speed = Vec3::from_array(state.velocity).with_y(0.).length();
        match (state.posture.as_str(), state.mode.as_str()) {
            ("crouch", _) => Clip::Sneak,
            _ if speed < 0.1 => Clip::Idle,
            (_, "run") => Clip::Run,
            _ => Clip::Walk,
        }
    }
    /// How far a foot stands in front of the hips and behind them on a full step.
    fn step(&self, gait: &Gait, forward: f32) -> [f32; 2] {
        let sink = self.leg_length() * (gait.sink + gait.bounce * (TAU * gait.duty).cos());
        let seat = self.leg_length() * gait.seat * forward;
        let full = [gait.front, gait.back].map(|part| part * self.leg_length());
        self.legs.iter().flatten().fold(full, |[front, back], leg| {
            let height = leg.length() - sink;
            let end = leg.ankle(gait.heel * forward);
            [
                front.min(leg.reach(height) - seat),
                back.min(leg.reach(height + leg.sole - end.y) - end.z * forward + seat),
            ]
        })
    }
    /// How far a knee and a hand stand from below the hip and the shoulder in a crawl.
    fn crawl_reach(&self) -> f32 {
        let thigh = self.legs.iter().flatten().map(|leg| leg.upper.length());
        thigh.reduce(f32::min).unwrap_or(self.leg_length() * 0.5) * CRAWL.sin()
    }
    fn pace(&self, clip: Clip, forward: f32, speed: f32) -> Pace {
        let (stride, cadence, quickest, duty) = if clip == Clip::Crawl {
            let stride = 2. * self.crawl_reach() / CRAWL_DUTY;
            (stride, 1., f32::INFINITY, CRAWL_DUTY)
        } else {
            let gait = gait(clip);
            let [front, back] = self.step(gait, forward);
            let stride = (front + back) / gait.duty;
            (stride, gait.cadence, gait.quickest, gait.duty)
        };
        let stride = stride.max(0.01);
        let fullness = (speed / (stride * cadence)).clamp(0., 1.);
        // A foot stands no farther than the leg reaches, so a longer leap is one with less of it.
        let leap = (speed / (stride * quickest)).max(1.);
        Pace {
            stride: stride * fullness * leap,
            fullness,
            duty: duty / leap,
            leap,
        }
    }
    /// How far the character travels in one cycle of its legs, in units of the model. They wait
    /// while it doesn't walk, and go on from there.
    pub fn stride(&self, clip: Clip, state: &Snapshot, legs: f32) -> f32 {
        if !matches!(clip, Clip::Walk | Clip::Run | Clip::Sneak | Clip::Crawl) {
            return f32::INFINITY;
        }
        let path = Path::of(self.rig, state, legs);
        self.pace(clip, path.forward(), path.speed).stride
    }
    /// Which foot goes ahead in a leap that starts in this phase.
    fn lead(phase: f32) -> usize {
        usize::from(phase < PI)
    }
    /// The phase after a leap, in which that foot comes down.
    pub fn touchdown(phase: f32) -> f32 {
        PI * Self::lead(phase) as f32
    }
    pub fn pose(&self, state: &Snapshot, clip: Clip, moment: Moment) -> Pose {
        let mut figure = Figure {
            body: self,
            turns: vec![None; self.rig.source.bones.len()],
            middle: Vec3::ZERO,
            neck: Vec3::ZERO,
            lift: 0.,
            seat: Vec3::ZERO,
            look: state.pitch,
            moment,
        };
        match clip {
            Clip::Idle | Clip::Land => figure.idle(),
            Clip::Walk | Clip::Run | Clip::Sneak => figure.travel(state, clip),
            Clip::Crawl => figure.crawl(state),
            Clip::Jump | Clip::Fall => figure.air(state),
            Clip::Hang => figure.hang(),
            Clip::Slide => figure.slide(state),
            Clip::SlideBack => figure.slide_back(state),
            Clip::WallSlide => figure.wall_slide(state),
            Clip::Roll => figure.roll(state),
        }
        figure.finish()
    }
}

/// Where the character goes, in units of its model.
struct Path {
    speed: f32,
    /// As its legs see it, which are turned like this.
    way: Vec3,
    hips: Quat,
}
impl Path {
    fn of(rig: &Rig, state: &Snapshot, legs: f32) -> Self {
        let scale = scale(rig, state);
        let velocity = Vec3::from_array(state.velocity).with_y(0.) / scale;
        let way = Quat::from_rotation_y(state.heading()) * velocity.normalize_or_zero();
        // Without a root the legs can't turn below the body.
        let turn = if rig.role("root").is_some() { legs } else { 0. };
        let hips = right(turn);
        let way = if way == Vec3::ZERO {
            hips * Vec3::NEG_Z
        } else {
            way
        };
        Self {
            speed: velocity.length(),
            way: hips.inverse() * way,
            hips,
        }
    }
    fn forward(&self) -> f32 {
        -self.way.z
    }
}

/// A pose in the making. All turns are given as seen from the feet, not from the parent.
struct Figure<'a> {
    body: &'a Body<'a>,
    turns: Vec<Option<Quat>>,
    /// The point the whole body turns around.
    middle: Vec3,
    /// How far the head moves from the neck, in the turn of the body.
    neck: Vec3,
    lift: f32,
    /// Where the hips sit as seen from above the feet.
    seat: Vec3,
    look: f32,
    moment: Moment<'a>,
}
impl Figure<'_> {
    fn turn(&mut self, role: &str, turn: Quat) {
        if let Some(at) = self.body.rig.role(role) {
            self.turns[at] = Some(turn);
        }
    }
    fn finish(self) -> Pose {
        let rig = self.body.rig;
        let (mut pose, turns) = Pose::turned(rig, &self.turns);
        let root = rig.role("root").map_or(Quat::IDENTITY, |at| turns[at]);
        if let Some(at) = rig.role("root") {
            pose.bones[at].offset = self.middle - root * self.middle + self.seat;
        }
        if let Some(at) = rig.role("head") {
            pose.bones[at].offset = self.neck;
        }
        // The belt leans with the body, but the legs stay where they were.
        for role in ["left_leg", "right_leg"] {
            let hips = rig.role("hips");
            if let Some((hips, (leg, rest))) = hips.and_then(|at| Some((at, rig.below(at, role)?)))
            {
                pose.bones[leg].offset = turns[hips].inverse() * root * rest - rest;
            }
        }
        pose.lift = self.lift;
        pose
    }
    /// Turns the whole body around a point.
    fn root(&mut self, turn: Quat, around: Vec3) {
        self.turn("root", turn);
        self.middle = around;
    }
    fn trunk(&mut self, torso: Quat, head: Quat) {
        self.turn("hips", torso);
        self.turn("torso", torso);
        self.turn("head", head);
    }
    /// The head follows the look, up to an angle. `tip` is how far it leans with the body.
    fn head(&mut self, tip: Quat, most: f32) {
        let up = pitch(self.look.clamp(-most, most));
        self.turn("head", tip * right(self.moment.neck) * up);
    }
    /// Upper and lower arm angles, and how far the arm spreads from the body. The right arm is
    /// the first side, as for the legs.
    fn arm(&mut self, side: usize, [upper, lower, out]: [f32; 3], frame: Quat) {
        let [arm, forearm] = ARMS[side];
        let spread = frame * Quat::from_rotation_z(out * self.side(arm));
        let twist = Quat::from_rotation_y(TWIST * self.side(arm));
        self.turn(arm, spread * pitch(upper));
        self.turn(forearm, spread * pitch(lower) * twist);
    }
    /// Puts the palm of a hand at a point as seen from the hips, with the elbow toward `elbow`.
    /// It leans there over an edge that touches the plane with this normal.
    fn hand(&mut self, side: usize, chest: Quat, to: Vec3, normal: Vec3, elbow: Vec3) {
        let rig = self.body.rig;
        let [arm, forearm] = ARMS[side];
        let hips = rig.role("hips").or(rig.role("torso")).or(rig.role("root"));
        let (Some(arm_at), Some(hips)) = (rig.role(arm), hips) else {
            return;
        };
        let shoulder = chest * (rig.origin(arm_at) - rig.origin(hips));
        let Some((lower_at, upper)) = rig.below(arm_at, forearm) else {
            let turn =
                Quat::from_rotation_arc(Vec3::NEG_Y, (to - shoulder).normalize_or(Vec3::NEG_Y));
            self.turn(arm, turn);
            return;
        };
        let palm = rig.depth(lower_at);
        let half = rig.source.bones[lower_at]
            .boxes
            .last()
            .map_or(Vec3::ZERO, |part| Vec3::from_array(part.size) * 0.5);
        let twist = Quat::from_rotation_y(TWIST * self.side(arm));
        let mut turns = [Quat::IDENTITY; 2];
        for _ in 0..4 {
            let bones = [upper.length(), palm];
            turns = bend(
                to + edge(turns[1], half, normal) - shoulder,
                bones,
                elbow,
                false,
            );
            if normal == Vec3::Y {
                // A hand on the ground keeps pointing ahead while the arm swings over it.
                let along = turns[1] * Vec3::Y;
                let across = along.cross(Vec3::Z).normalize_or(Vec3::X);
                turns[1] =
                    Quat::from_mat3(&glam::Mat3::from_cols(across, along, across.cross(along)));
            }
            turns[1] *= twist;
        }
        self.turn(arm, turns[0]);
        self.turn(forearm, turns[1]);
    }
    /// 1 for a limb on the right of the body, and -1 for one on the left.
    fn side(&self, role: &str) -> f32 {
        let rig = self.body.rig;
        rig.role(role).map_or(0., |at| rig.origin(at).x.signum())
    }
    fn leg(&mut self, side: usize, turns: [Quat; 3]) {
        for (role, turn) in LEGS[side].into_iter().zip(turns) {
            self.turn(role, turn);
        }
    }
    /// Thigh, shin and foot angles for each leg, the right one first.
    fn legs(&mut self, legs: [[f32; 3]; 2], frame: Quat) {
        for (side, angles) in legs.into_iter().enumerate() {
            self.leg(side, angles.map(|angle| frame * pitch(angle)));
        }
    }
    fn path(&self, state: &Snapshot) -> Path {
        Path::of(self.body.rig, state, self.moment.bearing.legs)
    }
    fn breath(&self) -> f32 {
        ((self.moment.time / f64::from(BREATH)).fract() as f32 * TAU).sin()
    }
    /// How deep the knees still give after a landing, from 0 to 1.
    fn dip(&self) -> f32 {
        let Bearing { landed, impact, .. } = *self.moment.bearing;
        let t = (landed / DIP_TIME).min(20.);
        impact * t * (1. - t).exp()
    }
    /// How the trunk leans because the character speeds up, brakes or turns.
    fn sway(&self) -> Vec3 {
        (self.moment.bearing.push * SWAY).clamp_length_max(MOST_SWAY)
    }

    fn idle(&mut self) {
        let (breath, dip) = (self.breath(), self.dip());
        let hips = right(self.moment.bearing.legs);
        self.root(hips, Vec3::ZERO);
        let length = self.body.leg_length();
        let seat = 0.25 * dip * length;
        self.seat = hips * Vec3::Z * seat;
        for (side, leg) in self.body.legs.iter().enumerate() {
            if let Some(leg) = leg {
                let sink = (0.025 + 0.012 * breath + DIP * dip) * length;
                let step = Step {
                    seat,
                    ..Step::default()
                };
                let turns = leg.stand(leg.length() + leg.sole - sink, Vec3::NEG_Z, step);
                self.leg(side, turns.map(|turn| hips * turn));
            }
        }
        let sway = tip(self.sway());
        let chest = right(self.moment.bearing.legs * CHEST) * sway;
        self.trunk(
            chest * pitch(-0.02 - 0.012 * breath - 0.4 * dip),
            Quat::IDENTITY,
        );
        self.head(tip(self.sway() * 0.3) * pitch(-0.1 * dip), PI);
        for side in 0..2 {
            let angles = [
                0.02 - 0.35 * dip,
                0.24 + 0.03 * breath + 0.25 * dip,
                0.05 + 0.015 * breath + 0.12 * dip,
            ];
            self.arm(side, angles, chest);
        }
    }
    fn travel(&mut self, state: &Snapshot, clip: Clip) {
        let gait = gait(clip);
        let path = self.path(state);
        let (forward, hips) = (path.forward(), path.hips);
        let Pace {
            fullness,
            duty,
            leap,
            ..
        } = self.body.pace(clip, forward, path.speed);
        self.root(hips, Vec3::ZERO);
        let [front, back] = self.body.step(gait, forward).map(|reach| reach * fullness);
        let length = self.body.leg_length();
        let cycle = self.moment.phase / TAU;
        let bounce = (2. * TAU * (cycle - duty * 0.5)).cos() * fullness;
        let dip = self.dip();
        let still = 0.012 * self.breath() * (1. - fullness);
        let sink = length * (gait.sink + gait.bounce * bounce + still + RUNNING_DIP * dip);
        let seat = length * gait.seat;
        self.seat = hips * Vec3::Z * seat;
        let mut steps = [0, 1].map(|side| {
            let cycle = (cycle + side as f32 * 0.5).fract();
            let mut step = tread(cycle, duty, front, back);
            step.seat = seat;
            // Deep in the knees there is less room for it below the hips.
            let room = leg_room(self.body, sink);
            step.up = (step.up * length * gait.lift * fullness).min(room);
            step.heel *= gait.heel * fullness * forward;
            step
        });
        self.keep_apart(&mut steps, path.way);
        let mut lift = f32::INFINITY;
        for ((side, leg), step) in self.body.legs.iter().enumerate().zip(steps) {
            let Some(leg) = leg else { continue };
            lift = lift.min(step.up);
            let height = leg.length() + leg.sole - sink;
            let turns = leg.stand(height, path.way, step);
            self.leg(side, turns.map(|turn| hips * turn));
        }
        self.lift = if lift.is_finite() { lift } else { 0. };

        // Each arm swings with the leg of the other side.
        let swing = (TAU * (cycle + 0.04)).cos() * fullness * forward;
        let twist = Quat::from_rotation_y(-gait.twist * swing * self.side("right_leg"));
        let chest = right(self.moment.bearing.legs * CHEST);
        // Backward the body leans against the way, to stay over the feet.
        let along = if forward > 0. { 1. } else { 0.25 };
        let lean = gait.lean * (2. - 1. / leap) * fullness * forward.max(0.);
        let lean =
            hips * path.way * lean + hips * Vec3::NEG_Z * gait.lean * (1. - along) * 0.3 * fullness;
        let hunch = chest * Vec3::NEG_Z * (gait.hunch + 0.3 * dip);
        let over = (TAU * (cycle - duty * 0.5)).cos() * fullness * self.side("right_leg");
        let over = hips * Vec3::X * gait.roll * over;
        let lean = lean + over + hunch + self.sway() * along.sqrt();
        // Below a body that bends forward it would stick out.
        let belt = if gait.hunch > 0. { CHEST } else { BELT };
        self.trunk(tip(lean) * twist * chest, Quat::IDENTITY);
        self.turn("hips", tip(lean) * right(self.moment.bearing.legs * belt));
        self.head(tip(lean * 0.15), PI);
        for (side, ahead) in [-swing, swing].into_iter().enumerate() {
            let upper = gait.arm + gait.swing * ahead - 0.2 * dip;
            let elbow = gait.elbow * (1. + 0.3 * ahead);
            self.arm(
                side,
                [upper, upper + elbow, 0.08 + 0.1 * dip],
                twist * chest,
            );
        }
    }
    /// Moves two feet that pass each other to the sides, as far as the boots are wide. That
    /// happens only while the legs still turn toward the way.
    fn keep_apart(&self, steps: &mut [Step; 2], way: Vec3) {
        let [Some(right), Some(left)] = &self.body.legs else {
            return;
        };
        let across = right.hip.x + way.x * steps[0].along - left.hip.x - way.x * steps[1].along;
        let along = (way.z * (steps[0].along - steps[1].along)).abs();
        let (long, wide) = (right.toe + right.heel, right.wide + left.wide);
        let side = (right.hip.x - left.hip.x).signum();
        let near = 1. - smooth((along - long) / (0.4 * long));
        let lacks = (1.04 * wide - across * side).max(0.) * near;
        steps[0].aside = side * lacks * 0.5;
        steps[1].aside = -side * lacks * 0.5;
    }
    /// A jump and a fall in one: how fast the body rises or drops says how far it is through.
    fn air(&mut self, state: &Snapshot) {
        let path = self.path(state);
        let scale = scale(self.body.rig, state);
        let rise = (state.velocity[1] / scale / LEAP_SPEED).clamp(-1., 1.);
        let leap = smooth(path.speed / LEAP_SPEED) * path.forward().max(0.);
        let at = |[up, top, down]: &[Shape; 3]| {
            if rise > 0. {
                mix(top, up, smooth(rise))
            } else {
                mix(top, down, smooth(-rise))
            }
        };
        // Coming down from a jump keeps the arms close. Only a longer fall opens them.
        let open = smooth((self.moment.falling - ARMS_WAIT) / ARMS_OPEN);
        let paddle = self.beat(7.);
        let (sine, cosine) = paddle.sin_cos();
        let plunge = [
            [0.7 + 0.35 * sine, -0.55 + 0.3 * sine, -0.35 + 0.2 * sine],
            [0.2 - 0.35 * sine, -0.95 - 0.3 * sine, -0.8 - 0.2 * sine],
            [0.35 + 0.25 * cosine, 0.75 + 0.3 * cosine, 1.3 + 0.14 * sine],
            [0.35 - 0.25 * cosine, 0.75 - 0.3 * cosine, 1.3 - 0.14 * sine],
            [-0.2, 0., 0.],
        ];
        let shape = mix(&mix(&at(&HOP), &at(&LEAP), leap), &plunge, open);
        let [ahead, behind, front, rear, trunk] = shape;
        let lead = Body::lead(self.moment.phase);
        let order = |a, b| if lead == 0 { [a, b] } else { [b, a] };
        self.root(path.hips, Vec3::ZERO);
        let legs = order(ahead, behind);
        self.legs(legs, path.hips);
        let low =
            |(leg, angles): (&Option<Leg>, [f32; 3])| leg.as_ref().map(|leg| leg.drop(angles));
        let low = self
            .body
            .legs
            .iter()
            .zip(legs)
            .filter_map(low)
            .reduce(f32::max);
        let length = self.body.leg_length();
        self.lift = low.map_or(0., |low| {
            (self.body.rig.leg_length() - low).clamp(0., TUCK * length)
        });
        let chest = right(self.moment.bearing.legs * CHEST);
        let lean = path.hips * path.way * (-trunk[0]) * path.speed.min(1.);
        let lean = lean + chest * Vec3::NEG_Z * -trunk[0] * (1. - path.speed.min(1.));
        self.trunk(tip(lean) * chest, Quat::IDENTITY);
        self.head(Quat::IDENTITY, PI);
        for (side, angles) in order(front, rear).into_iter().enumerate() {
            self.arm(side, angles, chest);
        }
    }
    fn hang(&mut self) {
        self.legs([[1.35, -0.45, 0.2], [0.3, -0.7, -0.3]], Quat::IDENTITY);
        self.trunk(pitch(-0.05), Quat::IDENTITY);
        self.head(Quat::IDENTITY, PI);
        self.arm(0, [2.45, 2.9, 0.], Quat::IDENTITY);
        self.arm(1, [2.1, 2.75, 0.], Quat::IDENTITY);
    }
    /// Both boots and hands brake on the wall, and the body leans away from it.
    fn wall_slide(&mut self, state: &Snapshot) {
        let rig = self.body.rig;
        let shake = 0.02 * self.beat(31.).sin();
        let drag = 0.06 * self.beat(9.).sin();
        self.root(Quat::IDENTITY, Vec3::ZERO);
        let wall = -state.radius / scale(rig, state);
        for (side, (deep, tilt)) in [(0.42, 1.25), (0.74, 1.05)].into_iter().enumerate() {
            let Some(leg) = &self.body.legs[side] else {
                continue;
            };
            let sole = pitch(tilt);
            let to = Vec3::new(0., -deep * leg.length(), wall) - sole * Vec3::NEG_Y * leg.sole;
            // The boot leans on its heel.
            let to = to + Vec3::Z * leg.heel * tilt.cos();
            let bones = [leg.upper.length(), leg.lower.length()];
            let [thigh, shin] = bend(to, bones, Vec3::new(0., 1., -1.), true);
            self.leg(side, [thigh, shin, sole]);
        }
        let chest = pitch(0.14 + shake);
        self.trunk(chest, Quat::IDENTITY);
        self.head(Quat::IDENTITY, PI);
        for (side, high) in [1.5 + drag, 0.98 - drag].into_iter().enumerate() {
            let Some(at) = rig.role(ARMS[side][0]) else {
                continue;
            };
            let shoulder = rig.origin(at) - Vec3::Y * rig.leg_length();
            let to = Vec3::new(shoulder.x * 1.02, shoulder.y * high, wall);
            let elbow = Vec3::new(shoulder.x.signum() * 0.25, -1., 0.5);
            self.hand(side, chest, to, Vec3::Z, elbow);
        }
    }
    /// Feet first on one hip, with the leg ahead stretched out and a hand behind on the ground.
    fn slide(&mut self, state: &Snapshot) {
        let path = self.path(state);
        let hips = path.hips;
        let rough = 0.02 * self.beat(23.).sin();
        self.root(hips * pitch(0.75), Vec3::Y * self.body.rig.leg_length());
        let lead = Body::lead(self.moment.phase);
        let mut ground = self.body.leg_length() * 0.45;
        for side in 0..2 {
            let angles = if side == lead {
                [1.42, 1.3 + rough, 1.15 + 2. * rough]
            } else {
                if let Some(leg) = &self.body.legs[side] {
                    ground = leg.upper.length() * 1.3_f32.cos() + leg.shin;
                }
                [1.3, -1.4, -2.4]
            };
            self.leg(side, angles.map(|angle| hips * pitch(angle)));
        }
        let chest = right(self.moment.bearing.legs * CHEST);
        let trunk = chest * pitch(0.62 + rough);
        self.trunk(trunk, Quat::IDENTITY);
        self.turn("hips", hips * pitch(0.62));
        self.head(chest * pitch(0.05) * chest.inverse(), 0.7);
        self.arm(lead, [1.05, 1.75 + rough, 0.2], chest);
        let long = self.body.leg_length();
        self.brace(
            1 - lead,
            trunk,
            Vec3::new(0.35, -ground, 0.4) * Vec3::new(long, 1., long),
        );
    }
    /// Backward it brakes low on both feet and a hand.
    fn slide_back(&mut self, state: &Snapshot) {
        let hips = self.path(state).hips;
        let rough = 0.02 * self.beat(23.).sin();
        self.root(hips, Vec3::ZERO);
        let lead = Body::lead(self.moment.phase);
        let long = self.body.leg_length();
        self.seat = hips * Vec3::Z * 0.45 * long;
        let mut ground = long * 0.6;
        for (side, leg) in self.body.legs.iter().enumerate() {
            let Some(leg) = leg else { continue };
            let height = leg.length() * 0.5 + leg.sole;
            ground = height;
            let step = if side == lead {
                Step {
                    seat: 0.45 * long,
                    along: 0.4 * long,
                    heel: -0.25 + rough,
                    ..Step::default()
                }
            } else {
                Step {
                    seat: 0.45 * long,
                    along: -0.35 * long,
                    heel: 0.75,
                    ..Step::default()
                }
            };
            let turns = leg.stand(height, Vec3::NEG_Z, step);
            self.leg(side, turns.map(|turn| hips * turn));
        }
        let chest = right(self.moment.bearing.legs * CHEST);
        let trunk = chest * pitch(-0.85 + rough);
        self.trunk(trunk, Quat::IDENTITY);
        self.head(Quat::IDENTITY, 0.7);
        self.brace(
            1 - lead,
            trunk,
            Vec3::new(0.15 * long, -ground, -0.35 * long),
        );
        self.arm(lead, [-0.9, -0.35, 0.5], chest);
    }
    /// Puts a hand on the ground. `to` goes outward, up from the hips and back from the shoulder.
    fn brace(&mut self, side: usize, trunk: Quat, to: Vec3) {
        let rig = self.body.rig;
        let Some(at) = rig.role(ARMS[side][0]) else {
            return;
        };
        let shoulder = trunk * (rig.origin(at) - Vec3::Y * rig.leg_length());
        let out = self.side(ARMS[side][0]);
        let to = shoulder.with_y(0.) + Vec3::new(to.x * out, to.y, to.z);
        self.hand(side, trunk, to, Vec3::Y, Vec3::new(out, 0., 1.));
    }
    /// The angle of something that turns this fast, in radians per second.
    fn beat(&self, speed: f64) -> f32 {
        (self.moment.time * speed).rem_euclid(f64::from(TAU)) as f32
    }
    fn crawl(&mut self, state: &Snapshot) {
        let rig = self.body.rig;
        let path = Path::of(rig, state, 0.);
        let Pace { fullness, .. } = self.body.pace(Clip::Crawl, path.forward(), path.speed);
        let cycle = self.moment.phase / TAU;
        let step = |half: f32| {
            let mut step = tread((cycle + half).fract(), CRAWL_DUTY, 1., 1.);
            step.along *= fullness;
            step.up *= fullness;
            step
        };
        let steps = [step(0.), step(0.5)];
        let reach = self.body.crawl_reach();
        let sway = (TAU * (cycle - 0.02)).cos() * fullness * path.forward();
        let chest = Quat::from_rotation_y(-0.09 * sway)
            * pitch(CRAWL_CHEST)
            * Quat::from_rotation_y(0.08 * sway);
        self.root(pitch(CRAWL_CHEST), Vec3::Y * rig.source.base_height * 0.5);
        self.trunk(chest, Quat::IDENTITY);
        self.head(Quat::IDENTITY, 0.5);
        let mut ground: f32 = 0.;
        for (side, step) in steps.into_iter().enumerate() {
            let Some(leg) = &self.body.legs[side] else {
                continue;
            };
            let thigh = leg.upper.length();
            // A knee swings around the other one, or it would drag on the ground.
            let across = path.way.cross(Vec3::Y);
            let outward = across.x * self.side(LEGS[side][0]);
            let around = if outward < -0.1 || (outward < 0.1 && across.z > 0.) {
                -across
            } else {
                across
            };
            let knee = path.way * step.along * reach + around * step.up * 0.45 * thigh;
            let high = (thigh * thigh - knee.length_squared()).max(0.).sqrt();
            let turn = Quat::from_rotation_arc(Vec3::NEG_Y, (knee - Vec3::Y * high) / thigh);
            let shin = Quat::from_rotation_y(0.12 * step.up * self.side(LEGS[side][0]));
            self.leg(side, [turn, shin * pitch(-FRAC_PI_2), shin * pitch(-2.9)]);
            if step.up < 0.01 {
                ground = ground.max(high + leg.shin);
            }
        }
        if ground == 0. {
            ground = self.body.leg_length() * 0.8;
        }
        for (side, step) in [steps[1], steps[0]].into_iter().enumerate() {
            let role = ARMS[side][0];
            let Some(arm) = rig.role(role) else { continue };
            let shoulder = pitch(CRAWL_CHEST) * (rig.origin(arm) - Vec3::Y * rig.leg_length());
            let out = self.side(role);
            let to = Vec3::new(
                shoulder.x + out * 0.1 * reach,
                -ground,
                shoulder.z + 1.1 * reach,
            ) + path.way * step.along * reach
                + Vec3::Y * step.up * reach * 1.2;
            let elbow = Vec3::new(out * 0.1, 0.2, 1.);
            self.hand(side, chest, to, Vec3::Y, elbow);
        }
        // The chin rests in front of the chest instead of inside it.
        self.neck = Vec3::new(0., 0.3, -0.15) * self.skull();
    }
    /// How deep the head is from front to back.
    fn skull(&self) -> f32 {
        let rig = self.body.rig;
        let head = rig.role("head").map(|at| &rig.source.bones[at].boxes);
        head.and_then(|boxes| boxes.first())
            .map_or(0., |part| part.size[2])
    }
    /// Over the hands into a tight ball, and up onto one foot. To a side the body turns that way.
    fn roll(&mut self, state: &Snapshot) {
        let Some(action) = &state.action else { return };
        let part = (action.elapsed / action.duration.max(0.1)).clamp(0., 1.);
        // It dives in and gets up a little slower than it turns over.
        let turn = (0.7 * part + 0.3 * smooth(part)) * TAU;
        let (way, spin) = match action.local_direction.as_str() {
            "back" | "backward" => (0., pitch(turn)),
            "left" => (-FRAC_PI_2, pitch(-turn)),
            "right" => (FRAC_PI_2, pitch(-turn)),
            _ => (0., pitch(-turn)),
        };
        let way = right(way);
        let spin = way * spin;
        // Backward there is nothing to dive over.
        let back = matches!(action.local_direction.as_str(), "back" | "backward");
        let dive = if back { 0. } else { 1. - smooth(part / 0.25) };
        let rise = smooth((part - 0.82) / 0.18);
        // The middle of the ball it curls into.
        let leg = self.body.leg_length();
        let middle = Vec3::new(0., self.body.rig.leg_length() + 0.35 * leg, -1.1 * leg);
        self.root(spin, middle);
        self.seat = way * (middle + Vec3::Z * 0.8 * leg) - middle;
        self.neck = Vec3::NEG_Y * 0.15 * self.skull() * (1. - rise);
        let lead = Body::lead(self.moment.phase);
        let shape = mix(&mix(&BALL, &DIVE, dive), &RISE, rise);
        let [ahead, behind, front, rear, [trunk, head, _]] = shape;
        let order = |a, b| if lead == 0 { [a, b] } else { [b, a] };
        self.legs(order(ahead, behind), spin);
        self.trunk(spin * pitch(trunk), spin * pitch(head));
        for (side, angles) in order(rear, front).into_iter().enumerate() {
            self.arm(side, angles, spin);
        }
    }
}

/// The start, the middle and the end of a roll. The last line has the turns of trunk and head.
const DIVE: Shape = [
    [0.9, -0.6, -0.3],
    [0.5, -1., -1.1],
    [1.5, 1.9, 0.05],
    [1.3, 1.8, 0.05],
    [-1.1, -1.2, 0.],
];
const BALL: Shape = [
    [1.75, -0.8, -0.7],
    [1.65, -0.9, -0.8],
    [0.6, 1.7, -0.2],
    [0.5, 1.6, -0.2],
    [-1., -1.75, 0.],
];
const RISE: Shape = [
    [1.65, -0.65, 0.],
    [1.1, -1.6, -0.9],
    [0.7, 1.7, 0.1],
    [-0.5, 0.4, 0.2],
    [-1.25, -1.1, 0.],
];

/// How far the middle of a palm moves from where it lay flat on a plane when it leans over one of
/// its edges, which stay where they are.
fn edge(turn: Quat, half: Vec3, normal: Vec3) -> Vec3 {
    [(Vec3::X, half.x), (Vec3::Z, half.z)]
        .into_iter()
        .map(|(axis, half)| {
            let axis = turn * axis;
            let flat = axis.reject_from(normal).normalize_or_zero();
            (axis - flat) * half * axis.dot(normal).signum()
        })
        .sum()
}
/// How high an ankle may come below hips that sank this far.
fn leg_room(body: &Body, sink: f32) -> f32 {
    (0.75 * body.leg_length() - sink).max(0.)
}
/// The turns of the upper and lower part of a limb whose end is there, as seen from its first
/// joint. The second one points toward `joint`.
fn bend(to: Vec3, [upper, lower]: [f32; 2], joint: Vec3, knee: bool) -> [Quat; 2] {
    let along = to.normalize_or(Vec3::NEG_Y);
    let far = to
        .length()
        .max((upper - lower).abs() + 0.05 * upper.min(lower))
        .min((upper + lower) * STRETCH)
        .max(1e-4);
    let aside = joint
        .reject_from(along)
        .normalize_or(along.any_orthonormal_vector());
    let cosine = (upper * upper + far * far - lower * lower) / (2. * upper * far);
    let cosine = cosine.clamp(-1., 1.);
    let middle = (along * cosine + aside * (1. - cosine * cosine).sqrt()) * upper;
    // The front of a limb stays in front, whether it bends like a knee or like an elbow.
    let hinge = aside.cross(along) * if knee { -1. } else { 1. };
    let bone = |way: Vec3| {
        let way = way.normalize_or(along);
        Quat::from_mat3(&glam::Mat3::from_cols(hinge, -way, way.cross(hinge)))
    };
    [bone(middle), bone(along * far - middle)]
}

/// Thigh, shin and foot of the leg ahead and of the other one, upper arm, forearm and spread of
/// the arm on the side of the leg ahead and of the other one, and how far the trunk leans.
type Shape = [[f32; 3]; 5];
fn mix(a: &Shape, b: &Shape, part: f32) -> Shape {
    [0, 1, 2, 3, 4].map(|i| [0, 1, 2].map(|j| a[i][j] + (b[i][j] - a[i][j]) * part))
}
/// Rising, at the top and coming down: a jump on the spot, and one out of a run.
const HOP: [Shape; 3] = [
    [
        [0.2, -0.35, -0.75],
        [-0.1, -0.5, -0.95],
        [0.75, 1.6, 0.12],
        [0.75, 1.6, 0.12],
        [-0.02, 0., 0.],
    ],
    [
        [0.95, -0.7, -0.3],
        [0.6, -0.95, -0.55],
        [0.45, 1.35, 0.2],
        [0.45, 1.35, 0.2],
        [-0.12, 0., 0.],
    ],
    [
        [0.4, -0.3, -0.05],
        [0.15, -0.45, -0.2],
        [0.2, 0.75, 0.26],
        [0.2, 0.75, 0.26],
        [-0.08, 0., 0.],
    ],
];
const LEAP: [Shape; 3] = [
    [
        [1.2, -0.4, -0.2],
        [-0.55, -0.95, -1.2],
        [-0.85, 0.3, 0.14],
        [1.15, 2.3, 0.08],
        [-0.18, 0., 0.],
    ],
    [
        [1.15, 0., 0.1],
        [-0.5, -1.15, -1.3],
        [-0.6, 0.45, 0.2],
        [0.85, 1.95, 0.12],
        [-0.22, 0., 0.],
    ],
    [
        [0.7, -0.05, 0.12],
        [-0.15, -1., -0.95],
        [-0.3, 0.6, 0.24],
        [0.55, 1.4, 0.18],
        [-0.12, 0., 0.],
    ],
];

/// One foot over a cycle: it stands and passes backward at an even speed while it bears the
/// body, rolls onto its toes, and swings forward again. Heights and turns go from 0 to 1.
fn tread(cycle: f32, duty: f32, front: f32, back: f32) -> Step {
    let travel = front + back;
    if cycle < duty {
        let t = cycle / duty;
        return Step {
            along: front - travel * t,
            up: 0.,
            heel: smooth((t - 0.5) * 2.),
            ..Step::default()
        };
    }
    let t = (cycle - duty) / (1. - duty);
    // Follow through behind and swing past the landing point, as a loose leg does.
    let slip = -0.4 * travel * (1. - duty) / duty;
    let ease = slip * t * (1. - t) * (1. - 2. * t);
    Step {
        along: -back + travel * smooth(t) + ease,
        up: (PI * t.powf(0.8)).sin(),
        heel: 1. - smooth(t / 0.6) - 0.3 * (PI * ((t - 0.5) * 2.).clamp(0., 1.)).sin(),
        ..Step::default()
    }
}

#[cfg(test)]
#[path = "jointed_tests.rs"]
mod tests;
