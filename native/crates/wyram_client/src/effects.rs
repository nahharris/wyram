//! What the camera adds so that a player feels speed and impacts. It only changes the picture:
//! the character and its aim stay where they are, and one setting turns all of it off.
//!
//! Every value follows the approved snapshots and eases with exact formulas, so it looks the same
//! at every frame rate. A new effect is one more field of `Feel`.
use crate::{replica::Snapshot, rope::Rope};
use glam::Vec3;
use std::f32::consts::{E, TAU};

/// What the view does in this frame.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Feel {
    /// How far the eye drops after an impact, in blocks.
    pub dip: f32,
    /// How far a run moves the eye of the character down and to its right.
    pub bob: [f32; 2],
    /// How many times as much the picture shows, from side to side.
    pub zoom: f32,
    /// How many times as far a camera stands behind the character.
    pub back: f32,
    /// Where the top of the view leans to, and how far, in radians. It is level.
    pub lean: Vec3,
    /// How strong the lines at the edges are, from 0 to 1.
    pub lines: f32,
    /// Where the character goes, and how far it came, which moves the lines.
    pub way: Vec3,
    pub travelled: f32,
}
impl Default for Feel {
    fn default() -> Self {
        Self {
            dip: 0.,
            bob: [0.; 2],
            zoom: 1.,
            back: 1.,
            lean: Vec3::ZERO,
            lines: 0.,
            way: Vec3::ZERO,
            travelled: 0.,
        }
    }
}
impl Feel {
    /// The field of view in degrees that a player who set `degrees` sees.
    pub fn field_of_view(&self, degrees: f32) -> f32 {
        let wide = (degrees.to_radians() * 0.5).tan() * self.zoom;
        (2. * wide.atan().to_degrees()).min(WIDEST.max(degrees))
    }
    /// Which way the top of a view in this direction points.
    pub fn up(&self, direction: Vec3) -> Vec3 {
        if self.lean == Vec3::ZERO {
            return Vec3::Y;
        }
        let right = direction.cross(Vec3::Y).normalize_or(Vec3::X);
        let (aside, upright) = self.lean.dot(right).clamp(-FURTHEST, FURTHEST).sin_cos();
        right.cross(direction) * upright + right * aside
    }
}

/// Speeds in blocks per second. A walk changes nothing, and a run is clearly wider.
const CALM: f32 = 5.;
/// How much wider the picture gets at most, and how much faster than calm brings most of it.
const WIDER: f32 = 0.5;
const RUSH: f32 = 8.;
/// The widest view in degrees, whatever the player set.
const WIDEST: f32 = 125.;
/// The part of the widening by which a camera falls back as well.
const BACK: f32 = 0.4;
/// How fast the view follows the speed, per second.
const FOLLOW: f32 = 8.;
/// A fall counts as speed from here on, so that jumps don't pump the view.
const FALL: f32 = 6.;
/// Where the lines begin and where they are strongest.
const LINES: [f32; 2] = [12., 26.];

/// Impacts up to this speed don't show.
const SOFT: f32 = 4.;
/// How far the eye drops for each block per second above that.
const DIP: f32 = 0.0085;
/// How fast it drops and comes back: it is lowest after `1 / SPRING` seconds.
const SPRING: f32 = 12.;
/// The most of its height that the eye drops.
const LOWEST: f32 = 0.4;

/// How far a swing leans the view to a hook that is level with the eyes, in radians. The more it is
/// above them the less.
const LEAN: f32 = 0.11;
/// How far it leans to the hand with the rope as well, and the speed at which it does so fully.
const HANDED: f32 = 0.045;
const SWOOP: f32 = 20.;
/// The most that a view leans.
const FURTHEST: f32 = 0.105;

/// How far a run moves the eye down and to each side, and the speed at which it does so fully.
const BOB: f32 = 0.032;
const SWAY: f32 = 0.018;
const RUN: f32 = 10.;
/// How many strides one sway takes. The legs are short and quick, so once for each would shake.
/// The eye is low at every third step, on the left foot and the right one in turn.
const STRIDES: f32 = 3.;

