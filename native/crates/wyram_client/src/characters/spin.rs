//! The view goes around with the body in a strike that takes it once around.
use std::f32::consts::{PI, TAU};

#[derive(Default)]
pub(super) struct Spin {
    angle: f32,
    /// How far the view still was from the body when the pose changed. It gets less from there.
    behind: f32,
    pose: Option<(String, f32)>,
}
impl Spin {
    /// How fast the view comes back when a strike ends on its way, as a part of the way per second.
    const BACK: f32 = 14.;

    pub(super) fn angle(&self) -> f32 {
        self.angle
    }
    /// `shown` is the pose, for how long it is there, and how far the body turned in it.
    pub(super) fn follow(&mut self, shown: Option<(&str, f32, f32)>, dt: f32) -> f32 {
        let to = shown.map_or(0., |(_, _, angle)| angle);
        let goes_on = match (&self.pose, shown) {
            (Some((pose, elapsed)), Some((id, now, _))) => pose == id && *elapsed <= now + 0.001,
            (None, None) => true,
            _ => false,
        };
        if !goes_on {
            self.behind = (self.angle - to + PI).rem_euclid(TAU) - PI;
        }
        self.behind *= (-Self::BACK * dt).exp();
        if self.behind.abs() < 1e-3 {
            self.behind = 0.;
        }
        self.pose = shown.map(|(id, elapsed, _)| (id.to_owned(), elapsed));
        self.angle = to + self.behind;
        self.angle
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_view_goes_once_around_and_never_jumps() {
        let mut spin = Spin::default();
        let mut before = 0.;
        for step in 0..=60 {
            let elapsed = step as f32 * 0.01;
            let shown = (elapsed <= 0.5).then_some(("spin", elapsed, TAU * elapsed / 0.5));
            let angle = spin.follow(shown, 0.01);
            let far = (angle - before + PI).rem_euclid(TAU) - PI;
            assert!((-1e-3..0.13).contains(&far), "{far} at {elapsed}");
            before = angle;
        }
        assert_eq!(before, 0.);
    }
    #[test]
    fn a_strike_that_ends_on_its_way_turns_the_view_back_the_short_way() {
        for (reached, back) in [(1., 1.), (TAU - 1., -1.)] {
            let mut spin = Spin::default();
            spin.follow(Some(("spin", 0., 0.)), 0.);
            assert_eq!(spin.follow(Some(("spin", 0.2, reached)), 0.02), reached);
            let mut left = back;
            for _ in 0..60 {
                let angle = spin.follow(None, 0.01);
                assert!(angle.abs() <= f32::abs(left) && angle * back >= 0.);
                left = angle;
            }
            assert_eq!(left, 0.);
        }
    }
}
