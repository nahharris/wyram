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

/// A wish survives a temporary increase in loaded distance.
pub const MAX_DETAIL: i32 = 44;

pub fn detail(loaded: i32, wish: Option<i32>) -> i32 {
    wish.unwrap_or(loaded).clamp(loaded, MAX_DETAIL)
}

pub fn shown(detail: i32, wish: u8) -> u8 {
    wish.clamp(least_rings(detail), most_rings(detail))
}

#[cfg(not(target_arch = "wasm32"))]
pub const DESKTOP_DETAIL: i32 = 22;

/// Match the saved wish before any repairs. A clamped distance can look like the old default.
#[cfg(not(target_arch = "wasm32"))]
pub fn upgraded_detail(version: u32, loaded: i32, wish: Option<i32>, count: u8) -> Option<i32> {
    if version < 3 && loaded == 11 && wish.is_none() && count == 3 {
        Some(DESKTOP_DETAIL)
    } else {
        wish
    }
}
