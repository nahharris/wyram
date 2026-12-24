//! The highest ground in the texture of heights. Nothing above it lies underground, so the
//! light need not look there. The proofs in `verification/kani` read this very file, so it
//! depends on nothing else.

/// Tiles in the texture, see `ground.rs`.
pub const SLOTS: usize = 256;
/// Where no tile has told the height of the ground, it counts as this high. Same as in
/// `underground.wgsl`.
pub const UNKNOWN: i16 = -32;

/// The highest of the ground in some cells, the ground around them and what covers them.
/// The underside of the cover does not count: it only tells where a cave ends.
pub fn top(heights: &[[i16; 4]]) -> i16 {
    let highest = |[own, floor, cover, _]: &[i16; 4]| *own.max(floor).max(cover);
    heights.iter().map(highest).fold(UNKNOWN, i16::max)
}

/// The top of each tile in the texture. The proofs take fewer tiles.
pub struct Tops<const TILES: usize = SLOTS>(pub [i16; TILES]);

impl<const TILES: usize> Default for Tops<TILES> {
    /// A new texture holds zeros, which is ground at height 0.
    fn default() -> Self {
        Self([0; TILES])
    }
}

impl<const TILES: usize> Tops<TILES> {
    /// Notes the heights that now fill one tile of the texture.
    pub fn write(&mut self, slot: usize, heights: &[[i16; 4]]) {
        self.0[slot] = top(heights);
    }

    /// No height that `underground.wgsl` reads is above this.
    pub fn highest(&self) -> i16 {
        self.0.iter().copied().fold(UNKNOWN, i16::max)
    }
}

#[cfg(test)]
#[path = "top_tests.rs"]
mod tests;
