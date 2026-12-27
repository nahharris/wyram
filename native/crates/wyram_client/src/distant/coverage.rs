//! Decides which terrain is drawn in each place. A place is as large as a chunk. Loaded
//! chunks mark theirs once they can be drawn, and distant terrain leaves out exactly the
//! marked places. Everywhere else the finest distant tile that is ready is drawn. A place
//! changes hands only when its new owner can be drawn, so terrain never leaves a hole
//! while something better loads.
use std::collections::{BTreeSet, HashMap, HashSet};
use std::ops::Range;

use super::place::*;

/// Chunks that may wait for distant terrain after the engine has dropped them. This is
/// more than a full radius-18 ball (24,405 chunks including the retention margin).
const MAX_LEAVING: usize = 32_768;

/// What is wanted around the player. Distances are in chunks.
#[cfg(any(test, diagnostics))]
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct View {
    /// The chunk that holds the player's eyes.
    pub center: [i32; 3],
    /// Radius of the loaded chunks.
    pub near: i32,
    pub detail: i32,
    /// Whether they form a ball. Otherwise they are full columns.
    pub ball: bool,
    /// Rings that each reach twice as far as the one before.
    pub rings: u8,
    /// Lowest and highest layer of the world.
    pub layers: [i32; 2],
}

/// Columns in view that are not drawn as they should be.
#[cfg(any(test, diagnostics))]
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct Unfinished {
    /// Columns with a place that nothing draws.
    pub undrawn: usize,
    /// These, and columns that coarser terrain draws until the right one is ready.
    pub waiting: usize,
    /// The waiting columns that lack a loaded chunk.
    pub near: usize,
}

/// Dropped terrain that nothing may draw any longer.
#[derive(Debug, Default, PartialEq)]
pub struct Released {
    pub chunks: Vec<[i32; 3]>,
    pub tiles: Vec<TileKey>,
}

impl Released {
    pub fn is_empty(&self) -> bool {
        self.chunks.is_empty() && self.tiles.is_empty()
    }
}

/// A tile that can be drawn.
#[derive(Default)]
struct Ready {
    /// Columns that show it: it owns them, and no loaded chunks hide all of it there.
    shown: u32,
    /// Where it has faces, as in `TileMesh::faces`.
    faces: Vec<u128>,
}

impl Ready {
    /// Whether a column with these marks shows the tile. Without knowing its faces, any
    /// place could hold one.
    fn shows(&self, key: TileKey, column: [i32; 2], marks: u128) -> bool {
        let faces = self.faces.get(within(key, column)).copied();
        !is_hidden(faces.unwrap_or(u128::MAX), marks)
    }
}

pub struct Coverage {
    /// Chunks in a full column.
    layers: u32,
    rings: u8,
    /// Start with four-column groups until the first two-column tile arrives.
    /// Keep using smaller groups even while the last fine tile is leaving.
    first: u8,
    /// Ready tiles.
    tiles: HashMap<TileKey, Ready>,
    /// Ring of the finest ready tile in each column.
    owners: Vec<u8>,
    /// One bit for each layer of a column, set where a loaded chunk is drawn.
    marks: Vec<u128>,
    /// Marked chunks that the engine has dropped. They are drawn until a tile is ready.
    leaving: HashSet<[i32; 3]>,
    /// Ready tiles that the engine has dropped. They are drawn until nothing needs them.
    leaving_tiles: HashSet<TileKey>,
    /// Columns that draw something else, and in which layers, for whoever keeps shadows of the land.
    moved: Vec<([i32; 2], u128)>,
    /// Rows of columns that changed.
    changed: BTreeSet<usize>,
    /// The last count beyond the loaded chunks and its view. Changes to columns keep it up to date.
    #[cfg(any(test, diagnostics))]
    unfinished: Option<(View, Unfinished)>,
}

impl Coverage {
    pub fn new(layers: u32, rings: u8) -> Self {
        let columns = (SIDE * SIDE) as usize;
        Self {
            layers,
            rings,
            first: 1,
            tiles: HashMap::new(),
            owners: vec![NOBODY; columns],
            marks: vec![0; columns],
            leaving: HashSet::new(),
            leaving_tiles: HashSet::new(),
            moved: Vec::new(),
            changed: (0..SIDE as usize).collect(),
            #[cfg(any(test, diagnostics))]
            unfinished: None,
        }
    }

