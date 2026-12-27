//! No two meshes ever own the same room of a buffer. These run the client's own `rooms.rs`.
//!
//! Each harness starts from any state in which the free parts are in order and apart, and looks at
//! any one unit. It is free exactly if it was free before, or belongs to the room that was given
//! back or taken. So whatever was taken and given back earlier, a unit that somebody owns is never
//! handed out again.
//!
//! First comes one buffer alone, with the real `Free`. The harnesses with several buffers replace
//! `take` and `give` of `Free` by what was proved about them, see `taken` and `given`. With the real
//! ones they ran out of memory.
//!
//! The number of free parts is written out in each harness, and loops name each buffer. If the
//! solver could choose them, it would also have to follow a list that grows by any amount.
#[path = "../../../native/crates/wyram_client/src/rooms.rs"]
mod rooms;
use rooms::*;
use std::num::NonZeroU32;

const PAGES: usize = 3;

fn valid(size: u32, parts: &[[u32; 2]]) -> bool {
    let mut after = None;
    for [start, end] in parts {
        // Parts that touch would be one part.
        if after.is_some_and(|after| *start <= after) || start >= end || *end > size {
            return false;
        }
        after = Some(*end);
    }
    true
}

/// A buffer of any size with this many free parts anywhere.
fn any_free(count: usize) -> Free {
    let size: NonZeroU32 = kani::any();
    let mut parts = Vec::with_capacity(count + 1);
    for _ in 0..count {
        parts.push(kani::any());
    }
    kani::assume(valid(size.get(), &parts));
    Free::from_parts(size.get(), parts)
}

/// Whether somebody owns all of this room.
fn is_owned(free: &Free, [start, end]: [u32; 2]) -> bool {
    let apart = |part: &[u32; 2]| part[1] <= start || end <= part[0];
    start < end && end <= free.size() && free.parts().iter().all(apart)
}

fn is_free(free: &Free, unit: u32) -> bool {
    free.parts()
        .iter()
        .any(|[start, end]| (*start..*end).contains(&unit))
}

/// What `take` does to any one unit.
fn takes(before: bool, inside: bool, after: bool) -> bool {
    (before || !inside) && after == (before && !inside)
}

/// What `give` does to any one unit.
fn gives_back(before: bool, inside: bool, after: bool) -> bool {
    after == (before || inside)
}

/// Takes any room out of a buffer with this many free parts. Tells whether it holds the unit.
fn take(count: usize) -> bool {
    let mut free = any_free(count);
    let (units, unit): (NonZeroU32, u32) = kani::any();
    let before = is_free(&free, unit);
    let fits = { free.parts().iter() }.any(|[start, end]| end - start >= units.get());
    let taken = free.take(units);
    assert!(taken.is_some() == fits, "room is found if there is any");
    let after = is_free(&free, unit);
    let mut inside = false;
    if let Some(room) = &taken {
        let [start, end] = room.ends();
        assert!(
            start < end && end - start == units.get(),
            "a room is too small"
        );
        assert!(end <= free.size(), "a room ends outside its buffer");
        inside = (start..end).contains(&unit);
    }
    assert!(!inside || before, "a room that somebody owns was taken");
    assert!(
        takes(before, inside, after),
        "free room is lost, or owned room is free"
    );
    assert!(valid(free.size(), free.parts()), "free parts overlap");
    inside
}

#[kani::proof]
#[kani::unwind(5)]
#[kani::solver(cadical)]
fn a_room_is_made_of_free_units() {
    assert!(!take(0), "room comes from nowhere");
    kani::cover!(take(1), "the room can hold the unit");
    kani::cover!(take(2), "the room can hold the unit");
}

#[kani::proof]
#[kani::unwind(5)]
#[kani::solver(cadical)]
fn a_room_is_made_of_free_units_among_three_parts() {
    kani::cover!(take(3), "the room can hold the unit");
}

/// Gives any room back to a buffer with this many free parts. Tells how many it has then,
/// or 0 if all of it is free.
fn give(count: usize) -> usize {
    let mut free = any_free(count);
    let [start, end]: [u32; 2] = kani::any();
    kani::assume(is_owned(&free, [start, end]));
    let unit: u32 = kani::any();
    let before = is_free(&free, unit);
    let all = free.size();
    free.give(Room::from_ends([start, end]));
    let inside = (start..end).contains(&unit);
    assert!(
        gives_back(before, inside, is_free(&free, unit)),
        "another room was given back"
    );
    assert!(valid(all, free.parts()), "free parts overlap");
    let whole = unit >= all || is_free(&free, unit);
    assert!(!free.is_whole() || whole, "an owned unit is overlooked");
    if free.is_whole() {
        0
    } else {
        free.parts().len()
    }
}

#[kani::proof]
#[kani::unwind(6)]
#[kani::solver(cadical)]
fn a_room_that_is_given_back_is_free() {
    kani::cover!(give(0) == 0, "all can be free again");
    kani::cover!(give(1) == 0, "all can be free again");
}

#[kani::proof]
#[kani::unwind(6)]
#[kani::solver(cadical)]
fn a_room_that_is_given_back_between_two_parts_is_free() {
    let parts = give(2);
    kani::cover!(parts == 0, "all can be free again");
    kani::cover!(parts == 3, "it can stay apart");
}

#[kani::proof]
#[kani::unwind(6)]
#[kani::solver(cadical)]
fn a_room_that_is_given_back_among_three_parts_is_free() {
    let parts = give(3);
    kani::cover!(parts == 2, "it can join two parts");
    kani::cover!(parts == 4, "it can stay apart");
}

