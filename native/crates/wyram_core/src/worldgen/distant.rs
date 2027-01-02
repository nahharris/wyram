//! Coarse surface tiles for terrain beyond the loaded chunks. A cell stores the column
//! of blocks in its middle as runs, which keeps islands, trees and structures but
//! leaves out caves that do not reach the surface.
use super::edits::{Changes, Edit};
use super::runs::{Run, Runs};
use super::{Column, Generator, Realm, caverns::Nearby, features, solid_below, structures};
use std::collections::HashMap;

/// Cells along each side of a tile.
pub const TILE_CELLS: i32 = 32;
/// Tiles also hold the nearest cells of their neighbors, so each can be drawn alone.
const SIDE: i32 = TILE_CELLS + 2;

#[cfg(kani)]
#[path = "../../../../../verification/kani/tile.rs"]
mod proofs;

fn sample(place: i32, cell: i32) -> i32 {
    place * cell + cell / 2
}

/// Whether something within `reach` of a coordinate touches no sample on that axis.
/// Every column is a sample if a cell is one block wide.
pub(super) fn misses(at: i32, reach: i32, cell: i32) -> bool {
    let past = (at - cell / 2).rem_euclid(cell);
    past.min(cell - past) > reach
}

/// Include parts widened into the outermost samples, also on adjacent tiles.
fn structure_area(min: [i32; 3], max: [i32; 3], cell: i32) -> ([i32; 3], [i32; 3]) {
    (
        [min[0] - cell, min[1], min[2] - cell],
        [max[0] + cell, max[1], max[2] + cell],
    )
}

impl Generator {
    /// Packs one tile of cells that are 1, 2, 4, 8, 16 or 32 blocks wide. See `TileColumns`.
    /// `edits` may include chunks outside the tile.
    pub fn distant_tile(
        &self,
        cell: i32,
        key: [i32; 2],
        edits: &[Edit<'_>],
    ) -> Result<Vec<u8>, &'static str> {
        self.distant_tile_in(cell, key, edits, &HashMap::new())
    }

    /// `distant_tile` for a world with submerged blocks, each given with its liquid. From
    /// afar only the liquid can be seen.
    pub fn distant_tile_in(
        &self,
        cell: i32,
        key: [i32; 2],
        edits: &[Edit<'_>],
        submerged: &HashMap<u16, u16>,
    ) -> Result<Vec<u8>, &'static str> {
        let far = 1_000_000 / (cell.max(1) * TILE_CELLS);
        if ![1, 2, 4, 8, 16, 32].contains(&cell) || key.iter().any(|v| !(-far..far).contains(v)) {
            return Err("invalid distant tile");
        }
        let (low, high) = self.bounds();
        let place = |axis: usize, i: i32| key[axis] * TILE_CELLS + i - 1;
        let at = |axis: usize, i: i32| sample(place(axis, i), cell);
        let reach = [0, SIDE - 1].map(|i| [place(0, i), place(1, i)]);
        let changes = Changes::new(self, cell, reach, edits)?;
        let min = [at(0, 0), low, at(1, 0)];
        let max = [at(0, SIDE - 1), high, at(1, SIDE - 1)];
        // Caves are left out, and their plants with them, unless they open the surface.
        let nearby = Nearby::new(self, min, max);
        let on_top = |realm| realm != Realm::Underworld;
        let features = features::instances_where(self, min, max, &nearby, cell, on_top);
        let (from, to) = structure_area(min, max, cell);
        let structures = structures::instances(self, from, to);
        let mut bytes = (low as i16).to_le_bytes().to_vec();
        let open = |id| id == 0 || self.settings.biomes.iter().any(|b| b.water == id);
        let (mut blocks, mut scratch) = (Runs::default(), Runs::default());
        for row in 0..SIDE {
            for i in 0..SIDE {
                let (x, z) = (at(0, i), at(1, row));
                let keep = self.surface_column([x, z], cell, (&features, &nearby), &mut blocks);
                structures::add_column(self, &structures, [x, z], cell, &mut scratch, &mut blocks);
                // The one-block tile keeps even the thin apron. Wider
                // cells sample the underlying river and its fixed level.
                if cell == 1
                    && let Some(sheet) = self.spillway([x, z])
                {
                    blocks.change(sheet.bottom, sheet.top, |y, id| sheet.block(y, id));
                }
                changes.apply([place(0, i), place(1, row)], &mut blocks);
                if !submerged.is_empty() {
                    blocks.replace(|id| submerged.get(&id).copied().unwrap_or(id));
                }
                if (2..=16).contains(&cell) {
                    blocks.thicken(cell, keep, open);
                }
                pack(blocks.runs(), &mut bytes);
            }
        }
        Ok(bytes)
    }

    /// The lowest height that is certainly open if a place in the ground or an island is,
    /// with everything between.
    pub(super) fn open_down_to(&self, p: [i32; 3], top: i32, column: &Column) -> Option<i32> {
        if let Some([low, _]) = column.opening(p[1]) {
            return Some(low);
        }
        if column.is_kept(p[1]) {
            return None;
        }
        let lowest = self.carver(p, top)?.open_down_to(p[1]);
        if !self.sheltered(p, column) {
            return None;
        }
        // The floor of an opening stops carvers, and so does the rock around a sealed cavern.
        let floors = column.openings.iter().map(|[low, _]| *low);
        let floors = floors.chain(column.sealed.iter().map(|[_, high]| *high + 1));
        Some(floors.filter(|low| *low <= p[1]).fold(lowest, i32::max))
    }

