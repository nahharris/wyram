//! How high the ground is, and what the texture that keeps it holds. This checks the very
//! file that the client uses. `verification/tla/Heights.tla` covers when tiles come and go.
#[path = "../../../native/crates/wyram_client/src/distant/ground.rs"]
#[allow(dead_code)]
mod ground;
#[path = "../../../native/crates/wyram_client/src/distant/place.rs"]
#[allow(dead_code)]
mod place;

use ground::{Slot, Slots};

/// Runs in a column.
const RUNS: usize = 6;
/// Worlds begin at -4,096 or above and are at most 2,048 blocks high, see `Settings::valid`.
const FAR: i32 = 4096;
const HIGHEST: i32 = 2048;
/// Tile positions of all blocks with 32-bit coordinates.
const FARTHEST: i32 = 1 << 25;

fn between(low: i32, high: i32) -> i32 {
    let value = kani::any();
    kani::assume(low <= value && value <= high);
    value
}

/// Any choice of solid and open runs is one of these.
fn solid(id: u16) -> bool {
    id % 2 == 1
}

/// Runs as `TileColumns::decode` accepts them: each reaches higher than the one below.
fn runs(low: i32) -> ([i32; RUNS], [(i32, u16); RUNS]) {
    let mut end = low - 1;
    let mut thick = [0; RUNS];
    let mut runs = [(0, 0); RUNS];
    let mut i = 0;
    while i < RUNS {
        thick[i] = between(1, HIGHEST);
        end += thick[i];
        runs[i] = (end, kani::any());
        i += 1;
    }
    (thick, runs)
}

fn bottom(low: i32, runs: &[(i32, u16)], i: usize) -> i32 {
    if i == 0 { low } else { runs[i - 1].0 + 1 }
}

/// The results are compared as 32-bit numbers, so a height that is cut off is wrong.
#[kani::proof]
#[kani::unwind(8)]
fn the_ground_and_its_cover_follow_the_rule() {
    let low = between(-FAR, FAR);
    let (thick, all) = runs(low);
    let count: usize = kani::any();
    kani::assume(count <= RUNS);
    let runs = &all[..count];
    let [floor, cover, under] = ground::column(low, runs, &solid).map(i32::from);

    // The ground: solid from the bottom of the world up to the first gap.
    let mut gap = 0;
    while gap < count && solid(runs[gap].1) {
        gap += 1;
    }
    let ground = bottom(low, runs, gap);
    assert!(floor == ground, "another floor");

    // One arbitrary layer above the gap.
    let layer: usize = kani::any();
    if gap < layer && layer < count && solid(runs[layer].1) {
        let top = runs[layer].0 + 1;
        let [mut rock, mut air] = [thick[layer], 0];
        let mut i = gap;
        while i < layer {
            if solid(runs[i].1) {
                rock += thick[i];
            } else {
                air += thick[i];
            }
            i += 1;
        }
        kani::cover!(rock == air);
        kani::cover!(rock + 1 == air);
        kani::cover!(gap == 0 && rock > air);
        if rock >= air {
            assert!(cover >= top, "a covering layer is left out");
        } else {
            assert!(cover != top, "a thin layer covers the land");
        }
    }

    // The cover ends on top of a solid run above the gap, or is the ground.
    let mut on_top = cover == ground;
    let mut lowest = None;
    let mut i = gap;
    while i < count {
        if solid(runs[i].1) {
            on_top |= cover == runs[i].0 + 1;
            if lowest.is_none() {
                lowest = Some(bottom(low, runs, i));
            }
        }
        i += 1;
    }
    assert!(on_top, "the cover ends in the air");
    assert!(cover >= floor, "the cover lies below the ground");
    if cover > floor {
        assert!(lowest == Some(under), "another underside");
        assert!(floor < under && under < cover, "the underside lies outside");
    } else {
        assert!(under == i32::from(i16::MAX), "an underside without a cover");
    }
    // The shader takes neither for a place without a tile, nor for one without a cover.
    assert!(floor > i32::from(i16::MIN) && cover < i32::from(i16::MAX));
}

/// What one part of the texture really holds.
#[derive(Clone, Copy, PartialEq, kani::Arbitrary)]
enum Held {
    /// Of a dropped tile or another world.
    Old,
    Unknown,
    Tile([i32; 3]),
}

fn any_slot() -> Slot {
    match kani::any::<u8>() {
        0 => Slot::Outdated,
        1 => Slot::Clear,
        _ => Slot::Shown(kani::any()),
    }
}

