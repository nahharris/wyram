//! How deep a body is said to be in a liquid.
use wyram_core::immersion::settled;

/// Whatever the sum over the cells is, even if it were no number.
#[kani::proof]
fn a_body_is_never_deeper_than_it_is_tall() {
    let (sum, height): (f64, f64) = kani::any();
    kani::assume((0.1..=8.0).contains(&height));
    match settled(sum, height) {
        Some(depth) => assert!(0.0 < depth && depth <= height, "too deep"),
        None => assert!(sum.is_nan() || sum < 1e-5, "dry in a liquid"),
    }
}
