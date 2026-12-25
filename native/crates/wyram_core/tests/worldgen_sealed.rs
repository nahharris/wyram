//! Caverns that nothing leads to, and the trail of crystals around them.
mod worlds;
use std::collections::{HashMap, HashSet};
use worlds::{CRYSTAL, SHARD, TRAIL, WATER, restless_caverns, sealed_caverns};
use wyram_core::{
    ChunkData,
    worldgen::{Generator, Room, Settings, TILE_CELLS, TileColumns},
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

#[test]
fn the_larger_a_cavern_the_more_often_it_is_sealed() {
    let g = Generator::new(2026, sealed_caverns()).unwrap();
    let mut sizes = [[0, 0]; 3];
    for room in g.rooms([-4000; 2], [4000; 2]) {
        // Radii lie between 16 and 48.
        let [all, sealed] = &mut sizes[((room.radius - 16) / 11).min(2) as usize];
        *all += 1;
        *sealed += usize::from(room.sealed);
        assert!(!room.sealed || room.entrance.is_none());
    }
    let share = sizes.map(|[all, sealed]| sealed as f64 / all as f64);
    println!("sealed among small, middling and large rooms: {share:?}");
    assert!(share[0] < 0.1 && share[0] < share[1] && share[1] * 2.0 < share[2]);
    assert!(share[2] > 0.4, "{share:?}");
}

#[test]
fn sealed_caverns_lie_about_as_far_apart_as_the_setting_says() {
    for distance in [150, 200, 300, 500] {
        let settings = worlds::with_rooms(sealed_caverns(), |rooms| {
            rooms.sealed.as_mut().unwrap().distance = distance;
        });
        let g = Generator::new(7, settings).unwrap();
        let places: Vec<_> = sealed_rooms(&g, 4000).iter().map(|r| r.place).collect();
        // Those at the edge have neighbors that were not asked for.
        let inner = places
            .iter()
            .filter(|p| p[0].abs() < 3400 && p[2].abs() < 3400);
        let nearest: Vec<_> = inner
            .map(|p| {
                let others = places.iter().filter(|q| *q != p);
                let away = |q: &[i32; 3]| (0..3).map(|i| f64::from(p[i] - q[i]).powi(2)).sum();
                others.map(away).fold(f64::INFINITY, f64::min).sqrt()
            })
            .collect();
        let mean = nearest.iter().sum::<f64>() / nearest.len() as f64;
        println!("wanted {distance}, found {mean:.0} among {}", nearest.len());
        assert!((mean / f64::from(distance) - 1.0).abs() < 0.2, "{mean}");
    }
}

/// How far a place lies from the cylinder around a room.
fn outside(room: &Room, [x, y, z]: [i32; 3]) -> f64 {
    let [mx, my, mz] = room.place;
    let flat = f64::from((x - mx).pow(2) + (z - mz).pow(2)).sqrt() - f64::from(room.radius);
    let up = f64::from((my - y).max(y - my - room.height));
    flat.max(0.0).hypot(up.max(0.0))
}

#[test]
fn crystals_become_more_frequent_toward_a_sealed_cavern_from_every_side() {
    let rare = worlds::with_rooms(sealed_caverns(), |rooms| {
        rooms.sealed.as_mut().unwrap().distance = 400;
    });
    let g = Generator::new(2026, rare).unwrap();
    let reach = 60;
    let all = sealed_rooms(&g, 2000);
    // Only one trail at a time, so none that another one reaches.
    let far = reach * 2 + 100;
    let alone = |a: &&Room| {
        let near = |b: &&Room| (0..3).all(|i| (a.place[i] - b.place[i]).abs() < far);
        all.iter().filter(near).count() == 1
    };
    let rooms = all.iter().filter(alone).filter(|r| r.place[1] < -350);
    let rooms: Vec<_> = rooms.take(8).collect();
    assert!(rooms.len() == 8);
    let counts = at_once(rooms, |room| {
        let mut blocks = Blocks::new(&g);
        // For each side, crystals and rock in five steps outward, and beyond the reach.
        let mut counts = [[[0u32; 2]; 6]; 6];
        let far = room.radius + reach + 12;
        let [mx, my, mz] = room.place;
        for i in 0..400_000i32 {
            let share =
                |step: i32, span: i32| (i.wrapping_mul(step)).rem_euclid(span * 2 + 1) - span;
            let high = room.height / 2 + reach + 12;
            let away = [
                share(7919, far),
                share(104_729, high),
                share(1_299_709, far),
            ];
            let p = [mx + away[0], my + room.height / 2 + away[1], mz + away[2]];
            let out = outside(room, p);
            if out == 0.0 {
                continue;
            }
            let sizes = [far, high, far].map(f64::from);
            let axis = (0..3)
                .max_by(|a, b| {
                    let part = |i: usize| f64::from(away[i]).abs() / sizes[i];
                    part(*a).total_cmp(&part(*b))
                })
                .unwrap();
            let side = axis * 2 + usize::from(away[axis] > 0);
            let ring = (out / f64::from(reach) * 5.0).ceil().min(6.0) as usize - 1;
            match blocks.at(p) {
                TRAIL => counts[side][ring][0] += 1,
                worlds::DEEP_ROCK => counts[side][ring][1] += 1,
                _ => {}
            }
        }
        counts
    });
    for side in 0..6 {
        let share: Vec<_> = (0..6)
            .map(|ring| {
                let of = |what: usize| counts.iter().map(|c| c[side][ring][what]).sum::<u32>();
                f64::from(of(0)) / f64::from(of(0) + of(1))
            })
            .collect();
        println!("side {side}: {share:.4?}");
        assert_eq!(share[5], 0.0, "beyond its reach");
        assert!(share[..5].windows(2).all(|s| s[0] > s[1]), "{share:?}");
        assert!(share[0] > share[3] * 4.0 && share[3] > 0.0, "{share:?}");
    }
}

/// Somebody who digs, and knows only the faces of the tunnel dug so far.
struct Digger<'a, 'b> {
    blocks: &'a mut Blocks<'b>,
    dug: HashSet<[i32; 3]>,
    /// Crystals that have shown in a face, the latest last.
    crystals: Vec<[i32; 3]>,
    /// Open places that were seen. Other caves may lie on the way.
    open: HashSet<[i32; 3]>,
    /// Only to know when to stop.
    goal: &'a Room,
    arrived: bool,
}
impl Digger<'_, '_> {
    /// Digs out one block and looks at what lies behind its sides.
    fn dig(&mut self, p: [i32; 3]) {
        if !self.dug.insert(p) {
            return;
        }
        for side in SIDES {
            let q = beside(p, side);
            if self.dug.contains(&q) {
                continue;
            }
            match self.blocks.at(q) {
                TRAIL if !self.crystals.contains(&q) => self.crystals.push(q),
                0 | CRYSTAL => self.look(q),
                _ => {}
            }
        }
    }
    /// Looks around in a cave: at its walls no further than 8 blocks from the hole.
    fn look(&mut self, hole: [i32; 3]) {
        self.arrived |= outside(self.goal, hole) == 0.0;
        let mut next = vec![hole];
        while let Some(p) = next.pop() {
            if (0..3).any(|i| (p[i] - hole[i]).abs() > 8) || !self.open.insert(p) {
                continue;
            }
            for q in SIDES.map(|side| beside(p, side)) {
                match self.blocks.at(q) {
                    TRAIL if !self.crystals.contains(&q) => self.crystals.push(q),
                    0 | CRYSTAL => next.push(q),
                    _ => {}
                }
            }
        }
    }
    /// A tunnel as high as a player, until a crystal shows.
    fn search(&mut self, from: [i32; 3], way: [i32; 3], most: i32) -> bool {
        let mut p = from;
        for _ in 0..most {
            self.dig(p);
            self.dig(beside(p, [0, 1, 0]));
            if !self.crystals.is_empty() || !self.open.is_empty() {
                break;
            }
            p = beside(p, way);
        }
        !self.crystals.is_empty()
    }
    fn richest(&self) -> Option<[i32; 3]> {
        let left = |p: &&[i32; 3]| !self.dug.contains(*p);
        let near = |p: &[i32; 3]| {
            let close = |q: &&[i32; 3]| (0..3).all(|i| (p[i] - q[i]).abs() <= 6);
            self.crystals.iter().filter(close).count()
        };
        let next = self.crystals.iter().filter(left).max_by_key(|p| near(p));
        next.copied()
    }
    /// Digs from crystal to crystal, always at the one with the most others around it that have
    /// shown so far, and the latest among equals.
    fn follow(&mut self, most: usize) -> bool {
        while !self.arrived && self.dug.len() < most {
            let Some(next) = self.richest() else {
                break;
            };
            self.dig(next);
            self.dig(beside(next, [0, 1, 0]));
        }
        self.arrived
    }
}

#[test]
fn whoever_digs_after_the_crystals_gets_to_the_cavern() {
    // One tunnel from each side of a cavern, begun without knowing where it lies.
    let rare = || {
        worlds::with_rooms(sealed_caverns(), |rooms| {
            rooms.sealed.as_mut().unwrap().distance = 400;
            rooms.density = 0.1;
        })
    };
    let results = at_once(vec![1, 7, 41, 2026, 90_001, 5_000_000_007], |seed| {
        let g = Generator::new(seed, rare()).unwrap();
        let mut blocks = Blocks::new(&g);
        let rooms = sealed_rooms(&g, 1500);
        let rooms = rooms
            .iter()
            .filter(|r| r.place[1] < -300 && r.place[1] > -850);
        let mut found = vec![];
        for room in rooms.take(5) {
            for (index, side) in SIDES.into_iter().enumerate() {
                // Most of the way out to where the trail ends.
                let out = [room.radius, room.height / 2, room.radius];
                let middle = beside(room.place, [0, room.height / 2, 0]);
                let start = std::array::from_fn(|i| middle[i] + side[i] * (out[i] + 30));
                let mut digger = Digger {
                    blocks: &mut blocks,
                    dug: HashSet::new(),
                    crystals: vec![],
                    open: HashSet::new(),
                    goal: room,
                    arrived: false,
                };
                // Across the way to the cavern, never toward it.
                let across = [side[2].abs() + side[1].abs(), 0, side[0].abs()];
                if !digger.search(start, across, 60) {
                    continue;
                }
                let searched = digger.dug.len();
                let arrived = digger.follow(1500);
                let (dug, left) = (digger.dug.len(), digger.crystals.len());
                assert!(
                    arrived,
                    "{dug} dug, {left} left: seed {seed}, side {index} of {room:?}"
                );
                found.push((index, digger.dug.len() - searched));
            }
        }
        found
    });
    let all: Vec<_> = results.iter().flatten().collect();
    let mut blocks: Vec<_> = all.iter().map(|r| r.1).collect();
    blocks.sort_unstable();
    println!(
        "{} trails followed, {} blocks dug in the middle, {} at most",
        all.len(),
        blocks[blocks.len() / 2],
        blocks[blocks.len() - 1]
    );
    assert!(all.len() > 80, "only {} tunnels met a trail", all.len());
    assert!((0..6).all(|side| all.iter().filter(|r| r.0 == side).count() > 5));
}

#[test]
fn a_trail_changes_nothing_beyond_its_reach() {
    let g = Generator::new(2026, sealed_caverns()).unwrap();
    let without = worlds::with_rooms(sealed_caverns(), |rooms| {
        rooms.sealed.as_mut().unwrap().trail = 0;
    });
    let without = Generator::new(2026, without).unwrap();
    let rooms = sealed_rooms(&g, 1200);
    let [mut same, mut plain, mut changed] = [0; 3];
    for [x, z] in worlds::places(5, 24).map(|p| p.map(|v| v / 5)) {
        for keys in (-62..-6).collect::<Vec<_>>().chunks(28) {
            let keys: Vec<_> = keys.iter().map(|y| [x, *y, z]).collect();
            let (a, b) = (g.chunks(&keys).unwrap(), without.chunks(&keys).unwrap());
            for ((key, a), b) in keys.iter().zip(a).zip(b) {
                // The place of a chunk that is nearest to a room.
                let away = |room: &Room| {
                    let nearest = |i: usize| room.place[i].clamp(key[i] * 16, key[i] * 16 + 15);
                    let y = (room.place[1] + room.height / 2).clamp(key[1] * 16, key[1] * 16 + 15);
                    outside(room, [nearest(0), y, nearest(2)])
                };
                if rooms.iter().any(|room| away(room) <= 60.0) {
                    changed += usize::from(a != b);
                } else {
                    // Also as short as before, if it was plain.
                    assert!(a == b, "{key:?} is beyond all trails");
                    same += 1;
                    plain += usize::from(a.len() == 2);
                }
            }
        }
    }
    println!("{same} chunks beyond all trails, {plain} plain, {changed} changed near them");
    assert!(plain > 200 && changed > 50);
}

#[test]
fn rifts_that_end_above_a_sealed_cavern_look_the_same_from_afar() {
    // Open from the sky down to the rock around the cavern, which the trail leads through.
    let mut settings = sealed_caverns();
    let rift = &mut settings.carvers[0];
    (rift.kind, rift.threshold, rift.surface_buffer) = (1, 0.5, 0);
    (rift.min_y, rift.max_y) = (-900, 500);
    let g = Generator::new(2026, settings).unwrap();
    let rooms: Vec<_> = sealed_rooms(&g, 600).into_iter().take(24).collect();
    let trails = at_once(rooms.chunks(6).collect(), |rooms: &[Room]| {
        let mut blocks = Blocks::new(&g);
        let mut trails = 0;
        for room in rooms {
            let key = [room.place[0], room.place[2]].map(|v| v.div_euclid(2 * TILE_CELLS));
            let tile = TileColumns::decode(&g.distant_tile(2, key, &[]).unwrap()).unwrap();
            for i in 0..TILE_CELLS * TILE_CELLS {
                let cell = [i % TILE_CELLS, i / TILE_CELLS];
                let [x, z] = [0, 1].map(|i| (key[i] * TILE_CELLS + cell[i]) * 2 + 1);
                let ground = g.column(x, z).height;
                let mut below = (-1000..=ground).rev();
                let top = below.find(|y| blocks.at([x, *y, z]) > 0).unwrap();
                let runs = tile.column(cell[0], cell[1]);
                let run = runs.iter().find(|run| run.0 >= top).unwrap();
                assert_eq!(*run, (top, blocks.at([x, top, z])), "{x} {z}");
                trails += usize::from(run.1 == TRAIL);
            }
        }
        trails
    });
    println!("crystals of a trail that show from the sky: {trails:?}");
    assert!(trails.iter().sum::<usize>() > 10);
}

/// Within a play session: near the first halls below the start, some wall shows a trail.
#[test]
fn a_trail_begins_near_the_first_halls_of_most_worlds() {
    let seeds: Vec<_> = (0..12u64).collect();
    let found = at_once(seeds.chunks(3).collect(), |seeds: &[u64]| {
        let far = |seed: &u64| {
            let g = Generator::new(*seed, sealed_caverns()).unwrap();
            let [x, _, z] = g.spawn();
            let mut blocks = Blocks::new(&g);
            let mut rooms = g.rooms([x - 500, z - 500], [x + 500, z + 500]);
            rooms.retain(|room| !room.sealed);
            let away = |p: [i32; 3]| (p[0] - x).abs().max((p[2] - z).abs()).max(-p[1]);
            rooms.sort_by_key(|room| away(room.place));
            let shows = |room: &Room| {
                let [x, y, z] = room.place;
                let near = -room.radius..=room.radius;
                near.clone().any(|dx| {
                    near.clone().step_by(2).any(|dz| {
                        let mut heights = -2..=room.height;
                        heights.any(|up| {
                            let p = [x + dx, y + up, z + dz];
                            let mut sides = SIDES.into_iter().map(|side| beside(p, side));
                            blocks.at(p) == TRAIL && sides.any(|q| blocks.at(q) == 0)
                        })
                    })
                })
            };
            rooms
                .iter()
                .position(shows)
                .map(|i| (i, away(rooms[i].place)))
        };
        seeds.iter().map(far).collect::<Vec<_>>()
    });
    let found: Vec<_> = found.into_iter().flatten().collect();
    println!("halls that are nearer, and distance: {found:?}");
    let within = |far: i32| {
        found
            .iter()
            .flatten()
            .filter(|(_, away)| *away < far)
            .count()
    };
    assert!(within(400) >= 9 && within(500) == 12, "{found:?}");
}

#[test]
fn some_things_grow_only_in_sealed_caverns() {
    let settings = worlds::with_rooms(sealed_caverns(), |rooms| {
        let shard = |hangs, salt| wyram_core::worldgen::Feature {
            block: SHARD,
            accent: SHARD,
            spacing: 32,
            density: 1.0,
            radius: 12,
            height: 40,
            hangs,
            salt,
            ..worlds::feature(4, 0, 0)
        };
        rooms.sealed.as_mut().unwrap().features = vec![shard(false, 611), shard(true, 612)];
    });
    let g = Generator::new(2026, settings).unwrap();
    let mut blocks = Blocks::new(&g);
    let mut found = [0, 0];
    for room in g.rooms([-350; 2], [350; 2]) {
        let [x, y, z] = room.place;
        let near = (-30..30).flat_map(|dx| (-30..30).map(move |dz| (dx, dz)));
        let shards = near.flat_map(|(dx, dz)| (0..room.height).map(move |up| [dx, up, dz]));
        let shards = shards.filter(|d| blocks.at(beside([x, y, z], *d)) == SHARD);
        let count = shards.count();
        assert!(room.sealed || count == 0, "{room:?}");
        found[usize::from(room.sealed)] += 1;
        assert!(!room.sealed || count > 100, "{count} in {room:?}");
    }
    assert!(found[0] > 25 && found[1] > 7, "{found:?}");
}

#[test]
fn sealed_caverns_that_do_not_fit_are_refused() {
    let refused = |change: fn(&mut wyram_core::worldgen::Sealed)| {
        let change =
            |rooms: &mut wyram_core::worldgen::Rooms| change(rooms.sealed.as_mut().unwrap());
        Generator::new(1, worlds::with_rooms(sealed_caverns(), change)).is_err()
    };
    assert!(!refused(|_| ()));
    assert!(refused(|s| s.distance = 127));
    assert!(refused(|s| s.distance = 1025));
    assert!(refused(|s| s.reach = 23));
    assert!(refused(|s| s.reach = 97));
    assert!(refused(|s| s.salt = 1 << 32));
    assert!(refused(|s| s.features = vec![worlds::feature(0, 0, 4)]));
    // Only islands have brooks.
    assert!(refused(|s| s.features = vec![worlds::feature(5, 14, 0)]));
}

/// In the smallest caverns the floor can rise above the place where the veins meet. About one
/// in 4,000 is like the first room here.
#[test]
fn a_trail_ends_in_an_open_place_even_in_the_smallest_caverns() {
    let settings = worlds::with_rooms(sealed_caverns(), |rooms| {
        rooms.density = 1.0;
        rooms.radius = [8, 8];
        rooms.height = [6, 6];
        rooms.entrances = 0.0;
    });
    let g = Generator::new(55_434, settings).unwrap();
    let mut blocks = Blocks::new(&g);
    let mut rooms = g.rooms([-1500, 1500], [-500, 2500]);
    rooms.retain(|room| room.sealed);
    assert!(rooms.iter().any(|room| room.place == [-1052, -301, 2017]));
    let mut led = 0;
    for room in rooms {
        let [x, y, z] = room.place;
        // The veins meet at 0.45 of its height.
        let end = blocks.at([x, y + 2, z]);
        assert!(end != TRAIL, "a trail ends in rock: {room:?}");
        let above = |i: i32| [x + i % 16 - 8, y + 8, z + i / 16 - 8];
        led += usize::from((0..256).any(|i| blocks.at(above(i)) == TRAIL));
    }
    assert!(led > 20, "only {led} caverns have a trail");
}
