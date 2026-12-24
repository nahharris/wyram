use super::*;
use std::slice::from_ref;

const CENTER: [i32; 2] = [0, 0];

fn mark_column(coverage: &mut Coverage, x: i32, z: i32) {
    for y in -1..=1 {
        coverage.mark([x, y, z]);
    }
}

#[test]
fn distant_terrain_gives_way_to_single_chunks() {
    let mut coverage = Coverage::new(3, 2);
    assert_eq!(coverage.owner([-1, -1]), NOBODY);
    coverage.set_tile([4, -1, -1], true);
    assert_eq!(coverage.owner([-1, -1]), 2);
    coverage.set_tile([2, -1, -1], true);
    assert_eq!(coverage.owner([-1, -1]), 1);
    assert_eq!(coverage.owner([-5, -1]), 2);

    coverage.mark([-1, -1, -1]);
    coverage.mark([-1, -1, -1]);
    assert!(coverage.is_marked([-1, -1, -1]));
    for place in [[-1, 0, -1], [-1, 1, -1], [-2, -1, -1], [-1, -1, -2]] {
        assert!(!coverage.is_marked(place), "{place:?}");
    }
    // The rest of the column still shows the finest tile.
    assert_eq!(coverage.owner([-1, -1]), 1);
}

#[test]
fn a_dropped_chunk_is_drawn_until_distant_terrain_is_ready() {
    let mut coverage = Coverage::new(3, 1);
    coverage.mark([1, 0, 1]);
    coverage.mark([5, 0, 1]);
    coverage.leave([1, 0, 1]);
    assert!(coverage.release(CENTER, 22).is_empty());
    assert!(coverage.is_marked([1, 0, 1]));
    coverage.set_tile([2, 0, 0], true);
    assert_eq!(coverage.release(CENTER, 22), [[1, 0, 1]]);
    assert!(!coverage.is_marked([1, 0, 1]));
    assert!(coverage.release(CENTER, 22).is_empty());
    // The other one was never dropped.
    assert!(coverage.is_marked([5, 0, 1]));
}

#[test]
fn dropped_chunks_do_not_wait_out_of_view() {
    let mut coverage = Coverage::new(3, 1);
    coverage.mark([5, 0, 0]);
    coverage.leave([5, 0, 0]);
    assert!(coverage.release([-17, 0], 22).is_empty());
    assert_eq!(coverage.release([-18, 0], 22), [[5, 0, 0]]);
    // A chunk that was never drawn has nothing to wait for.
    coverage.leave([1, 0, 0]);
    assert!(coverage.release([-90, 0], 22).is_empty());
}

#[test]
fn a_chunk_that_returns_stays() {
    let mut coverage = Coverage::new(3, 1);
    coverage.mark([1, 0, 1]);
    coverage.leave([1, 0, 1]);
    coverage.mark([1, 0, 1]);
    coverage.set_tile([2, 0, 0], true);
    assert!(coverage.release(CENTER, 22).is_empty());
    assert!(coverage.is_marked([1, 0, 1]));
}

/// Chunks and tiles come and go in random order. The test draws like the client: chunks from
/// `mark` until `release`, and tiles wherever they own a column and nothing is marked.
#[test]
fn every_place_is_drawn_once_in_any_order() {
    let mut random = 11u64;
    let mut pick = |count: usize| {
        random = random.wrapping_mul(6364136223846793005).wrapping_add(1);
        (random >> 33) as usize % count
    };
    let places: Vec<_> = (-4..4)
        .flat_map(|x| (-1..=1).flat_map(move |y| (-4..4).map(move |z| [x, y, z])))
        .collect();
    let tiles: Vec<_> = [2, 4]
        .into_iter()
        .flat_map(|cell| (-1..1).flat_map(move |x| (-1..1).map(move |z| [cell, x, z])))
        .collect();
    let mut coverage = Coverage::new(3, 2);
    let mut chunks = HashSet::new();
    let mut before = HashSet::new();
    for _ in 0..20_000 {
        let mut lost_tile = false;
        match pick(12) {
            0..=5 => {
                let key = places[pick(places.len())];
                chunks.insert(key);
                coverage.mark(key);
            }
            6..=9 => coverage.leave(places[pick(places.len())]),
            10 => coverage.set_tile(tiles[pick(tiles.len())], true),
            _ => {
                lost_tile = true;
                coverage.set_tile(tiles[pick(tiles.len())], false);
            }
        }
        for key in coverage.release(CENTER, 22) {
            assert!(chunks.remove(&key));
        }
        let mut drawn = HashSet::new();
        for key in &places {
            let near = chunks.contains(key);
            let distant = coverage.owner([key[0], key[2]]) != NOBODY && !coverage.is_marked(*key);
            assert!(!(near && distant), "{key:?} is drawn twice");
            if near || distant {
                drawn.insert(*key);
            }
        }
        // Only the engine can take away the last thing that draws a place.
        assert!(lost_tile || before.is_subset(&drawn));
        before = drawn;
    }
}

