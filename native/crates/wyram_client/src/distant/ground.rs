//! How high the ground is around the eye. Chunks above a cave may not be loaded, so the
//! light cannot see them. It asks here instead how deep a place lies. The finest tiles know
//! this for each of their cells, with all changes that players made. The proofs in
//! `verification/kani` read this very file.
use wyram_core::worldgen::{TILE_CELLS, TileColumns};

use super::place::TileKey;

/// Only tiles with cells of this size tell the height of the ground.
pub const CELL: i32 = 2;
/// Heights repeat after this many tiles. The finest ring is narrower.
const TILES: i32 = 16;
/// Heights along each side of the texture that keeps them.
pub const SIDE: i32 = TILES * TILE_CELLS;

/// Heights in one cell, as read by `underground.wgsl`:
///
/// - the first place above the ground of the cell itself
/// - the first place above the lowest ground in the cells around it
/// - the same for the ground together with the rock over its caves
/// - the underside of that rock in the cell itself, or `NO_ROOF`
pub type Heights = [i16; 4];

/// For places without a tile.
pub const UNKNOWN: Heights = [i16::MIN; 4];
const NO_ROOF: i32 = i16::MAX as i32;

/// The ground of a column, the top of what covers its caves, and the underside of that. A
/// layer above air belongs to the cover if there is at least as much rock as air above the
/// ground up to there. So the rock over a tunnel covers it, and an island or a bridge does
/// not cover the land below. Worlds are low enough for 16 bits, see `Settings::valid`.
pub fn column(low: i32, runs: &[(i32, u16)], solid: &impl Fn(u16) -> bool) -> [i16; 3] {
    let mut bottom = low;
    let [mut rock, mut air] = [0, 0];
    let [mut floor, mut cover] = [low; 2];
    let mut under = NO_ROOF;
    for &(top, id) in runs {
        let thick = top + 1 - bottom;
        bottom = top + 1;
        if !solid(id) {
            air += thick;
        } else if air == 0 {
            [floor, cover] = [bottom; 2];
        } else {
            under = under.min(bottom - thick);
            rock += thick;
            if rock >= air {
                cover = bottom;
            }
        }
    }
    let under = if cover > floor { under } else { NO_ROOF };
    [floor, cover, under].map(|height| height as i16)
}

/// The heights in each cell of a tile, in rows along X.
pub fn measure(tile: &TileColumns, solid: &impl Fn(u16) -> bool) -> Vec<Heights> {
    let wide = TILE_CELLS + 2;
    let columns: Vec<_> = (-1..=TILE_CELLS)
        .flat_map(|z| (-1..=TILE_CELLS).map(move |x| (x, z)))
        .map(|(x, z)| column(tile.low(), tile.column(x, z), solid))
        .collect();
    let at = |x: i32, z: i32| columns[((z + 1) * wide + x + 1) as usize];
    (0..TILE_CELLS)
        .flat_map(|z| (0..TILE_CELLS).map(move |x| (x, z)))
        .map(|(x, z)| {
            // The lowest cell around ignores trunks, and leaves the face of a cliff open.
            let around = || (z - 1..=z + 1).flat_map(|z| (x - 1..=x + 1).map(move |x| at(x, z)));
            let lowest = |i: usize| around().map(|heights| heights[i]).min().unwrap_or(0);
            let [own, _, under] = at(x, z);
            [own, lowest(0), lowest(1), under]
        })
        .collect()
}

/// What one part of the texture holds.
#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Slot {
    /// Heights that nobody wants any longer. The next frame clears them.
    Outdated,
    Clear,
    Shown(TileKey),
}

/// Remembers what each part of the texture holds. Before the first frame that may be heights
/// of another world.
pub struct Slots(pub [Slot; (TILES * TILES) as usize]);

impl Default for Slots {
    fn default() -> Self {
        Self([Slot::Outdated; (TILES * TILES) as usize])
    }
}

impl Slots {
    fn index([_, x, z]: TileKey) -> usize {
        (z.rem_euclid(TILES) * TILES + x.rem_euclid(TILES)) as usize
    }

    fn place(index: usize) -> [i32; 2] {
        let index = index as i32;
        [index % TILES, index / TILES].map(|v| v * TILE_CELLS)
    }

    /// Where to write the heights of a tile, if it has any.
    pub fn insert(&mut self, key: TileKey) -> Option<[i32; 2]> {
        let index = Self::index(key);
        (key[0] == CELL).then(|| {
            self.0[index] = Slot::Shown(key);
            Self::place(index)
        })
    }

    /// Notes that a tile is dropped. Heights of another tile at its place stay.
    pub fn remove(&mut self, key: TileKey) {
        let slot = &mut self.0[Self::index(key)];
        if *slot == Slot::Shown(key) {
            *slot = Slot::Outdated;
        }
    }

    /// Names each place whose heights must go.
    pub fn clear(&mut self, write: impl FnMut([i32; 2])) {
        (0..self.0.len())
            .filter_map(|index| self.clear_one(index))
            .for_each(write);
    }

    pub fn clear_one(&mut self, index: usize) -> Option<[i32; 2]> {
        (self.0[index] == Slot::Outdated).then(|| {
            self.0[index] = Slot::Clear;
            Self::place(index)
        })
    }
}

#[cfg(test)]
#[path = "ground_tests.rs"]
mod tests;
