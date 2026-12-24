//! One population in one cell. The query can see any subset of its attempts.
//! The attempt number names the entire (position, site, structure) record.
//! Noise gives the pose hash. Biome, density and terrain decide suitability.
use super::*;

#[kani::proof]
#[kani::unwind(33)]
fn one_winner_per_cell() {
    let search: bool = kani::any();
    let visible: u32 = kani::any();
    let suitable = kani::any::<u32>() & if search { u32::MAX } else { 1 };
    let hashes: [u64; 32] = kani::any();
    let calls = std::cell::Cell::new(0);
    let chosen = winner(
        search,
        |i| ([i, !i], hashes[i as usize]),
        |[i, _]| visible & (1 << i) != 0,
        |[i, z], hash| {
            assert!(i == calls.get() && z == !i && hash == hashes[i as usize]);
            calls.set(i + 1);
            (suitable & (1 << i) != 0).then_some(i)
        },
    );
    let first = suitable.trailing_zeros();
    let expected = if first < 32 && visible & (1 << first) != 0 {
        Some((first as i32, hashes[first as usize]))
    } else {
        None
    };
    kani::cover!(
        search && suitable == 3 && visible == 2,
        "earlier winner outside"
    );
    kani::cover!(
        first == 31 && chosen.is_some(),
        "last attempt reaches query"
    );
    kani::cover!(!search && chosen.is_some(), "single attempt");
    if calls.get() == 0 {
        assert!(
            visible & if search { u32::MAX } else { 1 } == 0,
            "skipped a reachable cell"
        );
    }
    assert!(chosen == expected, "query changed the winning site or pose");
}

fn coordinate() -> i32 {
    let v = kani::any();
    kani::assume((-1_010_000..=1_010_000).contains(&v));
    v
}

#[kani::proof]
fn a_reachable_anchor_passes_clipping() {
    let min = [coordinate(), coordinate()];
    let max = [coordinate(), coordinate()];
    let anchor = [coordinate(), coordinate()];
    let m = kani::any::<i32>();
    kani::assume((0..=257).contains(&m));
    for i in 0..2 {
        let at = coordinate();
        kani::assume(min[i] <= at && at <= max[i] && (at - anchor[i]).abs() <= m);
    }
    kani::cover!(anchor[0] < min[0] && anchor[1] > max[1]);
    assert!(near(anchor, min, max, m), "reachable anchor clipped");
}

/// One axis, used for both X and Z. The cell of an anchor is its floor quotient.
#[kani::proof]
fn a_reachable_cell_is_searched() {
    let (lo, hi, at) = (coordinate(), coordinate(), coordinate());
    let s = kani::any::<i32>();
    let m = kani::any::<i32>();
    kani::assume((64..=5734).contains(&s) && (0..=257).contains(&m));
    kani::assume(lo <= hi && lo <= at + m && hi >= at - m);
    kani::cover!(at < 0 && hi < at);
    assert!(cells(lo, hi, m, s).contains(&at.div_euclid(s)));
}
