//! One path at a time, before other trees, terrain or later structures obscure it.
//! The terrain queries may give each step a different biome, slope and set of openings.
use super::*;

/// For the plain and reach proofs. Both membership queries are stubbed there.
pub fn empty() -> Box<Tree> {
    Box::new(Tree {
        trunk: 7,
        crowns: vec![],
        branches: vec![],
        roots: vec![],
    })
}

fn between(low: i32, high: i32) -> i32 {
    let v = kani::any();
    kani::assume(low <= v && v <= high);
    v
}

fn joined(a: &Span, b: &Span) -> bool {
    (a.at[0] - b.at[0]).abs() + (a.at[1] - b.at[1]).abs() == 1
        && a.high >= b.low
        && b.high >= a.low
        && b.low <= b.high
}

/// The same landing check as in Tree::roots, against an independent truth table.
/// Any one hole is enough to reject a landing, including just below the deepest tip.
#[kani::proof]
#[kani::unwind(8)]
fn a_landing_has_solid_footing() {
    let bed = Bed {
        ground: between(-2_000_000, 2_000_000),
        sea: between(-2_000_000, 2_000_000),
        same_land: kani::any(),
        exposed: kani::any(),
    };
    let previous = between(-63, 2);
    let support = between(2, 64);
    let holes: [bool; 6] = kani::any();
    let landing = if bed.accepts(previous, support) {
        bed.landing(|h| holes[(bed.ground - h) as usize])
    } else {
        None
    };
    let bad = bed.ground < previous - 2
        || bed.ground > previous + 2
        || bed.ground <= bed.sea
        || bed.exposed
        || !bed.same_land
        || bed.ground <= -support
        || bed.ground >= 3
        || holes != [false; 6];
    assert!(
        landing == if bad { None } else { Some(bed.ground) },
        "unsafe landing"
    );
    kani::cover!(landing.is_some(), "dry ground");
    kani::cover!(
        bed.accepts(previous, support) && holes == [false, false, false, false, false, true],
        "only the footing is missing"
    );
}

/// Each successful sample stands for a column checked down to five below ground
/// by a_landing_has_solid_footing. A missing one can occur at any step.
/// The path takes at most five steps. Comparing the two i32 coordinates
/// can also run an eight-byte memcmp, plus its loop exit.
#[kani::proof]
#[kani::unwind(10)]
fn a_root_stops_at_the_first_bad_landing_and_digs_in() {
    let support = between(2, 64);
    let reach = between(4, 16).min(REACH);
    let hash: u64 = kani::any();
    let mut refused = false;
    let mut top = -1;
    let (mut rise, mut drop) = (false, false);
    let (mut n, mut emitted) = (0, 0);
    let mut last = Span {
        at: [0, 0],
        low: 0,
        high: 7,
    };
    // Compare the emitted span to its accepted landing at an arbitrary index.
    // This needs only one pair even when all five landings are good.
    let index = between(1, 5);
    let (mut accepted, mut recorded) = (None, None);
    Tree::root(
        between(0, 3),
        hash,
        reach,
        support,
        |at, previous| {
            assert!(!refused, "continued past a bad landing");
            assert!(previous == top, "wrong slope");
            let bed = Bed {
                ground: between(-2_000_000, 2_000_000),
                sea: between(-2_000_000, 2_000_000),
                same_land: kani::any(),
                exposed: kani::any(),
            };
            if !bed.accepts(previous, support) || kani::any::<bool>() {
                refused = true;
                return None;
            }
            rise |= n > 0 && bed.ground == previous + 2;
            drop |= bed.ground == previous - 2;
            n += 1;
            top = bed.ground;
            if n == index {
                accepted = Some((at, top));
            }
            Some(top)
        },
        |span| {
            emitted += 1;
            assert!(joined(&last, &span), "root lost a face");
            assert!(span.high <= 3 && span.low >= -support);
            assert!(span.at[0].abs() + span.at[1].abs() == emitted);
            if emitted == index {
                recorded = Some((span.at, span.low, span.high));
            }
            last = span;
        },
    );
    assert!(emitted == n && n <= 5, "one span for each accepted landing");
    assert!(
        refused || n == 3 + (hash % (reach - 2) as u64) as i32,
        "stopped early"
    );
    if let Some((at, ground)) = accepted {
        let (place, low, high) = recorded.unwrap();
        assert!(at == place && high > ground, "missed a landing");
        if index < n {
            assert!(low == ground + 1);
        }
    }
    kani::cover!(refused && n == 0, "no path");
    kani::cover!(refused && n > 0, "refused after a good landing");
    kani::cover!(n == 5, "full reach");
    kani::cover!(rise && drop, "upward elbow and downhill step");
    if n > 0 {
        assert!(
            last.low < top && last.low - 1 >= top - 5,
            "tip above ground or without footing"
        );
        let depth = 1 + ((hash >> 10) % 4) as i32;
        kani::cover!(top - depth < -support, "clipped tip");
        assert!(
            last.low == (top - depth).max(-support),
            "wrong burial depth"
        );
    }
}

fn any_hash(_: u64, _: i32, _: i32, _: i32) -> u64 {
    kani::any()
}

/// Every branch index of every form. Hashes can disagree even for equal inputs.
/// At most 14 forward steps and 7 sideways. The actual maximum is smaller.
#[kani::proof]
#[kani::unwind(23)]
#[kani::stub(noise::hash, any_hash)]
fn a_branch_joins_its_trunk_to_its_own_tuft() {
    let f = Feature {
        kind: 0,
        block: 1,
        accent: 2,
        root: 3,
        branch: 4,
        radius: between(4, 16),
        height: between(10, 64),
        support_depth: between(2, 64),
        salt: 1,
        spacing: 24,
        density: 1.0,
        hangs: false,
    };
    let (form, _) = Form::new(&f, kani::any());
    assert!((3..=5).contains(&form.count) && form.trunk >= 7);
    let mut last = Span {
        at: [0, 0],
        low: 0,
        high: form.trunk,
    };
    let mut count = 0;
    let tuft = form.branch(between(0, form.count - 1), kani::any(), true, |span| {
        assert!(joined(&last, &span), "branch lost a face");
        count += 1;
        assert!(span.at[0].abs() + span.at[1].abs() == count);
        assert!(span.low >= 4 && span.high <= form.trunk);
        last = span;
    });
    let [x, z] = last.at;
    assert!(
        count > 0 && tuft.center == [x, last.high + 1, z],
        "missed own tuft"
    );
    assert!(tuft.width >= 1 && tuft.depth >= 1 && tuft.rise >= 1);
    assert!(x.abs() + tuft.width <= f.radius && z.abs() + tuft.depth <= f.radius);
    assert!(tuft.center[1] + tuft.rise < f.height);
    assert!(
        tuft.contains([x, last.high, z]) && tuft.contains(tuft.center),
        "bare tip"
    );
    kani::cover!(f.radius == 4 && f.height == 10, "smallest tree");
    kani::cover!(
        f.radius == 16 && f.height == 64 && count == 18,
        "longest branch"
    );
    kani::cover!(x < 0 && z > 0, "quarter turn");
    kani::cover!(x > 0 && z < 0, "reverse bend");
}
