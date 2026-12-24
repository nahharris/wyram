//! Decides which terrain is drawn in each chunk column: the loaded chunks, or the
//! finest distant tile that is ready. A column changes hands only when its new owner
//! can be drawn, so terrain never leaves a hole while something better loads.
use std::collections::{HashMap, HashSet};
use std::ops::Range;

/// Columns repeat after this many chunks. It exceeds the widest possible view.
pub const SIDE: i32 = 512;
/// Owner of columns shown by loaded chunks. Rings are numbered from 1 outwards.
pub const NEAR: u8 = 0;
pub const NOBODY: u8 = 255;

/// Cell size in blocks, then position in tiles.
pub type TileKey = [i32; 3];

/// Ring number of a cell size.
pub fn ring(cell: i32) -> u8 {
    cell.trailing_zeros() as u8
}

/// Chunk columns along each side of a tile.
fn width(cell: i32) -> i32 {
    cell * 2
}

/// Center and radius of the loaded chunks, then the number of rings.
type View = ([i32; 2], i32, u8);

/// Columns in view that are not drawn as they should be.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Unfinished {
    /// Columns with a place that nothing draws.
    pub undrawn: usize,
    /// These, and columns that coarser terrain draws until the right one is ready.
    pub waiting: usize,
    /// The waiting columns that loaded chunks should draw.
    pub near: usize,
}

pub struct Coverage {
    /// Chunks in a full column.
    layers: u32,
    rings: u8,
    ready: HashSet<[i32; 3]>,
    near: HashMap<[i32; 2], u32>,
    /// Ready tiles, with the number of columns that each one shows.
    tiles: HashMap<TileKey, u32>,
    owners: Vec<u8>,
    changed: Option<Range<usize>>,
    /// The last count and what it was made for, until an owner changes.
    unfinished: Option<(View, Unfinished)>,
}

impl Coverage {
    pub fn new(layers: u32, rings: u8) -> Self {
        let owners = vec![NOBODY; (SIDE * SIDE) as usize];
        Self {
            layers,
            rings,
            ready: HashSet::new(),
            near: HashMap::new(),
            tiles: HashMap::new(),
            owners,
            changed: Some(0..SIDE as usize),
            unfinished: None,
        }
    }

    /// Records whether a loaded chunk is ready to draw.
    pub fn set_chunk(&mut self, key: [i32; 3], ready: bool) {
        let column = [key[0], key[2]];
        if ready {
            if self.ready.insert(key) {
                *self.near.entry(column).or_default() += 1;
            }
        } else if self.ready.remove(&key)
            && let Some(count) = self.near.get_mut(&column)
        {
            *count -= 1;
            if *count == 0 {
                self.near.remove(&column);
            }
        }
        self.update(column);
    }

    pub fn set_tile(&mut self, key: TileKey, ready: bool) {
        if ready {
            self.tiles.entry(key).or_insert(0);
        } else {
            self.tiles.remove(&key);
        }
        let width = width(key[0]);
        for z in key[2] * width..(key[2] + 1) * width {
            for x in key[1] * width..(key[1] + 1) * width {
                self.update([x, z]);
            }
        }
    }

    pub fn owner(&self, column: [i32; 2]) -> u8 {
        self.owners[index(column)]
    }

    /// Whether any column shows this tile.
    pub fn shows(&self, key: &TileKey) -> bool {
        self.tiles.get(key).is_some_and(|columns| *columns > 0)
    }

    /// Whether a loaded chunk is drawn. Until its whole column is ready, a distant tile
    /// may still stand in for it.
    pub fn shows_chunk(&self, key: [i32; 3]) -> bool {
        [NEAR, NOBODY].contains(&self.owner([key[0], key[2]]))
    }

    /// Owners in rows of `SIDE`, and the rows that changed since the last call.
    pub fn take_changes(&mut self) -> Option<(Range<usize>, &[u8])> {
        let rows = self.changed.take()?;
        let side = SIDE as usize;
        Some((
            rows.clone(),
            &self.owners[rows.start * side..rows.end * side],
        ))
    }