#[derive(Default)]
pub struct Effects {
    epoch: Option<u64>,
    /// The speed that the view shows, which follows the real one.
    speed: f32,
    way: Vec3,
    travelled: f32,
    /// How far the eye dropped after an impact, and how fast it still does.
    dip: f32,
    sinking: f32,
    /// How fast the character came down before this frame.
    fall: f32,
    /// How far a swing leans the view, and where to.
    lean: Vec3,
    /// How much the strides move the eye, and how many it made.
    bob: f32,
    strides: f32,
    height: f32,
}
impl Effects {
    #[cfg(test)]
    fn advance(&mut self, state: Option<&Snapshot>, stride: Option<f32>, on: bool, dt: f32) {
        self.advance_with_hand(state, stride, on, dt, false);
    }

    /// One more frame. `stride` is the part of its present stride that a walking character made.
    pub fn advance_with_hand(
        &mut self,
        state: Option<&Snapshot>,
        stride: Option<f32>,
        on: bool,
        dt: f32,
        left: bool,
    ) {
        let Some(state) = state.filter(|state| on && !state.unavailable) else {
            *self = Self::default();
            return;
        };
        if self.epoch != Some(state.epoch) {
            *self = Self {
                epoch: Some(state.epoch),
                ..Self::default()
            };
        }
        let dt = dt.clamp(0., 0.1);
        let velocity = Vec3::from_array(state.velocity);
        // A bouncy floor throws the character up before it ever stands.
        let thrown = state.transition == "bounce" && velocity.y > 0.;
        if state.grounded || thrown {
            // Its lowest point is this far down.
            let deep = (self.fall - SOFT).max(0.) * DIP;
            self.sinking += deep * SPRING * E;
            self.fall = 0.;
        } else {
            self.fall = (-velocity.y).max(0.);
        }
        let push = self.sinking + SPRING * self.dip;
        let fade = (-SPRING * dt).exp();
        self.dip = (self.dip + push * dt) * fade;
        self.sinking = (self.sinking - SPRING * push * dt) * fade;

        let along = velocity.with_y(0.).length();
        let speed = along.max(self.fall - FALL);
        let follow = 1. - (-FOLLOW * dt).exp();
        self.speed += (speed - self.speed) * follow;
        self.way = velocity.try_normalize().unwrap_or(self.way);
        self.lean += (lean(state, velocity.length(), left) - self.lean) * follow;
        if self.lean.length_squared() < 1e-8 {
            self.lean = Vec3::ZERO;
        }
        // The lines repeat after this many blocks, and a long journey stays exact.
        self.travelled = (self.travelled + velocity.length() * dt) % 512.;

        if let Some(stride) = stride {
            self.strides += (stride - self.strides).rem_euclid(1.);
            self.strides = self.strides.rem_euclid(STRIDES);
        }
        let bob = stride.map_or(0., |_| (along - CALM) / (RUN - CALM));
        self.bob += (bob.clamp(0., 1.) - self.bob) * follow;
        self.height = state.eye_height;
    }

    pub fn feel(&self) -> Feel {
        let wider = WIDER * (1. - (-(self.speed - CALM).max(0.) / RUSH).exp());
        let lines = ((self.speed - LINES[0]) / (LINES[1] - LINES[0])).clamp(0., 1.);
        let sway = TAU * self.strides / STRIDES;
        Feel {
            dip: self.dip.min(LOWEST * self.height),
            bob: [
                BOB * self.bob * 0.5 * (1. - (2. * sway).cos()),
                SWAY * self.bob * sway.sin(),
            ],
            zoom: 1. + wider,
            back: 1. + BACK * wider,
            lean: self.lean,
            lines: lines * lines * (3. - 2. * lines),
            way: self.way,
            travelled: self.travelled,
        }
    }
}

/// Where a swing leans the view to. Nothing else that a rope does leans it.
fn lean(state: &Snapshot, speed: f32, left: bool) -> Vec3 {
    if state.mode != "swing" {
        return Vec3::ZERO;
    }
    let Some(Rope::Attached { hook, .. }) = Rope::of(state) else {
        return Vec3::ZERO;
    };
    let away = Vec3::from_array(hook) - Vec3::new(state.x, state.y, state.z);
    let right = Vec3::new(state.yaw.cos(), 0., state.yaw.sin());
    let right = if left { -right } else { right };
    away.normalize_or_zero().with_y(0.) * LEAN + right * (HANDED * (speed / SWOOP).min(1.))
}

#[cfg(test)]
#[path = "effects_tests.rs"]
mod tests;