    /// Marks the place of a loaded chunk that is drawn from now on, even if it is empty.
    pub fn mark(&mut self, key: [i32; 3]) {
        self.leaving.remove(&key);
        let column = [key[0], key[2]];
        let marks = self.marks[index(column)] | bit(key[1]);
        self.set(column, self.owner(column), marks);
    }

    /// Notes that the engine has dropped a chunk. Keep drawing it until `release` names it.
    pub fn leave(&mut self, key: [i32; 3]) {
        if self.is_marked(key) {
            self.leaving.insert(key);
        }
    }

    /// Notes that a tile can be drawn from now on. `faces` tells where it has any, as
    /// `TileMesh::faces` does.
    pub fn add_tile(&mut self, key: TileKey, faces: &[u128]) {
        self.first = self.first.min(ring(key[0]));
        self.leaving_tiles.remove(&key);
        self.tiles.entry(key).or_default().faces = faces.to_vec();
        self.assign(key);
        // A tile that comes again may have other faces in columns that stay as they are.
        let shown = columns(key).filter(|column| {
            let state = (self.owner(*column), self.marks[index(*column)]);
            self.showing(*column, state) == Some(key)
        });
        let shown = shown.count() as u32;
        self.tiles.entry(key).or_default().shown = shown;
    }

    /// Notes that the engine has dropped a tile. Keep drawing it until `release` names it.
    pub fn leave_tile(&mut self, key: TileKey) {
        if self.tiles.contains_key(&key) {
            self.leaving_tiles.insert(key);
        }
    }

    /// Whether a tile can be drawn.
    #[cfg(test)]
    pub fn has(&self, key: &TileKey) -> bool {
        self.tiles.contains_key(key)
    }

    /// Lets go of dropped chunks and tiles once something else draws their places, or when
    /// they lie out of view, more than `last` columns from the center.
    pub fn release(&mut self, center: [i32; 2], last: i32) -> Released {
        let distance = |[x, z]: [i32; 2]| (x - center[0]).pow(2) + (z - center[1]).pow(2);
        let in_view = |column| distance(column) <= last * last;
        Released {
            chunks: self.release_chunks(distance, in_view),
            tiles: self.release_tiles(in_view),
        }
    }

    fn release_chunks(
        &mut self,
        distance: impl Fn([i32; 2]) -> i32,
        in_view: impl Fn([i32; 2]) -> bool,
    ) -> Vec<[i32; 3]> {
        if self.leaving.is_empty() {
            return Vec::new();
        }
        let (mut released, mut waiting): (Vec<_>, Vec<_>) = self
            .leaving
            .drain()
            .partition(|[x, _, z]| chunk_may_go(self.owners[index([*x, *z])], in_view([*x, *z])));
        if waiting.len() > MAX_LEAVING {
            waiting.sort_unstable_by_key(|[x, _, z]| distance([*x, *z]));
            released.extend(waiting.drain(MAX_LEAVING..));
        }
        self.leaving.extend(waiting);
        for key in &released {
            let column = [key[0], key[2]];
            let marks = self.marks[index(column)] & !bit(key[1]);
            self.set(column, self.owner(column), marks);
        }
        released
    }

    fn release_tiles(&mut self, in_view: impl Fn([i32; 2]) -> bool) -> Vec<TileKey> {
        let mut released = Vec::new();
        // One after the other, because two tiles may wait for each other.
        for key in self.leaving_tiles.iter().copied().collect::<Vec<_>>() {
            let may_go = columns(key).all(|column| {
                // Outside the view there is no need to search for a replacement.
                if !in_view(column) {
                    return true;
                }
                let next = self.finest(column, Some(key));
                let full = is_full(self.marks[index(column)], self.layers);
                tile_may_go(next, full, true)
            });
            if may_go {
                self.leaving_tiles.remove(&key);
                self.tiles.remove(&key);
                self.assign(key);
                released.push(key);
            }
        }
        released
    }

    /// The finest ready ring of a column, leaving out one tile.
    fn finest(&self, column: [i32; 2], without: Option<TileKey>) -> u8 {
        finest(self.rings, |ring| {
            if ring < self.first {
                return false;
            }
            let key = tile(ring, column);
            Some(key) != without && self.tiles.contains_key(&key)
        })
    }

