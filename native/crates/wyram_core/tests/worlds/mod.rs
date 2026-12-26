//! Worlds shared by the tests that compare two ways to make the same blocks.
#![allow(dead_code)]
use wyram_core::worldgen::{
    Biome, Carver, Cover, Feature, Field, Hall, Islands, Realm, Realms, Rooms, Sealed, Settings,
    Structure, StructurePart, Terrain,
};

pub const ROCK: u16 = 3;
pub const WATER: u16 = 4;
pub const OTHER_ROCK: u16 = 13;
pub const OTHER_WATER: u16 = 14;
pub const BONE: u16 = 9;
/// The underworld, the sea floor and the islands of `realms`.
pub const DEEP_ROCK: u16 = 23;
pub const DEEP_OTHER_ROCK: u16 = 24;
pub const KELP: u16 = 25;
pub const CRYSTAL: u16 = 26;
pub const FALL: u16 = 27;
pub const MIST: u16 = 28;

/// Water that falls from every brook of the islands.
pub fn waterfall() -> Feature {
    Feature {
        kind: 5,
        block: FALL,
        accent: MIST,
        spacing: 64,
        density: 1.0,
        radius: 10,
        height: 40,
        salt: 401,
        support_depth: 0,
        root: 0,
        branch: 0,
        hangs: false,
    }
}

/// `stream` keeps features of the same kind apart.
pub fn feature(kind: u8, stream: u64, support_depth: i32) -> Feature {
    Feature {
        kind,
        block: 5,
        accent: 6,
        spacing: 24,
        density: 0.7,
        radius: 7,
        height: 30,
        salt: 109 + u64::from(kind) * 2 + stream,
        support_depth,
        root: 0,
        branch: 0,
        hangs: false,
    }
}

pub const ROOT: u16 = 71;
pub const BRANCH: u16 = 72;

pub const BLADE: u16 = 73;
pub const CORAL: u16 = 74;

pub fn kelp_forest() -> Settings {
    with(low(), Realm::Ocean, |b| {
        let plant = Feature {
            block: KELP,
            accent: BLADE,
            spacing: 7,
            density: 0.55,
            radius: 3,
            height: 52,
            salt: 701,
            ..feature(6, 0, 0)
        };
        let fan = Feature {
            block: CORAL,
            accent: CORAL,
            height: 5,
            density: 0.65,
            salt: 702,
            ..plant.clone()
        };
        b.features = vec![plant, fan];
    })
}

pub fn forest() -> Settings {
    with(low(), Realm::Surface, |b| {
        b.features = vec![Feature {
            root: ROOT,
            branch: BRANCH,
            density: 1.0,
            spacing: 17,
            height: 22,
            radius: 8,
            ..feature(0, 0, 8)
        }];
    })
}

pub fn boulder() -> Feature {
    feature(1, 0, 24)
}

/// A full biome. The last two populations put a hollow and a high crown
/// across the borders used in the plain-chunk and distant-column comparisons.
fn woodland_structures() -> Vec<Structure> {
    let upright = |low, high, radius, block| StructurePart {
        from: [0.0, low, 0.0],
        to: [0.0, high, 0.0],
        radius: [radius; 2],
        block,
    };
    let mut sites: Vec<_> = (0..4).map(|i| structure(i, 40)).collect();
    for (stream, parts) in [
        (
            4,
            vec![
                upright(-12.0, 90.0, 21.0, BONE),
                upright(-24.0, 120.0, 14.0, 0),
            ],
        ),
        (
            5,
            vec![upright(-8.0, 52.0, 6.0, 5), upright(48.0, 58.0, 19.0, 6)],
        ),
    ] {
        sites.push(Structure {
            parts,
            search: true,
            follow_ground: true,
            wear: 0.0,
            ..structure(stream, 0)
        });
    }
    sites
}

