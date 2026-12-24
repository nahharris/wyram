//! Chunks that hold one kind of block are recognized before their blocks are computed.
use wyram_core::{
    BYTE_COUNT, ChunkData, SINGLE_BYTE_COUNT, read_block,
    worldgen::{
        Biome, Carver, Feature, Field, Generator, Islands, Settings, Structure, StructurePart,
    },
};

const ROCK: u16 = 3;
const WATER: u16 = 4;
const OTHER_ROCK: u16 = 13;
const OTHER_WATER: u16 = 14;
const BONE: u16 = 9;

fn feature(kind: u8, domain: u8, support_depth: i32) -> Feature {
    Feature {
        kind,
        block: 5,
        accent: 6,
        spacing: 24,
        density: 0.7,
        radius: 7,
        height: 30,
        salt: 109 + u64::from(kind) * 2 + u64::from(domain),
        domain,
        support_depth,
    }
}

fn structure(domain: u8, offset: i32) -> Structure {
    let part = |from, to, radius, block| StructurePart {
        from,
        to,
        radius,
        block,
    };
    Structure {
        spacing: 160,
        density: 1.0,
        salt: 5 + u64::from(domain),
        domain,
        offset,
        scale: [0.7, 1.3],
        max_slope: 1.0,
        parts: vec![
            part([-60.0, 12.0, 0.0], [60.0, 20.0, 0.0], [6.0, 2.0], BONE),
            part([0.0, 12.0, -30.0], [0.0, 18.0, 30.0], [3.0, 1.0], BONE),
            part([-20.0, 14.0, 0.0], [20.0, 16.0, 0.0], [2.0, 2.0], 0),
        ],
    }
}

fn carver(kind: u8, threshold: f64, surface_buffer: i32) -> Carver {
    Carver {
        kind,
        field: Field {
            scale: 40.0,
            octaves: 2,
            salt: 71 + u64::from(kind),
        },
        threshold,
        min_y: -181,
        max_y: 170,
        surface_buffer,
    }
}

/// Worlds that differ in everything that can disturb a plain chunk.
fn worlds() -> Vec<(&'static str, Settings)> {
    let usual = Settings::default();
    let biome = usual.biomes[0].clone();
    let islands = Islands {
        threshold: 0.5,
        ..usual.islands.clone().unwrap()
    };
    let second = Biome {
        climate: [0.4, 0.6, 0.5, 0.5, 0.45, 0.5],
        surface: 11,
        soil: 12,
        rock: OTHER_ROCK,
        water: OTHER_WATER,
        elevation_offset: 24,
        ..biome.clone()
    };
    let borders = Some(Field::new(96.0, 211));
    vec![
        ("usual", usual.clone()),
        (
            "low islands and plants",
            Settings {
                islands: Some(Islands {
                    base_y: 120,
                    thickness: 90,
                    ..islands.clone()
                }),
                biomes: vec![Biome {
                    features: vec![feature(0, 0, 24), feature(1, 1, 24), feature(2, 0, 0)],
                    ..biome.clone()
                }],
                ..usual.clone()
            },
        ),
        (
            "biomes",
            Settings {
                biomes: vec![biome.clone(), second.clone()],
                borders,
                ..usual.clone()
            },
        ),
        (
            "caves and rifts up to the surface",
            Settings {
                carvers: vec![carver(0, 0.62, 0), carver(1, 0.6, 0)],
                islands: Some(islands),
                ..usual.clone()
            },
        ),
        (
            "structures",
            Settings {
                carvers: vec![carver(0, 0.8, 32)],
                biomes: vec![Biome {
                    structures: vec![structure(0, -70), structure(1, 20), structure(2, -4)],
                    ..biome.clone()
                }],
                ..usual.clone()
            },
        ),
        (
            "everything",
            Settings {
                borders: None,
                carvers: vec![carver(1, 0.9, 4), carver(0, 0.7, 8)],
                biomes: vec![
                    Biome {
                        features: vec![feature(0, 0, 24)],
                        structures: vec![structure(0, 40)],
                        ..biome
                    },
                    Biome {
                        features: vec![feature(1, 0, 64)],
                        water: 0,
                        ..second
                    },
                ],
                ..usual
            },
        ),
    ]
}

/// The same chunks in every run, spread over the world.
fn places(seed: u64, count: u32) -> impl Iterator<Item = [i32; 2]> {
    let mut state = seed;
    let mut next = move || {
        state = state
            .wrapping_mul(6_364_136_223_846_793_005)
            .wrapping_add(1_442_695_040_888_963_407);
        ((state >> 40) % 512) as i32 - 256
    };
    (0..count).map(move |_| [next(), next()])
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
}

fn compare_columns(name: &str, settings: &Settings, seed: u64, count: u32) -> Counts {
    let mut counts = Counts::default();
    let g = Generator::new(seed, settings.clone()).unwrap();
    for [x, z] in places(seed, count) {
        let keys: Vec<_> = (-13..=20).map(|y| [x, y, z]).collect();
        let island = g.column(x * 16, z * 16).island;
        for (key, data) in keys.iter().zip(g.chunks(&keys).unwrap()) {
            let computed = g.computed_chunk(*key).unwrap();
            assert_eq!(computed.len(), BYTE_COUNT);
            let given = ChunkData::parse(&data).unwrap();
            let place = format!("{name}, seed {seed}, chunk {key:?}");
            assert!(given.to_vec() == computed, "{place} differs");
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
    let worlds = worlds();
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
            }
        }
    });
    let Counts {
        rock,
        water,
        air,
        below_islands,
        missed,
    } = sum;
    println!("plain: {rock} rock, {water} water, {air} air ({below_islands} below islands)");
    println!("computed although they hold one kind of block: {missed}");
    assert!(rock > 300 && water > 50 && air > 500 && below_islands > 20);
    assert!(missed * 5 < rock + water + air);
}

#[test]
fn a_plain_chunk_holds_exactly_the_blocks_that_computing_each_one_gives() {
    compare_worlds(&[7, 2026, 90_001], 8);
}

#[test]
fn a_cave_that_reaches_only_the_top_of_a_chunk_is_not_missed() {
    let g = Generator::new(2, Settings::default()).unwrap();
    let key = [217, -3, -173];
    let data = g.chunk(key).unwrap();
    let open = |y: i32| (0..256).any(|i| g.voxel([3472 + i % 16, y, -2768 + i / 16]) == 0);
    assert!((-48..-36).all(|y| !open(y)) && (-36..-32).any(open));
    assert!(data == g.computed_chunk(key).unwrap());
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
    for y in [-13, 20] {
        let data = g.chunk([0, y, 0]).unwrap();
        assert_eq!(data, [0; SINGLE_BYTE_COUNT]);
        assert_eq!(read_block(&data, 15, 15, 15), Ok(0));
    }
}
