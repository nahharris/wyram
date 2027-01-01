use super::{district, ocean_passage, offset};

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
