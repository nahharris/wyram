//! Decides which terrain is drawn in each place. A place is as large as a chunk. Loaded
//! chunks mark theirs once they can be drawn, and distant terrain leaves out exactly the
//! marked places. Everywhere else the finest distant tile that is ready is drawn. A place
//! changes hands only when its new owner can be drawn, so terrain never leaves a hole
//! while something better loads.
use std::collections::{BTreeSet, HashMap, HashSet};
use std::ops::Range;

/// Columns repeat after this many chunks. It exceeds the widest possible view.
pub const SIDE: i32 = 512;
/// Layers of chunks repeat after this many. No world is higher.
pub const LAYERS: i32 = u128::BITS as i32;
/// Chunk columns without a distant tile. Rings are numbered from 1 outwards.
pub const NOBODY: u8 = 255;
/// Chunks that may wait for distant terrain after the engine has dropped them. This is
/// more than a full view, so it only limits memory if distant terrain never comes.
const MAX_LEAVING: usize = 16_384;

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
    /// Ready tiles, with the number of columns that each one shows.
    tiles: HashMap<TileKey, u32>,
    /// Ring of the finest ready tile in each column.
    owners: Vec<u8>,
    /// One bit for each layer of a column, set where a loaded chunk is drawn.
    marks: Vec<u128>,
    /// Marked chunks that the engine has dropped. They are drawn until a tile is ready.
    leaving: HashSet<[i32; 3]>,
    /// Rows of columns that changed.
    changed: BTreeSet<usize>,
    /// The last count and what it was made for, until something changes.
    unfinished: Option<(View, Unfinished)>,
}

impl Coverage {
    pub fn new(layers: u32, rings: u8) -> Self {
        let columns = (SIDE * SIDE) as usize;
        Self {
            layers,
            rings,
            tiles: HashMap::new(),
            owners: vec![NOBODY; columns],
            marks: vec![0; columns],
            leaving: HashSet::new(),
            changed: (0..SIDE as usize).collect(),
            unfinished: None,
        }
    }

    /// Marks the place of a loaded chunk that is drawn from now on, even if it is empty.
    pub fn mark(&mut self, key: [i32; 3]) {
        self.leaving.remove(&key);
        let column = [key[0], key[2]];
        let marks = self.marks[index(column)] | bit(key);
        self.set(column, self.owner(column), marks);
    }

    /// Notes that the engine has dropped a chunk. Keep drawing it until `release` names it.
    pub fn leave(&mut self, key: [i32; 3]) {
        if self.is_marked(key) {
            self.leaving.insert(key);
        }
    }

