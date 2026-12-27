//! Finds the chunks that a straight line from the eye may reach, going from chunk to chunk
//! through their passages. All others are hidden behind blocks. It may find too many, never too
//! few. The proofs in `verification/kani` read this very file.
use std::{collections::HashMap, ops::RangeInclusive};

use crate::passages::{ALL, Passages, Sides, opposite};

/// Farther chunks from the one of the eye are never hidden. Loaded chunks may lie 16 chunks
/// around the player with a margin of two, and the camera is close to the player.
const FARTHEST: i32 = 20;

/// While land loads, chunks come in most frames and hide more and more. Then a search may wait for
/// this many frames, because the last one still finds all that can be seen.
const PATIENCE: u32 = 8;

/// The sides of a chunk that a line from the eye can leave through. It never turns back along
/// an axis. `offset` counts chunks from the one of the eye.
#[inline]
pub fn onward(offset: [i32; 3]) -> Sides {
    let mut sides = 0;
    for (axis, offset) in offset.into_iter().enumerate() {
        sides |= Sides::from(offset >= 0) << (2 * axis);
        sides |= Sides::from(offset <= 0) << (2 * axis + 1);
    }
    sides
}

/// Whether nothing around the eye hides anything. The nearest faces are cut off, so one would see
/// into a block that is within this distance.
pub fn in_the_open(eye: [f32; 3], distance: f32, hides: impl Fn([i32; 3]) -> bool) -> bool {
    let [xs, mut ys, zs] = eye.map(|v| blocks_near(v, distance));
    ys.all(|y| zs.clone().all(|z| xs.clone().all(|x| !hides([x, y, z]))))
}

/// The blocks along one axis that are within this distance.
fn blocks_near(at: f32, distance: f32) -> RangeInclusive<i32> {
    (at - distance).floor() as i32..=(at + distance).floor() as i32
}

/// The sides through which lines from the eye come into a chunk. `leaves` tells through which
/// ones they leave the next chunk beyond a side.
#[inline]
pub fn entered(offset: [i32; 3], leaves: impl Fn(usize) -> Sides) -> Sides {
    let mut sides = 0;
    for (axis, at) in offset.into_iter().enumerate() {
        if at != 0 {
            // The side that faces the eye.
            let side = 2 * axis + usize::from(at > 0);
            sides |= (leaves(side) >> opposite(side) & 1) << side;
        }
    }
    sides
}

/// Counts from the middle outwards: 0, 1, -1, 2, -2 and so on.
pub fn outwards(place: i32) -> i32 {
    if place % 2 == 0 {
        -place / 2
    } else {
        place / 2 + 1
    }
}

/// What the search knows about the chunks around the eye, in a cube with this one in the middle.
struct Cube {
    /// Chunks from the middle to each side.
    reach: i32,
    passages: Vec<Passages>,
    /// Sides through which lines from the eye leave each chunk.
    leaves: Vec<Sides>,
    reached: Vec<bool>,
}

impl Default for Cube {
    /// Holds nothing, not even the chunk of the eye.
    fn default() -> Self {
        Self {
            reach: -1,
            passages: Vec::new(),
            leaves: Vec::new(),
            reached: Vec::new(),
        }
    }
}

impl Cube {
    fn new(reach: i32) -> Self {
        let count = (2 * reach as usize + 1).pow(3);
        Self {
            reach,
            passages: vec![Passages::OPEN; count],
            leaves: vec![0; count],
            reached: vec![false; count],
        }
    }

    fn at(&self, offset: [i32; 3]) -> usize {
        let [x, y, z] = offset.map(|v| (v + self.reach) as usize);
        let wide = 2 * self.reach as usize + 1;
        (y * wide + z) * wide + x
    }

    /// The next chunk beyond a side.
    fn beyond(&self, at: usize, side: usize) -> usize {
        let wide = 2 * self.reach as usize + 1;
        let step = [1, wide * wide, wide][side / 2];
        if side.is_multiple_of(2) {
            at + step
        } else {
            at - step
        }
    }

    fn holds(&self, offset: [i32; 3]) -> bool {
        offset.iter().all(|v| v.abs() <= self.reach)
    }

