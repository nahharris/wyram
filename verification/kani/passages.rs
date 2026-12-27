//! Which sides of a chunk are connected. Part of `passages` in the client for Kani only.
//!
//! Each step of the search through a chunk is proven from any state, for any two open blocks side
//! by side. `Sight.rooms` in Lean joins these steps along a way of any length.
use super::*;

fn sides() -> Sides {
    let sides = kani::any();
    kani::assume(sides <= ALL);
    sides
}

fn side() -> usize {
    let side = kani::any();
    kani::assume(side < 6);
    side
}

fn row() -> usize {
    let row = kani::any();
    kani::assume(row < ROWS);
    row
}

/// One block of a row.
fn bit() -> u16 {
    let x: u32 = kani::any();
    kani::assume(x < 16);
    1 << x
}

fn passages() -> Passages {
    Passages(std::array::from_fn(|_| sides()))
}

/// Two blocks side by side, each with its row.
fn neighbors() -> [(usize, u16); 2] {
    let (row, bit) = (row(), bit());
    let [y, z] = [row / WIDE, row % WIDE];
    let to: u8 = kani::any();
    kani::assume(match to {
        0 => bit != 1 << 15,
        1 => bit != 1,
        2 => y + 1 < WIDE,
        3 => y > 0,
        4 => z + 1 < WIDE,
        5 => z > 0,
        _ => false,
    });
    let beside = match to {
        0 => (row, bit << 1),
        1 => (row, bit >> 1),
        2 => (row + WIDE, bit),
        3 => (row - WIDE, bit),
        4 => (row + 1, bit),
        _ => (row - 1, bit),
    };
    [(row, bit), beside]
}

/// In the middle of a room, with `open` as the blocks that belonged to no room when it began.
struct Middle {
    rooms: Rooms,
    open: [u16; ROWS],
}

impl Middle {
    fn any() -> Self {
        let rooms = Rooms {
            left: kani::any(),
            fresh: kani::any(),
            waiting: kani::any(),
            sides: sides(),
        };
        let open = kani::any();
        Self { rooms, open }
    }

    fn taken(&self, (row, bit): (usize, u16)) -> bool {
        self.open[row] & !self.rooms.left[row] & bit != 0
    }

    fn fresh(&self, (row, bit): (usize, u16)) -> bool {
        self.rooms.fresh[row] & bit != 0
    }

    fn waits(&self, row: usize) -> bool {
        self.rooms.waiting[row / 128] >> (row % 128) & 1 != 0
    }

    /// What holds in every row all the time.
    fn holds_in(&self, row: usize) -> bool {
        let taken = self.open[row] & !self.rooms.left[row];
        self.rooms.left[row] & !self.open[row] == 0
            && self.rooms.fresh[row] & !taken == 0
            && (self.rooms.fresh[row] == 0 || self.waits(row))
    }

    /// What holds for any two open blocks side by side all the time: if one belongs to the room,
    /// so does the other, or it will be looked at.
    fn holds_for(&self, one: (usize, u16), other: (usize, u16)) -> bool {
        let looked = one.0 == other.0 || !self.fresh(one);
        let sides = touched(one.0, one.1);
        !self.taken(one) || (!looked || self.taken(other)) && sides & !self.rooms.sides == 0
    }
}

/// The start of a room, and a step to the next row.
#[kani::proof]
#[kani::unwind(7)]
fn a_room_takes_whatever_lies_beside_it() {
    let mut middle = Middle::any();
    let [one, other] = neighbors();
    let both = middle.open[one.0] & one.1 != 0 && middle.open[other.0] & other.1 != 0;
    kani::assume(both);
    kani::assume(middle.holds_in(one.0) && middle.holds_in(other.0));
    kani::assume(middle.holds_for(one, other));
    let before = middle.rooms.left[one.0];
    let (was_taken, was_fresh) = (middle.taken(one), middle.fresh(one));

    let row = row();
    kani::assume(middle.holds_in(row));
    let begins: bool = kani::any();
    if begins {
        middle.rooms.reach(row, kani::any());
    } else {
        middle.rooms.spread(row);
    }

    assert!(middle.holds_in(one.0), "a row lost its marks");
    assert!(
        middle.holds_for(one, other),
        "a block beside the room was missed"
    );
    assert!(middle.rooms.left[one.0] & !before == 0, "a block came back");
    kani::cover!(!was_taken && middle.taken(one) && !begins && one.0 != other.0);
    kani::cover!(was_fresh && !middle.fresh(one));
    kani::cover!(!was_taken && middle.taken(one) && begins);
}

