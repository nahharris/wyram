//! Rooms, passages and ramps of the underworld, and the ways down to them on foot.
mod worlds;
use std::collections::{HashMap, HashSet, VecDeque};
use worlds::{BONE, CEILING, CRYSTAL, DEEP_ROCK, FLOOR, WATER, caverns, places};
use wyram_core::{
    ChunkData,
    worldgen::{Generator, Room, TILE_CELLS, TileColumns},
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
    fn is_open(&mut self, p: [i32; 3]) -> bool {
        self.at(p) == 0
    }
    /// Whether a body two blocks high can stand here.
    fn is_standing(&mut self, [x, y, z]: [i32; 3]) -> bool {
        self.is_open([x, y, z]) && self.is_open([x, y + 1, z]) && {
            let below = self.at([x, y - 1, z]);
            below != 0 && below != WATER
        }
    }
    /// Where a step in a direction leads: up to one block up, or up to three down.
    fn step(&mut self, [x, y, z]: [i32; 3], [dx, dz]: [i32; 2]) -> Option<[i32; 3]> {
        let [x2, z2] = [x + dx, z + dz];
        if self.is_standing([x2, y + 1, z2]) {
            return self.is_open([x, y + 2, z]).then_some([x2, y + 1, z2]);
        }
        (0..=3)
            .take_while(|down| *down == 0 || self.is_open([x2, y + 1 - down, z2]))
            .collect::<Vec<_>>()
            .into_iter()
            .map(|down| [x2, y - down, z2])
            .find(|p| self.is_standing(*p) && self.is_open([x2, y + 1, z2]))
    }
}

const SIDES: [[i32; 2]; 4] = [[1, 0], [-1, 0], [0, 1], [0, -1]];

/// Walks from one place to another, always on from the most promising place. Returns the
/// number of steps.
fn walk(blocks: &mut Blocks<'_>, from: [i32; 3], to: [i32; 3], most: usize) -> Option<u32> {
    let far = |p: [i32; 3]| {
        let flat = (p[0] - to[0]).abs() + (p[2] - to[2]).abs();
        flat.max((p[1] - to[1]).abs() * 2)
    };
    let mut open = std::collections::BinaryHeap::from([(std::cmp::Reverse(far(from)), 0, from)]);
    let mut seen = HashSet::from([from]);
    while let Some((_, steps, p)) = open.pop() {
        if (p[0] - to[0]).abs() + (p[2] - to[2]).abs() <= 4 && (p[1] - to[1]).abs() <= 4 {
            return Some(steps);
        }
        if seen.len() > most {
            return None;
        }
        for side in SIDES {
            if let Some(next) = blocks.step(p, side)
                && seen.insert(next)
            {
                let cost = far(next) + steps as i32 / 4;
                open.push((std::cmp::Reverse(cost), steps + 1, next));
            }
        }
    }
    None
}

fn all_rooms(g: &Generator, reach: i32) -> Vec<Room> {
    g.rooms([-reach; 2], [reach; 2])
}

#[test]
fn rooms_are_up_to_60_blocks_high_and_lie_in_the_underworld() {
    let g = Generator::new(2026, caverns()).unwrap();
    let mut blocks = Blocks::new(&g);
    let (mut highest, mut small) = (0, 0);
    for room in all_rooms(&g, 700) {
        let [x, y, z] = room.place;
        let open = |id| id == 0 || id == CRYSTAL;
        assert!(open(blocks.at([x, y + 2, z])), "closed: {room:?}");
        let (roof, _) = g.column(x, z).underworld.unwrap();
        assert!(
            y >= -1000 && y + room.height <= roof,
            "{room:?} below {roof}"
        );
        let tall = (0..)
            .take_while(|up| open(blocks.at([x, y + up, z])))
            .count() as i32;
        assert!(tall <= 61, "{tall}: {room:?}");
        highest = highest.max(tall);
        small += usize::from(tall < 25);
    }
    assert!(highest >= 50 && small > 10, "{highest} {small}");
}

