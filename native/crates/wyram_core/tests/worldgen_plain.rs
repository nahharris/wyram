//! Chunks that hold one kind of block are recognized before their blocks are computed.
mod worlds;
use worlds::{OTHER_ROCK, OTHER_WATER, ROCK, TRAIL, WATER, places, worlds};
use wyram_core::{
    BYTE_COUNT, ChunkData, SINGLE_BYTE_COUNT, read_block,
    worldgen::{Feature, Field, Generator, Islands, Realm, Settings},
};

#[test]
fn a_thin_bed_between_equal_ends_prevents_a_plain_fill() {
    let mut settings = Settings::default();
    settings.biomes.truncate(1);
    settings.islands = None;
    settings.carvers.clear();
    settings.biomes[0].bands = vec![(-504, OTHER_ROCK), (-502, ROCK)];
    let g = Generator::new(2026, settings).unwrap();
    let data = g.chunk([0, -32, 0]).unwrap();
    let chunk = ChunkData::parse(&data).unwrap();
    for y in 0..16 {
        let expected = if (8..10).contains(&y) {
            OTHER_ROCK
        } else {
            ROCK
        };
        assert_eq!(chunk.get(y * 256), expected, "height {}", y as i32 - 512);
    }
    assert_eq!(g.chunk([0, -33, 0]).unwrap().len(), SINGLE_BYTE_COUNT);
}

#[derive(Default)]
struct Counts {
    rock: usize,
    water: usize,
    air: usize,
    /// Air between the land and an island above it.
    below_islands: usize,
    /// Chunks of one kind of block that were computed nevertheless.
    missed: usize,
    /// Chunks of rock that only a trail to a sealed cavern keeps from being plain.
    trails: usize,
}

fn compare_columns(name: &str, settings: &Settings, seed: u64, count: u32) -> Counts {
    let mut counts = Counts::default();
    let g = Generator::new(seed, settings.clone()).unwrap();
    // Few random places lie in a chasm, so some of its chunks are visited on purpose.
    let ways = g.rooms([-600; 2], [600; 2]).into_iter();
    let ways = ways.filter_map(|room| room.entrance).take(3);
    let near = ways.flat_map(|[x, _, z]| {
        let [x, z] = [x, z].map(|v| v.div_euclid(16));
        [[0, 0], [2, 0], [-2, 0], [0, 2], [0, -2]].map(|[dx, dz]| [x + dx, z + dz])
    });
    // The same goes for the rock around sealed caverns, from their middle to beyond the trail.
    let sealed = g.rooms([-600; 2], [600; 2]).into_iter();
    let sealed = sealed.filter(|room| room.sealed).take(6).flat_map(|room| {
        let [x, _, z] = room.place.map(|v| v.div_euclid(16));
        [0, 3, 6, 8].map(|away| [x + away, z - away / 2])
    });
    for [x, z] in places(seed, count).chain(near).chain(sealed) {
        let keys: Vec<_> = (-13..=20).map(|y| [x, y, z]).collect();
        let island = g.column(x * 16, z * 16).island;
        for (key, data) in keys.iter().zip(g.chunks(&keys).unwrap()) {
            let computed = g.computed_chunk(*key).unwrap();
            assert_eq!(computed.len(), BYTE_COUNT);
            let given = ChunkData::parse(&data).unwrap();
            let place = format!("{name}, seed {seed}, chunk {key:?}");
            let holds = |id: u16| {
                ChunkData::parse(&computed)
                    .unwrap()
                    .blocks()
                    .any(|b| b == id)
            };
            assert!(given.to_vec() == computed, "{place} differs");
            counts.trails += usize::from(holds(TRAIL) && !holds(0));
            if data.len() != SINGLE_BYTE_COUNT {
                let uniform = computed.as_chunks::<2>().0.windows(2).all(|b| b[0] == b[1]);
                counts.missed += usize::from(uniform);
                continue;
            }
            let id = given.get(0);
            match id {
                0 => counts.air += 1,
                WATER | OTHER_WATER => counts.water += 1,
                ROCK | OTHER_ROCK => counts.rock += 1,
                // The rocks of `worlds::realms`.
                20.. => counts.rock += 1,
                _ => panic!("{place} is filled with {id}"),
            }
            let below = island.is_some_and(|(low, _)| key[1] * 16 < low);
            counts.below_islands += usize::from(id == 0 && below);
            // Asking for single places takes another path through the generator.
            for at in [0, 1234, 2741, 4095] {
                let local = [at % 16, at / 256, at / 16 % 16];
                let p = std::array::from_fn(|i| key[i] * 16 + local[i]);
                assert_eq!(g.voxel(p), id, "{place} at {p:?}");
            }
        }
    }
    counts
}

fn compare_worlds(seeds: &[u64], count: u32) {
    let mut worlds = worlds();
    worlds.push(("woodland", worlds::forest()));
    let mut sum = Counts::default();
    std::thread::scope(|scope| {
        let compare = |(name, settings)| {
            scope.spawn(move || {
                seeds
                    .iter()
                    .map(|seed| compare_columns(name, settings, *seed, count))
                    .collect::<Vec<_>>()
            })
        };
        let threads: Vec<_> = worlds.iter().map(|(n, s)| compare((*n, s))).collect();
        for (thread, (name, _)) in threads.into_iter().zip(&worlds) {
            for counts in thread.join().expect(name) {
                sum.rock += counts.rock;
                sum.water += counts.water;
                sum.air += counts.air;
                sum.below_islands += counts.below_islands;
                sum.missed += counts.missed;
                sum.trails += counts.trails;
            }
        }
    });
    let Counts {
        rock,
        water,
        air,
        below_islands,
        missed,
        trails,
    } = sum;
    println!("plain: {rock} rock, {water} water, {air} air ({below_islands} below islands)");
    println!("computed although they hold one kind of block: {missed}");
    println!("rock with a trail: {trails}");
    assert!(trails > 15);
    assert!(rock > 300 && water > 50 && air > 500 && below_islands > 20);
    assert!(missed * 5 < rock + water + air);
}

