//! Presentation cameras. Character look and edit rays are independent of camera placement.
use crate::{effects::Feel, world::VoxelWorld};
use glam::Vec3;
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub enum Mode {
    #[default]
    First,
    Third,
    Front,
}
pub struct View {
    pub position: Vec3,
    pub direction: Vec3,
    pub show_player: bool,
}
pub struct Camera {
    pub mode: Mode,
    distance: f32,
    /// The height that the eye reached on its way to another posture.
    visual_eye: Option<(u64, f32)>,
    /// How far above the eyes the camera turns around the player.
    raised: f32,
}
/// Who holds on to an edge has their eyes close above it. A camera there would look along the
/// ground, or end up in the wall when the player looks away from it.
const ABOVE_EDGE: f32 = 0.45;

/// Sideways, backward and upward in the horizontal frame of the look.
/// At steep pitch carry the shoulder around behind the player. The sideways
/// part shrinks with the horizontal look, so it cannot dominate the heading.
/// The extra setback and lift together are perpendicular to the aim.
pub(crate) fn shoulder(horizontal: f32, rise: f32, distance: f32) -> [f32; 3] {
    // Close in, an arm longer than the zoom distance would reverse a small pitch.
    // Ease in from level so a shallow look still dips the camera into water.
    let around = 0.75 * distance.min(1. + rise.abs()) * rise;
    [
        0.75 * horizontal,
        around * rise,
        0.125 + around * horizontal,
    ]
}

impl Default for Camera {
    fn default() -> Self {
        Self {
            mode: Mode::First,
            distance: 3.,
            visual_eye: None,
            raised: 0.,
        }
    }
}
impl Camera {
    pub fn cycle(&mut self) {
        self.visual_eye = None;
        self.mode = match self.mode {
            Mode::First => Mode::Third,
            Mode::Third => Mode::Front,
            Mode::Front => Mode::First,
        };
    }
    pub fn zoom(&mut self, amount: f32) {
        if amount.is_finite() {
            self.distance = (self.distance - amount * 0.25).clamp(1., 6.);
        }
    }
    /// Blend only the eye's local height. Translation, jumps and teleports never acquire camera lag.
    /// The effects move it a little further.
    pub fn eye(
        &mut self,
        approved: Vec3,
        state: Option<&crate::replica::Snapshot>,
        dt: f32,
        world: &VoxelWorld,
        feel: &Feel,
    ) -> Vec3 {
        let Some(s) = state else {
            self.visual_eye = None;
            self.raised = 0.;
            return approved;
        };
        let raised = if s.facing.is_some() { ABOVE_EDGE } else { 0. };
        self.raised += (raised - self.raised) * (1. - (-8. * dt.clamp(0., 0.05)).exp());
        let height = s.eye_height;
        let old = self
            .visual_eye
            .filter(|(epoch, _)| *epoch == s.epoch)
            .map_or(height, |(_, h)| h);
        // Water holds a body that dives or comes up, and the eye with it.
        let rate = if matches!(s.mode.as_str(), "swim" | "dive") {
            9.
        } else {
            24.
        };
        let next = old + (height - old) * (1. - (-rate * dt.clamp(0., 0.05)).exp());
        let desired = Vec3::Y * (next - height);
        let shift = |eye: Vec3, by: Vec3| {
            if by.length_squared() < 1e-10 {
                eye
            } else {
                world.camera_eye(eye, by).unwrap_or(eye)
            }
        };
        let safe = shift(approved, desired);
        // Collision can shorten a blend immediately under a low ceiling.
        self.visual_eye = Some((s.epoch, height + safe.y - approved.y));
        // A camera behind the character does not walk.
        let [down, right] = if self.mode == Mode::First {
            feel.bob
        } else {
            [0.; 2]
        };
        let (sin, cos) = s.yaw.sin_cos();
        shift(
            safe,
            Vec3::new(cos, 0., sin) * right - Vec3::Y * (feel.dip + down),
        )
    }
    fn offset(&self, aim: Vec3, sign: f32, back: f32) -> Vec3 {
        let distance = (self.distance * back).min(6.);
        if self.mode != Mode::Third {
            return aim * sign * distance;
        }
        let right = aim.cross(Vec3::Y);
        let [side, behind, lift] = shoulder(right.length(), aim.y, distance);
        let right = right.normalize_or_zero();
        let shoulder = right * side + right.cross(Vec3::Y) * behind + Vec3::Y * lift;
        // Keep the whole offset within the bounded collision-query reach, even at steep pitch.
        (aim * sign * distance + shoulder).normalize_or_zero() * distance
    }
    #[cfg(test)]
    pub fn view(&self, eye: Vec3, aim: Vec3, world: &VoxelWorld, radius: f32) -> View {
        self.view_at(eye, aim, world.aim_point(eye, aim), world, radius, 1.)
    }
    /// The view from this eye onto the target. An outside camera stands `back` times as far away.
    pub fn view_at(
        &self,
        eye: Vec3,
        aim: Vec3,
        target: Vec3,
        world: &VoxelWorld,
        radius: f32,
        back: f32,
    ) -> View {
        let first = View {
            position: eye,
            direction: (target - eye).normalize_or_zero(),
            show_player: false,
        };
        let sign = match self.mode {
            Mode::First => return first,
            Mode::Third => -1.,
            Mode::Front => 1.,
        };
        let above = if self.raised > 0.01 {
            world.camera_eye(eye, Vec3::Y * self.raised).unwrap_or(eye)
        } else {
            eye
        };
        let Some(position) = world.camera_eye(above, self.offset(aim, sign, back)) else {
            return first;
        };
        if position.distance(eye) < (radius + 0.5).max(0.8) {
            return first;
        }
        View {
            position,
            direction: (if self.mode == Mode::Third {
                target
            } else {
                eye
            } - position)
                .normalize_or_zero(),
            show_player: true,
        }
    }
}
#[cfg(test)]
#[path = "camera_tests.rs"]
mod tests;