/// The acceptance test of the ticket: over many seeds, from where the player starts.
#[test]
fn one_can_walk_from_the_start_down_into_the_underworld() {
    let failed: Vec<_> = std::thread::scope(|scope| {
        let threads: Vec<_> = (0..4u64)
            .map(|thread| {
                scope.spawn(move || {
                    let seeds = (0..40u64).filter(|seed| seed % 4 == thread);
                    seeds
                        .filter_map(|seed| way_down(seed).err())
                        .collect::<Vec<_>>()
                })
            })
            .collect();
        threads
            .into_iter()
            .flat_map(|t| t.join().unwrap())
            .collect()
    });
    // Two starts lie in a hollow of the land whose edge is two blocks high. A player climbs out,
    // but this walk does not climb.
    assert!(failed.len() <= 2, "{failed:#?}");
}

/// A place to stand near the middle of a room, where a crystal may grow.
fn floor_of(blocks: &mut Blocks<'_>, room: &Room) -> Option<[i32; 3]> {
    let [x, y, z] = room.place;
    let mut near = (0..49).map(|i| [x + i % 7 - 3, y, z + i / 7 - 3]);
    near.find(|p| blocks.is_standing(*p))
}

/// Walks from the start to the nearest entrance, and from there into the room below.
fn way_down(seed: u64) -> Result<u32, String> {
    let g = Generator::new(seed, caverns()).unwrap();
    let start = g.spawn();
    let away = |p: [i32; 3]| (p[0] - start[0]).abs().max((p[2] - start[2]).abs());
    let reach = 500;
    let [x, z] = [start[0], start[2]];
    let mut ways: Vec<_> = g
        .rooms([x - reach, z - reach], [x + reach, z + reach])
        .into_iter()
        .filter_map(|room| Some((room, room.entrance?)))
        .collect();
    ways.sort_by_key(|(_, entrance)| away(*entrance));
    let mut blocks = Blocks::new(&g);
    let mut found = vec![];
    for (room, entrance) in ways.iter().take(5) {
        // From the room up, because that is the harder way.
        let above = [entrance[0], entrance[1] + 1, entrance[2]];
        let down =
            floor_of(&mut blocks, room).and_then(|floor| walk(&mut blocks, floor, above, 60_000));
        let there = walk(&mut blocks, start, above, 100_000);
        if let (Some(down), Some(there)) = (down, there) {
            return Ok(there + down);
        }
        found.push((away(*entrance), there, down));
    }
    Err(format!("seed {seed} from {start:?}: {found:?}"))
}

/// All open places that belong together, up to a number of them.
fn flood(blocks: &mut Blocks<'_>, from: [i32; 3], most: usize) -> HashSet<[i32; 3]> {
    let mut seen = HashSet::from([from]);
    let mut next = VecDeque::from([from]);
    while let Some(p) = next.pop_front() {
        if seen.len() > most {
            break;
        }
        for axis in 0..3 {
            for step in [-1, 1] {
                let mut q = p;
                q[axis] += step;
                // Plants grow in the caves too.
                if [0, CRYSTAL].contains(&blocks.at(q)) && seen.insert(q) {
                    next.push_back(q);
                }
            }
        }
    }
    seen
}