/// The unit that a harness looks at.
static mut UNIT: u32 = 0;

fn any_unit() -> u32 {
    let unit = kani::any();
    unsafe { UNIT = unit };
    unit
}

/// `Rooms` can only see whether a buffer is whole, whether a room fits and, in these harnesses,
/// whether the unit is free. One free part or none is enough for every such buffer.
fn any_page() -> Free {
    if kani::any() {
        any_free(0)
    } else {
        any_free(1)
    }
}

/// Any buffer that `free` can become if the unit is free in it or not.
fn becomes(free: &mut Free, allowed: impl Fn(bool) -> bool) {
    let next = any_page();
    kani::assume(next.size() == free.size() && allowed(is_free(&next, unsafe { UNIT })));
    *free = next;
}

/// Stands for `Free::take`, with what `take` above proves.
fn taken(free: &mut Free, units: NonZeroU32) -> Option<Room> {
    let unit = unsafe { UNIT };
    let before = is_free(free, unit);
    let fits = { free.parts().iter() }.any(|[start, end]| end - start >= units.get());
    let start: u32 = kani::any();
    let end = start.saturating_add(units.get());
    kani::assume(!fits || end - start == units.get() && end <= free.size());
    let inside = fits && (start..end).contains(&unit);
    kani::assume(!inside || before);
    becomes(free, |after| takes(before, inside, after));
    fits.then(|| Room::from_ends([start, end]))
}

/// Stands for `Free::give`, with what `give` above asks for and proves.
fn given(free: &mut Free, room: Room) {
    let [start, end] = room.ends();
    assert!(is_owned(free, [start, end]), "not a room of this buffer");
    let unit = unsafe { UNIT };
    let (before, inside) = (is_free(free, unit), (start..end).contains(&unit));
    becomes(free, |after| gives_back(before, inside, after));
}

/// Any buffers, some of them gone.
fn any_rooms() -> Rooms {
    let mut pages = Vec::with_capacity(PAGES + 1);
    for _ in 0..PAGES {
        let there: bool = kani::any();
        pages.push(there.then(any_page));
    }
    Rooms::from_pages(kani::any(), pages, kani::any())
}

/// Whether a unit is free in each buffer. None if the buffer is not there.
fn state(rooms: &Rooms, unit: u32) -> [Option<bool>; PAGES + 1] {
    let mut state = [None; PAGES + 1];
    for (page, free) in rooms.pages().iter().enumerate() {
        state[page] = free.as_ref().map(|free| is_free(free, unit));
    }
    state
}

#[kani::proof]
#[kani::unwind(6)]
#[kani::solver(cadical)]
#[kani::stub(rooms::Free::take, taken)]
fn a_new_buffer_takes_the_place_of_none() {
    let mut rooms = any_rooms();
    let unit = any_unit();
    let units: NonZeroU32 = kani::any();
    let before = state(&rooms, unit);
    let (place, new) = rooms.take(units);
    let after = state(&rooms, unit);
    let [start, end] = place.room().ends();
    assert!(end - start == units.get(), "a room is too small");
    assert!(place.page() <= PAGES, "a buffer without a number");
    for page in 0..=PAGES {
        let here = place.page() == page;
        let inside = here && (start..end).contains(&unit);
        if let (true, Some(size)) = (here, new) {
            assert!(before[page].is_none(), "a buffer in use was replaced");
            assert!(end <= size.get(), "a new buffer is too small");
            assert!(after[page] == Some(unit < size.get() && !inside));
        } else {
            assert!(
                !inside || before[page] == Some(true),
                "a room that somebody owns was taken"
            );
            assert!(after[page] == before[page].map(|free| free && !inside));
        }
    }
    kani::cover!(new.is_none(), "room is used again");
    kani::cover!(new.is_some() && place.page() == 1, "a gap is filled");
    std::mem::forget(rooms);
}

/// Gives any room back to this buffer.
fn give_to(at: usize) {
    let mut rooms = any_rooms();
    let unit = any_unit();
    let room: [u32; 2] = kani::any();
    let free = rooms.pages()[at].as_ref();
    kani::assume(free.is_some_and(|free| is_owned(free, room)));
    let size = free.map_or(0, Free::size);
    let before = state(&rooms, unit);
    let gone = rooms.give(Place::from_parts(at, Room::from_ends(room)));
    let after = state(&rooms, unit);
    for page in 0..PAGES {
        let inside = page == at && (room[0]..room[1]).contains(&unit);
        if gone == Some(page) {
            assert!(page == at && after[page].is_none(), "another buffer went");
            assert!(
                unit >= size || before[page] == Some(true) || inside,
                "a buffer in use went"
            );
        } else {
            assert!(after[page] == before[page].map(|free| free || inside));
        }
    }
    std::mem::forget(rooms);
    kani::cover!(gone.is_some(), "a buffer can go");
    kani::cover!(gone.is_none(), "a buffer can stay");
}

#[kani::proof]
#[kani::unwind(6)]
#[kani::solver(cadical)]
#[kani::stub(rooms::Free::give, given)]
fn a_buffer_goes_only_when_nobody_owns_any_of_it() {
    give_to(0);
}

#[kani::proof]
#[kani::unwind(6)]
#[kani::solver(cadical)]
#[kani::stub(rooms::Free::give, given)]
fn the_second_buffer_goes_only_when_nobody_owns_any_of_it() {
    give_to(1);
}

#[kani::proof]
#[kani::unwind(6)]
#[kani::solver(cadical)]
#[kani::stub(rooms::Free::give, given)]
fn the_last_buffer_goes_only_when_nobody_owns_any_of_it() {
    give_to(2);
}
