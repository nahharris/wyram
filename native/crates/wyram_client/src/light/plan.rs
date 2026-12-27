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

/// What a frame draws.
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct Frame {
    /// The maps that draw all their land again.
    pub land: [bool; MAPS],
    /// Where each of the nearest maps gets its kept land back, because something that moves
    /// was drawn there before. A map that draws its land gets all of it back anyway.
    pub restore: [Option<Patch>; STEADY],
    /// Where things that move are drawn into them, and nowhere else.
    pub moving: [Option<Patch>; STEADY],
}

/// What the maps hold. The nearest ones keep their land and get the things that move on top
/// in every frame. The others only hold land, take turns and rest while it stays the same.
/// `P` is where a map lies in the world.
pub struct Plan<P> {
    /// Where each map was when its land was last drawn. Pixels look places up with this.
    pub places: [P; MAPS],
    /// The maps whose land has changed since.
    pub stale: [bool; MAPS],
    /// The map that had the last turn.
    pub last: usize,
    pub begun: bool,
    /// Where things that move were last drawn into the nearest maps.
    pub trails: [Option<Patch>; STEADY],
}

impl<P: Copy + PartialEq> Plan<P> {
    pub fn new(nowhere: P) -> Self {
        Self {
            places: [nowhere; MAPS],
            stale: [false; MAPS],
            last: 0,
            begun: false,
            trails: [None; STEADY],
        }
    }

    /// Call this after land has appeared, changed or gone. `holds` tells whether a map at some
    /// place shows it. A map that will move draws its land again in any case.
    pub fn changed(&mut self, holds: impl Fn(&P) -> bool) {
        for map in 0..MAPS {
            self.stale[map] = self.stale[map] || holds(&self.places[map]);
        }
    }

    /// Call this when a frame that `step` planned was not drawn after all. The maps then hold
    /// something else than the plan believes, so all of them start over.
    pub fn missed(&mut self) {
        self.stale = [true; MAPS];
    }

    /// Plans a frame. `wanted` is where each map should lie now and `moving` where things that
    /// move lie in the nearest ones. Without `kept`, these draw their land in every frame.
    pub fn step(
        &mut self,
        wanted: [P; MAPS],
        moving: [Option<Patch>; STEADY],
        kept: bool,
    ) -> Frame {
        let places = self.places;
        let stale = self.stale;
        let waits = |map: usize| stale[map] || places[map] != wanted[map];
        let next = (1..=MAPS)
            .map(|turn| (self.last + turn) % MAPS)
            .find(|&map| map >= STEADY && waits(map));
        self.last = next.unwrap_or(self.last);
        let begun = self.begun;
        let land = std::array::from_fn(|map| {
            let due = if map < STEADY {
                !kept || waits(map)
            } else {
                next == Some(map)
            };
            due || !begun
        });
        self.begun = true;
        for map in (0..MAPS).filter(|map| land[*map]) {
            self.places[map] = wanted[map];
            // Without `kept`, things that move are drawn all over a nearest map and leave no
            // trail. Such a map stays marked, in case the next frame keeps its land.
            self.stale[map] = map < STEADY && !kept;
        }
        let trails = std::mem::replace(&mut self.trails, moving);
        Frame {
            land,
            restore: std::array::from_fn(|map| trails[map].filter(|_| !land[map])),
            moving,
        }
    }
}