    /// Returns the last height that the smoothing of distant slopes must leave alone.
    pub(super) fn surface_column(
        &self,
        [x, z]: [i32; 2],
        cell: i32,
        (features, nearby): (&[features::Instance<'_>], &Nearby<'_>),
        blocks: &mut Runs,
    ) -> i32 {
        let mut column = self.column(x, z);
        nearby.open([x, z], &mut column);
        self.surface_blocks([x, z], &column, cell, features, blocks);
        self.protected_height(&column)
    }

    fn protected_height(&self, column: &Column) -> i32 {
        if self.layers(column).bands.is_empty() {
            self.bounds().0 - 1
        } else {
            column.height
        }
    }

    /// Drawing the runs leaves the sampled ground and its protected height unchanged.
    pub(super) fn surface_blocks(
        &self,
        [x, z]: [i32; 2],
        column: &Column,
        cell: i32,
        features: &[features::Instance<'_>],
        blocks: &mut Runs,
    ) {
        // Carvers only matter where they open the surface.
        let floor = |top: i32, bottom: i32| {
            solid_below(top, bottom, |y| self.open_down_to([x, y, z], top, column))
        };
        let ground = floor(column.height, self.bounds().0);
        let island = column.island.map_or(ground, |(bottom, top)| {
            floor(top, bottom.max(column.height + 1))
        });
        blocks.restart(self.bounds().0);
        self.layers(column)
            .runs([ground, island], |top, id| blocks.push(top, id));
        if let Some(([low, high], water)) = column.tidal_water(self) {
            blocks.change(low, high, |_, _| water);
        }
        let near = self.cover_depth().max(i32::from(self.has_trails()));
        if near > 0 && column.underworld.is_some_and(|(roof, _)| ground < roof) {
            // One can see the floor of the underworld from the sky, with the trail in it.
            let (min, max) = ([x, ground - near, z], [x, ground, z]);
            let mut column = column.clone();
            Nearby::new(self, min, max).trails(min, max, |[_, y, _], block| {
                column.trail.push((y, block));
            });
            blocks.change(ground - near, ground, |y, _| self.base([x, y, z], &column));
        }
        // At 32 blocks a crown can paint over the entire tree. Smooth the
        // bare slope first, leaving trunks, structures and edits intact.
        if cell > 16 {
            let open = |id| id == 0 || self.settings.biomes.iter().any(|b| b.water == id);
            blocks.thicken(cell, self.protected_height(column), open);
        }
        let deep = match column.underworld {
            Some((roof, _)) if ground < roof => {
                let (min, max) = ([x, ground, z], [x, roof, z]);
                let deep = |realm| realm == Realm::Underworld;
                features::instances_where(self, min, max, &Nearby::new(self, min, max), cell, deep)
            }
            _ => vec![],
        };
        for instance in features.iter().chain(&deep) {
            let (f, [ax, _, az]) = (instance.feature, instance.anchor);
            if (x - ax).abs() > f.radius || (z - az).abs() > f.radius {
                continue;
            }
            let [low, high] = instance.heights();
            blocks.change(low, high, |y, id| {
                instance.grown(id, [x, y, z], column, cell)
            });
        }
    }
}

/// Appends the number of runs, then the top and block of each from the bottom up. The
/// air above the last run is left out.
fn pack(runs: &[Run], bytes: &mut Vec<u8>) {
    let used = match runs {
        [used @ .., (_, 0)] => used,
        _ => runs,
    };
    bytes.extend((used.len() as u16).to_le_bytes());
    for (top, id) in used {
        bytes.extend((*top as i16).to_le_bytes());
        bytes.extend(id.to_le_bytes());
    }
}

/// The decoded columns of one tile.
#[derive(Debug)]
pub struct TileColumns {
    low: i32,
    /// Where the runs of each column end, in rows along X.
    ends: Vec<usize>,
    runs: Vec<(i32, u16)>,
}
impl TileColumns {
    pub fn decode(bytes: &[u8]) -> Option<Self> {
        let mut words = bytes.as_chunks::<2>().0.iter().copied();
        let low = i32::from(i16::from_le_bytes(words.next()?));
        let mut tile = Self {
            low,
            ends: Vec::with_capacity((SIDE * SIDE) as usize),
            runs: Vec::new(),
        };
        for _ in 0..SIDE * SIDE {
            let mut previous = low - 1;
            for _ in 0..u16::from_le_bytes(words.next()?) {
                let top = i32::from(i16::from_le_bytes(words.next()?));
                if top <= previous {
                    return None;
                }
                tile.runs.push((top, u16::from_le_bytes(words.next()?)));
                previous = top;
            }
            tile.ends.push(tile.runs.len());
        }
        (words.next().is_none() && bytes.len().is_multiple_of(2)).then_some(tile)
    }
    /// The lowest block of the world.
    pub fn low(&self) -> i32 {
        self.low
    }
    /// Top and block of each run from the bottom up, for cells from -1 to `TILE_CELLS`.
    pub fn column(&self, x: i32, z: i32) -> &[(i32, u16)] {
        let index = ((z + 1) * SIDE + x + 1) as usize;
        let start = index.checked_sub(1).map_or(0, |i| self.ends[i]);
        &self.runs[start..self.ends[index]]
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn only_what_reaches_no_sample_is_missed() {
        for cell in [1, 2, 4, 8, 16, 32] {
            for at in -80..80 {
                for reach in 0..40 {
                    let seen = (-90..90).any(|i| (sample(i, cell) - at).abs() <= reach);
                    assert_eq!(misses(at, reach, cell), !seen, "{cell} {at} {reach}");
                }
            }
        }
    }
}