    /// Gives the columns under a tile to their finest ready tiles.
    fn assign(&mut self, key: TileKey) {
        // Ring zero is the finest possible tile. Every coarser tile covers
        // whole ring-zero tiles, including at negative coordinates. Resolve
        // ownership once per such tile, but preserve each column's marks.
        let [cell, x, z] = key;
        let width = span(1 << self.first, 0).len();
        for start_z in span(cell, z).step_by(width) {
            for start_x in span(cell, x).step_by(width) {
                let corner = [start_x, start_z];
                let owner = self.finest(corner, None);
                for column in columns(tile(self.first, corner)) {
                    self.set(column, owner, self.marks[index(column)]);
                }
            }
        }
    }
    /// Distance in chunks from a chunk to the nearest place without a mark. Beyond `near`
    /// chunks nothing counts as drawn.
    pub fn drawn_around(&self, center: [i32; 3], near: i32) -> f32 {
        let [x, y, z] = center;
        let mut nearest = near * near + 1;
        for (dx, dz) in (-near..=near).flat_map(|dx| (-near..=near).map(move |dz| (dx, dz))) {
            let column = [x + dx, z + dz];
            let missing = (0..=near)
                .map(|dy| (dx * dx + dy * dy + dz * dz, dy))
                .take_while(|(distance, _)| *distance < nearest)
                .find(|(_, dy)| {
                    [y - dy, y + dy]
                        .iter()
                        .any(|y| !self.is_marked([column[0], *y, column[1]]))
                });
            if let Some((distance, _)) = missing {
                nearest = distance;
            }
        }
        (nearest as f32).sqrt()
    }

    /// The ring that draws the places of a column that are not marked.
    pub fn owner(&self, column: [i32; 2]) -> u8 {
        self.owners[index(column)]
    }

    /// Whether a loaded chunk is drawn in a place, so that distant terrain is not.
    pub fn is_marked(&self, key: [i32; 3]) -> bool {
        self.marks[index([key[0], key[2]])] & bit(key[1]) != 0
    }

    /// Whether any place shows this tile.
    pub fn shows(&self, key: &TileKey) -> bool {
        self.tiles.get(key).is_some_and(|tile| tile.shown > 0)
    }