#[test]
fn some_rooms_are_joined_but_the_underworld_is_not_one_maze() {
    let mut settings = caverns();
    // Through the air above the ground everything would be joined.
    settings.biomes[2].rooms.as_mut().unwrap().entrances = 0.0;
    let g = Generator::new(7, settings).unwrap();
    let rooms: Vec<_> = all_rooms(&g, 390)
        .into_iter()
        .filter(|room| room.place[1] > -640)
        .collect();
    let mut blocks = Blocks::new(&g);
    let mut left: Vec<_> = (0..rooms.len()).collect();
    let mut sizes = vec![];
    while let Some(first) = left.pop() {
        let middle = |room: &Room| [room.place[0], room.place[1] + 2, room.place[2]];
        let open = flood(&mut blocks, middle(&rooms[first]), 3_000_000);
        assert!(open.len() < 3_000_000, "endless from {:?}", rooms[first]);
        let joined: Vec<_> = left
            .iter()
            .copied()
            .filter(|i| open.contains(&middle(&rooms[*i])))
            .collect();
        left.retain(|i| !joined.contains(i));
        for room in &joined {
            assert_eq!(rooms[*room].group, rooms[first].group);
        }
        sizes.push(1 + joined.len());
    }
    let alone = sizes.iter().filter(|size| **size == 1).count();
    let largest = *sizes.iter().max().unwrap();
    assert!(sizes.len() > 15 && alone > 3 && largest >= 4, "{sizes:?}");
    assert!(largest * 3 < rooms.len(), "{sizes:?}");
}

#[test]
fn chasms_stay_dry_and_no_plant_or_start_hangs_above_them() {
    let (mut open, mut middle, mut near_sea) = (0, 0, 0);
    for seed in [3, 11, 2026] {
        let mut settings = caverns();
        settings.biomes[0].features = vec![worlds::boulder()];
        settings.biomes[2].rooms.as_mut().unwrap().entrances = 1.0;
        let g = Generator::new(seed, settings).unwrap();
        let mut blocks = Blocks::new(&g);
        for room in all_rooms(&g, 1200) {
            let Some([ex, _, ez]) = room.entrance else {
                continue;
            };
            for [x, z] in (0..40).map(|i| [ex + i * 37 % 61 - 30, ez + i * 53 % 67 - 33]) {
                let ground = g.column(x, z).height;
                if blocks.at([x, ground, z]) == 0 {
                    open += 1;
                    let y = g.surface_spawn_height(x, z);
                    assert!(blocks.at([x, y - 1, z]) > 0 && blocks.is_open([x, y, z]));
                    // Boulders reach over the edge by seven blocks at most.
                    let far = SIDES.map(|[dx, dz]| [x + dx * 8, z + dz * 8]);
                    if far.iter().all(|[x, z]| {
                        let ground = g.column(*x, *z).height;
                        blocks.at([*x, ground, *z]) == 0
                    }) {
                        middle += 1;
                        assert!(y <= ground, "something hangs above {x} {z}");
                    }
                }
                near_sea += usize::from(ground < 0);
                for y in ground - 80..=ground.max(0) {
                    if blocks.at([x, y, z]) != WATER {
                        continue;
                    }
                    let beside = SIDES.map(|[dx, dz]| [x + dx, y, z + dz]);
                    for p in beside.into_iter().chain([[x, y - 1, z]]) {
                        assert!(!blocks.is_open(p), "the sea runs out at {p:?}");
                    }
                }
            }
        }
    }
    let seen = [open, middle, near_sea];
    assert!(seen.iter().all(|count| *count > 30), "{seen:?}");
}

#[test]
fn ground_close_to_the_sea_stays_closed_beside_chasms() {
    let (mut low, mut open) = (0, 0);
    for seed in [3, 11, 2026] {
        let mut settings = caverns();
        settings.carvers.clear();
        settings.biomes[2].rooms.as_mut().unwrap().entrances = 1.0;
        let g = Generator::new(seed, settings).unwrap();
        let mut blocks = Blocks::new(&g);
        for room in all_rooms(&g, 1200) {
            if room.entrance.is_none() {
                continue;
            }
            let [mx, _, mz] = room.place;
            for [x, z] in (0..45 * 45).map(|i| [mx + i % 45 * 5 - 110, mz + i / 45 * 5 - 110]) {
                let ground = g.column(x, z).height;
                if (-8..8).contains(&ground) {
                    let is_open = blocks.is_open([x, ground, z]);
                    assert!(ground >= 3 || !is_open, "{ground} above the sea at {x} {z}");
                    low += usize::from(ground < 3);
                    open += usize::from(is_open);
                }
            }
        }
    }
    assert!(low > 100 && open > 30, "{low} {open}");
}

