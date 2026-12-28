//! Which sides of a chunk are connected through blocks that hide nothing. Whatever is seen
//! through a chunk is seen along such a passage. The proofs in `verification/kani` read this
//! very file, so it depends on nothing else.

/// Blocks along each side of a chunk.
const WIDE: usize = 16;
const ROWS: usize = WIDE * WIDE;

/// Some sides of a chunk, one bit for each in the order of `FACES`: +X, -X, +Y, -Y, +Z, -Z.
pub type Sides = u8;
pub const ALL: Sides = 0b11_1111;

/// The same side seen from the next chunk.
pub fn opposite(side: usize) -> usize {
    side ^ 1
}

/// For each side of a chunk, the sides that one can get to from there. A side with a block that
/// hides nothing is at least connected with itself.
#[derive(Clone, Copy, Debug, PartialEq)]
#[cfg_attr(target_arch = "wasm32", derive(serde::Serialize, serde::Deserialize))]
pub struct Passages([Sides; 6]);

impl Passages {
    /// As far as anybody knows, nothing in the chunk hides anything.
    pub const OPEN: Self = Self([ALL; 6]);
    pub const CLOSED: Self = Self([0; 6]);

    /// The sides that one can get to from any of these.
    pub fn from(self, sides: Sides) -> Sides {
        if self == Self::OPEN && sides != 0 {
            return ALL;
        }
        let mut reached = 0;
        for (side, beyond) in self.0.into_iter().enumerate() {
            // All bits if the side is one of them.
            reached |= beyond & (sides >> side & 1).wrapping_neg();
        }
        reached
    }

    /// Whether these passages lead nowhere that the others do not.
    pub fn within(self, others: Self) -> bool {
        self.0
            .iter()
            .zip(others.0)
            .all(|(own, other)| own & !other == 0)
    }

    /// Notes that all of these sides are connected.
    pub(crate) fn join(&mut self, sides: Sides) {
        for (side, beyond) in self.0.iter_mut().enumerate() {
            if sides >> side & 1 != 0 {
                *beyond |= sides;
            }
        }
    }
}

/// The blocks of a chunk that hide nothing: one bit for each along X, in rows along Z and then Y.
pub struct Gaps([u16; ROWS]);

impl Gaps {
    /// `block` tells the block in each place, counted as in the chunk data.
    pub fn new(block: impl Fn(usize) -> u16, hides: impl Fn(u16) -> bool) -> Self {
        Self(std::array::from_fn(|row| {
            gaps(|x| block(row * WIDE + x), &hides)
        }))
    }

    pub fn passages(self) -> Passages {
        let mut passages = Passages::CLOSED;
        let mut rooms = Rooms::new(self.0);
        for row in 0..ROWS {
            while let Some(sides) = rooms.explore(row) {
                passages.join(sides);
                if sides == ALL {
                    return passages;
                }
            }
        }
        passages
    }
}

/// The blocks of a row that hide nothing.
#[inline]
fn gaps(block: impl Fn(usize) -> u16, hides: impl Fn(u16) -> bool) -> u16 {
    let first = block(0);
    // Most rows hold one kind of block.
    if (1..WIDE).fold(0, |others, x| others | (block(x) ^ first)) == 0 {
        return if hides(first) { 0 } else { u16::MAX };
    }
    (0..WIDE).fold(0, |gaps, x| gaps | u16::from(!hides(block(x))) << x)
}

/// The blocks of a row that lie at a side of the chunk.
fn outer(row: usize) -> u16 {
    let inside = |v: usize| (1..WIDE - 1).contains(&v);
    if inside(row / WIDE) && inside(row % WIDE) {
        1 | 1 << (WIDE - 1)
    } else {
        u16::MAX
    }
}

/// The sides of the chunk where these blocks of a row lie.
fn touched(row: usize, blocks: u16) -> Sides {
    if blocks == 0 {
        return 0;
    }
    let [y, z] = [row / WIDE, row % WIDE];
    let sides = [
        blocks >> (WIDE - 1) != 0,
        blocks & 1 != 0,
        y == WIDE - 1,
        y == 0,
        z == WIDE - 1,
        z == 0,
    ];
    let bits = sides.into_iter().enumerate();
    bits.fold(0, |all, (side, at)| all | Sides::from(at) << side)
}

/// All open blocks of a row that are connected with some of these within the row.
fn run(from: u16, open: u16) -> u16 {
    let [mut up, mut down] = [from & open; 2];
    let [mut above, mut below] = [open; 2];
    for step in [1, 2, 4, 8] {
        up |= above & up << step;
        above &= above << step;
        down |= below & down >> step;
        below &= below >> step;
    }
    up | down
}

/// Finds connected open blocks, one room after the other.
struct Rooms {
    /// Open blocks that belong to no room yet. A run of a row is taken as a whole.
    left: [u16; ROWS],
    /// Blocks of this room whose neighbors in other rows were not looked at yet.
    fresh: [u16; ROWS],
    /// Rows with fresh blocks, one bit for each.
    waiting: [u128; 2],
    /// Sides of the chunk that this room touches.
    sides: Sides,
}

impl Rooms {
    fn new(open: [u16; ROWS]) -> Self {
        Self {
            left: open,
            fresh: [0; ROWS],
            waiting: [0; 2],
            sides: 0,
        }
    }

    /// Takes away the next room that comes to a side of the chunk in this row, and tells which
    /// sides it touches.
    fn explore(&mut self, row: usize) -> Option<Sides> {
        let blocks = self.left[row] & outer(row);
        if blocks == 0 {
            return None;
        }
        self.sides = 0;
        self.reach(row, 1 << blocks.trailing_zeros());
        while let Some(row) = self.next() {
            self.spread(row);
        }
        Some(self.sides)
    }

    /// Adds the blocks of a row that are connected with some of these.
    fn reach(&mut self, row: usize, from: u16) {
        let from = from & self.left[row];
        if from != 0 {
            let new = run(from, self.left[row]);
            self.left[row] &= !new;
            self.fresh[row] |= new;
            self.waiting[row / 128] |= 1 << (row % 128);
            self.sides |= touched(row, new);
        }
    }

    /// A row with fresh blocks. None if the room is complete.
    fn next(&self) -> Option<usize> {
        let half = usize::from(self.waiting[0] == 0);
        let row = self.waiting[half].trailing_zeros() as usize;
        (row < 128).then_some(half * 128 + row)
    }

    /// Reaches the open blocks beside the fresh ones of a row.
    fn spread(&mut self, row: usize) {
        self.waiting[row / 128] &= !(1 << (row % 128));
        let from = std::mem::take(&mut self.fresh[row]);
        let [y, z] = [row / WIDE, row % WIDE];
        if y + 1 < WIDE {
            self.reach(row + WIDE, from);
        }
        if y > 0 {
            self.reach(row - WIDE, from);
        }
        if z + 1 < WIDE {
            self.reach(row + 1, from);
        }
        if z > 0 {
            self.reach(row - 1, from);
        }
    }
}

#[cfg(kani)]
#[path = "../../../../verification/kani/passages.rs"]
mod proofs;

#[cfg(test)]
#[path = "passages_tests.rs"]
pub mod tests;
