//! Coarse surface tiles for terrain beyond the loaded chunks. A cell stores the column
//! of blocks in its middle as runs, which keeps islands, trees and structures but
//! leaves out caves that do not reach the surface.
use super::edits::{Changes, Edit};
use super::runs::Runs;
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
        let (mut blocks, mut scratch) = (Runs::default(), Runs::default());
        for row in 0..SIDE {
            for i in 0..SIDE {
                let (x, z) = (sample(0, i), sample(1, row));
                self.surface_column([x, z], cell, &features, &mut blocks);
                structures::add_column(&structures, [x, z], cell, &mut scratch, &mut blocks);
                changes.apply([place(0, i), place(1, row)], &mut blocks);
                self.thicken_surfaces(cell, &blocks, &mut scratch);
                pack(scratch.tops(), &mut bytes);
            }
        }
        Ok(bytes)
    }

    fn surface_column(
        &self,
        [x, z]: [i32; 2],
        cell: i32,
        features: &[features::Instance<'_>],
        blocks: &mut Runs,
    ) {
        let (low, high) = self.bounds();
        let column = self.column(x, z);
        // Carvers only matter where they open the surface.
        let ground = (self.solid_below([x, z], column.height, low), column.height);
        let island = column.island.map_or((high, high), |(bottom, top)| {
            let bottom = bottom.max(column.height + 1);
            (self.solid_below([x, z], top, bottom), top)
        });
        let mut tops = [ground.0; 11];
        tops[1] = island.0;
        tops[2..].copy_from_slice(&self.layer_tops(&column));
        tops.sort_unstable();
        blocks.restart(low);
        for y in tops.into_iter().filter(|y| (low..=high).contains(y)) {
            let open = [ground, island]
                .iter()
                .any(|(floor, top)| y > *floor && y <= *top);
            let layer = self.layer(y, &column).filter(|_| !open);
            blocks.push(y, layer.map_or(0, |(id, _)| id));
        }
        for instance in features {
            let (f, [ax, ay, az]) = (instance.feature, instance.anchor);
            if (x - ax).abs() > f.radius || (z - az).abs() > f.radius {
                continue;
            }
            blocks.change(ay - f.support_depth, ay + f.height - 1, |y, id| match id {
                0 => instance.sampled_block([x, y, z], &column, cell),
                _ => id,
            });
        }
    }

    /// Steps between coarse cells are taller than between blocks. Without this, the
    /// soil under the surface would show on every gentle slope.
    fn thicken_surfaces(&self, cell: i32, blocks: &Runs, thick: &mut Runs) {
        let open = |id| id == 0 || self.settings.biomes.iter().any(|b| b.water == id);
        thick.restart(self.bounds().0);
        let same = |a: &(i32, u16), b: &(i32, u16)| open(a.1) == open(b.1);
        let mut first = self.bounds().0;
        for part in blocks.tops().chunk_by(same) {
            let (top, surface) = part[part.len() - 1];
            let kept = if open(surface) { top } else { top - cell };
            for &(end, id) in part {
                if first <= kept {
                    thick.push(end.min(kept), id);
                    first = end + 1;
                }
            }
            thick.push(top, surface);
            first = top + 1;
        }
    }
}

/// Appends the number of runs, then the top and block of each from the bottom up. The
/// air above the last run is left out.
fn pack(runs: &[(i32, u16)], bytes: &mut Vec<u8>) {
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
