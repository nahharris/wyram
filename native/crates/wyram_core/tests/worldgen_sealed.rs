//! Caverns that nothing leads to, and the trail of crystals around them.
mod worlds;
use std::collections::{HashMap, HashSet};
use worlds::{CRYSTAL, WATER, restless_caverns, sealed_caverns};
use wyram_core::{
    ChunkData,
    worldgen::{Generator, Room, Settings},
};

/// Generated blocks, a chunk at a time.
struct Blocks<'a> {
    g: &'a Generator,
    chunks: HashMap<[i32; 3], Vec<u8>>,
}
impl<'a> Blocks<'a> {
    fn new(g: &'a Generator) -> Self {
        let chunks = HashMap::new();
        Self { g, chunks }
    }
    fn at(&mut self, p: [i32; 3]) -> u16 {
        let key = p.map(|v| v.div_euclid(16));
        if !self.chunks.contains_key(&key) {
            // Chunks above each other share most of the work.
            let keys: Vec<_> = (0..4)
                .map(|i| [key[0], key[1].div_euclid(4) * 4 + i, key[2]])
                .collect();
            let chunks = self.g.chunks(&keys).unwrap();
            self.chunks.extend(keys.into_iter().zip(chunks));
        }
        let [x, y, z] = p.map(|v| v.rem_euclid(16) as usize);
        let data = ChunkData::parse(&self.chunks[&key]).unwrap();
        data.get((y * 16 + z) * 16 + x)
    }
}

const SIDES: [[i32; 3]; 6] = [
    [1, 0, 0],
    [-1, 0, 0],
    [0, 1, 0],
    [0, -1, 0],
    [0, 0, 1],
    [0, 0, -1],
];

fn beside(p: [i32; 3], side: [i32; 3]) -> [i32; 3] {
    std::array::from_fn(|i| p[i] + side[i])
}

fn sealed_rooms(g: &Generator, reach: i32) -> Vec<Room> {
    let mut rooms = g.rooms([-reach; 2], [reach; 2]);
    rooms.retain(|room| room.sealed);
    rooms
}

/// Runs the parts of a test at the same time.
fn at_once<T: Send, R: Send>(all: Vec<T>, work: impl Fn(T) -> R + Sync) -> Vec<R> {
    let work = &work;
    std::thread::scope(|scope| {
        let threads: Vec<_> = all
            .into_iter()
            .map(|one| scope.spawn(move || work(one)))
            .collect();
        threads.into_iter().map(|t| t.join().unwrap()).collect()
    })
}

/// Visits all that one can reach from the middle of a room without digging. Returns the
/// number of places, or the first one outside of the room.
fn explore(blocks: &mut Blocks<'_>, room: &Room) -> Result<usize, [i32; 3]> {
    let [x, y, z] = room.place;
    // What grows in a cave is no wall.
    let open = |id| [0, CRYSTAL, WATER].contains(&id);
    let first = [x, y + room.height / 2, z];
    assert!(open(blocks.at(first)), "closed: {room:?}");
    let (mut seen, mut next) = (HashSet::from([first]), vec![first]);
    while let Some(p) = next.pop() {
        let away = (p[0] - x).pow(2) + (p[2] - z).pow(2);
        if away > (room.radius + 2).pow(2) || !(y..=y + room.height + 1).contains(&p[1]) {
            return Err(p);
        }
        for side in SIDES {
            let q = beside(p, side);
            if !seen.contains(&q) && open(blocks.at(q)) {
                seen.insert(q);
                next.push(q);
            }
        }
    }
    Ok(seen.len())
}

fn stay_closed(settings: impl Fn() -> Settings + Sync, count: usize) {
    let seen = at_once(vec![7, 2026, 90_001, 13], |seed| {
        let g = Generator::new(seed, settings()).unwrap();
        let mut blocks = Blocks::new(&g);
        let rooms = sealed_rooms(&g, 700);
        assert!(rooms.len() >= count, "only {}", rooms.len());
        // Those near the sea floor and those in the deep, where different things open rock.
        let mut rooms: Vec<_> = rooms.into_iter().collect();
        rooms.sort_by_key(|room| -room.place[1]);
        let deep = rooms.split_off(count / 2);
        let deep = deep.into_iter().rev().take(count / 2);
        rooms.into_iter().chain(deep).fold(0, |sum, room| {
            let places = explore(&mut blocks, &room);
            sum + places.unwrap_or_else(|p| panic!("seed {seed}: {p:?} is open to {room:?}"))
        })
    });
    assert!(seen.iter().all(|places| *places > 50_000), "{seen:?}");
}

#[test]
fn a_sealed_cavern_has_rock_on_every_side() {
    stay_closed(sealed_caverns, 10);
}

#[test]
fn nothing_opens_a_sealed_cavern_even_in_a_world_full_of_holes() {
    stay_closed(restless_caverns, 10);
}
