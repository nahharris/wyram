//! What a character went through lately: which way its legs turn, how hard it speeds up or turns,
//! and how it landed. Its poses show that. Nothing here moves a character.
use crate::replica::Snapshot;
use glam::{Quat, Vec3};
use std::f32::consts::PI;

/// How fast the legs turn toward a new way, as a part of what is left per second.
const TURN: f32 = 14.;
/// Legs go backward on a way farther than the first angle from ahead, and forward again on one
/// closer than the second, in radians. So a way right to the side is always taken forward.
const BACK: [f32; 2] = [1.95, 1.75];
/// Below this speed, in heights of the character per second, the legs turn less.
const SLOW: f32 = 0.6;
/// A larger change of the way between two snapshots is a new way and not a curve, in radians.
const SHARP: f32 = 0.5;
/// And so is a larger change of the speed, in blocks of the model per second.
const SUDDEN: f32 = 3.;
/// How fast a push builds up and fades, as a part of the rest per second.
const PUSH: f32 = 11.;
/// The speed of an impact that a landing shows in full, in blocks of the model per second.
const HARD: f32 = 12.;

#[derive(Clone, Copy, Default)]
pub struct Bearing {
    /// How far the legs are turned to the right of the body, in radians. The feet go along the
    /// way in this direction or straight against it.
    pub legs: f32,
    /// They go backward.
    pub back: bool,
    /// The way changed at once, so the feet can't follow it.
    pub turned: bool,
    /// How the velocity changes, as the character sees it, in blocks of its model per second
    /// squared.
    pub push: Vec3,
    /// Seconds since the last landing, and how hard it was from 0 to 1.
    pub landed: f32,
    pub impact: f32,
    fall: f32,
    last: Option<(u64, Vec3)>,
}
impl Bearing {
    /// A character that was going like this for a while.
    pub fn settled(state: &Snapshot, scale: f32, height: f32) -> Self {
        let mut bearing = Self {
            landed: f32::MAX,
            ..Self::default()
        };
        bearing.legs = bearing.turn(state, scale, height);
        bearing
    }
    /// Where the legs should turn now.
    fn turn(&mut self, state: &Snapshot, scale: f32, height: f32) -> f32 {
        let velocity = Vec3::from_array(state.velocity).with_y(0.) / scale;
        let way = Quat::from_rotation_y(state.heading()) * velocity;
        let speed = way.length();
        if speed < 0.05 {
            return 0.;
        }
        let angle = way.x.atan2(-way.z);
        self.back = angle.abs() > BACK[usize::from(self.back)];
        let turn = if self.back {
            angle - PI * angle.signum()
        } else {
            angle
        };
        turn * (speed / (SLOW * height)).min(1.)
    }
    /// One more frame. `height` is that of the standing body, in blocks of its model.
    pub fn follow(&mut self, state: &Snapshot, scale: f32, height: f32, dt: f32) {
        let to = self.turn(state, scale, height);
        self.legs = to + (self.legs - to) * (-TURN * dt).exp();
        let velocity = Vec3::from_array(state.velocity) / scale;
        self.turned = false;
        let mut push = None;
        if let Some((sequence, before)) = self.last
            && state.sequence != sequence
        {
            let ways = [velocity, before].map(|v| v.with_y(0.));
            let new_way = ways.iter().all(|way| way.length() > SLOW * height)
                && ways[0].angle_between(ways[1]) > SHARP;
            self.turned = new_way || ways[0].distance(ways[1]) > SUDDEN;
            let steps = state.sequence.saturating_sub(sequence).max(1);
            push = Some((velocity - before).with_y(0.) / (steps as f32 * 0.02));
        }
        if self.last.is_none() || push.is_some() {
            self.last = Some((state.sequence, velocity));
        }
        if let Some(push) = push {
            let local = Quat::from_rotation_y(state.heading()) * push;
            let ground = f32::from(state.grounded);
            self.push += (local * ground - self.push) * (1. - (-PUSH * 0.02_f32).exp());
        }
        self.landed += dt;
        if !state.grounded {
            self.fall = (-velocity.y).max(0.);
        } else if self.fall > 0. {
            self.impact = (self.fall / HARD).min(1.);
            (self.landed, self.fall) = (0., 0.);
        }
    }
}