    /// Distance in chunks to the nearest column without terrain, up to `last`.
    pub fn frontier(&self, center: [i32; 2], last: i32) -> f32 {
        let mut nearest = last * last;
        // Far columns come and go in whole tiles, so sampling them is enough.
        let step = |distance: i32| (distance.abs() / 16).max(1);
        let mut dz = -last;
        while dz <= last {
            let mut dx = -last;
            while dx <= last {
                let distance = dx * dx + dz * dz;
                if distance < nearest && self.owner([center[0] + dx, center[1] + dz]) == NOBODY {
                    nearest = distance;
                }
                dx += step(dx);
            }
            dz += step(dz);
        }
        (nearest as f32).sqrt()
    }

    /// Counts the columns that still lack the terrain meant for their distance: loaded
    /// chunks up to `near`, then `rings` that each reach twice as far as the one before.
    pub fn unfinished(&mut self, center: [i32; 2], near: i32, rings: u8) -> Unfinished {
        let view = (center, near, rings);
        if let Some((counted, unfinished)) = self.unfinished
            && counted == view
        {
            return unfinished;
        }
        let mut unfinished = Unfinished {
            undrawn: 0,
            waiting: 0,
            near: 0,
        };
        let last = near << rings;
        for dz in -last..=last {
            for dx in -last..=last {
                let distance = dx * dx + dz * dz;
                let Some(wanted) = (NEAR..=rings).find(|ring| distance <= (near << ring).pow(2))
                else {
                    continue;
                };
                let owner = self.owner([center[0] + dx, center[1] + dz]);
                unfinished.undrawn += usize::from(owner == NOBODY);
                unfinished.waiting += usize::from(owner > wanted);
                unfinished.near += usize::from(wanted == NEAR && owner != NEAR);
            }
        }
        self.unfinished = Some((view, unfinished));
        unfinished
    }

    fn update(&mut self, column: [i32; 2]) {
        let tile = |ring: u8| {
            let cell = 1 << ring;
            [
                cell,
                column[0].div_euclid(width(cell)),
                column[1].div_euclid(width(cell)),
            ]
        };
        let owner = if self.near.get(&column) == Some(&self.layers) {
            NEAR
        } else {
            (1..=self.rings)
                .find(|ring| self.tiles.contains_key(&tile(*ring)))
                .unwrap_or(NOBODY)
        };
        let index = index(column);
        let old = std::mem::replace(&mut self.owners[index], owner);
        if old == owner {
            return;
        }
        self.unfinished = None;
        if (1..=self.rings).contains(&old)
            && let Some(columns) = self.tiles.get_mut(&tile(old))
        {
            *columns -= 1;
        }
        if owner != NEAR && owner != NOBODY {
            *self.tiles.get_mut(&tile(owner)).expect("owner is ready") += 1;
        }
        let row = index / SIDE as usize;
        self.changed = Some(match self.changed.take() {
            Some(rows) => rows.start.min(row)..rows.end.max(row + 1),
            None => row..row + 1,
        });
    }
}

fn index(column: [i32; 2]) -> usize {
    (column[1].rem_euclid(SIDE) * SIDE + column[0].rem_euclid(SIDE)) as usize
}

#[cfg(test)]
mod tests {
    use super::*;

    fn load_column(coverage: &mut Coverage, x: i32, z: i32, ready: bool) {
        for y in -1..=1 {
            coverage.set_chunk([x, y, z], ready);
        }
    }

    #[test]
    fn a_column_changes_hands_only_when_its_new_owner_is_complete() {
        let mut coverage = Coverage::new(3, 2);
        assert_eq!(coverage.owner([-1, -1]), NOBODY);
        coverage.set_tile([4, -1, -1], true);
        assert_eq!(coverage.owner([-1, -1]), 2);
        coverage.set_tile([2, -1, -1], true);
        assert_eq!(coverage.owner([-1, -1]), 1);
        assert_eq!(coverage.owner([-5, -1]), 2);

        coverage.set_chunk([-1, 0, -1], true);
        coverage.set_chunk([-1, 0, -1], true);
        coverage.set_chunk([-1, 1, -1], true);
        assert_eq!(coverage.owner([-1, -1]), 1);
        assert!(!coverage.shows_chunk([-1, 0, -1]));
        coverage.set_chunk([-1, -1, -1], true);
        assert_eq!(coverage.owner([-1, -1]), NEAR);
        assert!(coverage.shows_chunk([-1, 0, -1]));

        coverage.set_chunk([-1, 1, -1], false);
        assert_eq!(coverage.owner([-1, -1]), 1);
        coverage.set_tile([2, -1, -1], false);
        assert_eq!(coverage.owner([-1, -1]), 2);
        coverage.set_tile([4, -1, -1], false);
        assert_eq!(coverage.owner([-1, -1]), NOBODY);
    }

