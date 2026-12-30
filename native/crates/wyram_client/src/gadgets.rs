//! The gadgets that the player wears, each in a slot with a key of its own.
use crate::hotbar::Item;
use winit::keyboard::KeyCode;

/// Each gadget slot has a key of its own.
pub const GADGET_KEYS: [(KeyCode, &str); 3] = [
    (KeyCode::KeyZ, "Z"),
    (KeyCode::KeyX, "X"),
    (KeyCode::KeyC, "C"),
];

#[derive(Default)]
pub struct Gadgets {
    pub slots: [Option<Item>; GADGET_KEYS.len()],
    /// The one that was used last.
    pub used: usize,
    /// Whether one was used since the last frame.
    pub triggered: bool,
}

impl Gadgets {
    /// Puts a gadget into a slot. Nobody wears the same one twice.
    pub fn wear(&mut self, slot: usize, gadget: Item) {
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

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_gadget_is_worn_once_and_the_next_one_goes_to_a_free_slot() {
        let mut gadgets = Gadgets::default();
        let [seven, eight, nine] = [7, 8, 9].map(|number| Item {
            number,
            worn: Some(number),
            ..Item::default()
        });
        assert_eq!(gadgets.next(), 0);
        gadgets.wear(1, seven);
        gadgets.wear(0, seven);
        assert_eq!(
            (gadgets.slots, gadgets.next()),
            ([Some(seven), None, None], 1)
        );
        gadgets.wear(1, eight);
        gadgets.wear(2, nine);
        // All are full, so the last one makes room.
        assert_eq!(gadgets.next(), 2);
        assert_eq!(Gadgets::slot_of(KeyCode::KeyX), Some(1));
        assert_eq!(Gadgets::slot_of(KeyCode::KeyV), None);
    }
}
