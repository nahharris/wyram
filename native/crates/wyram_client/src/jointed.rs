//! Poses for bodies with knees and elbows. Angles turn around the axis to the right of the
//! character: positive swings a limb forward from hanging down, and tips the body back.
use crate::animation::Clip;
use crate::replica::Snapshot;
use crate::rig::{Pose, Rig};
use glam::{Quat, Vec3};
use std::f32::consts::{PI, TAU};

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
    /// How far the body leans forward, and turns with the arms.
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
    front: 0.4,
    back: 0.55,
    heel: 0.3,
    lift: 0.22,
    cadence: 1.6,
    quickest: 4.4,
    lean: 0.5,
    twist: 0.06,
    arm: 0.2,
    swing: 0.25,
    elbow: 0.9,
};
/// A leg never stretches fully, or its knee would snap straight.
const STRETCH: f32 = 0.985;
/// How far the hips turn toward a diagonal path, in radians.
const HIP_TURN: f32 = 0.7;
/// How far a knee swings to each side of the hip in a crawl, in radians.
const CRAWL: f32 = 0.42;
/// Seconds of one breath.
const BREATH: f32 = 3.2;
/// Seconds of coming down before the arms open, longer than any jump on level ground, and seconds
/// until they are open.
const ARMS_WAIT: f32 = 0.45;
const ARMS_OPEN: f32 = 0.3;
/// The cosine of half the angle up to which a joint takes the short way.
const NEAR: f32 = 0.7;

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
    /// From the hip to the knee, and from the knee to the ankle.
    upper: Vec3,
    lower: Vec3,
    /// How far the foot reaches from the ankle: down, forward and back.
    sole: f32,
    toe: f32,
    heel: f32,
}
/// A foot that is about to stand somewhere, as seen from the ground under the hip.
#[derive(Clone, Copy, Default)]
struct Step {
    /// How far the hip is behind that place.
    seat: f32,
    /// Where the flat foot stands along the path.
    along: f32,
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
        let mut leg = Self {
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
    /// The turns of thigh, shin and foot that put the foot there. The knee points forward.
    fn stand(&self, height: f32, way: Vec3, step: Step) -> [Quat; 3] {
        let ankle =
            self.ankle(step.heel) + way * step.along + Vec3::new(0., step.up - height, -step.seat);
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
    fn pace(&self, clip: Clip, forward: f32, speed: f32) -> Pace {
        let (stride, cadence, quickest, duty) = if clip == Clip::Crawl {
            let thigh = self.legs.iter().flatten().map(|leg| leg.upper.length());
            let thigh = thigh.reduce(f32::min).unwrap_or(self.leg_length() * 0.5);
            (4. * thigh * CRAWL.sin(), 1., f32::INFINITY, 0.5)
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
    /// How far the character travels in one cycle of its legs, in units of the model.
    pub fn stride(&self, clip: Clip, state: &Snapshot) -> f32 {
        let path = Path::of(self.rig, state);
        self.pace(clip, path.forward(), path.speed).stride
    }
    pub fn pose(&self, state: &Snapshot, clip: Clip, phase: f32, time: f64, falling: f32) -> Pose {
        let mut figure = Figure {
            body: self,
            turns: vec![None; self.rig.source.bones.len()],
            middle: Vec3::ZERO,
            neck: Vec3::ZERO,
            lift: 0.,
            seat: 0.,
            look: state.pitch,
        };
        match clip {
            Clip::Idle => figure.idle(time),
            Clip::Walk | Clip::Run | Clip::Sneak => figure.travel(state, clip, phase),
            Clip::Crawl => figure.crawl(state, phase),
            Clip::Land => figure.land(),
            Clip::Jump => figure.jump(),
            Clip::Fall => figure.fall(falling),
            Clip::Hang => figure.hang(),
            Clip::Slide => figure.slide(),
            Clip::WallSlide => figure.wall_slide(),
            Clip::Roll => figure.roll(state),
        }
        figure.finish()
    }
}

/// Where the character goes, as it sees it, in units of its model.
struct Path {
    speed: f32,
    way: Vec3,
    /// How far the hips turn so that the legs run along a diagonal path.
    hips: Quat,
}
impl Path {
    fn of(rig: &Rig, state: &Snapshot) -> Self {
        let scale =
            state.standing_height.unwrap_or(rig.source.base_height) / rig.source.base_height;
        let velocity = Vec3::new(state.velocity[0], 0., state.velocity[2]) / scale;
        let way = Quat::from_rotation_y(state.heading()) * velocity.normalize_or(Vec3::NEG_Z);
        // Nothing straight ahead, back or sideways, and the most halfway between them.
        let turn = if rig.role("root").is_some() {
            2. * HIP_TURN * way.x * way.z
        } else {
            0.
        };
        let hips = Quat::from_rotation_y(turn);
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
    /// How far the hips sit behind the feet.
    seat: f32,
    look: f32,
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
            pose.bones[at].offset = self.middle - root * self.middle + Vec3::Z * self.seat;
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
    /// Upper and lower arm angles, and how far the arm spreads from the body. The right arm is
    /// the first side, as for the legs.
    fn arm(&mut self, side: usize, [upper, lower, out]: [f32; 3], frame: Quat) {
        let [arm, forearm] = [
            ["right_arm", "right_lower_arm"],
            ["left_arm", "left_lower_arm"],
        ][side];
        let spread = frame * Quat::from_rotation_z(out * self.side(arm));
        self.turn(arm, spread * pitch(upper));
        self.turn(forearm, spread * pitch(lower));
    }
    /// 1 for a limb on the right of the body, and -1 for one on the left.
    fn side(&self, role: &str) -> f32 {
        let rig = self.body.rig;
        rig.role(role).map_or(0., |at| rig.origin(at).x.signum())
    }
    fn leg(&mut self, side: usize, turns: [Quat; 3]) {
        let roles = [
            ["right_leg", "right_lower_leg", "right_foot"],
            ["left_leg", "left_lower_leg", "left_foot"],
        ][side];
        for (role, turn) in roles.into_iter().zip(turns) {
            self.turn(role, turn);
        }
    }
    /// Thigh, shin and foot angles for each leg, the right one first.
    fn legs(&mut self, legs: [[f32; 3]; 2], frame: Quat) {
        for (side, angles) in legs.into_iter().enumerate() {
            self.leg(side, angles.map(|angle| frame * pitch(angle)));
        }
    }
    /// Both feet flat on the ground. The hips sink and move back by parts of the leg.
    fn stand(&mut self, sink: f32, seat: f32) {
        let length = self.body.leg_length();
        self.seat = seat * length;
        let step = Step {
            seat: self.seat,
            ..Step::default()
        };
        for (side, leg) in self.body.legs.iter().enumerate() {
            if let Some(leg) = leg {
                let height = leg.length() + leg.sole - sink * length;
                self.leg(side, leg.stand(height, Vec3::NEG_Z, step));
            }
        }
    }

    fn idle(&mut self, time: f64) {
        let breath = ((time / f64::from(BREATH)).fract() as f32 * TAU).sin();
        self.stand(0.025 + 0.012 * breath, 0.);
        self.trunk(pitch(-0.02 - 0.012 * breath), pitch(self.look));
        for side in 0..2 {
            self.arm(
                side,
                [0.02, 0.24 + 0.03 * breath, 0.05 + 0.015 * breath],
                Quat::IDENTITY,
            );
        }
    }
    fn travel(&mut self, state: &Snapshot, clip: Clip, phase: f32) {
        let gait = gait(clip);
        let path = Path::of(self.body.rig, state);
        let forward = path.forward();
        let Pace {
            fullness,
            duty,
            leap,
            ..
        } = self.body.pace(clip, forward, path.speed);
        let hips = Quat::IDENTITY.slerp(path.hips, fullness);
        self.root(hips, Vec3::ZERO);
        let way = hips.inverse() * path.hips * path.way;
        let [front, back] = self.body.step(gait, forward).map(|reach| reach * fullness);
        let length = self.body.leg_length();
        let cycle = phase / TAU;
        let bounce = (2. * TAU * (cycle - duty * 0.5)).cos() * fullness;
        let sink = length * (gait.sink + gait.bounce * bounce);
        self.seat = length * gait.seat;
        let mut lift = f32::INFINITY;
        for (side, leg) in self.body.legs.iter().enumerate() {
            let Some(leg) = leg else { continue };
            let cycle = (cycle + side as f32 * 0.5).fract();
            let mut step = tread(cycle, duty, front, back);
            step.seat = length * gait.seat;
            step.up *= length * gait.lift * fullness;
            step.heel *= gait.heel * fullness * forward;
            lift = lift.min(step.up);
            let height = leg.length() + leg.sole - sink;
            let turns = leg.stand(height, way, step);
            self.leg(side, turns.map(|turn| hips * turn));
        }
        self.lift = if lift.is_finite() { lift } else { 0. };

        // Each arm swings with the leg of the other side.
        let swing = (TAU * (cycle + 0.04)).cos() * fullness * forward;
        let twist = Quat::from_rotation_y(-gait.twist * swing * self.side("right_leg"));
        let lean = gait.lean
            * (2. - 1. / leap)
            * if clip == Clip::Sneak {
                1.
            } else {
                fullness * forward
            };
        self.trunk(
            twist * Quat::IDENTITY.slerp(hips, 0.4) * pitch(-lean),
            pitch(self.look - lean * 0.15),
        );
        self.turn("hips", hips * pitch(-lean));
        for (side, ahead) in [-swing, swing].into_iter().enumerate() {
            let upper = gait.arm + gait.swing * ahead;
            let elbow = gait.elbow * (1. + 0.3 * ahead);
            self.arm(side, [upper, upper + elbow, 0.08], twist);
        }
    }
    fn land(&mut self) {
        self.stand(0.42, 0.35);
        self.trunk(pitch(-0.45), pitch(self.look - 0.1));
        for side in 0..2 {
            self.arm(side, [-0.45, 0.45, 0.3], Quat::IDENTITY);
        }
    }
    fn jump(&mut self) {
        self.legs([[0.95, -0.5, -0.45], [-0.3, -0.8, -1.1]], Quat::IDENTITY);
        self.trunk(pitch(-0.1), pitch(self.look));
        self.arm(0, [-0.6, 0.5, 0.2], Quat::IDENTITY);
        self.arm(1, [1.5, 2.5, 0.1], Quat::IDENTITY);
    }
    fn fall(&mut self, falling: f32) {
        self.legs([[0.55, -0.5, -0.25], [0.1, -0.75, -0.55]], Quat::IDENTITY);
        self.trunk(pitch(-0.12), pitch(self.look));
        // Coming down from a jump keeps the arms close. Only a longer fall opens them.
        let open = ((falling - ARMS_WAIT) / ARMS_OPEN).clamp(0., 1.);
        let open = open * open * (3. - 2. * open);
        let out = 0.2 + (1.15 - 0.2) * open;
        for side in 0..2 {
            self.arm(side, [0.35, 0.8, out], Quat::IDENTITY);
        }
    }
    fn hang(&mut self) {
        self.legs([[1.35, -0.45, 0.2], [0.3, -0.7, -0.3]], Quat::IDENTITY);
        self.trunk(pitch(-0.05), pitch(self.look));
        self.arm(0, [2.45, 2.9, 0.], Quat::IDENTITY);
        self.arm(1, [2.1, 2.75, 0.], Quat::IDENTITY);
    }
    fn wall_slide(&mut self) {
        self.legs([[1.05, -0.4, 0.45], [0.6, -0.6, 0.15]], Quat::IDENTITY);
        self.trunk(pitch(0.08), pitch(self.look));
        for side in 0..2 {
            self.arm(side, [0.6, 2.3, 0.1], Quat::IDENTITY);
        }
    }
    fn slide(&mut self) {
        self.root(pitch(0.75), Vec3::Y * self.body.rig.leg_length());
        self.legs([[1.42, 1.32, 1.2], [1.3, -1.4, -2.4]], Quat::IDENTITY);
        self.trunk(pitch(0.6), pitch(self.look.clamp(-0.6, 0.8) + 0.05));
        self.arm(0, [1.1, 1.7, 0.15], Quat::IDENTITY);
        self.arm(1, [-0.9, -0.3, 0.35], Quat::IDENTITY);
    }
    fn crawl(&mut self, state: &Snapshot, phase: f32) {
        let path = Path::of(self.body.rig, state);
        let Pace { fullness, .. } = self.body.pace(Clip::Crawl, path.forward(), path.speed);
        let middle = Vec3::Y * self.body.rig.source.base_height * 0.5;
        self.root(pitch(-1.45), middle);
        let step = |half: f32| {
            let mut step = tread((phase / TAU + half).fract(), 0.5, 1., 1.);
            step.along *= fullness * (1. + 4. * path.forward()).clamp(-1., 1.);
            step
        };
        let steps = [step(0.), step(0.5)];
        self.legs(
            steps.map(|step| [(step.along * CRAWL.sin()).asin(), -1.5, -2.9]),
            Quat::IDENTITY,
        );
        self.trunk(pitch(-1.45), pitch(self.look.clamp(-0.5, 0.5)));
        for side in 0..2 {
            let upper = -0.95 + 0.25 * steps[1 - side].along;
            self.arm(side, [upper, upper + 2.15, 0.15], Quat::IDENTITY);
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
    fn roll(&mut self, state: &Snapshot) {
        let Some(action) = &state.action else { return };
        let turn = (action.elapsed / action.duration.max(0.1)).clamp(0., 1.) * TAU;
        let spin = match action.local_direction.as_str() {
            "back" | "backward" => pitch(turn),
            "left" => Quat::from_rotation_z(turn),
            "right" => Quat::from_rotation_z(-turn),
            _ => pitch(-turn),
        };
        // The middle of the ball it curls into.
        let leg = self.body.leg_length();
        let hips = self.body.rig.leg_length();
        self.root(spin, Vec3::new(0., hips + 0.35 * leg, -1.1 * leg));
        self.seat = 0.8 * leg;
        self.neck = Vec3::NEG_Y * 0.15 * self.skull();
        self.legs([[1.7, -0.75, -0.8]; 2], spin);
        self.trunk(spin * pitch(-1.), spin * pitch(-1.75));
        for side in 0..2 {
            self.arm(side, [0.5, 1.6, -0.25], spin);
        }
    }
}

/// One foot over a cycle: it stands and passes backward at an even speed while it bears the
/// body, rolls onto its toes, and swings forward again. Heights and turns go from 0 to 1.
fn tread(cycle: f32, duty: f32, front: f32, back: f32) -> Step {
    let travel = front + back;
    if cycle < duty {
        let t = cycle / duty;
        return Step {
            seat: 0.,
            along: front - travel * t,
            up: 0.,
            heel: smooth((t - 0.5) * 2.),
        };
    }
    let t = (cycle - duty) / (1. - duty);
    // Follow through behind and swing past the landing point, as a loose leg does.
    let slip = -0.4 * travel * (1. - duty) / duty;
    let ease = slip * t * (1. - t) * (1. - 2. * t);
    Step {
        seat: 0.,
        along: -back + travel * smooth(t) + ease,
        up: (PI * t.powf(0.8)).sin(),
        heel: 1. - smooth(t / 0.6) - 0.3 * (PI * ((t - 0.5) * 2.).clamp(0., 1.)).sin(),
    }
}

#[cfg(test)]
#[path = "jointed_tests.rs"]
mod tests;
