//! Settle the exposed edges of a generated channel before the first edit.
//! Each patch owns its central 16x16 columns. One extra cell beyond the
//! maximum flow distance includes the source feeding a waterfall's foot.
use super::{Area, Column, Generator, corners};
use crate::{BYTE_COUNT, CHUNK_SIDE, ChunkData, SINGLE_BYTE_COUNT};
use std::collections::{HashMap, VecDeque};
use std::sync::{Arc, OnceLock, RwLock};

#[cfg(kani)]
#[path = "../../../../../verification/kani/spillways.rs"]
mod proofs;

const PAD: usize = 8;
const SIDE: usize = CHUNK_SIDE + 2 * PAD;
type Key = [i32; 2];
type Patch = Vec<Option<Sheet>>;
type Entry = Arc<OnceLock<Patch>>;

#[derive(Default)]
pub(super) struct Cache {
    palettes: Vec<Vec<u16>>,
    patches: RwLock<VecDeque<(Key, Entry)>>,
}

// Adjacent patches share their margins and may inspect the same fall.
// Reuse the inputs only for the duration of a native generation request.
#[derive(Default)]
pub(super) struct Batch {
    beds: HashMap<Key, Bed>,
    chunks: HashMap<[i32; 3], Vec<u8>>,
}

#[derive(Clone, Copy)]
pub(super) struct Sheet {
    pub(super) top: i32,
    pub(super) bottom: i32,
    lip: u16,
    falling: u16,
}

impl Sheet {
    pub(super) fn block(self, y: i32, old: u16) -> u16 {
        if old != 0 || y < self.bottom || y > self.top {
            old
        } else if y == self.top {
            self.lip
        } else {
            self.falling
        }
    }
}

#[derive(Clone, Copy)]
struct Bed {
    // The highest solid or source. Air immediately above can carry flow.
    floor: i32,
    source: u16,
    wet: bool,
    channel: bool,
}

fn neighbors(i: usize) -> [usize; 4] {
    [i - 1, i + 1, i - SIDE, i + SIDE]
}

fn interior(i: usize) -> bool {
    (1..SIDE - 1).contains(&(i % SIDE)) && (1..SIDE - 1).contains(&(i / SIDE))
}

