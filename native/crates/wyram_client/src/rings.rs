//! How many rings of distant terrain a near radius needs. The proofs in `verification/kani`
//! read this very file, so it depends on nothing else.

/// The most rings. `least_rings` gives the fewest.
pub const MOST_RINGS: u8 = 5;
const MOST_REACH: i32 = 352;

/// The highest ring whose outer radius fits in the view.
pub fn most_rings(near: i32) -> u8 {
    (1..=MOST_RINGS)
        .rev()
        .find(|rings| near << rings <= MOST_REACH)
        .unwrap_or(0)
}

/// Distant terrain always reaches this many chunks, so the ground stays in sight from high above.
const LEAST_REACH: i32 = 22;

/// The fewest rings around a near radius. The engine applies the same rule in
/// `distant_terrain.ex`.
pub fn least_rings(near: i32) -> u8 {
    // Radius one is accepted from older peers and keeps its four rings.
    (1..4)
        .find(|rings| near << rings >= LEAST_REACH)
        .unwrap_or(4)
}
