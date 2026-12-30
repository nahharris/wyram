//! The gadgets that the player wears, each in a slot with a key of its own.
use crate::hotbar::{Item, Stack};
use winit::keyboard::KeyCode;

/// Each gadget slot has a key of its own.
pub const GADGET_KEYS: [(KeyCode, &str); 3] = [
    (KeyCode::KeyZ, "Z"),
    (KeyCode::KeyX, "X"),
    (KeyCode::KeyC, "C"),
];

#[derive(Default)]
pub struct Gadgets {
    pub slots: [Option<Stack>; GADGET_KEYS.len()],
    /// The one that was used last.
    pub used: usize,
    /// Whether one was used since the last frame.
    pub triggered: bool,
}

impl Gadgets {
    /// Whether the player wears this already.
    pub fn wears(&self, item: Item) -> bool {
        self.slots.iter().flatten().any(|stack| stack.item == item)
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

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_next_gadget_goes_to_a_free_slot_or_the_last_used_one() {
        let mut gadgets = Gadgets::default();
        let [seven, eight, nine] = [7, 8, 9].map(|number| Item {
            number,
            worn: Some(number),
            ..Item::default()
        });
        assert_eq!(gadgets.next(), 0);
        gadgets.slots = [Some(seven.into()), None, Some(nine.into())];
        assert_eq!(gadgets.next(), 1);
        assert!(gadgets.wears(nine) && !gadgets.wears(eight));
        gadgets.slots[1] = Some(eight.into());
        gadgets.touch(2);
        // All are full, so the last one makes room.
        assert_eq!(gadgets.next(), 2);
        assert_eq!(Gadgets::slot_of(KeyCode::KeyX), Some(1));
        assert_eq!(Gadgets::slot_of(KeyCode::KeyV), None);
    }
}
