//! Which shadow maps are drawn in a frame, and how much of each. A shadow must never stay
//! after its land, its light or the thing that threw it has changed.
//!
//! Nothing here knows the graphics card, so `verification/kani/src/shadows.rs` checks this file.

/// Four maps seen from the sun and one seen from above.
pub const MAPS: usize = 5;
/// Maps before this one follow the eye at once and show things that move.
pub const STEADY: usize = 2;

/// A part of a map in texels: the first one that it holds and the first one after it, along
/// both sides.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Patch {
    pub low: [u32; 2],
    pub high: [u32; 2],
}

/// Squares along each side of a map. Land that changed is noted by whole squares.
pub const SQUARES: usize = 32;
/// Texels along each side of a square.
pub const SQUARE: u32 = 64;

/// Some squares of a map, in rows from the top. The first square of a row is its lowest bit.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Squares<const N: usize = SQUARES>(pub [u32; N]);

impl<const N: usize> Squares<N> {
    pub const NONE: Self = Self([0; N]);
    pub const ALL: Self = Self([u32::MAX >> (u32::BITS as usize - N); N]);

    pub fn is_empty(&self) -> bool {
        self.0.iter().all(|row| *row == 0)
    }

    /// The squares that hold a texel of a patch.
    pub fn under(patch: Patch) -> Self {
        let mut squares = Self::NONE;
        let [first, last] =
            [patch.low, patch.high.map(|end| end - 1)].map(|v| v.map(|v| v / SQUARE));
        for (y, row) in squares.0.iter_mut().enumerate() {
            if (first[1]..=last[1]).contains(&(y as u32)) {
                *row = (u32::MAX >> (u32::BITS - 1 - (last[0] - first[0]))) << first[0];
            }
        }
        squares
    }

    pub fn with(self, others: Self) -> Self {
        Self(std::array::from_fn(|row| self.0[row] | others.0[row]))
    }

    /// Whether a patch lies on any of these squares.
    pub fn hold_part_of(&self, patch: Patch) -> bool {
        let under = Self::under(patch);
        (0..N).any(|row| self.0[row] & under.0[row] != 0)
    }

    /// The same squares as patches, each a part of one row.
    pub fn patches(self) -> impl Iterator<Item = Patch> {
        (0..N as u32).flat_map(move |y| {
            let mut left = self.0[y as usize];
            std::iter::from_fn(move || {
                let first = left.trailing_zeros();
                let wide = left.checked_shr(first)?.trailing_ones();
                left &= !((u32::MAX >> (u32::BITS - wide)) << first);
                Some(Patch {
                    low: [first * SQUARE, y * SQUARE],
                    high: [(first + wide) * SQUARE, (y + 1) * SQUARE],
                })
            })
        })
    }
}

/// What a frame draws.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Frame<const N: usize = SQUARES> {
    /// The squares in which each map draws its land again.
    pub land: [Squares<N>; MAPS],
    /// Where each of the nearest maps gets its kept land back, because something that moves
    /// was drawn there before. A map that draws its land gets all of it back anyway.
    pub restore: [Option<Patch>; STEADY],
    /// Where things that move are drawn into them, and nowhere else.
    pub moving: [Option<Patch>; STEADY],
}

impl<const N: usize> Frame<N> {
    pub const NOTHING: Self = Self {
        land: [Squares::NONE; MAPS],
        restore: [None; STEADY],
        moving: [None; STEADY],
    };
}

/// What the maps hold. The nearest ones keep their land and get the things that move on top
/// in every frame. The others only hold land, take turns and rest while it stays the same.
/// `P` is where a map lies in the world.
pub struct Plan<P, const N: usize = SQUARES> {
    /// Where each map was when its land was last drawn. Pixels look places up with this.
    pub places: [P; MAPS],
    /// The squares of each map in which land has changed since.
    pub stale: [Squares<N>; MAPS],
    /// The map that had the last turn.
    pub last: usize,
    pub begun: bool,
    /// Where things that move were last drawn into the nearest maps.
    pub trails: [Option<Patch>; STEADY],
}

impl<P: Copy + PartialEq, const N: usize> Plan<P, N> {
    pub fn new(nowhere: P) -> Self {
        Self {
            places: [nowhere; MAPS],
            stale: [Squares::NONE; MAPS],
            last: 0,
            begun: false,
            trails: [None; STEADY],
        }
    }

    /// Call this after land has appeared, changed or gone. `holds` tells in which squares a map at
    /// some place shows it. A map that will move draws all its land again in any case.
    pub fn changed(&mut self, holds: impl Fn(&P) -> Squares<N>) {
        for map in 0..MAPS {
            self.stale[map] = self.stale[map].with(holds(&self.places[map]));
        }
    }

    /// Call this when a frame that `step` planned was not drawn after all. The maps then hold
    /// something else than the plan believes, so all of them start over.
    pub fn missed(&mut self) {
        self.stale = [Squares::ALL; MAPS];
    }

    /// Plans a frame. `wanted` is where each map should lie now and `moving` where things that
    /// move lie in the nearest ones. Without `kept`, these draw their land in every frame.
    pub fn step(
        &mut self,
        wanted: [P; MAPS],
        moving: [Option<Patch>; STEADY],
        kept: bool,
    ) -> Frame<N> {
        let places = self.places;
        let stale = self.stale;
        let moves = |map: usize| places[map] != wanted[map];
        let waits = |map: usize| moves(map) || !stale[map].is_empty();
        let next = (1..=MAPS)
            .map(|turn| (self.last + turn) % MAPS)
            .find(|&map| map >= STEADY && waits(map));
        self.last = next.unwrap_or(self.last);
        let begun = self.begun;
        let land = std::array::from_fn(|map| {
            let all = !begun || (map < STEADY && !kept);
            if !all && map >= STEADY && next != Some(map) {
                return Squares::NONE;
            }
            // In the other squares, a map that stays in place already shows the land.
            if all || moves(map) {
                Squares::ALL
            } else {
                stale[map]
            }
        });
        self.begun = true;
        for map in (0..MAPS).filter(|map| !land[*map].is_empty()) {
            self.places[map] = wanted[map];
            // Without `kept`, things that move are drawn all over a nearest map and leave no
            // trail. Such a map stays marked, in case the next frame keeps its land.
            self.stale[map] = if map < STEADY && !kept {
                Squares::ALL
            } else {
                Squares::NONE
            };
        }
        let trails = std::mem::replace(&mut self.trails, moving);
        Frame {
            land,
            restore: std::array::from_fn(|map| trails[map].filter(|_| land[map].is_empty())),
            moving,
        }
    }
}