impl Generator {
    pub fn with_surface_flows(mut self, palettes: Vec<Vec<u16>>) -> Result<Self, &'static str> {
        if palettes
            .iter()
            .any(|ids| !(3..=9).contains(&ids.len()) || ids.contains(&0))
        {
            return Err("invalid surface liquid palette");
        }
        self.drainage.surface = Cache {
            palettes,
            ..Cache::default()
        };
        Ok(self)
    }

    fn spill_patch(&self, origin: Key) -> Entry {
        let patches = &self.drainage.surface.patches;
        let find = |map: &VecDeque<(Key, Entry)>| {
            map.iter()
                .rev()
                .find(|(p, _)| *p == origin)
                .map(|(_, e)| Arc::clone(e))
        };
        let found = find(&patches.read().unwrap());
        found.unwrap_or_else(|| {
            let mut map = patches.write().unwrap();
            find(&map).unwrap_or_else(|| {
                if map.len() >= 512 {
                    map.pop_front();
                }
                let entry = Arc::new(OnceLock::new());
                map.push_back((origin, Arc::clone(&entry)));
                entry
            })
        })
    }

    // Outside the shaped channel and banks, only an ocean receiving
    // the outflow needs the overlay. Keep dry uplands and caves out.
    pub(super) fn receives(&self, c: &Column) -> bool {
        c.water.influence > 0. || c.height < c.water_level(self)
    }

    fn spill_bed(&self, [x, z]: Key) -> Bed {
        let p = [f64::from(x), 0., f64::from(z)];
        let land = self.land(p);
        let mut ground = self.ground(land.climate, land.shaped, land.detail, p);
        let flow = self.shape_water(&mut ground, x, z);
        self.bed_at(ground.height, ground.land, flow)
    }

    fn bed_at(&self, height: i32, land: usize, flow: super::Water) -> Bed {
        let water = flow.level.unwrap_or(self.settings.sea_level);
        let wet = height < water;
        Bed {
            floor: height.max(water),
            source: if flow.influence > 0. || wet {
                self.settings.biomes[land].water
            } else {
                0
            },
            wet,
            channel: flow.level.is_some() && wet,
        }
    }

    fn build_spills(&self, origin: Key, batch: &mut Batch) -> Patch {
        let pos = |i: usize| {
            [
                origin[0] + (i % SIDE) as i32 - PAD as i32,
                origin[1] + (i / SIDE) as i32 - PAD as i32,
            ]
        };
        let beds: Vec<_> = (0..SIDE * SIDE)
            .map(|i| {
                let p = pos(i);
                *batch.beds.entry(p).or_insert_with(|| self.spill_bed(p))
            })
            .collect();
        // Only sample actual packed blocks along a spill. Trees, ice and
        // structures can interrupt the path, even at a chunk boundary.
        let original = |i: usize, y: i32| {
            let [x, z] = pos(i);
            let key = [x, y, z].map(|v| v.div_euclid(16));
            let bytes = batch.chunks.entry(key).or_insert_with(|| {
                let (min, max) = corners(key);
                let area = self.area([key[0], key[2]], (key[1], key[1]));
                self.unsettled_chunk(min, max, &area)
            });
            let [x, y, z] = [x, y, z].map(|v| v.rem_euclid(16) as usize);
            ChunkData::parse(bytes).unwrap().get((y * 16 + z) * 16 + x)
        };
        let sheets = route(&beds, &self.drainage.surface.palettes, original);
        let mut patch = Vec::with_capacity(CHUNK_SIDE * CHUNK_SIDE);
        for row in &sheets.as_chunks::<SIDE>().0[PAD..PAD + CHUNK_SIDE] {
            patch.extend_from_slice(&row[PAD..PAD + CHUNK_SIDE]);
        }
        patch
    }

    pub(super) fn spillway(&self, [x, z]: Key) -> Option<Sheet> {
        if self.drainage.surface.palettes.is_empty() {
            return None;
        }
        let origin = [x, z].map(|v| v.div_euclid(16) * 16);
        let patch = self.spill_patch(origin);
        patch.get_or_init(|| self.build_spills(origin, &mut Batch::default()))
            [((z - origin[1]) * 16 + x - origin[0]) as usize]
    }

    pub(super) fn settle(
        &self,
        [x, y, z]: [i32; 3],
        area: &Area<'_>,
        bytes: &mut Vec<u8>,
        batch: &mut Batch,
    ) {
        if self.drainage.surface.palettes.is_empty()
            || y + 15 <= self.settings.sea_level
            || y > self.settings.sea_level + self.settings.realms.highest_land + 1
            || (bytes.len() == SINGLE_BYTE_COUNT && bytes != &[0, 0])
            || !area
                .columns
                .iter()
                .any(|c| self.receives(c) && c.height.max(c.water_level(self)) < y + 15)
        {
            return;
        }
        let origin = [x, z];
        let entry = self.spill_patch(origin);
        let patch = entry.get_or_init(|| {
            // Keep original cells, never a neighbour's settled overlay.
            batch
                .chunks
                .entry([x, y, z].map(|v| v.div_euclid(16)))
                .or_insert_with(|| bytes.clone());
            for (i, c) in area.columns.iter().enumerate() {
                let p = [x + (i % CHUNK_SIDE) as i32, z + (i / CHUNK_SIDE) as i32];
                batch.beds.insert(p, self.bed_at(c.height, c.land, c.water));
            }
            self.build_spills(origin, batch)
        });
        for (i, sheet) in patch.iter().enumerate() {
            let Some(s) = sheet else { continue };
            for h in s.bottom.max(y)..=s.top.min(y + 15) {
                if bytes.len() == SINGLE_BYTE_COUNT {
                    bytes.resize(BYTE_COUNT, 0);
                }
                let at = 2 * ((h - y) as usize * 256 + i);
                let old = u16::from_le_bytes([bytes[at], bytes[at + 1]]);
                bytes[at..at + 2].copy_from_slice(&s.block(h, old).to_le_bytes());
            }
        }
    }
}

