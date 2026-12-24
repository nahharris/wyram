//! Worlds shared by the tests that compare two ways to make the same blocks.
#![allow(dead_code)]
use wyram_core::worldgen::{
    Biome, Carver, Feature, Field, Islands, Settings, Structure, StructurePart,
};

pub const ROCK: u16 = 3;
pub const WATER: u16 = 4;
pub const OTHER_ROCK: u16 = 13;
pub const OTHER_WATER: u16 = 14;
pub const BONE: u16 = 9;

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

/// The usual world with 512 blocks. Tests that visit every block of a column take much
/// longer in taller worlds, and few of them depend on the height.
pub fn low() -> Settings {
    Settings {
        min_y: -192,
        height: 512,
        ..Settings::default()
    }
}

/// Worlds that differ in everything that can disturb a plain chunk.
pub fn worlds() -> Vec<(&'static str, Settings)> {
    let usual = low();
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
                islands: Some(islands.clone()),
                ..usual.clone()
            },
        ),
        (
            "caves and rifts through low islands",
            Settings {
                carvers: vec![carver(1, 0.6, 0), carver(0, 0.62, 0)],
                islands: Some(Islands {
                    base_y: 40,
                    ..islands
                }),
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
pub fn places(seed: u64, count: u32) -> impl Iterator<Item = [i32; 2]> {
    let mut state = seed;
    let mut next = move || {
        state = state
            .wrapping_mul(6_364_136_223_846_793_005)
            .wrapping_add(1_442_695_040_888_963_407);
        ((state >> 40) % 512) as i32 - 256
    };
    (0..count).map(move |_| [next(), next()])
}