    /// Goes through the cube so that every chunk comes after those that lead to it.
    fn search(&mut self) {
        let wide = 2 * self.reach + 1;
        for y in (0..wide).map(outwards) {
            for z in (0..wide).map(outwards) {
                for x in (0..wide).map(outwards) {
                    self.visit([x, y, z]);
                }
            }
        }
    }

    fn visit(&mut self, offset: [i32; 3]) {
        let at = self.at(offset);
        // Lines may begin anywhere in the chunk of the eye.
        let middle = offset == [0; 3];
        let entered = if middle {
            ALL
        } else {
            entered(offset, |side| self.leaves[self.beyond(at, side)])
        };
        self.reached[at] = entered != 0;
        self.leaves[at] = if entered == 0 {
            0
        } else {
            self.passages[at].from(entered) & onward(offset)
        };
    }
}

/// Remembers which chunks can be seen, until the eye comes into another chunk or land changes.
#[derive(Default)]
pub struct Sight {
    /// Of all chunks that are drawn, also of those without a face.
    passages: HashMap<[i32; 3], Passages>,
    eye: [i32; 3],
    cube: Cube,
    /// Whether a new search would find something else.
    changed: bool,
    /// Whether it could also find more.
    opened: bool,
    /// Frames since the last search.
    waited: u32,
    /// Whether the last search holds for the present frame.
    known: bool,
}

impl Sight {
    /// Takes the passages of a chunk together with its mesh.
    pub fn set(&mut self, key: [i32; 3], passages: Passages) {
        if self.passages.insert(key, passages) != Some(passages) {
            self.change(key, passages);
        }
    }

    pub fn forget(&mut self, key: [i32; 3]) {
        if self.passages.remove(&key).is_some() {
            self.change(key, Passages::OPEN);
        }
    }

    fn change(&mut self, key: [i32; 3], passages: Passages) {
        let offset = self.offset(key);
        if self.cube.holds(offset) {
            let at = self.cube.at(offset);
            let old = std::mem::replace(&mut self.cube.passages[at], passages);
            // No line comes through a chunk that is not reached.
            if self.cube.reached[at] {
                self.changed |= old != passages;
                self.opened |= !passages.within(old);
            }
        } else if offset.iter().all(|v| v.abs() <= FARTHEST) {
            // The next search needs a larger cube.
            self.cube = Cube::default();
        }
    }

    fn offset(&self, key: [i32; 3]) -> [i32; 3] {
        std::array::from_fn(|i| key[i].saturating_sub(self.eye[i]).clamp(-1 << 20, 1 << 20))
    }

    /// Looks around from the chunk of the eye. Everything may be seen if the eye is in a block
    /// that hides others, or in a chunk that is not drawn.
    pub fn look(&mut self, eye: [i32; 3], in_the_open: bool) {
        self.known = in_the_open && self.passages.contains_key(&eye);
        if !self.known {
            return;
        }
        if self.eye != eye || !self.cube.holds([0; 3]) {
            self.eye = eye;
            self.surround();
        }
        self.waited = self.waited.saturating_add(1);
        if self.opened || (self.changed && self.waited >= PATIENCE) {
            self.cube.search();
            self.opened = false;
            self.changed = false;
            self.waited = 0;
        }
    }

    /// Builds the cube around the eye, no larger than needed.
    fn surround(&mut self) {
        let distance = |key| self.offset(key).map(i32::abs).into_iter().max();
        let near = |distance: &i32| *distance <= FARTHEST;
        let distances = self.passages.keys().filter_map(|key| distance(*key));
        let mut cube = Cube::new(distances.filter(near).max().unwrap_or(0));
        for (key, passages) in &self.passages {
            let offset = self.offset(*key);
            if cube.holds(offset) {
                let at = cube.at(offset);
                cube.passages[at] = *passages;
            }
        }
        self.cube = cube;
        self.opened = true;
    }

    /// Whether a line from the eye may reach this chunk.
    pub fn reaches(&self, key: [i32; 3]) -> bool {
        let offset = self.offset(key);
        !self.known || !self.cube.holds(offset) || self.cube.reached[self.cube.at(offset)]
    }
}

#[cfg(kani)]
#[path = "../../../../verification/kani/sight.rs"]
mod proofs;

#[cfg(test)]
#[path = "sight_tests.rs"]
mod tests;