    /// Takes back the marks of dropped chunks that distant terrain can replace now, or that
    /// lie out of view, more than `last` columns from the center. Nothing may draw them
    /// any longer.
    pub fn release(&mut self, center: [i32; 2], last: i32) -> Vec<[i32; 3]> {
        if self.leaving.is_empty() {
            return Vec::new();
        }
        let distance = |key: &[i32; 3]| (key[0] - center[0]).pow(2) + (key[2] - center[1]).pow(2);
        let (mut waiting, mut released): (Vec<_>, Vec<_>) = self.leaving.drain().partition(|key| {
            self.owners[index([key[0], key[2]])] == NOBODY && distance(key) <= last * last
        });
        if waiting.len() > MAX_LEAVING {
            waiting.sort_unstable_by_key(distance);
            released.extend(waiting.drain(MAX_LEAVING..));
        }
        self.leaving.extend(waiting);
        for key in &released {
            let column = [key[0], key[2]];
            let marks = self.marks[index(column)] & !bit(*key);
            self.set(column, self.owner(column), marks);
        }
        released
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
                let column = [x, z];
                let owner = (1..=self.rings)
                    .find(|ring| self.tiles.contains_key(&tile(*ring, column)))
                    .unwrap_or(NOBODY);
                self.set(column, owner, self.marks[index(column)]);
            }
        }
    }

    /// The ring that draws the places of a column that are not marked.
    pub fn owner(&self, column: [i32; 2]) -> u8 {
        self.owners[index(column)]
    }

    /// Whether a loaded chunk is drawn in a place, so that distant terrain is not.
    pub fn is_marked(&self, key: [i32; 3]) -> bool {
        self.marks[index([key[0], key[2]])] & bit(key) != 0
    }

    /// Whether any place shows this tile.
    pub fn shows(&self, key: &TileKey) -> bool {
        self.tiles.get(key).is_some_and(|columns| *columns > 0)
    }

    /// Groups of rows of `SIDE` columns that changed since the last call.
    pub fn take_changes(&mut self) -> Vec<Range<usize>> {
        let mut groups: Vec<Range<usize>> = Vec::new();
        for row in std::mem::take(&mut self.changed) {
            match groups.last_mut() {
                Some(group) if group.end == row => group.end += 1,
                _ => groups.push(row..row + 1),
            }
        }
        groups
    }

    /// Owners and marks of all columns in some rows.
    pub fn rows(&self, rows: Range<usize>) -> (&[u8], &[u128]) {
        let side = SIDE as usize;
        let columns = rows.start * side..rows.end * side;
        (&self.owners[columns.clone()], &self.marks[columns])
    }

    /// Distance in chunks to the nearest column without terrain, up to `last`.
    pub fn frontier(&self, center: [i32; 2], last: i32) -> f32 {
        let empty = |column| self.owner(column) == NOBODY && self.marks[index(column)] == 0;
        let mut nearest = last * last;
        // Far columns come and go in whole tiles, so sampling them is enough.
        let step = |distance: i32| (distance.abs() / 16).max(1);
        let mut dz = -last;
        while dz <= last {
            let mut dx = -last;
            while dx <= last {
                let distance = dx * dx + dz * dz;
                if distance < nearest && empty([center[0] + dx, center[1] + dz]) {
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
                let Some(wanted) = (0..=rings).find(|ring| distance <= (near << ring).pow(2))
                else {
                    continue;
                };
                let column = [center[0] + dx, center[1] + dz];
                if self.is_full(self.marks[index(column)]) {
                    continue;
                }
                let owner = self.owner(column);
                unfinished.undrawn += usize::from(owner == NOBODY);
                // Loaded chunks are wanted where `wanted` is 0.
                unfinished.waiting += usize::from(owner > wanted);
                unfinished.near += usize::from(wanted == 0);
            }
        }
        self.unfinished = Some((view, unfinished));
        unfinished
    }

    fn is_full(&self, marks: u128) -> bool {
        marks.count_ones() == self.layers
    }

    /// Changes a column, and which tile it shows.
    fn set(&mut self, column: [i32; 2], owner: u8, marks: u128) {
        let index = index(column);
        let old = (self.owners[index], self.marks[index]);
        if old == (owner, marks) {
            return;
        }
        for ((owner, marks), shown) in [(old, false), ((owner, marks), true)] {
            if owner != NOBODY
                && !self.is_full(marks)
                && let Some(columns) = self.tiles.get_mut(&tile(owner, column))
            {
                *columns = if shown { *columns + 1 } else { *columns - 1 };
            }
        }
        self.owners[index] = owner;
        self.marks[index] = marks;
        self.changed.insert(index / SIDE as usize);
        self.unfinished = None;
    }
}

/// The tile of a ring that holds a column.
fn tile(ring: u8, column: [i32; 2]) -> TileKey {
    let cell = 1 << ring;
    let [x, z] = column.map(|v| v.div_euclid(width(cell)));
    [cell, x, z]
}

fn index(column: [i32; 2]) -> usize {
    (column[1].rem_euclid(SIDE) * SIDE + column[0].rem_euclid(SIDE)) as usize
}

fn bit(key: [i32; 3]) -> u128 {
    1 << key[1].rem_euclid(LAYERS)
}

#[cfg(test)]
#[path = "coverage_tests.rs"]
mod tests;
