//! The cut planes are in sixteenths, so an odd core width still has two equal margins.
use wyram_core::shape::{Shapes, bounds};

fn width() -> u8 {
    let w = kani::any();
    kani::assume((1..=7).contains(&w));
    w
}

// Pick any elementary cube. Every one of the 27 pieces contains at least one,
// and the required set of neighbors is constant throughout a piece.
#[kani::proof]
#[kani::unwind(8)]
fn connecting_pieces_require_exactly_their_sides() {
    let w = width();
    let reaches: [bool; 6] = kani::any();
    let [x, y, z]: [u8; 3] = kani::any();
    kani::assume(x < 16 && y < 16 && z < 16);
    let needs = |p, minus, plus| {
        if p < 8 - w {
            minus
        } else if p >= 8 + w {
            plus
        } else {
            true
        }
    };
    let expected = needs(x, reaches[1], reaches[0])
        && needs(y, reaches[3], reaches[2])
        && needs(z, reaches[5], reaches[4]);
    let edges = bounds(w, reaches);
    let mut inside = true;
    for i in 0..3 {
        let [low, high] = edges[i];
        assert!(low < high && high <= 16);
        inside &= (low..high).contains(&[x, y, z][i]);
    }
    assert_eq!(
        inside, expected,
        "occupied exactly when all required sides reach"
    );
}

// Use a real catalog. Classify the lookup by coordinates, independently of
// NEIGHBORS and its order. Each neighbor may be absent, air or any handle.
#[kani::proof]
#[kani::unwind(9)]
fn connecting_neighbors_determine_the_right_faces() {
    let w = width();
    let cell: [i32; 3] = kani::any();
    kani::assume(cell.iter().all(|n| (-1_000_020..=1_000_020).contains(n)));
    let [x, y, z] = cell;
    let tag: u16 = kani::any();
    kani::assume(tag != 0);
    let ids: [Option<u16>; 6] = kani::any();
    let catalog = Shapes::new(vec![(1, w, vec![tag])]).unwrap();
    let found = catalog.at(1, cell, |p| match [p[0] - x, p[1] - y, p[2] - z] {
        [1, 0, 0] => ids[0],
        [-1, 0, 0] => ids[1],
        [0, 1, 0] => ids[2],
        [0, -1, 0] => ids[3],
        [0, 0, 1] => ids[4],
        [0, 0, -1] => ids[5],
        _ => panic!("not a face neighbor"),
    });
    assert_eq!(
        found.is_some(),
        ids.iter().all(Option::is_some),
        "missing terrain"
    );
    if let Some(spans) = found {
        let edges = bounds(w, ids.map(|id| id == Some(tag)));
        for i in 0..3 {
            assert_eq!(
                spans[i].low,
                f64::from(cell[i]) + f64::from(edges[i][0]) / 16.
            );
            assert_eq!(
                spans[i].high,
                f64::from(cell[i]) + f64::from(edges[i][1]) / 16.
            );
        }
    }
}

/// Rounding contracts in Sweep.lean, with the first or last occupied
/// sixteenth in place of a whole block. All faces through 2^20 blocks.
#[kani::proof]
#[kani::solver(kissat)]
fn connecting_faces_agree_on_epsilon() {
    let end: f64 = kani::any();
    kani::assume((-1_048_576.0..=1_048_576.0).contains(&end));
    let n: i32 = kani::any();
    kani::assume((-16_777_216..16_777_216).contains(&n));
    let low = f64::from(n) / 16.;
    let high = f64::from(n + 1) / 16.;
    const E: f64 = 1e-9;
    assert_eq!(end <= low + E, end - E <= low, "in front");
    assert_eq!(high - E <= end, high <= end + E, "behind");
}

// These shapes are fixed even when the next chunk is missing. Use the public wire
// numbers as the oracle so a change of the encoding cannot move the aiming box.
#[kani::proof]
#[kani::unwind(9)]
fn sprays_and_layers_keep_their_box_without_neighbors() {
    let cell: [i32; 3] = kani::any();
    kani::assume(cell.iter().all(|n| (-1_000_020..=1_000_020).contains(n)));
    let h = width();
    let code = if kani::any() {
        8
    } else if kani::any() {
        9
    } else {
        16 + h
    };
    let catalog = Shapes::new(vec![(1, code, vec![])]).unwrap();
    let actual = catalog.at(1, cell, |_| None).unwrap();
    assert_eq!(catalog.is_cutout(1), code <= 9);
    assert_eq!(catalog.layer(1), (code > 16).then_some(h));
    for i in 0..3 {
        let origin = f64::from(cell[i]);
        let (low, high) = match (code, i) {
            (8, 1) => (0., 0.75),
            (8, _) => (0.25, 0.75),
            (9, 1) => (0., 1. / 256.),
            (_, 1) => (0., f64::from(h) / 8.),
            (_, _) => (0., 1.),
        };
        assert_eq!(actual[i].low, origin + low);
        assert_eq!(actual[i].high, origin + high);
    }
}
