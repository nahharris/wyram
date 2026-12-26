//! How high the ground is around the eye. Chunks above a cave may not be loaded, so the
//! light cannot see them. It asks here instead how deep a place lies. The finest tiles know
//! this for each of their cells, with all changes that players made. The texture that keeps
//! the heights repeats, so it only holds the tiles in a window around the eye. The proofs in
//! `verification/kani` read this very file.
use wyram_core::worldgen::{TILE_CELLS, TileColumns};

use super::place::TileKey;

/// Only tiles with cells of this size tell the height of the ground.
pub const CELL: i32 = 2;
/// Heights repeat after this many tiles. The finest ring may be wider, so the texture only
/// holds a window of this many tiles around the eye.
const TILES: i32 = 16;
/// Heights along each side of the texture that keeps them.
pub const SIDE: i32 = TILES * TILE_CELLS;
/// Blocks along each side of a tile.
const WIDE: i32 = CELL * TILE_CELLS;
/// The window holds every place up to this many blocks from the eye along X and Z, wherever
/// the eye is in its tile.
const HOLDS: i32 = (TILES - 1) * WIDE / 2;
/// The shaders read heights up to this many blocks from the eye. Half a tile is left for the
/// rounding of positions far from the middle of the world.
pub const REACH: i32 = HOLDS - WIDE / 2;
/// Land reaches at least 352 blocks. Loaded chunks may come to lie 16 chunks around the one
/// of the eye, with a margin of two.
const _: () = assert!(REACH >= 352 && REACH >= (16 + 2 + 1) * 16);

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

/// Parts of the texture, one for each tile of the window.
pub const PARTS: usize = (TILES * TILES) as usize;

/// Remembers what each part of the texture holds, and where the window is. Before the first
/// frame the texture may hold heights of another world.
pub struct Slots {
    pub held: [Slot; PARTS],
    /// The first tile of the window along X and Z. The window is `TILES` tiles wide, so each
    /// part of the texture belongs to exactly one of its tiles.
    pub first: [i32; 2],
}

impl Default for Slots {
    fn default() -> Self {
        Self {
            held: [Slot::Outdated; PARTS],
            first: Self::first([0; 2]),
        }
    }
}

impl Slots {
    /// The first tile of the window around an eye in the given block.
    pub fn first(eye: [i32; 2]) -> [i32; 2] {
        let tile = |block| (i64::from(block) - i64::from(HOLDS)).div_euclid(i64::from(WIDE));
        eye.map(|block| tile(block) as i32)
    }

    /// Whether a tile tells heights and lies in the window. No two tiles lie 2^32 tiles
    /// apart, so wrapping lets none in from outside.
    pub fn holds(&self, [cell, x, z]: TileKey) -> bool {
        let inside = |at: i32, first: i32| (0..TILES).contains(&at.wrapping_sub(first));
        cell == CELL && inside(x, self.first[0]) && inside(z, self.first[1])
    }

    /// The tile of the window that a part of the texture belongs to.
    pub fn due(&self, index: usize) -> TileKey {
        let index = index as i32;
        let at =
            |part: i32, first: i32| first.wrapping_add(part.wrapping_sub(first).rem_euclid(TILES));
        [
            CELL,
            at(index % TILES, self.first[0]),
            at(index / TILES, self.first[1]),
        ]
    }

    fn index([_, x, z]: TileKey) -> usize {
        (z.rem_euclid(TILES) * TILES + x.rem_euclid(TILES)) as usize
    }

    fn place(index: usize) -> [i32; 2] {
        let index = index as i32;
        [index % TILES, index / TILES].map(|v| v * TILE_CELLS)
    }

    /// Moves the window and tells whether it moved. Heights of tiles that it leaves behind
    /// are no longer wanted.
    pub fn move_to(&mut self, first: [i32; 2]) -> bool {
        let moved = first != self.first;
        if moved {
            self.first = first;
            (0..PARTS).for_each(|index| self.leave_one(index));
        }
        moved
    }

    pub fn leave_one(&mut self, index: usize) {
        if matches!(self.held[index], Slot::Shown(key) if !self.holds(key)) {
            self.held[index] = Slot::Outdated;
        }
    }

    /// The tile whose heights a part of the texture should show and does not.
    pub fn missing(&self, index: usize) -> Option<TileKey> {
        let due = self.due(index);
        (self.held[index] != Slot::Shown(due)).then_some(due)
    }

    /// Where to write the heights of a tile, if it lies in the window.
    pub fn insert(&mut self, key: TileKey) -> Option<[i32; 2]> {
        let index = Self::index(key);
        self.holds(key).then(|| {
            self.held[index] = Slot::Shown(key);
            Self::place(index)
        })
    }

    /// Notes that a tile is dropped. Heights of another tile at its place stay.
    pub fn remove(&mut self, key: TileKey) {
        let slot = &mut self.held[Self::index(key)];
        if *slot == Slot::Shown(key) {
            *slot = Slot::Outdated;
        }
    }

    /// Names each place whose heights must go.
    pub fn clear(&mut self, write: impl FnMut([i32; 2])) {
        (0..PARTS)
            .filter_map(|index| self.clear_one(index))
            .for_each(write);
    }

    pub fn clear_one(&mut self, index: usize) -> Option<[i32; 2]> {
        (self.held[index] == Slot::Outdated).then(|| {
            self.held[index] = Slot::Clear;
            Self::place(index)
        })
    }
}

#[cfg(test)]
#[path = "ground_tests.rs"]
mod tests;
