//! How high the ground is around the eye. Chunks above a cave may not be loaded, so the
//! light cannot see them. It asks here instead how deep a place lies. The finest tiles know
//! this for each of their cells, with all changes that players made.
use std::collections::HashMap;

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
/// How high the ground counts there. Same as in `underground.wgsl`.
pub const UNKNOWN_GROUND: i16 = -32;
const NO_ROOF: i32 = i16::MAX as i32;

/// The ground of a column, the top of what covers its caves, and the underside of that. A
/// layer above air belongs to the cover if there is at least as much rock as air above the
/// ground up to there. So the rock over a tunnel covers it, and an island or a bridge does
/// not cover the land below.
fn column(low: i32, runs: &[(i32, u16)], solid: &impl Fn(u16) -> bool) -> [i32; 3] {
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
    [floor, cover, if cover > floor { under } else { NO_ROOF }]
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
            [own, lowest(0), lowest(1), under].map(|height| height as i16)
        })
        .collect()
}

/// Remembers which tile each part of the texture shows, and its highest ground.
#[derive(Default)]
pub struct Slots(HashMap<[i32; 2], (TileKey, i32)>);

impl Slots {
    /// Where the heights of all tiles lie.
    pub fn all() -> Vec<[i32; 2]> {
        (0..TILES * TILES)
            .map(|i| [i % TILES, i / TILES].map(|v| v * TILE_CELLS))
            .collect()
    }

    fn place([_, x, z]: TileKey) -> [i32; 2] {
        [x, z].map(|v| v.rem_euclid(TILES) * TILE_CELLS)
    }

    /// No height that `underground.wgsl` can read is above this.
    pub fn highest(&self) -> i32 {
        let highest = self.0.values().map(|(_, highest)| *highest);
        highest.fold(i32::from(UNKNOWN_GROUND), i32::max)
    }

    /// Where to write the heights of a tile, if it has any.
    pub fn insert(&mut self, key: TileKey, heights: &[Heights]) -> Option<[i32; 2]> {
        let place = Self::place(key);
        (key[0] == CELL).then(|| {
            // The ground of a cell and what covers it. The other two heights lie below.
            let highest = heights.iter().map(|[own, _, cover, _]| *own.max(cover));
            let highest = highest.max().map_or(i32::MIN, i32::from);
            self.0.insert(place, (key, highest));
            place
        })
    }

    /// What to clear for a dropped tile, unless another one is already there.
    pub fn remove(&mut self, key: TileKey) -> Option<[i32; 2]> {
        let place = Self::place(key);
        (self.0.get(&place).map(|(key, _)| key) == Some(&key)).then(|| {
            self.0.remove(&place);
            place
        })
    }
}

#[cfg(test)]
#[path = "ground_tests.rs"]
mod tests;