#[test]
fn marks_repeat_only_beyond_the_widest_view() {
    let mut coverage = Coverage::new(128, 4);
    coverage.mark([-3, 5, 7]);
    // Four rings around 11 chunks, on both sides, with the tiles kept at their edges.
    let widest = 2 * ((11 << 4) + 32);
    for offset in [[widest, 0, 0], [0, 127, 0], [0, 0, widest]] {
        for sign in [-1, 1] {
            let key: [i32; 3] = std::array::from_fn(|i| [-3, 5, 7][i] + sign * offset[i]);
            assert!(!coverage.is_marked(key), "{key:?}");
        }
    }
}

#[test]
fn tiles_hidden_by_better_terrain_are_not_drawn() {
    let mut coverage = Coverage::new(3, 1);
    coverage.set_tile([2, 0, 0], true);
    assert!(coverage.shows(&[2, 0, 0]));
    for x in 0..4 {
        for z in 0..4 {
            assert!(coverage.shows(&[2, 0, 0]));
            mark_column(&mut coverage, x, z);
        }
    }
    assert!(!coverage.shows(&[2, 0, 0]));
    coverage.leave([3, 1, 3]);
    coverage.release(CENTER, 22);
    assert!(coverage.shows(&[2, 0, 0]));
    assert!(!coverage.shows(&[2, 1, 0]));
}

#[test]
fn changes_report_the_rows_to_upload_once() {
    let mut coverage = Coverage::new(3, 1);
    assert_eq!(coverage.take_changes(), from_ref(&(0..512)));
    assert!(coverage.take_changes().is_empty());
    coverage.set_tile([2, 0, 2], true);
    assert_eq!(coverage.take_changes(), from_ref(&(8..12)));
    let (owners, marks) = coverage.rows(8..12);
    assert_eq!((owners.len(), marks.len()), (4 * 512, 4 * 512));
    assert_eq!(owners[..5], [1, 1, 1, 1, NOBODY]);
    coverage.set_tile([2, 0, 2], true);
    assert!(coverage.take_changes().is_empty());

    // Rows on both sides of zero lie at the two ends.
    coverage.mark([1, -1, 0]);
    coverage.mark([1, 1, -1]);
    assert_eq!(coverage.take_changes(), [0..1, 511..512]);
    assert_eq!(coverage.rows(0..1).1[..3], [0, 1 << 127, 0]);
    assert_eq!(coverage.rows(511..512).1[1], 2);
}

#[test]
fn the_frontier_is_the_nearest_gap() {
    let mut coverage = Coverage::new(3, 1);
    assert_eq!(coverage.frontier([0, 0], 22), 0.0);
    for x in -6..6 {
        for z in -6..6 {
            coverage.set_tile([2, x, z], true);
        }
    }
    assert_eq!(coverage.frontier([0, 0], 22), 22.0);
    coverage.set_tile([2, 2, 0], false);
    assert_eq!(coverage.frontier([0, 0], 22), 8.0);
    // Fog never hides a chunk that is drawn.
    coverage.mark([8, 0, 0]);
    assert!(coverage.frontier([0, 0], 22) > 8.0);
}

#[test]
fn columns_are_unfinished_until_terrain_of_the_right_detail_draws_them() {
    let count = |undrawn, waiting, near| Unfinished {
        undrawn,
        waiting,
        near,
    };
    // Around the center, 13 columns lie within 2 chunks and 49 within 4.
    let mut coverage = Coverage::new(3, 2);
    assert_eq!(coverage.unfinished([0, 0], 2, 1), count(49, 49, 13));
    // One missing place is enough to leave a hole.
    coverage.mark([0, -1, 0]);
    coverage.mark([0, 0, 0]);
    assert_eq!(coverage.unfinished([0, 0], 2, 1), count(49, 49, 13));
    coverage.mark([0, 1, 0]);
    assert_eq!(coverage.unfinished([0, 0], 2, 1), count(48, 48, 12));
    for x in -1..=0 {
        for z in -1..=0 {
            coverage.set_tile([4, x, z], true);
        }
    }
    assert_eq!(coverage.unfinished([0, 0], 2, 1), count(0, 48, 12));
    for x in -2..2 {
        for z in -2..2 {
            coverage.set_tile([2, x, z], true);
        }
    }
    assert_eq!(coverage.unfinished([0, 0], 2, 1), count(0, 12, 12));
    for x in -2..=2 {
        for z in -2..=2 {
            mark_column(&mut coverage, x, z);
        }
    }
    assert_eq!(coverage.unfinished([0, 0], 2, 1), count(0, 0, 0));
    coverage.leave([0, 0, 0]);
    coverage.release([0, 0], 4);
    assert_eq!(coverage.unfinished([0, 0], 2, 1), count(0, 1, 1));
    // Only the column at [4, 0] of this tile is near enough to matter.
    coverage.set_tile([2, 1, 0], false);
    assert_eq!(coverage.unfinished([0, 0], 2, 1), count(0, 2, 1));
    coverage.set_tile([4, 0, 0], false);
    assert_eq!(coverage.unfinished([0, 0], 2, 1), count(1, 2, 1));
    assert_eq!(coverage.unfinished([-64, 0], 2, 1), count(49, 49, 13));
}