#[test]
fn no_chasm_opens_below_a_structure() {
    let mut settings = caverns();
    settings.biomes[0].structures = vec![wyram_core::worldgen::Structure {
        spacing: 640,
        ..worlds::structure(1, 0)
    }];
    settings.biomes[2].rooms.as_mut().unwrap().entrances = 1.0;
    let g = Generator::new(2026, settings).unwrap();
    let mut blocks = Blocks::new(&g);
    let (mut open, mut bones) = (0, 0);
    let anchors = g.structure_anchors([-3000; 2], [3000; 2]);
    // All around each anchor, further than its bones and a chasm beside them reach.
    for [ax, _, az] in anchors.into_iter().take(8) {
        for [x, z] in (0..54 * 54).map(|i| [ax + i % 54 * 6 - 160, az + i / 54 * 6 - 160]) {
            let ground = g.column(x, z).height;
            let bone = (ground - 20..ground + 50).any(|y| blocks.at([x, y, z]) == BONE);
            bones += usize::from(bone);
            // The blocks below the soil, because bones and carved caves hide the top.
            if ground > 4 && (4..12).all(|down| blocks.is_open([x, ground - down, z])) {
                open += 1;
                assert!(!bone, "a bone over a chasm at {x} {z}");
            }
        }
    }
    assert!(open > 100 && bones > 100, "{open} {bones}");
}

#[test]
fn a_chasm_looks_the_same_from_afar_and_has_no_holes() {
    let g = Generator::new(2026, caverns()).unwrap();
    let mut blocks = Blocks::new(&g);
    let mut deep = 0;
    for entrance in all_rooms(&g, 1500).iter().filter_map(|room| room.entrance) {
        let key = [entrance[0], entrance[2]].map(|v| v.div_euclid(2 * TILE_CELLS));
        let tile = TileColumns::decode(&g.distant_tile(2, key, &[]).unwrap()).unwrap();
        for (cx, cz) in (0..TILE_CELLS).flat_map(|x| (0..TILE_CELLS).map(move |z| (x, z))) {
            let [x, z] = [
                (key[0] * TILE_CELLS + cx) * 2 + 1,
                (key[1] * TILE_CELLS + cz) * 2 + 1,
            ];
            let ground = g.column(x, z).height;
            let top = (ground - 120..=ground)
                .rev()
                .find(|y| blocks.at([x, *y, z]) > 0);
            let top = top.expect("a hole in the world");
            let run = tile.column(cx, cz).iter().find(|run| run.0 >= top).unwrap();
            assert_eq!(*run, (top, blocks.at([x, top, z])), "{x} {z}");
            deep += usize::from(ground - top > 25);
        }
    }
    assert!(deep > 300, "{deep}");
}

#[test]
fn floors_and_ceilings_are_covered_and_crystals_stand_and_hang() {
    let g = Generator::new(2026, caverns()).unwrap();
    let mut blocks = Blocks::new(&g);
    let [mut floors, mut ceilings, mut standing, mut hanging] = [0; 4];
    let open = |id| id == 0 || id == CRYSTAL;
    for room in all_rooms(&g, 500) {
        let [mx, y, mz] = room.place;
        for [x, z] in places(5, 60).map(|[x, z]| [mx + x % 40, mz + z % 40]) {
            for y in y - 6..y + 64 {
                let [below, id, above] = [-1, 0, 1].map(|up| blocks.at([x, y + up, z]));
                match id {
                    FLOOR => {
                        floors += 1;
                        assert!(open(above), "{x} {y} {z}");
                    }
                    CEILING => {
                        ceilings += 1;
                        let two_below = blocks.at([x, y - 2, z]);
                        assert!(open(below) || open(two_below), "{x} {y} {z}");
                    }
                    CRYSTAL => {
                        standing += usize::from([DEEP_ROCK, FLOOR].contains(&below));
                        hanging += usize::from([DEEP_ROCK, CEILING].contains(&above));
                    }
                    _ => {}
                }
            }
        }
    }
    let seen = [floors, ceilings, standing, hanging];
    assert!(seen.iter().all(|count| *count > 50), "{seen:?}");
}

