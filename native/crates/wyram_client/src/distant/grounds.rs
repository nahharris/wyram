//! Which heights of the ground the texture shows. The finest ring may be wider than the
//! texture, so only tiles in a window around the eye are written. A tile that is already
//! loaded gets no new packet when the window reaches it. So the heights of every finest tile
//! are kept here, 8 KiB each.
use std::collections::HashMap;

use super::ground::{CELL, Heights, PARTS, Slots};
use super::place::TileKey;

#[derive(Default)]
pub struct Grounds {
    slots: Slots,
    /// The heights of every finest tile that is made and still wanted.
    kept: HashMap<TileKey, Vec<Heights>>,
}

impl Grounds {
    /// Starts a frame for an eye in the given block, before any tile of this frame is kept.
    /// `write` gets the place and the heights of each tile that the window has reached, and
    /// no heights for each place that must be cleared.
    pub fn frame(&mut self, eye: [i32; 2], mut write: impl FnMut([i32; 2], Option<&[Heights]>)) {
        if self.slots.move_to(Slots::first(eye)) {
            for index in 0..PARTS {
                let Some(key) = self.slots.missing(index) else {
                    continue;
                };
                let Some(heights) = self.kept.get(&key) else {
                    continue;
                };
                if let Some(place) = self.slots.insert(key) {
                    write(place, Some(heights));
                }
            }
        }
        self.slots.clear(|place| write(place, None));
    }

    /// Keeps the heights of a tile that was made. `write` gets them if the window holds it.
    pub fn keep(
        &mut self,
        key: TileKey,
        heights: Vec<Heights>,
        write: impl FnOnce([i32; 2], &[Heights]),
    ) {
        if key[0] != CELL {
            return;
        }
        if let Some(place) = self.slots.insert(key) {
            write(place, &heights);
        }
        self.kept.insert(key, heights);
    }

    /// Notes that a tile is dropped. The next frame clears its heights, unless another tile
    /// has taken their place by then.
    pub fn forget(&mut self, key: TileKey) {
        self.kept.remove(&key);
        self.slots.remove(key);
    }

    /// Whether the texture shows a tile.
    #[cfg(test)]
    pub fn shows(&self, key: TileKey) -> bool {
        self.slots.held.contains(&super::ground::Slot::Shown(key))
    }
}

#[cfg(test)]
#[path = "grounds_tests.rs"]
mod tests;