#[test]
fn a_plain_chunk_holds_exactly_the_blocks_that_computing_each_one_gives() {
    compare_worlds(&[7, 2026, 90_001], 8);
}

#[test]
fn the_depth_and_height_of_the_usual_world_are_caves_in_rock_and_plain_air() {
    let bare = |settings| Settings {
        islands: None,
        realms: worlds::low().realms,
        ..settings
    };
    let tall = Generator::new(2026, bare(Settings::default())).unwrap();
    let low = Generator::new(2026, bare(worlds::low())).unwrap();
    assert_eq!(tall.bounds(), (-1024, 1023));
    let (mut plain, mut caves) = (0, 0);
    for [x, z] in places(17, 12) {
        let column = |g: &Generator, y| g.computed_chunk([x, y, z]).unwrap();
        for y in [-65, -64, -63, -50, -37, -24, -13] {
            let data = tall.chunk([x, y, z]).unwrap();
            assert!(ChunkData::parse(&data).unwrap().to_vec() == column(&tall, y));
            let count = |id| {
                let blocks = ChunkData::parse(&data).unwrap().blocks();
                blocks.filter(|block| *block == id).count()
            };
            assert_eq!(count(ROCK) + count(0), 4096);
            assert!(y >= -64 || count(ROCK) == 0);
            plain += usize::from(data.len() == SINGLE_BYTE_COUNT);
            caves += usize::from(y >= -64 && count(0) > 0);
        }
        // The land is the same as in a lower world, above the lowest chunk of that one.
        for y in [-11, -5, -1, 0, 1, 4, 13, 15, 19] {
            assert!(column(&tall, y) == column(&low, y), "chunk {x} {y} {z}");
        }
        for y in [20, 41, 63, 64] {
            assert_eq!(tall.chunk([x, y, z]).unwrap(), [0; SINGLE_BYTE_COUNT]);
        }
    }
    assert!(plain > 20 && caves > 10, "{plain} {caves}");
}

#[test]
fn a_cave_that_reaches_only_the_top_of_a_chunk_is_not_missed() {
    let g = Generator::new(2, Settings::default()).unwrap();
    let key = [200, -3, -128];
    let data = g.chunk(key).unwrap();
    let open = |y: i32| (0..256).any(|i| g.voxel([3200 + i % 16, y, -2048 + i / 16]) == 0);
    assert!((-48..-36).all(|y| !open(y)) && (-36..-32).any(open));
    assert!(data == g.computed_chunk(key).unwrap());
}

/// Here the highest column of a chunk decides how high carvers reach.
#[test]
fn a_deep_cave_below_steep_ground_is_not_missed() {
    let mut settings = Settings {
        relief: 192,
        ..Settings::default()
    };
    settings.terrain.roughness = 32.0;
    settings.carvers[0].threshold = 0.55;
    settings.carvers[0].surface_buffer = 32;
    compare_columns("steep", &settings, 7, 16);
}

/// Rifts of slow noise are so wide that some chunks lie at their edge only.
#[test]
fn the_edge_of_a_wide_rift_is_not_missed() {
    let mut settings = Settings::default();
    let rift = &mut settings.carvers[0];
    (rift.kind, rift.threshold) = (1, 0.5);
    rift.field.scale = 1024.0;
    compare_columns("wide rifts", &settings, 7, 24);
}

/// Plants of the ocean take the place of its water, also where an island is made of it.
#[test]
fn an_island_of_water_below_the_sea_is_not_plain_where_plants_grow() {
    let settings = Settings {
        islands: Some(Islands {
            field: Field::new(512.0, 97),
            layers: vec![[-100, 0]],
            thickness: 96,
            relief: 0,
            threshold: 0.5,
        }),
        ..worlds::low()
    };
    let settings = worlds::with(settings, Realm::Skies, |b| b.rock = WATER);
    let settings = worlds::with(settings, Realm::Ocean, |b| {
        b.features = vec![Feature {
            root: 0,
            branch: 0,
            hangs: false,
            kind: 1,
            block: 5,
            accent: 5,
            spacing: 16,
            density: 1.0,
            radius: 16,
            height: 64,
            salt: 7,
            support_depth: 0,
        }];
    });
    compare_columns("islands of water", &settings, 1, 200);
}

#[test]
#[ignore = "the same for far more places; run it with --release after changing the proof"]
fn plain_chunks_are_right_in_many_more_places() {
    compare_worlds(&[1, 2, 3, 5, 8, 13, 21, 34], 150);
}

#[test]
fn a_chunk_is_the_same_alone_and_in_any_batch() {
    for (name, settings) in worlds() {
        let g = Generator::new(41, settings).unwrap();
        for [x, z] in places(3, 2) {
            let keys: Vec<_> = (-13..=20)
                .rev()
                .flat_map(|y| [[x, y, z], [x + 1, y, z]])
                .collect();
            for (key, data) in keys.iter().zip(g.chunks(&keys).unwrap()) {
                assert!(g.chunk(*key).unwrap() == data, "{name}: {key:?}");
            }
        }
    }
}

#[test]
fn a_chunk_beyond_the_world_is_a_single_air_block() {
    let g = Generator::new(1, Settings::default()).unwrap();
    for y in [-65, 64] {
        let data = g.chunk([0, y, 0]).unwrap();
        assert_eq!(data, [0; SINGLE_BYTE_COUNT]);
        assert_eq!(read_block(&data, 15, 15, 15), Ok(0));
    }
}
