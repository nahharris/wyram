use super::*;
use crate::passages::{Gaps, tests::dice};
use glam::Vec3;
use std::collections::HashSet;

/// A small world of loaded chunks. Blocks that are not listed are open.
#[derive(Default)]
struct Land {
    solid: HashSet<[i32; 3]>,
    chunks: HashSet<[i32; 3]>,
}

fn chunk([x, y, z]: [i32; 3]) -> [i32; 3] {
    [x, y, z].map(|v| v.div_euclid(16))
}

impl Land {
    /// All chunks up to this many from the middle.
    fn new(reach: i32) -> Self {
        let line = || -reach..=reach;
        let chunks = line().flat_map(|x| line().flat_map(move |y| line().map(move |z| [x, y, z])));
        Self {
            solid: HashSet::new(),
            chunks: chunks.collect(),
        }
    }

    fn passages(&self, key: [i32; 3]) -> Passages {
        let block = |at: usize| {
            let [x, y, z] = [at % 16, at / 256, at / 16 % 16].map(|v| v as i32);
            let cell = [key[0] * 16 + x, key[1] * 16 + y, key[2] * 16 + z];
            u16::from(self.hides(cell))
        };
        Gaps::new(block, |id| id == 1).passages()
    }

    fn hides(&self, cell: [i32; 3]) -> bool {
        self.solid.contains(&cell) && self.chunks.contains(&chunk(cell))
    }

    fn sight(&self) -> Sight {
        let mut sight = Sight::default();
        for key in &self.chunks {
            sight.set(*key, self.passages(*key));
        }
        sight
    }

    /// Fills a box of blocks.
    fn fill(&mut self, low: [i32; 3], high: [i32; 3]) {
        for x in low[0]..=high[0] {
            for y in low[1]..=high[1] {
                self.solid.extend((low[2]..=high[2]).map(|z| [x, y, z]));
            }
        }
    }

    /// The chunks along a line up to the one of the first block that hides what is behind.
    fn line(&self, eye: Vec3, way: Vec3, length: f32) -> Vec<[i32; 3]> {
        let mut cell = eye.floor().as_ivec3().to_array();
        let mut chunks = vec![chunk(cell)];
        while !self.hides(cell) {
            // The next side of a block that the line meets.
            let along = |axis: usize| {
                let side = cell[axis] as f32 + f32::from(way[axis] > 0.0);
                if way[axis] == 0.0 {
                    f32::INFINITY
                } else {
                    (side - eye[axis]) / way[axis]
                }
            };
            let axis = (0..3).min_by(|a, b| along(*a).total_cmp(&along(*b)));
            let axis = axis.unwrap();
            if along(axis) > length {
                break;
            }
            cell[axis] += if way[axis] > 0.0 { 1 } else { -1 };
            chunks.push(chunk(cell));
        }
        chunks.dedup();
        chunks
    }
}

fn look(sight: &mut Sight, eye: Vec3, land: &Land) {
    let open = in_the_open(eye.to_array(), 0.1, |cell| land.hides(cell));
    sight.look(chunk(eye.floor().as_ivec3().to_array()), open);
}

#[test]
fn every_chunk_on_a_free_line_is_found() {
    let mut dice = dice(275);
    let mut hidden = 0;
    for round in 0..12 {
        let mut land = Land::new(2);
        // Slabs with holes, so that some lines go far and most chunks have few passages.
        for _ in 0..12 {
            let axis = dice(3) as usize;
            let mut low = [-40; 3];
            let mut high = [39; 3];
            low[axis] = dice(80) as i32 - 40;
            high[axis] = low[axis] + dice(3) as i32;
            land.fill(low, high);
        }
        for _ in 0..80 {
            let middle: [i32; 3] = std::array::from_fn(|_| dice(80) as i32 - 40);
            let size = dice(6) as i32;
            land.solid
                .retain(|cell| (0..3).any(|i| (cell[i] - middle[i]).abs() > size));
        }
        // Some chunks are still missing. The one of the eye is there.
        let missing: Vec<_> = (0..round % 7)
            .map(|_| std::array::from_fn(|_| dice(5) as i32 - 2))
            .collect();
        missing.iter().for_each(|key| {
            land.chunks.remove(key);
        });
        let mut sight = land.sight();
        for _ in 0..4 {
            let eye = Vec3::from_array(std::array::from_fn(|_| dice(6400) as f32 / 100.0 - 32.0));
            look(&mut sight, eye, &land);
            hidden += land
                .chunks
                .iter()
                .filter(|key| !sight.reaches(**key))
                .count();
            for _ in 0..1000 {
                let way: [f32; 3] = std::array::from_fn(|_| dice(2001) as f32 / 1000.0 - 1.0);
                for key in land.line(eye, Vec3::from_array(way).normalize_or(Vec3::X), 200.0) {
                    assert!(
                        sight.reaches(key),
                        "{key:?} from {eye:?} along {way:?}, round {round}"
                    );
                }
            }
        }
    }
    assert!(hidden > 300, "only {hidden} chunks were ever hidden");
}

