//! The steps of the sweep along one axis, with the real functions and floats.
use wyram_core::collision::within_world;
use wyram_core::span::Span;

const LIMIT: f64 = 1_000_000.0;
const EPSILON: f64 = 1e-9;

fn between(low: f64, high: f64) -> f64 {
    let value = kani::any();
    kani::assume(low <= value && value <= high);
    value
}

fn side() -> Span {
    let radius = between(0.1, 2.0);
    Span {
        low: -radius,
        high: radius,
    }
}

/// Any body that the game accepts, along any axis.
fn body() -> Span {
    let upright = Span {
        low: 0.0,
        high: between(0.1, 8.0),
    };
    if kani::any() { side() } else { upright }
}

/// Any cell that a body inside the world can come near.
fn cell() -> i32 {
    let cell = kani::any();
    kani::assume((-1_000_020..1_000_020).contains(&cell));
    cell
}

/// The outer half of the world, where floats lie the furthest apart and rounding does the most.
fn far() -> f64 {
    if kani::any() { far_east() } else { -far_east() }
}
fn far_east() -> f64 {
    between(524_288.0, LIMIT)
}

#[kani::proof]
fn a_way_ends_inside_the_world() {
    let (at, by) = (between(-LIMIT, LIMIT), between(-8.0, 8.0));
    let reach = within_world(at, by);
    assert!((at + reach).abs() <= LIMIT, "left the world");
    assert!(
        by.min(0.0) <= reach && reach <= by.max(0.0),
        "turned around"
    );
}

/// `Rounding.front` and `Rounding.behind` in Sweep.lean, up to the same `W` of 2^20 blocks.
#[kani::proof]
fn both_ways_to_be_beside_a_block_agree() {
    let end = between(-1_048_576.0, 1_048_576.0);
    let cell: i32 = kani::any();
    kani::assume((-1_048_576..1_048_576).contains(&cell));
    let cell = f64::from(cell);
    assert!(
        (end <= cell + EPSILON) == (end - EPSILON <= cell),
        "in front"
    );
    let far_side = cell + 1.0;
    assert!(
        (far_side - EPSILON <= end) == (far_side <= end + EPSILON),
        "behind"
    );
}

#[kani::proof]
#[kani::solver(kissat)]
fn every_cell_on_the_way_is_looked_at() {
    let (body, cell, at) = (body(), cell(), far());
    let by = within_world(at, between(-8.0, 8.0));
    let there = between(at.min(at + by), at.max(at + by));
    kani::assume(body.overlaps(there, cell));
    assert!(body.cells(at, by).contains(&cell), "a cell was skipped");
}

/// `InFront` and `Behind` in Sweep.lean are the two ways of not sharing space with a cell.
fn in_front(body: Span, at: f64, cell: i32) -> bool {
    at + body.high <= f64::from(cell) + EPSILON
}
fn behind(body: Span, at: f64, cell: i32) -> bool {
    f64::from(cell) + 1.0 - EPSILON <= at + body.low
}

#[kani::proof]
#[kani::solver(kissat)]
fn a_body_overlaps_or_is_in_front_or_behind() {
    let (body, cell, at) = (body(), cell(), between(-LIMIT, LIMIT));
    let apart = in_front(body, at, cell) || behind(body, at, cell);
    assert!(body.overlaps(at, cell) != apart);
}

/// It neither gets into the block nor past it. Each end of the world has its own harness, so that
/// they can run at the same time.
fn stays_in_front(at: f64) {
    let (body, cell) = (body(), cell());
    let by = within_world(at, between(-8.0, 8.0));
    kani::assume(in_front(body, at, cell));
    let there = at + body.limit(at, by, cell);
    assert!(in_front(body, there, cell), "got into it from the front");
}
fn stays_behind(at: f64) {
    let (body, cell) = (body(), cell());
    let by = within_world(at, between(-8.0, 8.0));
    kani::assume(behind(body, at, cell));
    let there = at + body.limit(at, by, cell);
    assert!(behind(body, there, cell), "got into it from behind");
}

