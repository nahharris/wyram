//! The veins that lead to sealed caverns. Part of `trails` for Kani only.
use super::*;
use std::cell::Cell;

fn real(low: f64, high: f64) -> f64 {
    let value: f64 = kani::any();
    kani::assume(low <= value && value <= high);
    value
}

fn any_trail() -> Trail {
    Trail {
        hub: [real(-2e6, 2e6), real(-1e4, 1e4), real(-2e6, 2e6)],
        radius: real(8.0, 60.0),
        heights: [real(1.0, 88.0), real(1.0, 88.0)],
        reach: real(24.0, 96.0),
        block: 1,
        hash: kani::any(),
    }
}

fn any_vein() -> Vein {
    Vein {
        hash: kani::any(),
        toward: [real(-1.0, 1.0), real(-1.0, 1.0), real(-1.0, 1.0)],
        wall: real(1.0, 200.0),
        length: real(1.0, 300.0),
    }
}

struct Ghost {
    step: Cell<i32>,
    /// Where the vein is at this step and at the next one.
    places: Cell<[[i32; 3]; 2]>,
    last: Cell<Option<[i32; 3]>>,
}
unsafe impl Sync for Ghost {}
static GHOST: Ghost = Ghost {
    step: Cell::new(0),
    places: Cell::new([[0; 3]; 2]),
    last: Cell::new(None),
};

fn known_place(_: &Trail, _: &Vein, step: i32) -> [i32; 3] {
    let next = step - GHOST.step.get();
    assert!(next == 0 || next == 1, "asked for another step");
    GHOST.places.get()[next as usize]
}

fn any_hash(_: u64, _: i32, _: i32, _: i32) -> u64 {
    kani::any()
}

/// `random_numbers_lie_between_0_and_1` shows it.
fn any_unit(_: u64) -> f64 {
    let value = real(0.0, 1.0);
    kani::assume(value < 1.0);
    value
}

/// Comparing whole arrays would add a loop over their bytes.
fn is_same(a: [i32; 3], b: [i32; 3]) -> bool {
    a[0] == b[0] && a[1] == b[1] && a[2] == b[2]
}

/// Whether two blocks share a whole side.
fn touches(a: [i32; 3], b: [i32; 3]) -> bool {
    a[0].abs_diff(b[0]) + a[1].abs_diff(b[1]) + a[2].abs_diff(b[2]) == 1
}

/// One link begins at its own place and ends at the place of the next step, where the next
/// link begins. Between them every block touches the one before it, and the thicker ones touch
/// the first. By induction over the steps, a vein is one piece from its hub outward. A step
/// moves by up to 4 blocks along each axis here. See `README.md` for why no real one does more.
#[kani::proof]
#[kani::unwind(6)]
#[kani::stub(Trail::place, known_place)]
#[kani::stub(crate::worldgen::noise::hash, any_hash)]
#[kani::stub(crate::worldgen::noise::unit, any_unit)]
fn a_vein_has_no_gaps() {
    let (trail, vein) = (any_trail(), any_vein());
    let step: i32 = kani::any();
    kani::assume(0 <= step && step <= vein.length as i32);
    let [first, next]: [[i32; 3]; 2] = kani::any();
    let far = -3_000_000..=3_000_000;
    kani::assume((0..3).all(|i| far.contains(&first[i]) && next[i].abs_diff(first[i]) <= 4));
    GHOST.step.set(step);
    GHOST.places.set([first, next]);
    trail.link(&vein, step, |p| {
        match GHOST.last.get() {
            None => assert!(is_same(p, first), "it begins elsewhere"),
            Some(last) => assert!(touches(p, last) || touches(p, first), "a gap in a vein"),
        }
        GHOST.last.set(Some(p));
    });
    if step < vein.length as i32 {
        let last = GHOST.last.get().unwrap();
        kani::cover!(
            first[0].abs_diff(next[0]) == 4 && first[2] != next[2],
            "a long step"
        );
        assert!(
            is_same(last, next) || is_same(first, next),
            "it does not reach the next step"
        );
    }
}

/// Every vein begins at the hub, wherever it leads. `a_trail_leads_into_its_cavern` shows that
/// this place is open.
#[kani::proof]
#[kani::unwind(4)]
#[kani::stub(crate::worldgen::noise::hash, any_hash)]
#[kani::stub(crate::worldgen::noise::unit, any_unit)]
fn every_vein_meets_the_others_at_the_hub() {
    let (trail, vein) = (any_trail(), any_vein());
    let end = trail.place(&vein, 0);
    assert!(
        is_same(end, trail.hub.map(|v| v.floor() as i32)),
        "it ends elsewhere"
    );
}