/// A search that keeps only the first side by which it came into a chunk loses the room here.
#[test]
fn a_chunk_that_is_entered_by_two_sides_keeps_both_ways() {
    let mut sight = Sight::default();
    let ways = |pairs: &[Sides]| {
        let mut passages = Passages::CLOSED;
        pairs.iter().for_each(|sides| passages.join(*sides));
        passages
    };
    let [east, west, south, north]: [Sides; 4] = [1, 2, 16, 32];
    let mut all = |chunks: &[([i32; 3], Passages)]| {
        chunks
            .iter()
            .for_each(|(key, passages)| sight.set(*key, *passages));
    };
    // Two ways lead into the chunk in the southeast. Only the one from the north goes on.
    all(&[
        ([0, 0, 0], Passages::OPEN),
        ([1, 0, 0], ways(&[west | south])),
        ([0, 0, 1], ways(&[north | east])),
        ([1, 0, 1], ways(&[west, north | south])),
        ([1, 0, 2], Passages::CLOSED),
        ([2, 0, 1], Passages::CLOSED),
        ([2, 0, 0], Passages::CLOSED),
    ]);
    sight.look([0; 3], true);
    assert!(sight.reaches([1, 0, 2]));
    assert!(!sight.reaches([2, 0, 1]) && !sight.reaches([2, 0, 0]));
}

#[test]
fn a_line_never_turns_back() {
    let [east, west, south, north]: [Sides; 4] = [1, 2, 16, 32];
    let mut sight = Sight::default();
    // East, north and back west into the chunk north of the eye.
    for (key, sides) in [
        ([0, 0, 0], east),
        ([1, 0, 0], west | north),
        ([1, 0, -1], south | west | east),
        ([0, 0, -1], east),
        ([2, 0, -1], west),
    ] {
        let mut passages = Passages::CLOSED;
        passages.join(sides);
        sight.set(key, passages);
    }
    sight.look([0; 3], true);
    let seen = |x, z| sight.reaches([x, 0, z]);
    assert!(seen(1, 0) && seen(1, -1) && seen(2, -1));
    assert!(!seen(0, -1));
}

/// What is remembered may only be more than a new search finds, and not for long.
#[test]
fn a_remembered_search_misses_nothing_and_catches_up() {
    let mut dice = dice(77);
    let mut known = std::collections::HashMap::new();
    let mut sight = Sight::default();
    let mut eye = [0; 3];
    for step in 0..3000 {
        let mut place = |reach: u64| -> [i32; 3] {
            std::array::from_fn(|_| dice(2 * reach + 1) as i32 - reach as i32)
        };
        let key = if step % 500 == 499 {
            place(25)
        } else {
            place(3)
        };
        if step % 40 == 39 {
            eye = place(2);
        }
        let mut passages = Passages::CLOSED;
        (0..dice(4)).for_each(|_| passages.join((1 << dice(6)) | (1 << dice(6))));
        if dice(5) == 0 {
            known.remove(&key);
            sight.forget(key);
        } else {
            known.insert(key, passages);
            sight.set(key, passages);
        }
        // Several changes may come before the next frame.
        if dice(3) == 0 {
            continue;
        }
        sight.look(eye, true);
        let mut new = Sight::default();
        known
            .iter()
            .for_each(|(key, passages)| new.set(*key, *passages));
        new.look(eye, true);
        for key in known.keys() {
            let missed = new.reaches(*key) && !sight.reaches(*key);
            assert!(!missed, "{key:?} at step {step}");
        }
        if dice(20) == 0 {
            (0..PATIENCE).for_each(|_| sight.look(eye, true));
            for key in known.keys() {
                let [old, new] = [&sight, &new].map(|sight| sight.reaches(*key));
                assert_eq!(old, new, "{key:?} after step {step}");
            }
        }
    }
}

