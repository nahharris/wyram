//! Which chunks a line from the eye may reach. Part of `sight` in the client for Kani only.
//!
//! Each step from chunk to chunk is proven for any passages. `Sight.Search.finds` in Lean follows
//! a line of any length from there.
use super::*;
use std::collections::hash_map::RandomState;

use std::sync::atomic::{AtomicBool, Ordering::Relaxed};

/// The smallest cube in which a chunk has others before and behind it.
const REACH: i32 = 1;
const COUNT: usize = 27;

fn sides() -> Sides {
    let sides = kani::any();
    kani::assume(sides <= ALL);
    sides
}

fn side() -> usize {
    let side = kani::any();
    kani::assume(side < 6);
    side
}

fn offset(reach: i32) -> [i32; 3] {
    let offset: [i32; 3] = kani::any();
    kani::assume(offset.iter().all(|v| (-reach..=reach).contains(v)));
    offset
}

/// Any passages at all, not only those that a chunk can have.
fn passages() -> Passages {
    let mut passages = Passages::CLOSED;
    for _ in 0..3 {
        passages.join(sides());
    }
    passages
}

fn beside(mut offset: [i32; 3], side: usize) -> [i32; 3] {
    offset[side / 2] += if side.is_multiple_of(2) { 1 } else { -1 };
    offset
}

/// `Search.begins` and `Search.enters` in Lean, for one chunk and a line that comes in through one
/// side and would go on through another.
fn goes_on(cube: &Cube, offset: [i32; 3], from: usize, to: usize) -> bool {
    let at = cube.at(offset);
    let away = offset[from / 2] * if from.is_multiple_of(2) { 1 } else { -1 };
    // In the chunk of the eye a line may begin at any side.
    let middle = offset == [0; 3];
    let comes = middle
        || away < 0 && {
            let before = cube.at(beside(offset, from));
            cube.leaves[before] >> opposite(from) & 1 != 0
        };
    let ahead = offset[to / 2] * if to.is_multiple_of(2) { 1 } else { -1 } >= 0;
    let through = cube.passages[at].from(1 << from) >> to & 1 != 0;
    let leaves = cube.leaves[at] >> to & 1 != 0;
    !comes || cube.reached[at] && (!through || !ahead || leaves)
}

/// Whether a chunk was visited, and the one before it. Their places stand in `leaves`, which the
/// stand-in for a visit does not need otherwise.
static VISITED: [AtomicBool; 2] = [AtomicBool::new(false), AtomicBool::new(false)];

/// Notes the visits to these two chunks instead of making them.
fn note_visit(cube: &mut Cube, offset: [i32; 3]) {
    let at = cube.at(offset);
    let [here, before] = [cube.leaves[0], cube.leaves[1]].map(usize::from);
    if at == before {
        VISITED[1].store(true, Relaxed);
    }
    if at == here {
        assert!(!VISITED[0].load(Relaxed), "visited twice");
        assert!(VISITED[1].load(Relaxed), "visited too early");
        VISITED[0].store(true, Relaxed);
    }
}

/// The search visits each chunk once, after those that lead to it. A visit changes no other chunk,
/// so what `a_visit_joins_all_ways_into_a_chunk` says holds for all of them at the end.
#[kani::proof]
#[kani::stub(Cube::visit, note_visit)]
#[kani::unwind(28)]
fn a_search_visits_every_chunk_after_those_before_it() {
    let mut cube = Cube::new(REACH);
    let here = offset(REACH);
    let from = side();
    let before = beside(here, from);
    kani::assume(before[from / 2].abs() < here[from / 2].abs());
    // Both places fit into a byte: the cube has 27.
    cube.leaves[0] = cube.at(here) as Sides;
    cube.leaves[1] = cube.at(before) as Sides;
    cube.search();
    assert!(VISITED[0].load(Relaxed), "a chunk was left out");
    kani::cover!(here == [1, -1, 1] && from == 2);
}

/// One visit, whatever the chunks before it say.
#[kani::proof]
#[kani::unwind(28)]
fn a_visit_joins_all_ways_into_a_chunk() {
    let mut cube = Cube::new(REACH);
    let here = offset(REACH);
    let at = cube.at(here);
    for side in 0..6 {
        let before = beside(here, side);
        if cube.holds(before) {
            let before = cube.at(before);
            cube.leaves[before] = sides();
        }
    }
    cube.passages[at] = passages();
    let any: usize = kani::any();
    kani::assume(any < COUNT && any != at);
    let old = cube.leaves[any];
    cube.visit(here);
    let (from, to) = (side(), side());
    assert!(
        goes_on(&cube, here, from, to),
        "a way into a chunk was missed"
    );
    assert!(cube.leaves[any] == old, "another chunk changed");
    kani::cover!(here[0] > 0 && here[1] < 0 && from == 2 && cube.leaves[at] >> to & 1 != 0);
}

/// Chunks nearer to the eye come first: the one beside a chunk towards the eye has the same place
/// along two axes and an earlier one along the third.
#[kani::proof]
fn the_way_outwards_starts_at_the_eye() {
    let reach: i32 = kani::any();
    kani::assume((0..=FARTHEST).contains(&reach));
    let at: i32 = kani::any();
    kani::assume((-reach..=reach).contains(&at));
    let place = |at: i32| if at > 0 { 2 * at - 1 } else { -2 * at };
    assert!((0..2 * reach + 1).contains(&place(at)), "outside the cube");
    assert!(outwards(place(at)) == at, "a chunk is left out");
    assert!(at == 0 || place(at - at.signum()) < place(at), "too early");
    kani::cover!(at == -FARTHEST);
}