/// Route downhill first, then across supported water. The packed reader
/// is lazy so a lake or an open ocean with no drops reads no voxels.
fn route(
    beds: &[Bed],
    palettes: &[Vec<u16>],
    mut original: impl FnMut(usize, i32) -> u16,
) -> Vec<Option<Sheet>> {
    let mut sheets = vec![None; beds.len()];
    let mut queue = VecDeque::new();
    let mut distance = vec![u8::MAX; beds.len()];
    for (i, bed) in beds.iter().enumerate() {
        if !interior(i) || bed.source == 0 {
            continue;
        }
        let Some(up) = neighbors(i)
            .into_iter()
            .filter(|&j| {
                let high = beds[j];
                high.channel
                    && high.source == bed.source
                    && high.floor > bed.floor
                    && original(j, high.floor) == high.source
            })
            .map(|j| beds[j].floor)
            .max()
        else {
            continue;
        };
        let Some(ids) = palettes.iter().find(|ids| ids[0] == bed.source) else {
            continue;
        };
        let mut bottom = bed.floor + 1;
        if let Some(stop) = (bottom..=up).rev().find(|&y| original(i, y) != 0) {
            bottom = stop + 1;
        }
        if bottom > up {
            continue;
        }
        sheets[i] = Some(Sheet {
            top: up,
            bottom,
            lip: ids[1],
            falling: *ids.last().unwrap(),
        });
        // A falling column starts a fresh run. A shallow step spends
        // its first level at the lip. Keep the apron in the wet bed.
        if bed.wet && bottom == bed.floor + 1 {
            distance[i] = u8::from(up == bottom);
            queue.push_back((i, ids));
        }
    }
    while let Some((i, ids)) = queue.pop_front() {
        let next = distance[i] + 1;
        if usize::from(next) >= ids.len() - 1 {
            continue;
        }
        for j in neighbors(i) {
            if !interior(j)
                || distance[j] <= next
                || !beds[j].wet
                || beds[j].source != ids[0]
                || beds[j].floor != beds[i].floor
            {
                continue;
            }
            let y = beds[j].floor + 1;
            if original(j, y) != 0 {
                continue;
            }
            sheets[j] = Some(Sheet {
                top: y,
                bottom: y,
                lip: ids[usize::from(next)],
                falling: *ids.last().unwrap(),
            });
            distance[j] = next;
            queue.push_back((j, ids));
        }
    }
    // A shallow sheet may reach the brink of another drop. Project
    // its last supported level over that brink, or an edit at the
    // mouth will fill a missing row above the falling column. Use
    // only settled distances, so iteration order cannot extend reach.
    for (i, sheet) in sheets.iter_mut().enumerate() {
        let Some(sheet) = sheet else { continue };
        let y = sheet.top + 1;
        let level = neighbors(i)
            .into_iter()
            .filter(|&j| beds[j].floor == sheet.top && beds[j].source == beds[i].source)
            .map(|j| distance[j])
            .min()
            .unwrap_or(u8::MAX);
        if level == u8::MAX {
            continue;
        }
        let ids = palettes
            .iter()
            .find(|ids| ids[0] == beds[i].source)
            .unwrap();
        let next = usize::from(level) + 1;
        if next < ids.len() - 1 && original(i, y) == 0 {
            sheet.top = y;
            sheet.lip = ids[next];
        }
    }

    sheets
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_last_level_reaches_the_seam_but_never_crosses_a_wall() {
        let water = Bed {
            floor: 0,
            source: 12,
            wet: true,
            channel: false,
        };
        let mut beds = vec![water; SIDE * SIDE];
        let palette = [vec![12, 31, 32, 33, 34, 35, 36, 37, 40]];
        let start = SIDE * PAD;
        beds[start] = Bed {
            floor: 5,
            channel: true,
            ..water
        };
        let read = |i: usize, y: i32| if y <= beds[i].floor { 12 } else { 0 };
        let sheets = route(&beds, &palette, read);
        let fall = sheets[start + 1].unwrap();
        assert_eq!(fall.block(5, 0), 31);
        assert_eq!(fall.block(1, 0), 40);
        assert_eq!(sheets[start + PAD].unwrap().lip, 37);
        assert!(sheets[start + PAD + 1].is_none());

        let blocked = route(&beds, &palette, |i, y| {
            if i == start + 1 && y == 3 {
                99
            } else {
                read(i, y)
            }
        });
        let above = blocked[start + 1].unwrap();
        assert_eq!(above.bottom, 4);
        assert_eq!(above.block(3, 99), 99);
        assert_eq!(above.block(2, 0), 0);
        assert!(blocked[start + 2].is_none());
    }

    #[test]
    fn an_unbroken_surface_needs_no_packed_reads() {
        let lake = Bed {
            floor: 42,
            source: 12,
            wet: true,
            channel: true,
        };
        let sheets = route(&[lake; SIDE * SIDE], &[vec![12, 31, 40]], |_, _| {
            panic!("level lake")
        });
        assert!(sheets.iter().all(Option::is_none));
    }
}
