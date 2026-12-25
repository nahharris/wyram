//! Remains in every realm: in halls and in solid rock below the ground, on islands and on
//! the floor of the sea.
mod worlds;
use std::collections::{HashMap, HashSet};
use worlds::{BONE, CRYSTAL, WATER, caverns, low, restless_caverns, with};
use wyram_core::{
    ChunkData,
    worldgen::{
        Generator, Hall, Lying, Realm, Realms, Room, Settings, Structure, StructurePart,
        TILE_CELLS, TileColumns,
    },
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

/// A spine with a skull and ribs, about 90 blocks long, 24 wide and 16 high. Its ribs end
/// a little below the height that it lies on.
fn remains(hall: Option<Hall>) -> Structure {
    let part = |from, to, radius: [f64; 2]| StructurePart {
        from,
        to,
        radius,
        block: BONE,
    };
    let mut parts = vec![
        part([-40.0, 11.0, 0.0], [40.0, 7.0, 0.0], [3.0, 2.0]),
        part([-48.0, 6.0, 0.0], [-41.0, 8.0, 0.0], [5.0, 4.0]),
    ];
    for i in -3..=3 {
        let x = f64::from(i) * 10.0;
        for side in [-1.0, 1.0] {
            parts.push(part([x, 11.0, 0.0], [x, 0.0, side * 10.0], [1.5, 1.5]));
        }
    }
    Structure {
        hall,
        spacing: 192,
        density: 1.0,
        salt: 77,
        offset: -1,
        scale: [0.8, 1.2],
        parts,
        ..worlds::structure(0, 0)
    }
}

fn hall(open: f64, partly: f64) -> Hall {
    Hall {
        open,
        partly,
        margin: [8, 16],
        headroom: [6, 14],
    }
}

fn below(settings: Settings, hall: Hall) -> Settings {
    with(settings, Realm::Underworld, |b| {
        b.structures = vec![remains(Some(hall))]
    })
}

/// The usual world with nothing in its underworld but remains.
fn bare(hall: Hall) -> Settings {
    let mut settings = Settings::default();
    settings.carvers[0].min_y = -96;
    below(settings, hall)
}

/// What stands in the columns around some remains: the places of their bones, and the
/// lowest and highest open place of every column that is open between two heights.
struct Around {
    bones: Vec<[i32; 3]>,
    open: HashMap<[i32; 2], [i32; 2]>,
}

fn around(blocks: &mut Blocks<'_>, [x, y, z]: [i32; 3], reach: i32, heights: [i32; 2]) -> Around {
    let (mut bones, mut open) = (vec![], HashMap::new());
    for at_z in z - reach..=z + reach {
        for at_x in x - reach..=x + reach {
            for at_y in y + heights[0]..=y + heights[1] {
                match blocks.at([at_x, at_y, at_z]) {
                    BONE => bones.push([at_x, at_y, at_z]),
                    0 => {
                        let span = open.entry([at_x, at_z]).or_insert([at_y, at_y]);
                        span[1] = at_y;
                    }
                    _ => {}
                }
            }
        }
    }
    Around { bones, open }
}

fn lying(g: &Generator, reach: i32) -> Vec<([i32; 3], Lying)> {
    let mut lying = g.structures_lying([-reach; 2], [reach; 2]);
    lying.sort();
    lying
}

#[test]
fn a_hall_opens_around_remains_and_they_rest_on_its_floor() {
    for (name, settings) in [
        ("bare", bare(hall(1.0, 0.0))),
        ("rooms", below(caverns(), hall(1.0, 0.0))),
        // Caves and rifts would open the ground below them.
        ("holes", below(restless_caverns(), hall(1.0, 0.0))),
    ] {
        // Far enough apart that the bones of one never lie beside the next.
        let apart = with(settings, Realm::Underworld, |b| {
            b.structures[0].spacing = 512
        });
        let g = Generator::new(2026, apart).unwrap();
        let mut blocks = Blocks::new(&g);
        let found = lying(&g, 1300);
        assert!(found.len() >= 12, "{name}: only {}", found.len());
        let mut shown = vec![];
        for (anchor, how) in found.into_iter().take(5) {
            assert_eq!(how, Lying::Open, "{name}");
            let Around { bones, open } = around(&mut blocks, anchor, 70, [-8, 40]);
            assert!(
                bones.len() > 2500,
                "{name}: {} bones at {anchor:?}",
                bones.len()
            );
            let columns: HashSet<[i32; 2]> = bones.iter().map(|[x, _, z]| [*x, *z]).collect();
            for [x, z] in &columns {
                // Four blocks below their lowest bone, which is three below the floor.
                for y in anchor[1] - 7..anchor[1] {
                    let block = blocks.at([*x, y, *z]);
                    assert_ne!(
                        block, 0,
                        "{name}: no ground at {x} {y} {z} below {anchor:?}"
                    );
                }
            }
            // Its highest bone stands free in most columns.
            let free = columns.iter().filter(|at| {
                let top = bones
                    .iter()
                    .filter(|[x, _, z]| [*x, *z] == **at)
                    .map(|b| b[1]);
                open.get(*at)
                    .is_some_and(|[_, high]| *high > top.max().unwrap())
            });
            shown.push(free.count() as f64 / columns.len() as f64);
        }
        println!("{name}: share of the columns of some remains that stand free: {shown:?}");
        assert!(shown.iter().all(|share| *share > 0.8), "{name}: {shown:?}");
    }
}

#[test]
fn a_hall_is_as_uneven_as_a_cave() {
    // Far enough apart that no hall meets the next one.
    let wide = Hall {
        margin: [6, 40],
        ..hall(1.0, 0.0)
    };
    let apart = with(bare(wide), Realm::Underworld, |b| {
        b.structures[0].spacing = 512
    });
    let g = Generator::new(2026, apart).unwrap();
    let mut blocks = Blocks::new(&g);
    let found = lying(&g, 1200);
    assert!(found.len() >= 12, "only {}", found.len());
    for (anchor, _) in found.into_iter().take(5) {
        let Around { open, .. } = around(&mut blocks, anchor, 140, [0, 60]);
        let least = |i: usize| open.keys().map(|at| at[i]).min().unwrap();
        let most = |i: usize| open.keys().map(|at| at[i]).max().unwrap();
        let (low, high) = ([least(0), least(1)], [most(0), most(1)]);
        // Nothing may cut it off at the end of what was looked at.
        for i in 0..2 {
            let edge = [anchor[0], anchor[2]][i];
            assert!(
                low[i] > edge - 140 && high[i] < edge + 140,
                "cut off at {anchor:?}"
            );
        }
        let area = (high[0] - low[0] + 1) * (high[1] - low[1] + 1);
        let share = open.len() as f64 / f64::from(area);
        // A box fills all of the rectangle around it, an ellipse 79 percent.
        assert!(
            (0.35..0.75).contains(&share),
            "{share} of the rectangle at {anchor:?}"
        );
        let floors: HashSet<i32> = open.values().map(|[floor, _]| *floor).collect();
        let ceilings: HashSet<i32> = open.values().map(|[_, ceiling]| *ceiling).collect();
        assert!(
            floors.len() >= 4 && ceilings.len() >= 12,
            "{floors:?} {ceilings:?}"
        );
        assert_eq!(
            floors.iter().min(),
            Some(&anchor[1]),
            "the floor at {anchor:?}"
        );
        // The two halves of an ellipsoid would mirror each other.
        let mirrored = |at: &[i32; 2]| [low[0] + high[0] - at[0], low[1] + high[1] - at[1]];
        let differs = |(at, [_, ceiling]): &(&[i32; 2], &[i32; 2])| {
            open.get(&mirrored(at))
                .is_none_or(|[_, other]| (ceiling - other).abs() >= 3)
        };
        let uneven = open.iter().filter(differs).count() as f64 / open.len() as f64;
        assert!(
            uneven > 0.3,
            "{uneven} of the hall at {anchor:?} differs from its mirror"
        );
    }
}

#[test]
fn one_end_of_some_remains_lies_in_a_hall_and_the_rest_in_rock() {
    let g = Generator::new(2026, bare(hall(0.0, 1.0))).unwrap();
    let mut blocks = Blocks::new(&g);
    for (anchor, how) in lying(&g, 400).into_iter().take(4) {
        assert_eq!(how, Lying::Partly);
        let Around { bones, open } = around(&mut blocks, anchor, 70, [-8, 40]);
        let columns: HashSet<[i32; 2]> = bones.iter().map(|[x, _, z]| [*x, *z]).collect();
        let free = columns.iter().filter(|at| open.contains_key(*at)).count();
        let share = free as f64 / columns.len() as f64;
        assert!(
            (0.2..0.75).contains(&share),
            "{share} of {anchor:?} stands free"
        );
    }
}

/// All that one can reach from a place without digging, up to a number of places.
fn flood(blocks: &mut Blocks<'_>, from: [i32; 3], most: usize) -> HashSet<[i32; 3]> {
    let open = |id| [0, CRYSTAL, WATER].contains(&id);
    let (mut seen, mut next) = (HashSet::from([from]), vec![from]);
    while let Some(p) = next.pop() {
        if seen.len() >= most {
            break;
        }
        for side in SIDES {
            let q: [i32; 3] = std::array::from_fn(|i| p[i] + side[i]);
            if !seen.contains(&q) && open(blocks.at(q)) {
                seen.insert(q);
                next.push(q);
            }
        }
    }
    seen
}

#[test]
fn buried_remains_have_rock_on_every_side_even_in_a_world_full_of_holes() {
    for seed in [7, 2026] {
        let g = Generator::new(seed, below(restless_caverns(), hall(0.0, 0.0))).unwrap();
        let mut blocks = Blocks::new(&g);
        let found = lying(&g, 400);
        assert!(found.len() >= 8, "only {}", found.len());
        let mut holes = 0;
        for (anchor, how) in found.into_iter().take(6) {
            assert_eq!(how, Lying::Buried);
            let Around { bones, open } = around(&mut blocks, anchor, 70, [-12, 30]);
            assert!(bones.len() > 1500, "{} bones at {anchor:?}", bones.len());
            holes += open.len();
            for bone in bones {
                for side in SIDES {
                    for step in 1..=3 {
                        let p: [i32; 3] = std::array::from_fn(|i| bone[i] + side[i] * step);
                        assert_ne!(
                            blocks.at(p),
                            0,
                            "seed {seed}: {p:?} is open near {anchor:?}"
                        );
                    }
                }
            }
        }
        // The rock around them is full of holes all the same.
        assert!(holes > 2000, "seed {seed}: {holes} open columns");
    }
}

#[test]
fn most_remains_lie_in_a_hall_and_a_few_in_solid_rock() {
    let g = Generator::new(2026, below(caverns(), hall(0.6, 0.25))).unwrap();
    let found = lying(&g, 6000);
    let share = |how| {
        let count = found.iter().filter(|(_, lying)| *lying == how).count();
        count as f64 / found.len() as f64
    };
    let shares = [Lying::Open, Lying::Partly, Lying::Buried].map(share);
    println!(
        "{} remains, in a hall, partly in one, buried: {shares:?}",
        found.len()
    );
    assert!(found.len() > 2000);
    for (share, wanted) in shares.iter().zip([0.6, 0.25, 0.15]) {
        assert!((share - wanted).abs() < 0.03, "{shares:?}");
    }
}

#[test]
fn halls_open_into_the_rooms_around_them() {
    let g = Generator::new(2026, below(caverns(), hall(1.0, 0.0))).unwrap();
    let floors: HashSet<[i32; 3]> = g
        .rooms([-3200; 2], [3200; 2])
        .iter()
        .filter(|room| !room.sealed)
        .map(|room| {
            [
                room.place[0].div_euclid(192),
                room.place[1],
                room.place[2].div_euclid(192),
            ]
        })
        .collect();
    let found = lying(&g, 3000);
    let level = |([x, y, z], _): &&([i32; 3], Lying)| {
        floors.contains(&[x.div_euclid(192), *y, z.div_euclid(192)])
    };
    let share = found.iter().filter(level).count() as f64 / found.len() as f64;
    println!(
        "{share} of {} remains lie on the floor of a room around them",
        found.len()
    );
    assert!(share > 0.8, "{share}");
    // One can walk from such a room to the bones without digging.
    let mut blocks = Blocks::new(&g);
    let rooms: Vec<Room> = g.rooms([-600; 2], [600; 2]);
    let mut reached = 0;
    let close = |([x, _, z], _): &&([i32; 3], Lying)| x.abs().max(z.abs()) < 400;
    let near: Vec<_> = found.iter().filter(level).filter(close).take(6).collect();
    for ([x, y, z], _) in &near {
        let same = |room: &&Room| {
            !room.sealed
                && room.place[1] == *y
                && [0, 2]
                    .iter()
                    .all(|i| room.place[*i].div_euclid(192) == [*x, 0, *z][*i].div_euclid(192))
        };
        let Some(room) = rooms.iter().find(same) else {
            continue;
        };
        let [rx, ry, rz] = room.place;
        let start = (0..room.height)
            .map(|up| [rx, ry + up, rz])
            .find(|p| blocks.at(*p) == 0);
        let seen = flood(&mut blocks, start.expect("an open room"), 400_000);
        let beside_bone = |p: &[i32; 3]| {
            SIDES
                .iter()
                .any(|side| blocks.at(std::array::from_fn(|i| p[i] + side[i])) == BONE)
        };
        let seen: Vec<_> = seen.into_iter().collect();
        reached += usize::from(seen.iter().any(beside_bone));
    }
    println!(
        "bones reached from the room around them: {reached} of {}",
        near.len()
    );
    assert!(
        reached * 2 >= near.len() && reached >= 2,
        "{reached} of {}",
        near.len()
    );
}

/// Visits all that one can reach from the middle of a room without digging. Returns the
/// number of places, or the first one outside of the room.
fn explore(blocks: &mut Blocks<'_>, room: &Room) -> Result<usize, [i32; 3]> {
    let [x, y, z] = room.place;
    let open = |id| [0, CRYSTAL, WATER].contains(&id);
    let first = (0..room.height)
        .map(|up| [x, y + up, z])
        .find(|p| open(blocks.at(*p)));
    let Some(first) = first else {
        return Ok(0);
    };
    let (mut seen, mut next) = (HashSet::from([first]), vec![first]);
    while let Some(p) = next.pop() {
        let away = (p[0] - x).pow(2) + (p[2] - z).pow(2);
        if away > (room.radius + 2).pow(2) || !(y..=y + room.height + 1).contains(&p[1]) {
            return Err(p);
        }
        for side in SIDES {
            let q: [i32; 3] = std::array::from_fn(|i| p[i] + side[i]);
            if !seen.contains(&q) && open(blocks.at(q)) {
                seen.insert(q);
                next.push(q);
            }
        }
    }
    Ok(seen.len())
}

#[test]
fn no_hall_opens_a_sealed_cavern() {
    for seed in [7, 2026] {
        let settings = with(
            below(restless_caverns(), hall(0.7, 0.3)),
            Realm::Underworld,
            |b| {
                b.structures[0].spacing = 128;
                b.structures[0].hall.as_mut().unwrap().margin = [40, 48];
            },
        );
        let g = Generator::new(seed, settings).unwrap();
        let mut blocks = Blocks::new(&g);
        let mut sealed = g.rooms([-500; 2], [500; 2]);
        sealed.retain(|room| room.sealed);
        assert!(sealed.len() >= 8, "only {}", sealed.len());
        // Halls are so wide here that they reach every one of them.
        let (mut places, mut cut) = (0, 0);
        for room in sealed.iter().take(8) {
            let seen = explore(&mut blocks, room);
            let seen = seen.unwrap_or_else(|p| panic!("seed {seed}: {p:?} is open to {room:?}"));
            places += seen;
            cut += usize::from(seen < 2000);
        }
        println!("seed {seed}: {places} places in sealed caverns, {cut} of them small");
        assert!(places > 20_000, "seed {seed}: {places}");
    }
}

/// A thin tower of about 380 blocks in a hall that is a little higher.
fn tower() -> Structure {
    Structure {
        hall: Some(Hall {
            open: 1.0,
            partly: 0.0,
            margin: [40, 48],
            headroom: [20, 24],
        }),
        scale: [1.5, 1.5],
        parts: vec![StructurePart {
            from: [0.0, 0.0, 0.0],
            to: [0.0, 248.0, 0.0],
            radius: [4.0, 4.0],
            block: BONE,
        }],
        ..remains(None)
    }
}

/// A hall that meets a sealed cavern stays closed in the whole column. The cavern can lie
/// further from a chunk than any plant reaches, at the other end of a high hall.
#[test]
fn all_chunks_of_a_high_hall_know_a_sealed_cavern_at_its_other_end() {
    let settings = with(worlds::sealed_caverns(), Realm::Underworld, |b| {
        b.structures = vec![tower()];
        // They look for a ceiling far above the chunk that they hang into.
        b.features.push(wyram_core::worldgen::Feature {
            spacing: 128,
            height: 64,
            density: 1.0,
            hangs: true,
            block: CRYSTAL,
            accent: CRYSTAL,
            ..worlds::feature(4, 20, 0)
        });
    });
    let g = Generator::new(2026, settings).unwrap();
    let mut sealed = g.rooms([-4100; 2], [4100; 2]);
    sealed.retain(|room| room.sealed);
    let layers = g.bounds().0.div_euclid(16)..=g.bounds().1.div_euclid(16);
    let mut cases = [0; 2];
    for ([x, y, z], _) in lying(&g, 4000) {
        for room in &sealed {
            let [rx, ry, rz] = room.place;
            // Rock around it, as high as the part of the hall above it is wide enough.
            let end = match (ry + room.height + 4 - y, ry - 4 - y) {
                (top, _) if (24..=64).contains(&top) => 0,
                (_, low) if (272..=330).contains(&low) => 1,
                _ => continue,
            };
            // A column inside both.
            let away = f64::from((rx - x).pow(2) + (rz - z).pow(2)).sqrt();
            let share = (28.0 / away.max(1.0)).min(1.0);
            let at = [(x, rx), (z, rz)].map(|(a, r)| a + (f64::from(r - a) * share) as i32);
            let beside = (at[0] - rx).pow(2) + (at[1] - rz).pow(2);
            if cases[end] == 12 || beside >= (room.radius - 4).pow(2) {
                continue;
            }
            cases[end] += 1;
            let [cx, cz] = at.map(|v| v.div_euclid(16));
            let keys: Vec<_> = layers.clone().map(|cy| [cx, cy, cz]).collect();
            // Together they know all that lies in the column.
            let whole = g.chunks(&keys).unwrap();
            let block = |y: i32| {
                let chunk = ChunkData::parse(&whole[(y.div_euclid(16) - keys[0][1]) as usize]);
                let [x, z] = at.map(|v| v.rem_euclid(16) as usize);
                chunk
                    .unwrap()
                    .get((y.rem_euclid(16) as usize * 16 + z) * 16 + x)
            };
            let hall = (y.div_euclid(16) - 5)..=((y + 400).div_euclid(16) + 5);
            for (key, chunk) in keys.iter().zip(&whole).rev() {
                if hall.contains(&key[1]) {
                    assert!(
                        g.chunk(*key).unwrap() == *chunk,
                        "chunk {key:?} differs alone, beside {room:?} and remains at {x} {y} {z}"
                    );
                }
            }
            for y in (y - 60..y + 440).step_by(7) {
                let p = [at[0], y, at[1]];
                assert_eq!(g.voxel(p), block(y), "at {p:?} beside {room:?}");
            }
            let key = at.map(|v| v.div_euclid(2 * TILE_CELLS));
            let tile = TileColumns::decode(&g.distant_tile(2, key, &[]).unwrap()).unwrap();
            let cell = [0, 1].map(|i| at[i].div_euclid(2) - key[i] * TILE_CELLS);
            let [mx, mz] = at.map(|v| v.div_euclid(2) * 2 + 1);
            for (top, id) in tile.column(cell[0], cell[1]) {
                // The top of the ground and everything above it.
                if *top >= g.column(mx, mz).height - 100 {
                    assert_eq!(g.voxel([mx, *top, mz]), *id, "from afar at {mx} {top} {mz}");
                }
            }
        }
    }
    println!("sealed caverns near the lower and the upper end of a hall: {cases:?}");
    assert!(cases.iter().all(|count| *count >= 3), "{cases:?}");
}

#[test]
fn halls_keep_below_the_roof_and_above_the_lowest_layer() {
    // An underworld that is hardly higher than a hall, below a shallow sea.
    let cramped = Settings {
        realms: Realms {
            underworld: [-190, -10],
            ..low().realms
        },
        carvers: vec![],
        ..low()
    };
    let settings = with(cramped, Realm::Underworld, |b| {
        b.structures = vec![Structure {
            hall: Some(Hall {
                headroom: [40, 48],
                ..hall(1.0, 0.0)
            }),
            ..remains(None)
        }];
    });
    let g = Generator::new(2026, settings).unwrap();
    let mut blocks = Blocks::new(&g);
    let found = lying(&g, 2500);
    assert!(found.len() >= 8, "only {}", found.len());
    let (mut open, mut wet) = (0, 0);
    for ([x, _, z], _) in found.into_iter().take(6) {
        for at_z in (z - 60..=z + 60).step_by(3) {
            for at_x in (x - 60..=x + 60).step_by(3) {
                let column = g.column(at_x, at_z);
                let (roof, _) = column.underworld.unwrap();
                wet += usize::from(column.sea.is_some());
                assert_ne!(
                    blocks.at([at_x, -192, at_z]),
                    0,
                    "the lowest layer at {at_x} {at_z}"
                );
                for y in -191..=column.height {
                    let block = blocks.at([at_x, y, at_z]);
                    open += usize::from(block == 0);
                    assert!(
                        y <= roof || block != 0,
                        "open above the roof at {at_x} {y} {at_z}"
                    );
                    assert_ne!(block, WATER, "water below the ground at {at_x} {y} {at_z}");
                }
            }
        }
    }
    assert!(
        open > 20_000 && wet > 0,
        "{open} open places, {wet} columns below the sea"
    );
}

/// Remains that follow the ground, small enough for an island: two rows of short bones
/// that cross each other.
fn stray(reach: f64) -> Structure {
    let part = |from, to| StructurePart {
        from,
        to,
        radius: [2.0, 2.0],
        block: BONE,
    };
    Structure {
        spacing: 96,
        density: 1.0,
        salt: 78,
        offset: -1,
        scale: [1.0, 1.0],
        follow_ground: true,
        wear: 0.0,
        parts: (0..8)
            .flat_map(|i| {
                let at = |i: i32| (reach - 2.0) * (f64::from(i) / 4.0 - 1.0);
                let (from, to) = (at(i), at(i + 1));
                [
                    part([from, 3.0, 0.0], [to, 3.0, 0.0]),
                    part([0.0, 3.0, from], [0.0, 3.0, to]),
                ]
            })
            .collect(),
        ..worlds::structure(0, 0)
    }
}

#[test]
fn remains_on_islands_rest_on_their_island() {
    let islands = |settings: Settings| Settings {
        islands: settings
            .islands
            .clone()
            .map(|islands| wyram_core::worldgen::Islands {
                threshold: 0.5,
                ..islands
            }),
        ..settings
    };
    let settings = with(islands(low()), Realm::Skies, |b| {
        b.structures = vec![stray(24.0)]
    });
    let g = Generator::new(2026, settings).unwrap();
    let mut blocks = Blocks::new(&g);
    let anchors = g.structure_anchors([-3000; 2], [3000; 2]);
    assert!(anchors.len() >= 8, "only {}", anchors.len());
    let (mut bones, mut columns, mut gaps) = (0, 0, 0);
    for [x, _, z] in anchors.into_iter().take(12) {
        for at_z in z - 26..=z + 26 {
            for at_x in x - 26..=x + 26 {
                let found: Vec<i32> = (184..=262)
                    .filter(|y| blocks.at([at_x, *y, at_z]) == BONE)
                    .collect();
                let Some(lowest) = found.first() else {
                    continue;
                };
                bones += found.len();
                let island = g.column(at_x, at_z).island;
                let Some((_, top)) = island else {
                    panic!("bones at {at_x} {at_z} hang beside their island");
                };
                // They follow the meadow the way they follow the ground, and span a brook.
                assert!(
                    (lowest - top).abs() <= 12,
                    "{lowest} over {top} at {at_x} {at_z}"
                );
                // Where they are thickest, they lie on it.
                if found.len() >= 4 {
                    columns += 1;
                    gaps += usize::from(*lowest > top + 2);
                }
            }
        }
    }
    println!(
        "{bones} bones on islands, {gaps} of {columns} columns in which they lie above the meadow"
    );
    assert!(
        bones > 3000 && gaps * 10 < columns,
        "{bones} bones, {gaps} of {columns}"
    );
}

#[test]
fn islands_too_small_for_remains_have_none() {
    let settings = with(low(), Realm::Skies, |b| {
        b.structures = vec![Structure {
            scale: [2.0, 2.0],
            spacing: 256,
            ..stray(120.0)
        }]
    });
    let g = Generator::new(2026, settings).unwrap();
    assert_eq!(
        g.structure_anchors([-3000; 2], [3000; 2]),
        vec![] as Vec<[i32; 3]>
    );
}

#[test]
fn remains_on_the_sea_floor_stand_in_water_without_air() {
    let calm = Settings {
        carvers: vec![],
        ..low()
    };
    let settings = with(calm, Realm::Ocean, |b| {
        b.structures = vec![Structure {
            // A cut through its middle, which must fill with water as well.
            parts: [
                stray(24.0).parts,
                vec![StructurePart {
                    from: [0.0, 0.0, 0.0],
                    to: [0.0, 8.0, 0.0],
                    radius: [3.0, 3.0],
                    block: 0,
                }],
            ]
            .concat(),
            ..stray(24.0)
        }]
    });
    let g = Generator::new(2026, settings).unwrap();
    let mut blocks = Blocks::new(&g);
    let anchors = g.structure_anchors([-1500; 2], [1500; 2]);
    assert!(anchors.len() >= 8, "only {}", anchors.len());
    let (mut bones, mut water) = (0, 0);
    for [x, _, z] in anchors.into_iter().filter(|a| a[1] < -12).take(8) {
        for at_z in z - 26..=z + 26 {
            for at_x in x - 26..=x + 26 {
                let ground = g.column(at_x, at_z).height;
                for at_y in ground + 1..0 {
                    let block = blocks.at([at_x, at_y, at_z]);
                    assert_ne!(block, 0, "air in the sea at {at_x} {at_y} {at_z}");
                    bones += usize::from(block == BONE);
                    water += usize::from(block == WATER);
                }
            }
        }
    }
    assert!(
        bones > 2000 && water > 20_000,
        "{bones} bones in {water} blocks of water"
    );
}

#[test]
fn a_hall_needs_the_underworld_and_sensible_sizes() {
    let refused = |settings: Settings| Generator::new(1, settings).is_err();
    assert!(!refused(bare(hall(0.6, 0.25))));
    assert!(refused(bare(hall(0.8, 0.3))), "chances above one");
    assert!(
        refused(bare(Hall {
            margin: [2, 16],
            ..hall(1.0, 0.0)
        })),
        "no margin"
    );
    assert!(
        refused(bare(Hall {
            headroom: [20, 10],
            ..hall(1.0, 0.0)
        })),
        "headroom reversed"
    );
    assert!(
        refused(bare(Hall {
            margin: [8, 64],
            ..hall(1.0, 0.0)
        })),
        "too wide"
    );
    let on_land = with(low(), Realm::Surface, |b| {
        b.structures = vec![remains(Some(hall(1.0, 0.0)))]
    });
    assert!(refused(on_land), "a hall on dry land");
}
