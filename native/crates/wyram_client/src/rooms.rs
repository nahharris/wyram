//! Shares out the room of large buffers. Faces of many chunks or tiles lie in one buffer, so a draw
//! must never read room that belongs to something else.
//!
//! Every unit of a buffer is either free or part of one `Room`. Only `Free::take` makes a room, out
//! of free units, and `Free::give` consumes it. So nobody can give a room back twice or draw from it
//! afterwards.
use std::num::NonZeroU32;

/// Some units in a row that belong to one owner.
#[derive(Debug, PartialEq)]
pub struct Room {
    start: u32,
    end: u32,
}

#[cfg(any(test, kani))]
impl Room {
    pub fn ends(&self) -> [u32; 2] {
        [self.start, self.end]
    }

    #[cfg(kani)]
    pub fn from_ends([start, end]: [u32; 2]) -> Self {
        Self { start, end }
    }
}

/// The free units of one buffer.
#[derive(Debug)]
pub struct Free {
    size: u32,
    /// Where each free part starts and ends, in order. Parts never touch, so what is given back
    /// joins its free neighbors, and there is at most one part more than there are rooms.
    parts: Vec<[u32; 2]>,
}

impl Free {
    pub fn new(size: NonZeroU32) -> Self {
        let size = size.get();
        Self {
            size,
            parts: vec![[0, size]],
        }
    }

    /// Takes room from the first part that is large enough. None if there is no such part.
    pub fn take(&mut self, units: NonZeroU32) -> Option<Room> {
        let units = units.get();
        let large = |[start, end]: &[u32; 2]| end - start >= units;
        let at = self.parts.iter().position(large)?;
        let [start, end] = self.parts[at];
        let room = Room {
            start,
            end: start + units,
        };
        if room.end == end {
            self.parts.remove(at);
        } else {
            self.parts[at][0] = room.end;
        }
        Some(room)
    }

    pub fn give(&mut self, Room { start, end }: Room) {
        let at = self.parts.partition_point(|part| part[0] < start);
        let before = at > 0 && self.parts[at - 1][1] == start;
        let after = self.parts.get(at).is_some_and(|part| part[0] == end);
        match (before, after) {
            (true, true) => self.parts[at - 1][1] = self.parts.remove(at)[1],
            (true, false) => self.parts[at - 1][1] = end,
            (false, true) => self.parts[at][0] = start,
            (false, false) => self.parts.insert(at, [start, end]),
        }
    }

    /// Whether nobody has room here.
    pub fn is_whole(&self) -> bool {
        matches!(self.parts[..], [[0, end]] if end == self.size)
    }

    #[cfg(kani)]
    pub fn from_parts(size: u32, parts: Vec<[u32; 2]>) -> Self {
        Self { size, parts }
    }

    #[cfg(kani)]
    pub fn size(&self) -> u32 {
        self.size
    }

    #[cfg(any(test, kani))]
    pub fn parts(&self) -> &[[u32; 2]] {
        &self.parts
    }
}

/// Room in one of several buffers.
#[derive(Debug, PartialEq)]
pub struct Place {
    page: usize,
    room: Room,
}

impl Place {
    pub fn page(&self) -> usize {
        self.page
    }

    /// The first unit in its buffer.
    pub fn start(&self) -> u32 {
        self.room.start
    }

    #[cfg(kani)]
    pub fn room(&self) -> &Room {
        &self.room
    }

    #[cfg(kani)]
    pub fn from_parts(page: usize, room: Room) -> Self {
        Self { page, room }
    }
}

/// The room of several buffers. Buffers keep their number while they are there.
pub struct Rooms {
    /// The units of a buffer, unless something needs more.
    size: NonZeroU32,
    pages: Vec<Option<Free>>,
    /// Whether everything gets a buffer of its own, to compare the two.
    pub alone: bool,
}

impl Rooms {
    pub fn new(size: NonZeroU32) -> Self {
        Self {
            size,
            pages: Vec::new(),
            alone: false,
        }
    }

    #[cfg(kani)]
    pub fn from_pages(size: NonZeroU32, pages: Vec<Option<Free>>, alone: bool) -> Self {
        Self { size, pages, alone }
    }

    #[cfg(kani)]
    pub fn pages(&self) -> &[Option<Free>] {
        &self.pages
    }

    /// Finds room, and says how large a new buffer has to be if it needs one. The first buffers fill
    /// up first, so that the last ones empty.
    pub fn take(&mut self, units: NonZeroU32) -> (Place, Option<NonZeroU32>) {
        if !self.alone {
            for (page, free) in self.pages.iter_mut().enumerate() {
                if let Some(room) = free.as_mut().and_then(|free| free.take(units)) {
                    return (Place { page, room }, None);
                }
            }
        }
        let size = if self.alone {
            units
        } else {
            self.size.max(units)
        };
        let mut free = Free::new(size);
        let room = free.take(units).expect("a new buffer has room");
        let gap = self.pages.iter().position(Option::is_none);
        let page = gap.unwrap_or(self.pages.len());
        if page == self.pages.len() {
            self.pages.push(None);
        }
        self.pages[page] = Some(free);
        (Place { page, room }, Some(size))
    }

    /// Makes room for others, and names a buffer that is no longer needed. One empty buffer stays,
    /// so that something that comes and goes does not make a new one each time.
    pub fn give(&mut self, Place { page, room }: Place) -> Option<usize> {
        let free = self.pages[page].as_mut().expect("the buffer is there");
        free.give(room);
        if !free.is_whole() {
            return None;
        }
        let empty = self.pages.iter().flatten().filter(|free| free.is_whole());
        let spare = self.alone || empty.count() > 1;
        spare.then(|| {
            self.pages[page] = None;
            page
        })
    }
}

#[cfg(test)]
#[path = "rooms_tests.rs"]
mod tests;
