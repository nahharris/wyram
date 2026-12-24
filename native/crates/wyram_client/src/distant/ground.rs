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

/// Heights in one cell, as read by `underground.wgsl`. Each is the first place above the
/// ground: of the cell itself, and of the lowest cell around it. Then the same for the ground
/// together with the rock over caves, and 1 to tell it from places without a tile.
pub type Heights = [i16; 4];

/// The ground of a column, and the top of what covers its caves. A layer above air belongs to
/// the cover if there is at least as much rock as air above the ground up to there. So the
/// rock over a tunnel covers it, and an island or a bridge does not cover the land below.
fn column(low: i32, runs: &[(i32, u16)], solid: &impl Fn(u16) -> bool) -> [i32; 2] {
    let mut bottom = low;
    let [mut rock, mut air] = [0, 0];
    let [mut floor, mut cover] = [low; 2];
    for &(top, id) in runs {
        let thick = top + 1 - bottom;
        bottom = top + 1;
        if !solid(id) {
            air += thick;
        } else if air == 0 {
            [floor, cover] = [bottom; 2];
        } else {
            rock += thick;
            if rock >= air {
                cover = bottom;
            }
        }
    }
    [floor, cover]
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
            let around = (z - 1..=z + 1).flat_map(|z| (x - 1..=x + 1).map(move |x| at(x, z)));
            let [floor, cover] = around
                .reduce(|a, b| [a[0].min(b[0]), a[1].min(b[1])])
                .expect("a cell has cells around it");
            [at(x, z)[0] as i16, floor as i16, cover as i16, 1]
        })
        .collect()
}

/// Remembers which tile each part of the texture shows.
#[derive(Default)]
pub struct Slots(HashMap<[i32; 2], TileKey>);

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

    /// Where to write the heights of a tile, if it has any.
    pub fn insert(&mut self, key: TileKey) -> Option<[i32; 2]> {
        let place = Self::place(key);
        (key[0] == CELL).then(|| {
            self.0.insert(place, key);
            place
        })
    }

    /// What to clear for a dropped tile, unless another one is already there.
    pub fn remove(&mut self, key: TileKey) -> Option<[i32; 2]> {
        let place = Self::place(key);
        (self.0.get(&place) == Some(&key)).then(|| {
            self.0.remove(&place);
            place
        })
    }
}

#[cfg(test)]
#[path = "ground_tests.rs"]
mod tests;