    #[test]
    fn chunks_without_a_stand_in_are_drawn_as_they_arrive() {
        let mut coverage = Coverage::new(3, 0);
        coverage.set_chunk([4, 0, 4], true);
        assert!(coverage.shows_chunk([4, 0, 4]));
    }

    #[test]
    fn tiles_hidden_by_better_terrain_are_not_drawn() {
        let mut coverage = Coverage::new(3, 1);
        coverage.set_tile([2, 0, 0], true);
        assert!(coverage.shows(&[2, 0, 0]));
        for x in 0..4 {
            for z in 0..4 {
                load_column(&mut coverage, x, z, true);
            }
        }
        assert!(!coverage.shows(&[2, 0, 0]));
        load_column(&mut coverage, 3, 3, false);
        assert!(coverage.shows(&[2, 0, 0]));
        assert!(!coverage.shows(&[2, 1, 0]));
    }

    #[test]
    fn changes_report_the_rows_to_upload_once() {
        let mut coverage = Coverage::new(3, 1);
        assert_eq!(coverage.take_changes().unwrap().0, 0..512);
        assert!(coverage.take_changes().is_none());
        coverage.set_tile([2, 0, 2], true);
        let (rows, owners) = coverage.take_changes().unwrap();
        assert_eq!(rows, 8..12);
        assert_eq!(owners.len(), 4 * 512);
        assert_eq!(owners[..5], [1, 1, 1, 1, NOBODY]);
        coverage.set_tile([2, 0, 2], true);
        assert!(coverage.take_changes().is_none());
    }

    #[test]
    fn the_frontier_is_the_nearest_gap() {
        let mut coverage = Coverage::new(1, 1);
        assert_eq!(coverage.frontier([0, 0], 22), 0.0);
        for x in -6..6 {
            for z in -6..6 {
                coverage.set_tile([2, x, z], true);
            }
        }
        assert_eq!(coverage.frontier([0, 0], 22), 22.0);
        coverage.set_tile([2, 2, 0], false);
        assert_eq!(coverage.frontier([0, 0], 22), 8.0);
    }

    #[test]
    fn columns_are_unfinished_until_terrain_of_the_right_detail_draws_them() {
        let count = |undrawn, waiting, near| Unfinished {
            undrawn,
            waiting,
            near,
        };
        // Around the center, 13 columns lie within 2 chunks and 49 within 4.
        let mut coverage = Coverage::new(1, 2);
        assert_eq!(coverage.unfinished([0, 0], 2, 1), count(49, 49, 13));
        for x in -1..=0 {
            for z in -1..=0 {
                coverage.set_tile([4, x, z], true);
            }
        }
        assert_eq!(coverage.unfinished([0, 0], 2, 1), count(0, 49, 13));
        for x in -2..2 {
            for z in -2..2 {
                coverage.set_tile([2, x, z], true);
            }
        }
        assert_eq!(coverage.unfinished([0, 0], 2, 1), count(0, 13, 13));
        for x in -2..=2 {
            for z in -2..=2 {
                coverage.set_chunk([x, 0, z], true);
            }
        }
        assert_eq!(coverage.unfinished([0, 0], 2, 1), count(0, 0, 0));
        coverage.set_chunk([0, 0, 0], false);
        assert_eq!(coverage.unfinished([0, 0], 2, 1), count(0, 1, 1));
        // Only the column at [4, 0] of this tile is near enough to matter.
        coverage.set_tile([2, 1, 0], false);
        assert_eq!(coverage.unfinished([0, 0], 2, 1), count(0, 2, 1));
        coverage.set_tile([4, 0, 0], false);
        assert_eq!(coverage.unfinished([0, 0], 2, 1), count(1, 2, 1));
        assert_eq!(coverage.unfinished([-64, 0], 2, 1), count(49, 49, 13));
    }
}
