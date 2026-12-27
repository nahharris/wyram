//! The blocks and weapons at hand, one of them selected, and the gadgets that the player wears.
use winit::keyboard::KeyCode;

pub const SLOTS: usize = 9;
/// Each gadget slot has a key of its own.
pub const GADGET_KEYS: [(KeyCode, &str); 3] = [
    (KeyCode::KeyZ, "Z"),
    (KeyCode::KeyX, "X"),
    (KeyCode::KeyC, "C"),
];

#[derive(Default)]
pub struct Gadgets {
    pub slots: [Option<u16>; GADGET_KEYS.len()],
    /// The one that was used last.
    pub used: usize,
    /// Whether one was used since the last frame.
    pub triggered: bool,
}

impl Gadgets {
    /// Puts a gadget into a slot. Nobody wears the same one twice.
    pub fn wear(&mut self, slot: usize, gadget: u16) {
        for worn in &mut self.slots {
            if *worn == Some(gadget) {
                *worn = None;
            }
        }
        self.slots[slot] = Some(gadget);
        self.touch(slot);
    }

    /// The slot that takes the next gadget: a free one, or the one that was used last.
    pub fn next(&self) -> usize {
        let free = self.slots.iter().position(|slot| slot.is_none());
        free.unwrap_or(self.used)
    }

    pub fn touch(&mut self, slot: usize) {
        self.used = slot;
        self.triggered = true;
    }

    pub fn slot_of(key: KeyCode) -> Option<usize> {
        GADGET_KEYS.iter().position(|(code, _)| *code == key)
    }
}

/// What a slot can hold, by the number that the engine gave it.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Item {
    Block(u16),
    Weapon(u16),
    /// Only fits into the slots of `Gadgets`, and nothing else does.
    Gadget(u16),
}

impl From<u16> for Item {
    fn from(block: u16) -> Self {
        Self::Block(block)
    }
}

#[derive(Default)]
pub struct Hotbar {
    pub slots: [Option<Item>; SLOTS],
    pub selected: usize,
    /// Coalesce inputs between frames, even when they return to the same slot.
    pub triggered: bool,
}

impl Hotbar {
    pub fn item(&self) -> Option<Item> {
        self.slots[self.selected]
    }

    pub fn block(&self) -> Option<u16> {
        match self.item() {
            Some(Item::Block(id)) => Some(id),
            _ => None,
        }
    }

    pub fn weapon(&self) -> Option<u16> {
        match self.item() {
            Some(Item::Weapon(id)) => Some(id),
            _ => None,
        }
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

    /// Fills the bar with the first of these.
    pub fn fill(&mut self, items: impl Iterator<Item = impl Into<Item>>) {
        self.slots = [None; SLOTS];
        for (slot, item) in self.slots.iter_mut().zip(items) {
            *slot = Some(item.into());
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
        bar.fill([7u16, 8].into_iter());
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
    fn a_slot_holds_a_block_or_a_weapon_but_never_both() {
        let mut bar = Hotbar::default();
        bar.fill([Item::Block(3), Item::Weapon(3)].into_iter());
        assert_eq!((bar.block(), bar.weapon()), (Some(3), None));
        bar.select(1);
        assert_eq!((bar.block(), bar.weapon()), (None, Some(3)));
        bar.select(2);
        assert_eq!((bar.block(), bar.weapon()), (None, None));
    }

    #[test]
    fn a_gadget_is_worn_once_and_the_next_one_goes_to_a_free_slot() {
        let mut gadgets = Gadgets::default();
        assert_eq!(gadgets.next(), 0);
        gadgets.wear(1, 7);
        gadgets.wear(0, 7);
        assert_eq!((gadgets.slots, gadgets.next()), ([Some(7), None, None], 1));
        gadgets.wear(1, 8);
        gadgets.wear(2, 9);
        // All are full, so the last one makes room.
        assert_eq!(gadgets.next(), 2);
        assert_eq!(Gadgets::slot_of(KeyCode::KeyX), Some(1));
        assert_eq!(Gadgets::slot_of(KeyCode::KeyV), None);
    }

    #[test]
    fn small_wheel_movements_add_up_to_steps() {
        let mut wheel = Wheel::default();
        assert_eq!([0.5, 0.25, 0.25, 0.0].map(|v| wheel.turn(v)), [0, 0, 1, 0]);
        assert_eq!(wheel.turn(-2.0), -2);
        assert_eq!(wheel.turn(f32::NAN), 0);
    }
}
