use super::{district, ocean_passage, offset};

#[kani::proof]
fn a_reach_never_routes_uphill_or_above_its_lowest_spill() {
    let local: i32 = kani::any();
    let downstream: i32 = kani::any();
    let level = super::spill(local, downstream);
    assert!(level >= downstream);
    assert!(level >= local);
    assert!(level == local || level == downstream);
    kani::cover!(level > local);
    kani::cover!(level > downstream);
}

#[kani::proof]
fn rain_shadow_retains_moisture_without_creating_it() {
    let supply: u16 = kani::any();
    let ridge: i16 = kani::any();
    let basin: i16 = kani::any();
    kani::assume(supply <= 1000);
    let left = super::across_divide(supply, ridge, basin);
    assert!(left <= supply);
    if ridge <= basin {
        assert_eq!(left, supply);
    } else if supply > 0 {
        assert!(left < supply);
        assert!(left >= supply / 2);
    }
    kani::cover!(supply == 800 && left == 400);
    kani::cover!(left == 1000);
}

#[kani::proof]
fn signed_plate_edges_keep_an_open_ocean_passage() {
    let x: i32 = kani::any();
    let z: i32 = kani::any();
    kani::assume((-1_000_000..=1_000_000).contains(&x));
    kani::assume((-1_000_000..=1_000_000).contains(&z));
    let delta = x - district(x) * 20_000;
    assert_eq!(delta, offset(x));
    assert!((-10_000..10_000).contains(&delta));
    if delta.abs() >= 9850 {
        assert!(ocean_passage(x, z));
        assert!(ocean_passage(z, x));
    }
    kani::cover!(x < 0 && delta == -10_000);
    kani::cover!(x > 0 && delta == 9850);
    kani::cover!(!ocean_passage(x, z));
}

#[kani::proof]
fn local_hollows_open_or_leave_a_substantial_roof() {
    let top: i32 = kani::any();
    let wanted: i32 = kani::any();
    kani::assume((-4096..=4095).contains(&top));
    kani::assume((-4352..=4352).contains(&wanted));
    let high = super::chamber_ceiling(top, wanted);
    assert!(high == top || high <= top - 7);
    if wanted >= top - 2 {
        assert_eq!(high, top);
    } else {
        assert!(high <= wanted);
        if wanted <= top - 7 {
            assert_eq!(high, wanted);
        }
    }
    kani::cover!(high == top);
    kani::cover!(high == top - 7 && wanted > high);
    kani::cover!(high < top - 7);
}
