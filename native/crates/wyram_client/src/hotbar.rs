//! The items at hand, one of them selected.
pub const SLOTS: usize = 9;

/// What a slot can hold: the number that the engine gave the item, and for each of its traits the number of
/// what it names. An item can have any of them together, or none.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct Item {
    pub number: u16,
    /// The block that it becomes.
    pub places: Option<u16>,
    /// The weapon that it is in the hand.
    pub strikes: Option<u16>,
    /// The gadget that it is in one of the slots of `Gadgets`.
    pub worn: Option<u16>,
}

/// Equal pieces of an item in a slot.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Stack {
    pub item: Item,
    pub amount: u16,
}

impl From<Item> for Stack {
    fn from(item: Item) -> Self {
        Self { item, amount: 1 }
    }
}

impl Item {
    /// Whether it is of use in the hotbar. Only what does nothing but being worn goes to a gadget slot instead.
    pub fn fits_the_hand(self) -> bool {
        self.worn.is_none() || self.places.is_some() || self.strikes.is_some()
    }

    pub fn fits_a_gadget_slot(self) -> bool {
        self.worn.is_some()
    }
}

#[derive(Default)]
pub struct Hotbar {
    pub slots: [Option<Stack>; SLOTS],
    pub selected: usize,
    /// Coalesce inputs between frames, even when they return to the same slot.
    pub triggered: bool,
}

impl Hotbar {
    pub fn item(&self) -> Option<Item> {
        Some(self.slots[self.selected]?.item)
    }

    pub fn block(&self) -> Option<u16> {
        self.item()?.places
    }

    pub fn weapon(&self) -> Option<u16> {
        self.item()?.strikes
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
}

/// The first row of a list when it is scrolled to its end, with this many rows of the screen.
pub fn last_row(items: usize, columns: usize, rows: usize) -> usize {
    items.div_ceil(columns).saturating_sub(rows)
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

    fn bar(items: &[Item]) -> Hotbar {
        let mut bar = Hotbar::default();
        for (slot, item) in bar.slots.iter_mut().zip(items) {
            *slot = Some((*item).into());
        }
        bar
    }

    fn block(id: u16) -> Item {
        Item {
            number: id + 100,
            places: Some(id),
            ..Item::default()
        }
    }

    #[test]
    fn selection_wraps_around_and_ignores_missing_slots() {
        let mut bar = bar(&[7, 8].map(block));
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
    fn the_hand_does_what_the_traits_of_its_item_say() {
        let weapon = Item {
            strikes: Some(3),
            ..Item::default()
        };
        let mut bar = bar(&[block(3), weapon]);
        assert_eq!((bar.block(), bar.weapon()), (Some(3), None));
        bar.select(1);
        assert_eq!((bar.block(), bar.weapon()), (None, Some(3)));
        bar.select(2);
        assert_eq!((bar.block(), bar.weapon()), (None, None));
    }

    #[test]
    fn traits_decide_where_an_item_goes() {
        let fits = |places, strikes, worn| {
            let item = Item {
                number: 5,
                places,
                strikes,
                worn,
            };
            (item.fits_the_hand(), item.fits_a_gadget_slot())
        };
        // Something without a trait can still be carried.
        assert_eq!(fits(None, None, None), (true, false));
        assert_eq!(fits(Some(1), None, None), (true, false));
        assert_eq!(fits(None, None, Some(1)), (false, true));
        // A lantern to put down or to wear, and a shield to strike with.
        assert_eq!(fits(Some(1), None, Some(2)), (true, true));
        assert_eq!(fits(None, Some(1), Some(2)), (true, true));
    }

    #[test]
    fn small_wheel_movements_add_up_to_steps() {
        let mut wheel = Wheel::default();
        assert_eq!([0.5, 0.25, 0.25, 0.0].map(|v| wheel.turn(v)), [0, 0, 1, 0]);
        assert_eq!(wheel.turn(-2.0), -2);
        assert_eq!(wheel.turn(f32::NAN), 0);
    }
}
