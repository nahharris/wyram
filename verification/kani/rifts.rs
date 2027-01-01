//! Plate edges at deposition and today. All measurements are in blocks.
use super::{Edges, displaced};

pub(in crate::worldgen) fn two_beds() -> super::Strata {
    super::Beds {
        limestone: Some(12),
        sandstone: Some(22),
    }
    .strata(0, 1, &[2; 11])
    .unwrap()
}

#[kani::proof]
fn a_bed_records_only_motion_after_deposition() {
    let base: i32 = kani::any();
    let distance: i32 = kani::any();
    kani::assume((14..=52).contains(&base));
    kani::assume((-256..=256).contains(&distance));
    let edges = || Edges {
        west: -i32::from(kani::any::<u8>()),
        east: i32::from(kani::any::<u8>()),
        throw: i32::from(kani::any::<u8>()),
    };
    let then = edges();
    let now = edges();
    kani::assume(now.west <= then.west && now.east >= then.east && now.throw >= then.throw);
    let bed = displaced(then, now, distance, base);
    // Rewind each side independently to the original half of the bed.
    if distance - now.west + then.west <= 0 {
        assert_eq!(bed, Some(base));
    } else if distance - now.east + then.east >= 0 {
        assert_eq!(bed.map(|y| y + now.throw), Some(base + then.throw));
    } else {
        assert!(bed.is_none());
    }
    assert_eq!(displaced(now, now, distance, base), Some(base));
    kani::cover!(bed.is_none());
    kani::cover!(distance > 0 && bed.is_some() && now.throw > then.throw && then.throw > 0);
}
