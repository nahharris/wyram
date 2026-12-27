//! No two meshes ever own the same room of a buffer. These run the client's own `rooms.rs`.
//!
//! Each harness starts from any state in which the free parts are in order and apart, and looks at
//! any one unit. It is free exactly if it was free before, or belongs to the room that was given
//! back or taken. So whatever was taken and given back earlier, a unit that somebody owns is never
//! handed out again.
#[path = "../../../native/crates/wyram_client/src/rooms.rs"]
mod rooms;
use rooms::*;
use std::num::NonZeroU32;

/// Free parts of one buffer. One step changes one part and at most the one after it.
const PARTS: usize = 3;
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

fn any_free() -> Free {
    let size: NonZeroU32 = kani::any();
    let mut parts = Vec::with_capacity(PARTS + 1);
    let count: usize = kani::any();
    kani::assume(count <= PARTS);
    for _ in 0..count {
        parts.push(kani::any());
    }
    kani::assume(valid(size.get(), &parts));
    Free::from_parts(size.get(), parts)
}

fn is_free(free: &Free, unit: u32) -> bool {
    free.parts()
        .iter()
        .any(|[start, end]| (*start..*end).contains(&unit))
}

fn within(room: &Room, unit: u32) -> bool {
    let [start, end] = room.ends();
    (start..end).contains(&unit)
}

#[kani::proof]
#[kani::unwind(6)]
#[kani::solver(cadical)]
fn a_room_is_made_of_free_units() {
    let mut free = any_free();
    let units: NonZeroU32 = kani::any();
    let unit: u32 = kani::any();
    let before = is_free(&free, unit);
    let fits = { free.parts().iter() }.any(|[start, end]| end - start >= units.get());
    let taken = free.take(units);
    assert!(taken.is_some() == fits, "room is found if there is any");
    let inside = taken.as_ref().is_some_and(|room| within(room, unit));
    if let Some(room) = &taken {
        let [start, end] = room.ends();
        assert!(end - start == units.get(), "a room is too small");
    }
    assert!(!inside || before, "a room that somebody owns was taken");
    assert!(
        is_free(&free, unit) == (before && !inside),
        "free room is lost, or owned room is free"
    );
    assert!(valid(free.size(), free.parts()), "free parts overlap");
    kani::cover!(inside, "the room can hold the unit");
}

#[kani::proof]
#[kani::unwind(6)]
#[kani::solver(cadical)]
fn a_room_that_is_given_back_is_free() {
    let mut free = any_free();
    let [start, end]: [u32; 2] = kani::any();
    kani::assume(start < end && end <= free.size());
    // Somebody owns all of it.
    kani::assume(
        free.parts()
            .iter()
            .all(|part| part[1] <= start || end <= part[0]),
    );
    let unit: u32 = kani::any();
    let before = is_free(&free, unit);
    let all = free.size();
    free.give(Room::from_ends([start, end]));
    assert!(
        is_free(&free, unit) == (before || (start..end).contains(&unit)),
        "another room was given back"
    );
    assert!(valid(all, free.parts()), "free parts overlap");
    let whole = unit >= all || is_free(&free, unit);
    assert!(!free.is_whole() || whole, "an owned unit is overlooked");
    kani::cover!(free.is_whole(), "all can be free again");
}

/// Any buffers, some of them gone.
fn any_rooms() -> Rooms {
    let mut pages = Vec::with_capacity(PAGES + 1);
    for _ in 0..PAGES {
        let there: bool = kani::any();
        pages.push(there.then(any_free));
    }
    Rooms::from_pages(kani::any(), pages, kani::any())
}

/// None if the buffer is not there.
fn state(rooms: &Rooms, page: usize, unit: u32) -> Option<bool> {
    let free = rooms.pages().get(page)?.as_ref()?;
    Some(is_free(free, unit))
}

#[kani::proof]
#[kani::unwind(6)]
#[kani::solver(cadical)]
fn a_new_buffer_takes_the_place_of_none() {
    let mut rooms = any_rooms();
    let (page, unit, units): (usize, u32, NonZeroU32) = kani::any();
    let before = state(&rooms, page, unit);
    let (place, new) = rooms.take(units);
    let [start, end] = place.room().ends();
    let inside = place.page() == page && (start..end).contains(&unit);
    assert!(end - start == units.get(), "a room is too small");
    if place.page() == page && new.is_some() {
        assert!(before.is_none(), "a buffer in use was replaced");
        assert!(
            new.is_some_and(|size| end <= size.get()),
            "a new buffer is too small"
        );
        let all = new.map_or(0, NonZeroU32::get);
        assert!(state(&rooms, page, unit) == Some(unit < all && !inside));
    } else {
        assert!(
            !inside || before == Some(true),
            "a room that somebody owns was taken"
        );
        assert!(state(&rooms, page, unit) == before.map(|free| free && !inside));
    }
    kani::cover!(inside && new.is_none(), "room is used again");
}

#[kani::proof]
#[kani::unwind(6)]
#[kani::solver(cadical)]
fn a_buffer_goes_only_when_nobody_owns_any_of_it() {
    let mut rooms = any_rooms();
    let (page, unit): (usize, u32) = kani::any();
    let before = state(&rooms, page, unit);
    let (at, [start, end]): (usize, [u32; 2]) = kani::any();
    kani::assume(at < PAGES && start < end);
    let owned = rooms.pages()[at].as_ref().is_some_and(|free| {
        end <= free.size()
            && free
                .parts()
                .iter()
                .all(|part| part[1] <= start || end <= part[0])
    });
    kani::assume(owned);
    let size = rooms.pages()[at].as_ref().map_or(0, Free::size);
    let inside = at == page && (start..end).contains(&unit);
    let gone = rooms.give(Place::from_parts(at, Room::from_ends([start, end])));
    let after = state(&rooms, page, unit);
    if gone == Some(page) {
        assert!(at == page && after.is_none(), "another buffer went");
        assert!(
            unit >= size || before == Some(true) || inside,
            "a buffer in use went"
        );
    } else {
        assert!(after == before.map(|free| free || inside));
    }
    kani::cover!(gone.is_some(), "a buffer can go");
}
