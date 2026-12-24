//! Coarse surface tiles for terrain beyond the loaded chunks. A cell stores the column
//! of blocks in its middle as runs, which keeps islands, trees and structures but
//! leaves out caves that do not reach the surface.
use super::edits::{Changes, Edit};
use super::{Generator, features, structures};

/// Cells along each side of a tile.
pub const TILE_CELLS: i32 = 32;
/// Tiles also hold the nearest cells of their neighbors, so each can be drawn alone.
const SIDE: i32 = TILE_CELLS + 2;

impl Generator {
    /// Packs one tile of cells that are 2, 4, 8 or 16 blocks wide. See `TileColumns`.
    /// `edits` may include chunks outside the tile.
    pub fn distant_tile(
        &self,
        cell: i32,
        key: [i32; 2],
        edits: &[Edit<'_>],
    ) -> Result<Vec<u8>, &'static str> {
        let far = 1_000_000 / (cell.max(1) * TILE_CELLS);
        if ![2, 4, 8, 16].contains(&cell) || key.iter().any(|v| !(-far..far).contains(v)) {
            return Err("invalid distant tile");
        }
        let (low, high) = self.bounds();
        let place = |axis: usize, i: i32| key[axis] * TILE_CELLS + i - 1;
        let sample = |axis: usize, i: i32| place(axis, i) * cell + cell / 2;
        let reach = [0, SIDE - 1].map(|i| [place(0, i), place(1, i)]);
        let changes = Changes::new(self, cell, reach, edits)?;
        let min = [sample(0, 0), low, sample(1, 0)];
        let max = [sample(0, SIDE - 1), high, sample(1, SIDE - 1)];
        let features = features::instances(self, min, max);
        let structures = structures::instances(self, min, max);
        let mut bytes = (low as i16).to_le_bytes().to_vec();
        let mut ids = vec![0; (high - low + 1) as usize];
        let mut own = ids.clone();
        for row in 0..SIDE {
            for i in 0..SIDE {
                let (x, z) = (sample(0, i), sample(1, row));
                self.surface_column([x, z], cell, &features, &mut ids);
                structures::add_column(&structures, [x, low, z], cell, &mut own, &mut ids);
                changes.apply([place(0, i), place(1, row)], low, &mut ids);
                self.thicken_surfaces(cell, &mut ids);
                pack(low, &ids, &mut bytes);
            }
        }
        Ok(bytes)
    }

    fn surface_column(
        &self,
        [x, z]: [i32; 2],
        cell: i32,
        features: &[features::Instance<'_>],
        ids: &mut [u16],
    ) {
        let (low, high) = self.bounds();
        let column = self.column(x, z);
        for (y, id) in (low..=high).zip(ids.iter_mut()) {
            *id = self.layer(y, &column).map_or(0, |(id, _)| id);
        }
        // Carvers only matter where they open the surface.
        let tops = [Some(column.height), column.island.map(|(_, top)| top)];
        for top in tops.into_iter().flatten() {
            for y in (low..=top.min(high)).rev() {
                if !self.carved([x, y, z], top) {
                    break;
                }
                ids[(y - low) as usize] = 0;
            }
        }
        for instance in features {
            let (f, [ax, ay, az]) = (instance.feature, instance.anchor);
            if (x - ax).abs() > f.radius || (z - az).abs() > f.radius {
                continue;
            }
            for y in (ay - f.support_depth).max(low)..(ay + f.height).min(high + 1) {
                let id = &mut ids[(y - low) as usize];
                if *id == 0 {
                    *id = instance.sampled_block([x, y, z], &column, cell);
                }
            }
        }
    }

    /// Steps between coarse cells are taller than between blocks. Without this, the
    /// soil under the surface would show on every gentle slope.
    fn thicken_surfaces(&self, cell: i32, ids: &mut [u16]) {
        let liquid = |id| self.settings.biomes.iter().any(|b| b.water == id);
        let (mut above, mut surface, mut left) = (0, 0, 0);
        for id in ids.iter_mut().rev() {
            let current = *id;
            if current == 0 || liquid(current) {
                left = 0;
            } else if above == 0 || liquid(above) {
                (surface, left) = (current, cell - 1);
            } else if left > 0 {
                *id = surface;
                left -= 1;
            }
            above = current;
        }
    }
}

/// Appends the number of runs, then the top and block of each from the bottom up. The
/// air above the last run is left out.
fn pack(low: i32, ids: &[u16], bytes: &mut Vec<u8>) {
    let count = bytes.len();
    bytes.extend([0; 2]);
    let mut runs = 0u16;
    let used = ids.iter().rposition(|id| *id > 0).map_or(0, |i| i + 1);
    for (i, id) in ids[..used].iter().enumerate() {
        if ids[..used].get(i + 1) != Some(id) {
            bytes.extend(((low + i as i32) as i16).to_le_bytes());
            bytes.extend(id.to_le_bytes());
            runs += 1;
        }
    }
    bytes[count..count + 2].copy_from_slice(&runs.to_le_bytes());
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
