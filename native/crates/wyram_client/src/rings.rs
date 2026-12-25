//! How many rings of distant terrain a near radius needs. The proofs in `verification/kani`
//! read this very file, so it depends on nothing else.

/// The most rings. `least_rings` gives the fewest.
pub const MOST_RINGS: u8 = 4;
/// Distant terrain always reaches this many chunks, so the ground stays in sight from high above.
const LEAST_REACH: i32 = 22;

/// The fewest rings around a near radius. The engine applies the same rule in
/// `distant_terrain.ex`.
pub fn least_rings(near: i32) -> u8 {
    (1..MOST_RINGS)
        .find(|rings| near << rings >= LEAST_REACH)
        .unwrap_or(MOST_RINGS)
}