    /// The columns in which distant terrain gives way to chunks in other places than at the
    /// last call, or another ring draws it, and the layers of the faces that came or went. Each is
    /// named once for every change. Tiles that come or go themselves are not named here.
    pub fn take_columns(&mut self) -> Vec<([i32; 2], u128)> {
        std::mem::take(&mut self.moved)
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

    /// Counts the columns that still lack the terrain meant for their distance: first loaded
    /// chunks, then finer and coarser rings. The places above and below a ball belong to the
    /// first ring. `awaits` tells whether a loaded chunk can't be drawn before the one above.
    #[cfg(any(test, diagnostics))]
    pub fn unfinished(&mut self, view: View, awaits: impl Fn([i32; 3]) -> bool) -> Unfinished {
        let mut unfinished = match self.unfinished {
            Some((counted, unfinished)) if counted == view => unfinished,
            _ => self.unfinished_rings(view),
        };
        self.unfinished = Some((view, unfinished));
        // Chunks also arrive without changing a mark, so these are counted every time.
        for (column, distance) in columns_around(view, view.near) {
            let [x, z] = column;
            let mut layers = loaded(view.ball, distance, view.near, view.center[1], view.layers);
            let missing = layers.any(|y| !self.is_marked([x, y, z]) && !awaits([x, y, z]));
            self.count(
                &mut unfinished,
                column,
                u8::from(view.detail == view.near),
                missing,
            );
        }
        unfinished
    }

    #[cfg(any(test, diagnostics))]
    fn unfinished_rings(&self, view: View) -> Unfinished {
        let mut unfinished = Unfinished::default();
        for (column, distance) in columns_around(view, view.detail << view.rings) {
            if let Some(ring) = ring_beyond(view, distance) {
                self.count(&mut unfinished, column, ring, false);
            }
        }
        unfinished
    }

    /// Adds a column whose places without a loaded chunk belong to a ring.
    #[cfg(any(test, diagnostics))]
    fn count(&self, unfinished: &mut Unfinished, column: [i32; 2], ring: u8, missing: bool) {
        let owner = self.owner(column);
        let open = !is_full(self.marks[index(column)], self.layers);
        unfinished.undrawn += usize::from(open && owner == NOBODY);
        unfinished.waiting += usize::from(missing || open && owner > ring);
        unfinished.near += usize::from(missing);
    }

    /// What a column adds to the count that is kept.
    #[cfg(any(test, diagnostics))]
    fn counted(&self, column: [i32; 2]) -> Unfinished {
        let mut unfinished = Unfinished::default();
        if let Some((view, _)) = self.unfinished {
            // Columns `SIDE` apart share their place in the table, and only one of them is in view.
            let [x, z] = [(column[0], view.center[0]), (column[1], view.center[2])]
                .map(|(v, center)| (v - center + SIDE / 2).rem_euclid(SIDE) - SIDE / 2);
            let distance = x * x + z * z;
            if let Some(ring) = ring_beyond(view, distance) {
                self.count(&mut unfinished, column, ring, false);
            }
        }
        unfinished
    }

    /// The tile that a column with an owner and marks shows, if any.
    fn showing(&self, column: [i32; 2], (owner, marks): (u8, u128)) -> Option<TileKey> {
        if owner == NOBODY {
            return None;
        }
        let key = tile(owner, column);
        let shows = |tile: &Ready| tile.shows(key, column, marks);
        self.tiles.get(&key).is_some_and(shows).then_some(key)
    }

    /// The tile that a column with an owner and marks belongs to, and the layers in which it shows
    /// faces.
    fn faces(&self, column: [i32; 2], (owner, marks): (u8, u128)) -> Option<(TileKey, u128)> {
        let key = (owner != NOBODY).then(|| tile(owner, column))?;
        let faces = &self.tiles.get(&key)?.faces;
        let faces = faces.get(within(key, column)).copied();
        Some((key, faces.unwrap_or(u128::MAX) & !marks))
    }

    /// Changes a column, and which tile it shows.
    fn set(&mut self, column: [i32; 2], owner: u8, marks: u128) {
        let index = index(column);
        let old = (self.owners[index], self.marks[index]);
        if old == (owner, marks) {
            return;
        }
        let [before, after] = [old, (owner, marks)].map(|state| self.faces(column, state));
        let same = before.map(|(key, _)| key) == after.map(|(key, _)| key);
        let layers = [before, after].map(|faces| faces.map_or(0, |(_, layers)| layers));
        let layers = redrawn(same, layers[0], layers[1]);
        if layers != 0 {
            self.moved.push((column, layers));
        }
        for (state, shown) in [(old, false), ((owner, marks), true)] {
            if let Some(tile) = self
                .showing(column, state)
                .and_then(|key| self.tiles.get_mut(&key))
            {
                tile.shown = if shown {
                    tile.shown + 1
                } else {
                    tile.shown - 1
                };
            }
        }
        #[cfg(any(test, diagnostics))]
        let before = self.counted(column);
        self.owners[index] = owner;
        self.marks[index] = marks;
        self.changed.insert(index / SIDE as usize);
        #[cfg(any(test, diagnostics))]
        {
            let after = self.counted(column);
            if let Some((_, unfinished)) = &mut self.unfinished {
                unfinished.undrawn = unfinished.undrawn + after.undrawn - before.undrawn;
                unfinished.waiting = unfinished.waiting + after.waiting - before.waiting;
            }
        }
    }
}

/// The ring meant for a column beyond the loaded chunks, by the square of its distance.
#[cfg(any(test, diagnostics))]
fn ring_beyond(view: View, distance: i32) -> Option<u8> {
    let mut rings = 0..=view.rings;
    let ring = rings.find(|ring| distance <= (view.detail << ring).pow(2));
    ring.filter(|_| distance > view.near.pow(2))
}

/// The columns around the player, each with the square of its distance.
#[cfg(any(test, diagnostics))]
fn columns_around(view: View, last: i32) -> impl Iterator<Item = ([i32; 2], i32)> {
    let [x, _, z] = view.center;
    (-last..=last)
        .flat_map(move |dz| (-last..=last).map(move |dx| ([x + dx, z + dz], dx * dx + dz * dz)))
        .filter(move |(_, distance)| *distance <= last * last)
}

/// Chunk columns under a tile.
fn columns([cell, x, z]: TileKey) -> impl Iterator<Item = [i32; 2]> {
    span(cell, z).flat_map(move |z| span(cell, x).map(move |x| [x, z]))
}

#[cfg(test)]
#[path = "coverage_tests.rs"]
mod tests;