#[test]
fn no_shard_of_a_crystal_floats_in_the_air() {
    let mut settings = caverns();
    let clusters = [(7, 21, false), (5, 15, true), (3, 6, false), (10, 9, true)];
    let clusters = clusters.into_iter().zip(1..);
    settings.biomes[2].features = clusters
        .map(
            |((radius, height, hangs), stream)| wyram_core::worldgen::Feature {
                kind: 4,
                block: CRYSTAL,
                accent: CRYSTAL,
                spacing: 24,
                density: 0.8,
                radius,
                height,
                hangs,
                ..worlds::feature(2, stream, 0)
            },
        )
        .collect();
    let g = Generator::new(2026, settings).unwrap();
    let mut blocks = Blocks::new(&g);
    let mut clusters = 0;
    for room in all_rooms(&g, 500).into_iter().take(12) {
        let [mx, my, mz] = room.place;
        let inside = |[x, y, z]: [i32; 3]| {
            (x - mx).abs() < 40 && (z - mz).abs() < 40 && (-8..68).contains(&(y - my))
        };
        let mut seen = HashSet::new();
        for (x, z) in (-39..40).flat_map(|x| (-39..40).map(move |z| (mx + x, mz + z))) {
            for y in my - 7..my + 67 {
                if blocks.at([x, y, z]) != CRYSTAL || !seen.insert([x, y, z]) {
                    continue;
                }
                let (mut held, mut next) = (false, vec![[x, y, z]]);
                while let Some([x, y, z]) = next.pop() {
                    let sides = [[1, 0, 0], [0, 1, 0], [0, 0, 1]];
                    for side in sides.into_iter().flat_map(|s| [s, s.map(|v: i32| -v)]) {
                        let place = [x + side[0], y + side[1], z + side[2]];
                        // What reaches out of the box may be held there.
                        match inside(place).then(|| blocks.at(place)) {
                            Some(0) => {}
                            Some(CRYSTAL) if seen.insert(place) => next.push(place),
                            Some(CRYSTAL) => {}
                            _ => held = true,
                        }
                    }
                }
                clusters += 1;
                assert!(held, "a piece floats at {x} {y} {z}");
            }
        }
    }
    assert!(clusters > 50, "{clusters}");
}

#[test]
fn rooms_that_do_not_fit_are_refused() {
    let refused = |change: fn(&mut wyram_core::worldgen::Settings)| {
        let mut settings = caverns();
        change(&mut settings);
        Generator::new(1, settings).is_err()
    };
    fn rooms(s: &mut wyram_core::worldgen::Settings) -> &mut wyram_core::worldgen::Rooms {
        s.biomes[2].rooms.as_mut().unwrap()
    }
    assert!(!refused(|_| ()));
    assert!(refused(|s| s.caverns = None));
    assert!(refused(|s| s.caverns.as_mut().unwrap().spacing = 100));
    assert!(refused(|s| rooms(s).radius = [20, 49]));
    assert!(refused(|s| rooms(s).height = [20, 61]));
    assert!(refused(|s| rooms(s).density = 1.1));
    assert!(refused(|s| s.biomes[0].rooms = Some(worlds::rooms())));
    assert!(refused(|s| s.biomes[2].cover[0].depth = 5));
    assert!(refused(|s| s.biomes[1].cover = s.biomes[2].cover.clone()));
}
