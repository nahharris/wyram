//! The blocks at hand, one of them selected.
pub const SLOTS: usize = 9;

#[derive(Default)]
pub struct Hotbar {
    pub slots: [Option<u16>; SLOTS],
    pub selected: usize,
    /// Coalesce inputs between frames, even when they return to the same slot.
    pub triggered: bool,
}

impl Hotbar {
    pub fn block(&self) -> Option<u16> {
        self.slots[self.selected]
    }

    pub fn select(&mut self, slot: usize) {
        if slot < SLOTS {
            self.selected = slot;
            self.triggered = true;
        }
    }

    /// Moves the selection down the bar, or up for negative steps, around its ends.
    pub fn scroll(&mut self, steps: i32) {
        if steps != 0 {
            self.select((self.selected + steps.rem_euclid(SLOTS as i32) as usize) % SLOTS);
        }
    }

    /// Fills the bar with the first blocks.
    pub fn fill(&mut self, blocks: impl Iterator<Item = u16>) {
        self.slots = [None; SLOTS];
        for (slot, block) in self.slots.iter_mut().zip(blocks) {
            *slot = Some(block);
        }
    }
}

/// Turns wheel movement into whole steps, also for wheels that report small parts.
#[derive(Default)]
pub struct Wheel(f32);

impl Wheel {
    pub fn turn(&mut self, amount: f32) -> i32 {
        if !amount.is_finite() {
            return 0;
        }
        self.0 += amount;
        let steps = self.0.trunc();
        self.0 -= steps;
        steps as i32
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn selection_wraps_around_and_ignores_missing_slots() {
        let mut bar = Hotbar::default();
        bar.fill([7, 8].into_iter());
        assert_eq!(bar.block(), Some(7));
        bar.scroll(1);
        assert_eq!(bar.block(), Some(8));
        bar.scroll(-2);
        assert_eq!((bar.selected, bar.block()), (8, None));
        bar.scroll(1);
        assert_eq!(bar.selected, 0);
        bar.select(SLOTS);
        assert_eq!(bar.selected, 0);
    }

    #[test]
    fn small_wheel_movements_add_up_to_steps() {
        let mut wheel = Wheel::default();
        assert_eq!([0.5, 0.25, 0.25, 0.0].map(|v| wheel.turn(v)), [0, 0, 1, 0]);
        assert_eq!(wheel.turn(-2.0), -2);
        assert_eq!(wheel.turn(f32::NAN), 0);
    }
}