/// A room is complete after finitely many steps: each ends the wait of a row, and only rows that
/// lost blocks begin to wait.
#[kani::proof]
#[kani::unwind(7)]
fn a_row_only_waits_again_for_new_blocks() {
    let mut middle = Middle::any();
    let Some(row) = middle.rooms.next() else {
        let [low, high] = middle.rooms.waiting;
        assert!(low == 0 && high == 0, "a row was forgotten");
        kani::cover!(true, "complete");
        return;
    };
    assert!(row < ROWS && middle.waits(row), "a row that does not wait");
    let any = self::row();
    let waited = middle.waits(any);
    let left = middle.rooms.left[any];
    middle.rooms.spread(row);
    assert!(!middle.waits(row), "the row waits for ever");
    let lost = middle.rooms.left[any] != left;
    assert!(
        waited || lost || !middle.waits(any),
        "a row waits for nothing"
    );
    kani::cover!(!waited && middle.waits(any));
}

/// The doubling steps of `run` find the same as going on block by block.
#[kani::proof]
#[kani::unwind(17)]
fn a_run_is_all_that_is_connected_in_a_row() {
    let [from, open]: [u16; 2] = kani::any();
    let mut slow = from & open;
    for _ in 1..16 {
        slow |= (slow << 1 | slow >> 1) & open;
    }
    let fast = run(from, open);
    kani::cover!(from == 1 && fast == u16::MAX);
    assert!(fast == slow, "another run");
    assert!(
        (fast << 1 | fast >> 1) & open & !fast == 0,
        "a gap in a run"
    );
}

/// Sides are counted as in `FACES`, and a room starts at each block that lies at one.
#[kani::proof]
#[kani::unwind(7)]
fn blocks_touch_the_sides_where_they_lie() {
    let (row, bit) = (row(), bit());
    let blocks: u16 = kani::any();
    kani::assume(blocks & bit != 0);
    let at = [bit.trailing_zeros() as usize, row / WIDE, row % WIDE];
    let side = side();
    let there = at[side / 2] == if side.is_multiple_of(2) { 15 } else { 0 };
    assert!(
        (touched(row, bit) >> side & 1 != 0) == there,
        "another side"
    );
    assert!(
        touched(row, bit) & !touched(row, blocks) == 0,
        "a side was lost"
    );
    assert!(!there || outer(row) & bit != 0, "no room starts there");
    kani::cover!(there && side == 5);
    kani::cover!(!there && outer(row) & bit == 0);
}

/// All sides of a room are connected with each other, and stay so.
#[kani::proof]
#[kani::unwind(7)]
fn sides_of_a_room_are_connected() {
    let old = passages();
    let (from, to, room, others) = (side(), side(), sides(), sides());
    let connected = old.0[from] >> to & 1 != 0;
    let mut new = old;
    new.join(room);
    let joined = room >> from & 1 != 0 && room >> to & 1 != 0;
    assert!(
        (new.0[from] >> to & 1 != 0) == (connected || joined),
        "wrong sides joined"
    );
    assert!(room != ALL || new == Passages::OPEN, "stopped too early");

    let entered = others >> from & 1 != 0;
    if entered && (connected || joined) {
        assert!(new.from(others) >> to & 1 != 0, "a way was lost");
    }
    assert!(old.within(new), "a room closed a way");
    let other = passages();
    if other.within(new) {
        assert!(
            other.from(others) & !new.from(others) == 0,
            "fewer ways lead farther"
        );
    }
    kani::cover!(entered && joined && !connected);
    kani::cover!(other.within(new) && other != new && other != Passages::CLOSED);
}

/// Only blocks that hide others close a way. `hides` may say anything.
#[kani::proof]
#[kani::unwind(17)]
fn blocks_that_hide_nothing_are_gaps() {
    let x: usize = kani::any();
    kani::assume(x < WIDE);
    let blocks: [u16; WIDE] = kani::any();
    let (id, hidden) = (blocks[x], kani::any());
    // The same block must get the same answer each time.
    let hides = |other| if other == id { hidden } else { kani::any() };
    let gaps = gaps(|x| blocks[x], hides);
    let open = gaps >> x & 1 != 0;
    kani::cover!(open && gaps != u16::MAX);
    kani::cover!(!open && gaps != 0);
    assert!(open != hidden, "a block was taken for another kind");
}