/// Follows one arbitrary part of the texture. `kept` is the last tile written there, until
/// that tile is dropped.
struct Part {
    index: usize,
    place: [i32; 2],
    held: Held,
    kept: Option<[i32; 3]>,
}

impl Part {
    fn any() -> Self {
        let index: usize = kani::any();
        kani::assume(index < 256);
        let at = index as i32;
        let kept: Option<[i32; 3]> = kani::any();
        kani::assume(kept.is_none_or(exists));
        Self {
            index,
            place: [at % 16 * 32, at / 16 * 32],
            held: kani::any(),
            kept,
        }
    }

    /// The first cell of a tile, where the shader looks for it.
    fn holds([cell, x, z]: [i32; 3], place: [i32; 2]) -> bool {
        cell == 2 && [x * 32 & 511, z * 32 & 511] == place
    }

    /// True after any number of steps, as each step below keeps it.
    fn agrees(&self, slots: &Slots) -> bool {
        let state = match slots.0[self.index] {
            Slot::Outdated => self.kept.is_none(),
            Slot::Clear => self.kept.is_none() && self.held == Held::Unknown,
            Slot::Shown(key) => self.kept == Some(key) && self.held == Held::Tile(key),
        };
        state && self.kept.is_none_or(|key| Self::holds(key, self.place))
    }
}

fn exists([cell, x, z]: [i32; 3]) -> bool {
    let positions = -FARTHEST..FARTHEST;
    [2, 4, 8, 16, 32].contains(&cell) && positions.contains(&x) && positions.contains(&z)
}

fn any_tile() -> [i32; 3] {
    let key = kani::any();
    kani::assume(exists(key));
    key
}

/// Any state for the part that is followed and for the place of a tile. All other slots share
/// one arbitrary state, which is enough to see whether a step touches or reads them.
fn any_state([_, x, z]: [i32; 3]) -> (Slots, Part) {
    let mut slots = Slots([any_slot(); 256]);
    slots.0[((z & 15) * 16 + (x & 15)) as usize] = any_slot();
    let part = Part::any();
    slots.0[part.index] = any_slot();
    kani::assume(part.agrees(&slots));
    (slots, part)
}

/// Whatever the texture held before, nothing of it counts as wanted.
#[kani::proof]
fn a_new_world_starts_without_heights() {
    let mut part = Part::any();
    part.kept = None;
    assert!(part.agrees(&Slots::default()), "old heights stay");
}

#[kani::proof]
fn a_written_tile_is_shown() {
    let key = any_tile();
    let (mut slots, mut part) = any_state(key);
    let here = Part::holds(key, part.place);
    let written = slots.insert(key);
    assert!(written.is_some() == (key[0] == 2), "wrong ring");
    assert!((written == Some(part.place)) == here, "wrong place");
    if here {
        part.held = Held::Tile(key);
        part.kept = Some(key);
    }
    kani::cover!(here);
    assert!(part.agrees(&slots), "another tile is shown");
}

#[kani::proof]
fn a_dropped_tile_takes_only_its_own_heights() {
    let key = any_tile();
    let (mut slots, mut part) = any_state(key);
    let other = part.kept.is_some() && part.kept != Some(key);
    kani::cover!(part.kept == Some(key));
    kani::cover!(other && Part::holds(key, part.place));
    slots.remove(key);
    if part.kept == Some(key) {
        part.kept = None;
    }
    assert!(part.agrees(&slots), "wrong heights are dropped");
}

/// One step of the loop in `clear`, which visits each part once. Its own step leaves a part
/// with the last tile that is still wanted, or with nothing, and no other step touches it.
/// It stays so while the frame writes more tiles.
#[kani::proof]
fn a_frame_clears_all_that_is_dropped() {
    let index: usize = kani::any();
    kani::assume(index < 256);
    let (mut slots, mut part) = any_state([2, index as i32 % 16, index as i32 / 16]);
    let written = slots.clear_one(index);
    kani::cover!(index == part.index && written.is_some());
    kani::cover!(index == part.index && part.kept.is_some());
    kani::cover!(index != part.index && written.is_some());
    if written == Some(part.place) {
        assert!(index == part.index, "wrong place");
        part.held = Held::Unknown;
    }
    let wanted = part.kept.map_or(Held::Unknown, Held::Tile);
    assert!(
        index != part.index || part.held == wanted,
        "wrong heights after clearing"
    );
    assert!(part.agrees(&slots), "wrong state after clearing");
}
