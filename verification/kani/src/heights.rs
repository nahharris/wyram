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
    /// Of a dropped tile, of one that the window has left, or of another world.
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

/// Whether a tile tells heights and lies in a window of 16 by 16 tiles that begins at
/// `first`. Tiles 1,024 blocks apart share a place in the texture, and never a window.
fn inside([cell, x, z]: [i32; 3], first: [i32; 2]) -> bool {
    let within = |at: i32, first: i32| first <= at && at < first + 16;
    cell == 2 && within(x, first[0]) && within(z, first[1])
}

/// Follows one arbitrary part of the texture. `kept` is the last tile written there, until
/// that tile is dropped or the window leaves it.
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

    /// True after any number of steps, as each step below keeps it. A tile that is shown
    /// lies in the window, so no part ever shows a tile from 1,024 blocks away.
    fn agrees(&self, slots: &Slots) -> bool {
        let state = match slots.held[self.index] {
            Slot::Outdated => self.kept.is_none(),
            Slot::Clear => self.kept.is_none() && self.held == Held::Unknown,
            Slot::Shown(key) => self.kept == Some(key) && self.held == Held::Tile(key),
        };
        let here = |key| Self::holds(key, self.place) && inside(key, slots.first);
        state && self.kept.is_none_or(here)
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

/// A window around any eye in the world.
fn any_window() -> [i32; 2] {
    let first: [i32; 2] = kani::any();
    kani::assume(exists([2, first[0], first[1]]));
    first
}

/// Any window, and any state for the part that is followed and for the place of a tile. All
/// other slots share one arbitrary state, which is enough to see whether a step touches or
/// reads them.
fn any_state([_, x, z]: [i32; 3]) -> (Slots, Part) {
    let mut slots = Slots {
        held: [any_slot(); 256],
        first: any_window(),
    };
    slots.held[((z & 15) * 16 + (x & 15)) as usize] = any_slot();
    let part = Part::any();
    slots.held[part.index] = any_slot();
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

/// The shaders read heights up to `REACH` blocks from the eye along X and Z. The window
/// around any eye holds the tile of every such place, and of those up to 32 blocks further,
/// which leaves room for the rounding of positions.
#[kani::proof]
fn the_window_holds_every_place_that_the_light_reads() {
    let eye: [i32; 2] = kani::any();
    let by = [between(-480, 480), between(-480, 480)];
    assert!(ground::REACH + 32 <= 480, "the light reads further");
    let first = Slots::first(eye);
    let held = |axis: usize| {
        let tile = (i64::from(eye[axis]) + i64::from(by[axis])).div_euclid(64);
        let first = i64::from(first[axis]);
        first <= tile && tile < first + 16
    };
    assert!(held(0) && held(1), "a place outside the window");
    kani::cover!(by[0] == -480 && eye[0] % 64 == 0);
    kani::cover!(by[0] == 480 && eye[0] % 64 == 63);
    assert!(
        ground::REACH >= 352,
        "land reaches further than its heights"
    );
    // Loaded chunks may come to lie 16 chunks around the one of the eye, with a margin of two.
    assert!(
        ground::REACH >= (16 + 2 + 1) * 16,
        "chunks beyond the heights"
    );
}

/// Each part of the texture belongs to exactly one tile of the window: the window holds the
/// tile that a part names, no other tile of the window has that part, and a tile outside is
/// never named.
#[kani::proof]
fn each_part_belongs_to_one_tile_of_the_window() {
    let slots = Slots {
        held: [Slot::Clear; 256],
        first: any_window(),
    };
    let index: usize = kani::any();
    kani::assume(index < 256);
    let place = [index as i32 % 16 * 32, index as i32 / 16 * 32];
    let due = slots.due(index);
    assert!(inside(due, slots.first), "a part without a tile");
    assert!(Part::holds(due, place), "a tile at another part");
    let key = any_tile();
    assert!(
        slots.holds(key) == inside(key, slots.first),
        "another window"
    );
    if inside(key, slots.first) && Part::holds(key, place) {
        assert!(key == due, "two tiles of the window share a part");
    }
    kani::cover!(key == due);
    kani::cover!(Part::holds(key, place) && key != due);
}

/// Only a tile of the window is written. Heights of any other tile would lie where the
/// light looks for land that is 1,024 blocks away from them.
#[kani::proof]
fn a_written_tile_is_shown() {
    let key = any_tile();
    let (mut slots, mut part) = any_state(key);
    let here = Part::holds(key, part.place) && inside(key, slots.first);
    let written = slots.insert(key);
    assert!(written.is_some() == inside(key, slots.first), "wrong tile");
    assert!((written == Some(part.place)) == here, "wrong place");
    if here {
        part.held = Held::Tile(key);
        part.kept = Some(key);
    }
    kani::cover!(here);
    kani::cover!(Part::holds(key, part.place) && key[0] == 2 && !here);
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

/// One step of the loop in `move_to`, which visits each part once after the window has
/// moved anywhere. Its own step takes a tile that the window has left out of a part, and
/// leaves one that the window still holds. No other step touches the part.
#[kani::proof]
fn a_tile_that_the_window_leaves_is_no_longer_shown() {
    let index: usize = kani::any();
    kani::assume(index < 256);
    let (mut slots, mut part) = any_state([2, index as i32 % 16, index as i32 / 16]);
    slots.first = any_window();
    let before = slots.held[part.index];
    slots.leave_one(index);
    if index != part.index {
        assert!(slots.held[part.index] == before, "wrong part");
        return;
    }
    let left = part.kept.is_some_and(|key| !inside(key, slots.first));
    kani::cover!(left);
    kani::cover!(part.kept.is_some() && !left);
    if left {
        part.kept = None;
    }
    assert!(part.agrees(&slots), "a tile outside the window is shown");
}

/// One step of the loop in `Grounds::frame`. A part names the tile of the window that it
/// lacks, and only that one. Writing the tile then fills the part. Whether its heights are
/// kept is up to `Grounds`.
#[kani::proof]
fn a_tile_that_the_window_reaches_is_named() {
    let index: usize = kani::any();
    kani::assume(index < 256);
    let (mut slots, mut part) = any_state([2, index as i32 % 16, index as i32 / 16]);
    kani::assume(index == part.index);
    let due = slots.due(index);
    let missing = slots.missing(index);
    assert!(
        missing.is_none() == (part.kept == Some(due)),
        "wrong answer"
    );
    assert!(missing.is_none_or(|key| key == due), "wrong tile");
    kani::cover!(missing.is_none());
    kani::cover!(missing.is_some());
    // Another tile of the window cannot be there, as each part belongs to one.
    assert!(
        missing.is_none() || part.kept.is_none(),
        "two tiles at a part"
    );
    if let Some(key) = missing {
        assert!(slots.insert(key) == Some(part.place), "wrong place");
        part.held = Held::Tile(key);
        part.kept = Some(key);
        assert!(part.agrees(&slots), "another tile is shown");
        assert!(slots.missing(index).is_none(), "still missing");
    }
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