pub fn structure(stream: u64, offset: i32) -> Structure {
    let part = |from, to, radius, block| StructurePart {
        from,
        to,
        radius,
        block,
    };
    Structure {
        alternatives: vec![],
        hall: None,
        burial: None,
        water_depth: None,
        overgrowth: (0.0, 0),
        search: false,
        follow_ground: stream % 2 == 1,
        wear: if stream % 2 == 1 { 0.4 } else { 0.0 },
        spacing: 160,
        density: 1.0,
        salt: 5 + stream,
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

/// The usual world with 512 blocks, low islands and a shallow sea. Tests that visit every block of a
/// column take much longer in taller worlds, and few of them depend on the height.
pub fn low() -> Settings {
    let usual = Settings::default();
    Settings {
        min_y: -192,
        height: 512,
        realms: Realms {
            deepest_sea: -100,
            ..usual.realms
        },
        islands: usual.islands.clone().map(|islands| Islands {
            layers: vec![[184, 256]],
            ..islands
        }),
        ..usual
    }
}

/// Changes the first biome of a realm.
pub fn with(mut settings: Settings, realm: Realm, change: impl FnOnce(&mut Biome)) -> Settings {
    let biome = settings.biomes.iter_mut().find(|b| b.realm == realm);
    change(biome.unwrap());
    settings
}

/// Two biomes in every realm, all with blocks, plants and structures of their own. The
/// roof of the underworld lies high enough for a world of 512 blocks.
pub fn realms() -> Settings {
    let usual = low();
    let biome = |realm, number: u16, near: f64| {
        let first = 40 + 20 * realm as u16 + 10 * number;
        let rock = match (realm, number) {
            (Realm::Underworld, 0) => DEEP_ROCK,
            (Realm::Underworld, _) => DEEP_OTHER_ROCK,
            _ => first + 2,
        };
        let plant = match realm {
            Realm::Ocean => KELP,
            Realm::Underworld => CRYSTAL,
            _ => first + 3,
        };
        Biome {
            realm,
            climate: [near, 1.0 - near, 0.5, 0.5, 0.5, 0.5],
            surface: first,
            soil: first + 1,
            rock,
            water: WATER,
            elevation_offset: 0,
            mesas: None,
            bands: vec![],
            grove: None,
            features: vec![Feature {
                block: plant,
                accent: plant,
                salt: 200 + u64::from(number),
                spacing: 16,
                ..feature(1, 0, 0)
            }],
            structures: vec![],
            rooms: None,
            cover: vec![],
        }
    };
    Settings {
        blend: 0.05,
        borders: Some(Field::new(96.0, 211)),
        realms: Realms {
            deepest_sea: -70,
            underworld: [-190, -40],
            ..Realms::default()
        },
        carvers: vec![carver(0, 0.62, 8), carver(1, 0.9, 0)],
        islands: usual.islands.clone().map(|islands| Islands {
            threshold: 0.5,
            ..islands
        }),
        biomes: Realm::ALL
            .into_iter()
            .flat_map(|realm| [biome(realm, 0, 0.45), biome(realm, 1, 0.55)])
            .collect(),
        ..usual
    }
}

/// Rooms with everything that they can have.
pub fn rooms() -> Rooms {
    Rooms {
        density: 0.8,
        radius: [16, 48],
        height: [14, 60],
        passages: 0.6,
        ramps: 0.5,
        entrances: 0.4,
        sealed: None,
    }
}

pub const CEILING: u16 = 27;
pub const FLOOR: u16 = 28;

fn cover(ceiling: bool, threshold: f64, depth: i32) -> Cover {
    Cover {
        ceiling,
        block: if ceiling { CEILING } else { FLOOR },
        field: Field {
            scale: 16.0,
            octaves: 2,
            salt: 83,
        },
        threshold,
        depth,
    }
}

/// The usual world with rooms in the underworld and ways down to them. Its rock, its cover
/// and its plants are found nowhere else.
pub fn caverns() -> Settings {
    let mut settings = Settings::default();
    settings.carvers[0].min_y = -96;
    caverns_in(settings)
}

fn caverns_in(settings: Settings) -> Settings {
    with(settings, Realm::Underworld, |b| {
        // As in the crystal dark of the game, where large ones could stand in the way.
        let crystal = |stream, kind, [spacing, radius, height]: [i32; 3], density, hangs| Feature {
            block: CRYSTAL,
            accent: CRYSTAL,
            spacing,
            density,
            radius,
            height,
            hangs,
            ..feature(kind, stream, 0)
        };
        b.rock = DEEP_ROCK;
        b.rooms = Some(rooms());
        b.features = vec![
            crystal(0, 4, [40, 7, 21], 0.7, false),
            crystal(1, 4, [40, 5, 15], 0.6, true),
            crystal(2, 4, [18, 3, 8], 0.65, false),
            crystal(13, 2, [24, 3, 12], 0.6, false),
            crystal(14, 2, [20, 3, 16], 0.7, true),
        ];
        b.cover = vec![cover(false, 0.55, 1), cover(true, 0.5, 2)];
    })
}

pub fn mesas() -> Settings {
    with(low(), Realm::Surface, |land| {
        land.mesas = Some((Field::new(112.0, 201), 96));
        land.bands = vec![(-16, 32), (0, ROCK), (32, 30), (45, 31), (50, 30), (89, 32)];
    })
}

/// Worlds that differ in everything that can disturb a plain chunk.
pub fn worlds() -> Vec<(&'static str, Settings)> {
    let usual = low();
    let biome = usual.biomes[0].clone();
    let others = &usual.biomes[1..];
    let land = |biomes: Vec<Biome>| [&biomes, others].concat();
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
        ("banded mesas", mesas()),
        (
            "low islands and plants",
            Settings {
                islands: Some(Islands {
                    layers: vec![[30, 152]],
                    thickness: 90,
                    ..islands.clone()
                }),
                ..with(
                    with(usual.clone(), Realm::Surface, |b| {
                        b.features = vec![feature(0, 0, 24), feature(2, 0, 0)];
                    }),
                    Realm::Skies,
                    |b| b.features = vec![feature(1, 1, 24), waterfall()],
                )
            },
        ),
        (
            "biomes",
            Settings {
                biomes: land(vec![biome.clone(), second.clone()]),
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
                    layers: vec![[0, 72]],
                    ..islands
                }),
                ..usual.clone()
            },
        ),
        (
            "structures",
            Settings {
                carvers: vec![carver(0, 0.8, 32)],
                ..[
                    (Realm::Surface, structure(0, -70)),
                    (Realm::Skies, structure(1, 20)),
                    (Realm::Ocean, structure(2, -4)),
                ]
                .into_iter()
                .fold(usual.clone(), |settings, (realm, structure)| {
                    with(settings, realm, |b| b.structures = vec![structure])
                })
            },
        ),
        (
            "only a surface",
            Settings {
                biomes: vec![biome.clone(), second.clone()],
                borders,
                ..usual.clone()
            },
        ),
        ("realms", realms()),
        (
            "realms with structures and shafts",
            Settings {
                carvers: vec![carver(1, 0.7, 0), carver(0, 0.62, 0)],
                borders: None,
                ..Realm::ALL.into_iter().fold(realms(), |settings, realm| {
                    with(settings, realm, |b| {
                        b.structures = vec![structure(realm as u64, -20)];
                    })
                })
            },
        ),
        (
            "rooms below a low roof",
            Settings {
                realms: Realms {
                    underworld: [-190, -10],
                    ..usual.realms
                },
                ..caverns_in(usual.clone())
            },
        ),
        (
            "chasms through banded mesas",
            with(
                Settings {
                    realms: Realms {
                        underworld: [-190, -30],
                        ..usual.realms
                    },
                    carvers: vec![],
                    ..caverns_in(mesas())
                },
                Realm::Underworld,
                |b| {
                    b.rooms = Some(Rooms {
                        density: 1.0,
                        entrances: 1.0,
                        ..rooms()
                    })
                },
            ),
        ),
        (
            "sealed caverns and their trails",
            Settings {
                realms: Realms {
                    underworld: [-190, -10],
                    ..usual.realms
                },
                carvers: vec![carver(1, 0.9, 0)],
                ..with_rooms(caverns_in(usual.clone()), |rooms| {
                    rooms.entrances = 0.1;
                    rooms.sealed = Some(sealed());
                })
            },
        ),
        (
            "remains in halls and in rock",
            with(
                Settings {
                    realms: Realms {
                        underworld: [-190, -10],
                        ..usual.realms
                    },
                    carvers: vec![carver(0, 0.62, 0)],
                    ..with_rooms(caverns_in(usual.clone()), |rooms| {
                        rooms.sealed = Some(sealed());
                    })
                },
                Realm::Underworld,
                |b| {
                    b.structures = vec![Structure {
                        hall: Some(Hall {
                            open: 0.5,
                            partly: 0.3,
                            margin: [6, 30],
                            headroom: [6, 20],
                        }),
                        ..structure(2, -3)
                    }];
                },
            ),
        ),
        (
            "everything",
            Settings {
                borders: None,
                carvers: vec![carver(1, 0.9, 4), carver(0, 0.7, 8)],
                biomes: land(vec![
                    Biome {
                        features: vec![feature(0, 0, 24)],
                        structures: woodland_structures(),
                        ..biome
                    },
                    Biome {
                        features: vec![feature(1, 0, 64)],
                        water: 0,
                        ..second
                    },
                ]),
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

pub const TRAIL: u16 = 29;
pub const SHARD: u16 = 33;

/// Sealed caverns with everything that they can have.
pub fn sealed() -> Sealed {
    Sealed {
        distance: 160,
        trail: TRAIL,
        reach: 60,
        salt: 601,
        features: vec![],
    }
}

/// Changes the rooms of the underworld.
pub fn with_rooms(settings: Settings, change: impl FnOnce(&mut Rooms)) -> Settings {
    with(settings, Realm::Underworld, |b| {
        change(b.rooms.as_mut().unwrap());
    })
}

/// `caverns`, some of them sealed.
pub fn sealed_caverns() -> Settings {
    with_rooms(caverns(), |rooms| rooms.sealed = Some(sealed()))
}

/// All that could open a sealed cavern, as often as it can be: ways everywhere, caves and
/// rifts through all of the rock, and a sea floor that falls away from one block to the next.
pub fn restless_caverns() -> Settings {
    let mut settings = with_rooms(sealed_caverns(), |rooms| {
        rooms.density = 1.0;
        rooms.passages = 1.0;
        rooms.ramps = 1.0;
        rooms.entrances = 0.5;
    });
    settings.caverns.as_mut().unwrap().closed = 0.0;
    settings.carvers = vec![
        Carver {
            min_y: -1024,
            max_y: 500,
            ..carver(0, 0.6, 0)
        },
        Carver {
            min_y: -1024,
            max_y: 500,
            ..carver(1, 0.5, 0)
        },
    ];
    settings.relief = 192;
    settings.terrain = Terrain {
        roughness: 32.0,
        valley_depth: 64.0,
        ..Terrain::default()
    };
    for field in &mut settings.fields[..3] {
        field.scale = 16.0;
        field.octaves = 5;
    }
    settings
}
