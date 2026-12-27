use std::collections::HashMap;

use super::*;

fn units(count: u32) -> NonZeroU32 {
    NonZeroU32::new(count).unwrap()
}

#[test]
fn room_that_is_given_back_joins_its_neighbors() {
    let mut free = Free::new(units(10));
    let [a, b, c] = [4, 3, 3].map(|count| free.take(units(count)).unwrap());
    assert_eq!([&a, &b, &c].map(Room::ends), [[0, 4], [4, 7], [7, 10]]);
    assert_eq!(free.take(units(1)), None);
    free.give(a);
    free.give(c);
    assert_eq!(free.parts(), [[0, 4], [7, 10]]);
    // Six units are free, but not in a row.
    assert_eq!(free.take(units(5)), None);
    free.give(b);
    assert!(free.is_whole());
}

#[test]
fn an_empty_buffer_goes_if_there_is_another() {
    let mut rooms = Rooms::new(units(10));
    let (a, new) = rooms.take(units(8));
    assert_eq!((a.page(), new), (0, Some(units(10))));
    let (b, new) = rooms.take(units(8));
    assert_eq!((b.page(), new), (1, Some(units(10))));
    // Something larger than a buffer gets one that is large enough.
    let (c, new) = rooms.take(units(25));
    assert_eq!((c.page(), new), (2, Some(units(25))));
    assert_eq!(rooms.give(a), None, "the only empty one stays");
    assert_eq!(rooms.give(c), Some(2));
    // Its number is free again.
    let (d, new) = rooms.take(units(8));
    assert_eq!((d.page(), new), (0, None));
    let (e, new) = rooms.take(units(8));
    assert_eq!((e.page(), new), (2, Some(units(10))));
}

/// Numbers that look random, as `xorshift` makes them.
struct Dice(u32);
impl Dice {
    fn below(&mut self, end: u32) -> u32 {
        self.0 ^= self.0 << 13;
        self.0 ^= self.0 >> 17;
        self.0 ^= self.0 << 5;
        self.0 % end
    }
}

/// Chunks come ahead and go behind for a long time, some change on the way, and their sizes differ
/// as those of real chunks. Nothing may overlap, and the buffers must not grow without end.
#[test]
fn a_long_flight_keeps_its_memory() {
    const SIZE: u32 = 1 << 18;
    let mut rooms = Rooms::new(units(SIZE));
    let mut dice = Dice(2026);
    let mut held: HashMap<[u32; 2], (Place, u32)> = HashMap::new();
    let mut sizes: Vec<u32> = Vec::new();
    // Every unit that something owns, by buffer.
    let mut owned: Vec<Vec<bool>> = Vec::new();
    let (mut used, mut most_used, mut most_held) = (0, 0, 0);
    for step in 0..3000 {
        let mut gone: Vec<_> = (0..200).map(|row| [step, row]).collect();
        let first = step + 23;
        let mut new: Vec<_> = (0..200).map(|row| [first, row]).collect();
        // Land that changes gets new faces before the old ones go.
        new.extend((0..20).map(|_| [step + 1 + dice.below(22), dice.below(200)]));
        new.dedup();
        for key in new {
            // Most chunks have a few faces, some have thousands.
            let most = 1 << (4 + dice.below(8));
            let count = 1 + dice.below(most);
            let (place, opened) = rooms.take(units(count));
            if let Some(size) = opened {
                sizes.resize(sizes.len().max(place.page() + 1), 0);
                owned.resize(sizes.len(), Vec::new());
                sizes[place.page()] = size.get();
                owned[place.page()] = vec![false; size.get() as usize];
            }
            let range = place.start() as usize..(place.start() + count) as usize;
            let room = &mut owned[place.page()][range];
            assert!(room.iter().all(|owned| !owned), "two own the same room");
            room.fill(true);
            used += count;
            if let Some((old, count)) = held.insert(key, (place, count)) {
                give(&mut rooms, &mut owned, &mut sizes, old, count);
                used -= count;
            }
        }
        gone.retain(|key| held.contains_key(key));
        for key in gone {
            let (place, count) = held.remove(&key).unwrap();
            give(&mut rooms, &mut owned, &mut sizes, place, count);
            used -= count;
        }
        most_used = most_used.max(used);
        most_held = most_held.max(sizes.iter().sum());
    }
    // Two buffers more than what is needed at most: one that empties, and one for what lies between.
    assert!(most_used > 4 * SIZE, "{most_used}");
    assert!(
        most_held <= most_used.next_multiple_of(SIZE) + 2 * SIZE,
        "{most_held} units for {most_used}"
    );
    for (_, (place, count)) in held {
        give(&mut rooms, &mut owned, &mut sizes, place, count);
    }
    assert_eq!(sizes.iter().filter(|size| **size > 0).count(), 1);
}

fn give(rooms: &mut Rooms, owned: &mut [Vec<bool>], sizes: &mut [u32], place: Place, count: u32) {
    let (page, start) = (place.page(), place.start() as usize);
    owned[page][start..start + count as usize].fill(false);
    if let Some(gone) = rooms.give(place) {
        assert!(!owned[gone].contains(&true), "a buffer in use went");
        sizes[gone] = 0;
    }
}