#[test]
fn everything_is_drawn_from_inside_a_block_or_outside_the_land() {
    let mut land = Land::new(1);
    land.fill([-16, -16, -16], [31, 31, 31]);
    land.solid.remove(&[8, 8, 8]);
    let mut sight = land.sight();
    let all = |sight: &Sight| land.chunks.iter().all(|key| sight.reaches(*key));
    look(&mut sight, Vec3::splat(8.5), &land);
    assert!(!all(&sight) && sight.reaches([0; 3]));
    // Its own block is open, but the faces beside it are too close to be drawn.
    look(&mut sight, Vec3::new(8.5, 8.95, 8.5), &land);
    assert!(all(&sight));
    look(&mut sight, Vec3::splat(9.5), &land);
    assert!(all(&sight));
    look(&mut sight, Vec3::splat(8.5), &land);
    assert!(!all(&sight));
    look(&mut sight, Vec3::splat(40.0), &land);
    assert!(all(&sight));
}

#[test]
fn changes_count_at_once() {
    let mut land = Land::new(2);
    land.fill([-32, -32, -32], [47, 47, 47]);
    land.fill([5, 5, 5], [10, 10, 10]);
    land.solid
        .retain(|cell| cell.iter().any(|v| !(5..=10).contains(v)));
    let eye = Vec3::splat(8.0);
    let mut sight = land.sight();
    look(&mut sight, eye, &land);
    assert!(!sight.reaches([1, 0, 0]) && !sight.reaches([2, 0, 0]));
    // A hole through the wall.
    (11..=15).for_each(|x| {
        land.solid.remove(&[x, 8, 8]);
    });
    sight.set([0; 3], land.passages([0; 3]));
    look(&mut sight, eye, &land);
    assert!(sight.reaches([1, 0, 0]) && !sight.reaches([0, 1, 0]));
    // A chunk that goes leaves a hole.
    sight.forget([1, 0, 0]);
    sight.set([2, 0, 0], Passages::CLOSED);
    look(&mut sight, eye, &land);
    assert!(sight.reaches([2, 0, 0]) && !sight.reaches([0, 1, 0]));
    // Far away nothing is known.
    sight.set([1000, 0, 0], Passages::CLOSED);
    look(&mut sight, eye, &land);
    assert!(sight.reaches([1000, 0, 0]));
}

#[test]
fn the_search_goes_outwards() {
    let places: Vec<_> = (0..7).map(outwards).collect();
    assert_eq!(places, [0, 1, -1, 2, -2, 3, -3]);
}

/// A view of 11 chunks over ground with caves, and what a frame pays when land changed.
#[test]
#[ignore = "a measurement for an optimized build"]
fn how_long_a_search_takes() {
    for reach in [11, 16] {
        let mut dice = dice(3);
        let mut sight = Sight::default();
        for x in -reach..=reach {
            for y in -reach..=reach {
                for z in (-reach..=reach).filter(|z| x * x + y * y + z * z <= reach * reach) {
                    let passages = match y {
                        0.. => Passages::OPEN,
                        _ if dice(3) == 0 => Passages::OPEN,
                        _ => Passages::CLOSED,
                    };
                    sight.set([x, y, z], passages);
                }
            }
        }
        let mut time = |name: &str, step: &mut dyn FnMut(&mut Sight, usize)| {
            let mut times: Vec<_> = (0..1000)
                .map(|round| {
                    let start = std::time::Instant::now();
                    step(&mut sight, round);
                    start.elapsed().as_secs_f64() * 1000.0
                })
                .collect();
            times.sort_by(f64::total_cmp);
            let [least, middle] = [times[0], times[500]];
            println!("{reach} chunks, {name}: {middle:.4} ms, at least {least:.4} ms");
        };
        time("eye in another chunk", &mut |sight, round| {
            sight.look([round as i32 % 2, 0, 0], true);
        });
        time("land opened", &mut |sight, _| {
            sight.set([3, 1, 3], Passages::CLOSED);
            sight.set([3, 1, 3], Passages::OPEN);
            sight.look([1, 0, 0], true);
        });
        time("nothing changed", &mut |sight, _| {
            sight.look([1, 0, 0], true);
        });
    }
}