/// Every chunk of the cube has a place of its own, and `beyond` finds the ones beside it.
#[kani::proof]
#[kani::unwind(22)]
fn chunks_of_a_cube_never_share_a_place() {
    // One size after the other. Products of two unknown numbers take the solver very long.
    for reach in 0..=FARTHEST {
        places(reach);
    }
}

fn places(reach: i32) {
    let cube = Cube {
        reach,
        ..Cube::default()
    };
    let (one, other) = (offset(reach), offset(reach));
    let wide = 2 * reach as usize + 1;
    assert!(cube.at(one) < wide * wide * wide, "outside the cube");
    assert!(
        one == other || cube.at(one) != cube.at(other),
        "a shared place"
    );
    let side = side();
    if beside(one, side) == other {
        kani::cover!(reach == FARTHEST && side == 3);
        assert!(
            cube.beyond(cube.at(one), side) == cube.at(other),
            "another chunk"
        );
    }
}

/// Fixed numbers for the hash map, which stays empty here. The real ones come from the system.
fn fixed_state() -> RandomState {
    // SAFETY: the state is two numbers, and any will do.
    unsafe { std::mem::transmute([1u64, 2]) }
}

/// Land changes after a search. If no new search is asked for at once, the last one still finds
/// all that a line may come to.
#[kani::proof]
#[kani::stub(std::collections::hash_map::RandomState::new, fixed_state)]
#[kani::unwind(28)]
fn an_old_search_holds_until_a_way_opens() {
    let mut cube = Cube::new(REACH);
    let here = offset(REACH);
    let at = cube.at(here);
    for side in 0..6 {
        let before = beside(here, side);
        if cube.holds(before) {
            let before = cube.at(before);
            cube.leaves[before] = sides();
        }
    }
    cube.passages[at] = passages();
    cube.leaves[at] = sides();
    cube.reached[at] = kani::any();
    let (from, to) = (side(), side());
    kani::assume(goes_on(&cube, here, from, to));

    let eye: [i32; 3] = kani::any();
    kani::assume(eye.iter().all(|v| (-1 << 27..1 << 27).contains(v)));
    let key = std::array::from_fn(|i| eye[i] + here[i]);
    let mut sight = Sight {
        eye,
        cube,
        known: true,
        ..Sight::default()
    };
    let new = passages();
    sight.change(key, new);
    assert!(sight.cube.passages[at] == new, "the change was lost");
    if !sight.opened {
        assert!(goes_on(&sight.cube, here, from, to), "a new way waits");
    }
    assert!(
        sight.reaches(key) == sight.cube.reached[at],
        "another chunk"
    );
    kani::cover!(sight.changed && !sight.opened);
    kani::cover!(sight.opened);
    std::mem::forget(sight);
}

/// Without a search, and too far away for one, everything is drawn.
#[kani::proof]
#[kani::stub(std::collections::hash_map::RandomState::new, fixed_state)]
#[kani::unwind(28)]
fn what_nobody_searched_is_drawn() {
    let mut sight = Sight {
        cube: Cube::new(REACH),
        known: kani::any(),
        ..Sight::default()
    };
    let key: [i32; 3] = kani::any();
    let inside = sight.cube.holds(sight.offset(key));
    kani::cover!(inside && sight.known && !sight.reaches(key));
    assert!(
        sight.reaches(key) || inside && sight.known,
        "hidden without a reason"
    );
    // Nothing is known about the chunk of the eye.
    sight.look(kani::any(), kani::any());
    assert!(sight.reaches(key), "hidden behind a chunk without a mesh");
    std::mem::forget(sight);
}

/// The blocks near the eye are those of all points within the distance, along each axis.
#[kani::proof]
fn every_point_near_the_eye_is_in_a_block_near_it() {
    let [eye, point, distance]: [f32; 3] = kani::any();
    kani::assume(distance >= 0.0 && distance <= 1.0);
    kani::assume(eye.abs() <= 800_000.0);
    // A point at this distance may be rounded to either side, so some a little farther count too.
    let away = f64::from(distance);
    kani::assume(f64::from(point) >= f64::from(eye) - away);
    kani::assume(f64::from(point) <= f64::from(eye) + away);
    let blocks = blocks_near(eye, distance);
    let more = *blocks.end() - *blocks.start();
    // Large numbers are rounded away from each other, so four blocks may be near.
    kani::cover!(more == 3);
    assert!(
        (0..=3).contains(&more),
        "more blocks than the next proof looks at"
    );
    assert!(
        blocks.contains(&(point.floor() as i32)),
        "a block was missed"
    );
}

/// Any one to four blocks around a whole number.
fn some_blocks_near(at: f32, _: f32) -> RangeInclusive<i32> {
    let more: i32 = kani::any();
    let before: i32 = kani::any();
    kani::assume((0..=3).contains(&more) && (0..=more).contains(&before));
    let first = at as i32 - before;
    first..=first + more
}

/// No block that hides others lies near the eye, so none is cut open by the nearest faces.
#[kani::proof]
#[kani::stub(blocks_near, some_blocks_near)]
#[kani::unwind(6)]
fn nothing_near_an_eye_in_the_open_hides_anything() {
    // The places of the blocks do not matter, only that the axes are not mixed up.
    let open = in_the_open([1.0, 2.0, 3.0], 0.0, |at| {
        (0..3).all(|axis| at[axis] == axis as i32 + 1)
    });
    assert!(!open, "a block near the eye was missed");
}