#[kani::proof]
#[kani::solver(kissat)]
fn a_body_in_front_of_a_block_stays_there_in_the_east() {
    stays_in_front(far_east());
}
#[kani::proof]
#[kani::solver(kissat)]
fn a_body_in_front_of_a_block_stays_there_in_the_west() {
    stays_in_front(-far_east());
}
#[kani::proof]
#[kani::solver(kissat)]
fn a_body_behind_a_block_stays_there_in_the_east() {
    stays_behind(far_east());
}
#[kani::proof]
#[kani::solver(kissat)]
fn a_body_behind_a_block_stays_there_in_the_west() {
    stays_behind(-far_east());
}

#[kani::proof]
#[kani::solver(kissat)]
fn a_block_only_shortens_a_way() {
    let (body, cell, at) = (body(), cell(), far());
    let by = within_world(at, between(-8.0, 8.0));
    let allowed = body.limit(at, by, cell);
    assert!(by.min(0.0) <= allowed && allowed <= by.max(0.0), "sped up");
}

#[kani::proof]
#[kani::solver(kissat)]
fn a_block_ahead_that_stops_a_body_is_right_there() {
    let (body, cell, at, by) = (body(), cell(), far(), between(0.0, 8.0));
    kani::assume(in_front(body, at, cell));
    let allowed = body.limit(at, by, cell);
    kani::cover!(allowed != by, "stopped");
    assert!(allowed == by || body.touches(at + allowed, cell, true));
}

#[kani::proof]
#[kani::solver(kissat)]
fn a_block_on_the_way_back_that_stops_a_body_is_right_there() {
    let (body, cell, at, by) = (body(), cell(), far(), between(-8.0, 0.0));
    kani::assume(behind(body, at, cell));
    let allowed = body.limit(at, by, cell);
    kani::cover!(allowed != by, "stopped");
    assert!(allowed == by || body.touches(at + allowed, cell, false));
}

// Any pair of sixteenth faces within a whole cell, including every odd core.
// Keep the original whole-cell harnesses on the integer specialization.
fn inset() -> (i32, Span) {
    let n = cell();
    let [lo, hi]: [u8; 2] = kani::any();
    kani::assume(lo < hi && hi <= 16);
    let edge = |x: u8| f64::from(n * 16 + i32::from(x)) / 16.;
    (
        n,
        Span {
            low: edge(lo),
            high: edge(hi),
        },
    )
}

#[kani::proof]
#[kani::solver(kissat)]
fn connecting_sweep_visits_the_containing_cell() {
    let (n, block) = inset();
    let (s, at) = (body(), far());
    let by = within_world(at, between(-8., 8.));
    let there = between(at.min(at + by), at.max(at + by));
    kani::assume(s.overlaps(there, block));
    assert!(s.cells(at, by).contains(&n), "skipped a thin block");
}

fn stays_outside(at: f64, forward: bool) {
    let (_, block) = inset();
    let s = body();
    let by = within_world(at, between(-8., 8.));
    let clear = |p: f64| {
        if forward {
            p + s.high <= block.low + EPSILON
        } else {
            block.high - EPSILON <= p + s.low
        }
    };
    kani::assume(clear(at));
    let allowed = s.limit(at, by, block);
    assert!(clear(at + allowed), "crossed a connecting face");
    assert!(by.min(0.) <= allowed && allowed <= by.max(0.), "sped up");
}

#[kani::proof]
#[kani::solver(kissat)]
fn connecting_sweep_stays_in_front_east() {
    stays_outside(far_east(), true);
}
#[kani::proof]
#[kani::solver(kissat)]
fn connecting_sweep_stays_in_front_west() {
    stays_outside(-far_east(), true);
}
#[kani::proof]
#[kani::solver(kissat)]
fn connecting_sweep_stays_behind_east() {
    stays_outside(far_east(), false);
}
#[kani::proof]
#[kani::solver(kissat)]
fn connecting_sweep_stays_behind_west() {
    stays_outside(-far_east(), false);
}
