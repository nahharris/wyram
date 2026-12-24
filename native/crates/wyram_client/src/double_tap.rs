use std::time::{Duration, Instant};

/// The longest time from one press to the next that still counts as a double tap.
const WINDOW: Duration = Duration::from_millis(300);

/// Tells a key that was tapped and then held from one that was only held.
#[derive(Default)]
pub struct DoubleTap {
    last: Option<Instant>,
    held: bool,
}

impl DoubleTap {
    pub fn press(&mut self, now: Instant) {
        self.held = self
            .last
            .is_some_and(|last| now.duration_since(last) <= WINDOW);
        self.last = Some(now);
    }

    pub fn release(&mut self) {
        self.held = false;
    }

    /// Whether the key is still down after a double tap.
    pub fn held(&self) -> bool {
        self.held
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn only_a_second_press_soon_after_the_first_counts_until_the_release() {
        let start = Instant::now();
        let at = |milliseconds| start + Duration::from_millis(milliseconds);
        let mut key = DoubleTap::default();
        key.press(at(0));
        assert!(!key.held());
        key.release();
        key.press(at(200));
        assert!(key.held());
        key.release();
        assert!(!key.held());
        // Too late after the last press.
        key.press(at(501));
        assert!(!key.held());
        // A long walk before the second press is no tap either.
        key.release();
        key.press(at(2000));
        assert!(!key.held());
    }
}
