//! Each realm picks its own biome for a place, and changes nothing in the others.
mod worlds;
use std::{collections::HashSet, rc::Rc};
use worlds::{CRYSTAL, DEEP_OTHER_ROCK, DEEP_ROCK, KELP, WATER, places, realms};
use wyram_core::{
    ChunkData,
    worldgen::{Column, Cover, Field, Generator, Islands, Realm, Realms, Rooms, Settings},
};

/// The blocks of a chunk column, from the lowest one up, with the place of each.
fn blocks(g: &Generator, [cx, cz]: [i32; 2]) -> Vec<([i32; 3], u16)> {
    let (low, high) = g.bounds();
    let keys: Vec<_> = (low / 16..=high / 16).map(|y| [cx, y, cz]).collect();
    let chunks = g.chunks(&keys).unwrap();
    let place = |key: &[i32; 3], i: i32| {
        let local = [i % 16, i / 256, i / 16 % 16];
        std::array::from_fn(|axis| key[axis] * 16 + local[axis])
    };
    keys.iter()
        .zip(&chunks)
        .flat_map(|(key, data)| {
            let blocks = ChunkData::parse(data).unwrap().to_vec();
            let ids: Vec<_> = blocks.as_chunks::<2>().0.to_vec();
            (0..)
                .zip(ids)
                .map(|(i, id)| (place(key, i), u16::from_le_bytes(id)))
        })
        .collect()
}

/// The columns of a chunk column, found by the place of a block.
fn columns(g: &Generator, [cx, cz]: [i32; 2]) -> impl Fn([i32; 3]) -> Rc<Column> {
    let columns: Vec<_> = (0..256)
        .map(|i| Rc::new(g.column(cx * 16 + i % 16, cz * 16 + i / 16)))
        .collect();
    move |[x, _, z]| columns[(z.rem_euclid(16) * 16 + x.rem_euclid(16)) as usize].clone()
}

/// The realm that a place belongs to. The air above the land belongs to the skies from
/// halfway up to the islands, because plants grow into it from both sides.
fn realm_at(column: &Column, y: i32) -> Realm {
    if column.underworld.is_some_and(|(roof, _)| y <= roof) {
        Realm::Underworld
    } else if y >= 160 {
        Realm::Skies
    } else if column.sea.is_some() && y <= 0 {
        Realm::Ocean
    } else {
        Realm::Surface
    }
}

/// Rooms, passages, ramps and cover in both biomes of the underworld. Only entrances may
/// open the ground above, so there are none.
fn realms_with_rooms() -> Settings {
    let mut settings = realms();
    // Room for two levels, one of them below nearly all land.
    (settings.min_y, settings.height) = (-320, 640);
    settings.realms.underworld = [-310, -30];
    // Plants on the highest land stay below the skies, see `realm_at`.
    settings.realms.highest_land = 90;
    for b in &mut settings.biomes[4..6] {
        b.rooms = Some(Rooms {
            entrances: 0.0,
            ..worlds::rooms()
        });
        b.cover = [false, true]
            .map(|ceiling| Cover {
                ceiling,
                block: b.rock + 1,
                field: Field::new(16.0, 83),
                threshold: 0.5,
                depth: 2,
            })
            .into();
    }
    settings
}

#[test]
fn changing_the_biomes_of_one_realm_leaves_the_blocks_of_the_others() {
    changes_stay_in_their_realm(realms, places(5, 12));
}

#[test]
fn only_entrances_let_the_biomes_of_one_realm_open_another() {
    // Where rooms lie, and where ways down would begin if there were any.
    let mut opened = realms_with_rooms();
    for b in &mut opened.biomes[4..6] {
        b.rooms.as_mut().unwrap().entrances = 1.0;
    }
    let rooms = Generator::new(2026, opened)
        .unwrap()
        .rooms([-3000, -3000], [3000, 3000]);
    let entrances: Vec<_> = rooms.iter().filter_map(|room| room.entrance).collect();
    let found = [rooms.len(), entrances.len()];
    assert!(found[0] > 20 && found[1] > 8, "{found:?}");
    let middles = rooms
        .iter()
        .map(|room| room.place)
        .step_by(rooms.len() / 10);
    let places = middles.chain(entrances.into_iter().take(8));
    let places = places.map(|[x, _, z]| [x.div_euclid(16), z.div_euclid(16)]);
    changes_stay_in_their_realm(realms_with_rooms, places);
}

fn changes_stay_in_their_realm(realms: fn() -> Settings, places: impl Iterator<Item = [i32; 2]>) {
    let before = Generator::new(2026, realms()).unwrap();
    let before = &before;
    let old: Vec<_> = places.map(|at| (at, blocks(before, at))).collect();
    let compare = &|changed: Realm| {
        let mut settings = realms();
        let mut third = settings.biomes[2 * changed as usize].clone();
        third.climate[1] = 0.2;
        settings.biomes.push(third);
        for b in settings.biomes.iter_mut().filter(|b| b.realm == changed) {
            (b.surface, b.soil, b.rock) = (b.surface + 100, b.soil + 100, b.rock + 100);
            (b.features[0].block, b.features[0].accent) = (150, 150);
            (b.features[0].height, b.features[0].density) = (50, 1.0);
            b.climate[0] = 1.0 - b.climate[0];
            if let Some(rooms) = &mut b.rooms {
                (rooms.density, rooms.passages, rooms.ramps) = (1.0, 1.0, 1.0);
                (rooms.radius, rooms.height) = ([40, 48], [40, 60]);
            }
            if matches!(changed, Realm::Surface | Realm::Ocean) {
                b.elevation_offset = if b.surface % 20 == 0 { 60 } else { -60 };
            }
        }
        let after = Generator::new(2026, settings).unwrap();
        let mut differences = 0;
        for (at, old) in &old {
            let column = columns(before, *at);
            for ((p, old), (_, new)) in old.iter().zip(blocks(&after, *at)) {
                if *old == new {
                    continue;
                }
                let realm = realm_at(&column(*p), p[1]);
                assert_eq!(realm, changed, "{changed:?} changed {p:?}: {old} to {new}");
                differences += 1;
            }
        }
        assert!(differences > 1000, "{changed:?}: {differences}");
    };
    std::thread::scope(|scope| {
        for changed in Realm::ALL {
            scope.spawn(move || compare(changed));
        }
    });
}

#[test]
fn every_biome_of_a_realm_meets_every_biome_of_the_others() {
    let g = Generator::new(2026, realms()).unwrap();
    let mut met = HashSet::new();
    for (x, z) in (-48..48).flat_map(|x| (-48..48).map(move |z| (x * 64, z * 64))) {
        let c = g.column(x, z);
        let (_, deep) = c.underworld.unwrap();
        met.insert((c.land, deep));
        met.extend(c.skies.map(|skies| (c.land, skies)));
        met.extend(c.skies.map(|skies| (deep, skies)));
        let biome = |index: usize| &g.settings().biomes[index];
        let land = if c.sea.is_some() {
            Realm::Ocean
        } else {
            Realm::Surface
        };
        assert_eq!(biome(c.land).realm, land);
        assert_eq!(c.sea.is_some(), c.height < 0);
        assert_eq!(biome(deep).realm, Realm::Underworld);
        assert_eq!(c.skies.is_some(), c.island.is_some());
    }
    // Four of the land and two below, four and two above, two below and two above.
    assert_eq!(met.len(), 8 + 8 + 4);
}

#[test]
fn plants_of_each_realm_grow_there_and_nowhere_else() {
    let g = Generator::new(2026, realms()).unwrap();
    let mut grown = [0; 4];
    for at in places(5, 30) {
        let columns = columns(&g, at);
        for (p, id) in blocks(&g, at) {
            let column = columns(p);
            match id {
                KELP => {
                    grown[1] += 1;
                    assert!(column.sea.is_some() && column.height < p[1] && p[1] <= 0);
                }
                CRYSTAL => {
                    grown[2] += 1;
                    assert!(p[1] <= column.underworld.unwrap().0);
                }
                43 | 53 => {
                    grown[0] += 1;
                    // Rifts open the land below its top, and plants fill them.
                    assert!(p[1] > 0 && p[1] < 160);
                }
                103 | 113 => {
                    grown[3] += 1;
                    assert!(p[1] > 200, "{p:?}");
                }
                _ => {}
            }
        }
    }
    assert!(grown.iter().all(|count| *count > 200), "{grown:?}");
}

#[test]
fn plants_of_the_underworld_stand_on_the_floor_of_a_cave() {
    let g = Generator::new(2026, realms()).unwrap();
    let mut floors = 0;
    for at in places(23, 30) {
        for (p, id) in blocks(&g, at).into_iter().filter(|(_, id)| *id == CRYSTAL) {
            let below = g.voxel([p[0], p[1] - 1, p[2]]);
            floors += usize::from(below == DEEP_ROCK || below == DEEP_OTHER_ROCK);
            assert_eq!(g.voxel(p), id);
        }
    }
    assert!(floors > 50, "{floors}");
}

/// The usual world, whose underworld has a rock that no other realm has.
fn usual() -> Settings {
    let mut settings = Settings::default();
    settings.biomes[2].rock = DEEP_ROCK;
    settings
}

#[test]
fn the_realms_of_the_usual_world_lie_at_their_heights() {
    let g = Generator::new(2026, usual()).unwrap();
    let (mut deepest, mut islands) = (0, 0);
    for (x, z) in (-64..64).flat_map(|x| (-64..64).map(move |z| (x * 96, z * 96))) {
        let c = g.column(x, z);
        assert!((-300..=500).contains(&c.height), "{}", c.height);
        deepest = deepest.min(c.height);
        // The underworld lies below everything, deeper where the sea is deep.
        let (roof, _) = c.underworld.expect("no underworld");
        assert!((-412..=-100).contains(&roof), "{roof}");
        assert!(roof <= c.height - 32);
        if let Some((bottom, top)) = c.island {
            islands += 1;
            assert!(bottom >= 500 && top <= 1000);
        }
        if (x / 96 + z / 96) % 16 == 0 {
            for y in [-1024, roof] {
                assert!([0, DEEP_ROCK].contains(&g.voxel([x, y, z])));
            }
            assert_ne!(g.voxel([x, roof + 1, z]), DEEP_ROCK);
        }
    }
    assert!(deepest < -250 && islands > 100, "{deepest} {islands}");
}

#[test]
fn the_heights_of_the_realms_are_settings() {
    let lowered = Settings {
        realms: Realms {
            highest_land: 30,
            deepest_sea: -40,
            underworld: [-900, -200],
            skies: [300, 400],
        },
        ..usual()
    };
    let g = Generator::new(2026, lowered.clone()).unwrap();
    let usual = Generator::new(2026, usual()).unwrap();
    let mut heights = HashSet::new();
    for (x, z) in (-32..32).flat_map(|x| (-32..32).map(move |z| (x * 128, z * 128))) {
        let c = g.column(x, z);
        heights.insert(c.height);
        assert!((-216..=-200).contains(&c.underworld.unwrap().0));
        // The shore lies where it always does.
        assert_eq!(c.sea.is_some(), usual.column(x, z).sea.is_some());
    }
    assert_eq!(heights.iter().min(), Some(&-40));
    assert_eq!(heights.iter().max(), Some(&30));
    assert!(g.air([0, 300, 0])[3] == 1.0 && usual.air([0, 300, 0])[3] == 0.0);

    let reject = |change: fn(&mut Realms)| {
        let mut settings = lowered.clone();
        change(&mut settings.realms);
        assert!(Generator::new(1, settings).is_err());
    };
    reject(|r| r.highest_land = 0);
    reject(|r| r.deepest_sea = 0);
    reject(|r| r.underworld = [-200, -200]);
    reject(|r| r.underworld = [-200, 0]);
    reject(|r| r.skies = [0, 100]);
    reject(|r| r.skies = [i32::MIN, i32::MAX]);
}

#[test]
fn the_air_changes_smoothly_and_belongs_to_one_realm_in_its_middle() {
    let g = Generator::new(2026, Settings::default()).unwrap();
    let find = |sea| {
        let mut all = (-64..64).flat_map(|x| (-64..64).map(move |z| (x * 64, z * 64)));
        let deep = |h: i32| if sea { h < -100 } else { h > 20 };
        all.find(|(x, z)| deep(g.column(*x, *z).height)).unwrap()
    };
    for (sea, middle) in [(false, [1.0, 0.0, 0.0, 0.0]), (true, [0.0, 1.0, 0.0, 0.0])] {
        let (x, z) = find(sea);
        let air = |y| g.air([x, y, z]);
        assert_eq!(air(30), middle);
        assert_eq!(air(500), [0.0, 0.0, 0.0, 1.0]);
        assert_eq!(air(-600), [0.0, 0.0, 1.0, 0.0]);
        for y in -1024..1023 {
            let (here, above) = (air(y), air(y + 1));
            assert!((here.iter().sum::<f64>() - 1.0).abs() < 1e-12);
            let step = here.iter().zip(&above).map(|(a, b)| (a - b).abs());
            assert!(step.fold(0.0, f64::max) < 0.05, "jump at {y}");
        }
    }
    // Along the ground, from land to sea and between the biomes of each realm.
    let g = Generator::new(2026, realms()).unwrap();
    let mut mixed = [0; 4];
    for x in -4000..4000 {
        let (here, next) = (g.air([x, 0, 640]), g.air([x + 1, 0, 640]));
        let step = here.iter().zip(&next).map(|(a, b)| (a - b).abs());
        assert!(step.fold(0.0, f64::max) < 0.25, "jump at {x}");
        let shares = [here[0] + here[1], here[2] + here[3]];
        mixed[0] += usize::from(shares.iter().all(|share| *share > 0.1));
        for (realm, y) in [(0, 0), (2, -120), (3, 500)] {
            let air = g.air([x, y, 640]);
            let pair = &air[realm * 2..realm * 2 + 2];
            mixed[realm] += usize::from(pair.iter().all(|share| *share > 0.2));
        }
    }
    assert!(mixed[0] > 10 && mixed[2] > 10 && mixed[3] > 10, "{mixed:?}");
}

/// Carvers stay away from the top of the ground, which biomes lift or lower. The
/// underworld lies so deep that this never reaches it.
#[test]
fn caves_near_the_roof_of_the_underworld_do_not_depend_on_the_sea_floor() {
    let with_floor = |elevation_offset| {
        let mut settings = usual();
        settings.biomes[1].elevation_offset = elevation_offset;
        settings.carvers[0].threshold = 0.5;
        settings.carvers[0].surface_buffer = 32;
        Generator::new(2026, settings).unwrap()
    };
    let (lifted, lowered) = (with_floor(64), with_floor(-64));
    let mut caves = 0;
    for (x, z) in (-64..64).flat_map(|x| (-64..64).map(move |z| (x * 96, z * 96))) {
        let (high, low) = (lifted.column(x, z), lowered.column(x, z));
        if high.height > -200 {
            continue;
        }
        let (roof, _) = high.underworld.unwrap();
        assert_eq!(Some(roof), low.underworld.map(|(roof, _)| roof));
        assert!(high.height > low.height + 40);
        for y in roof - 24..=roof {
            let id = lifted.voxel([x, y, z]);
            assert_eq!(id, lowered.voxel([x, y, z]), "{x} {y} {z}");
            caves += usize::from(id == 0);
        }
    }
    assert!(caves > 200, "{caves}");
}

/// Cover looks a few blocks above the roof for caves, which stay away from the sea floor.
/// Only a very deep sea and a high roof bring them this close together.
#[test]
fn cover_below_the_roof_of_the_underworld_does_not_depend_on_the_sea_floor() {
    let with_floor = |elevation_offset| {
        let mut settings = usual();
        (settings.min_y, settings.height) = (-2032, 2048);
        settings.sea_level = 0;
        settings.realms.deepest_sea = -1900;
        settings.realms.underworld[0] = -2032;
        // One octave makes the roof reach its highest place more often.
        settings.fields[5].octaves = 1;
        settings.islands = None;
        settings.biomes[1].elevation_offset = elevation_offset;
        settings.biomes[2].cover = vec![Cover {
            ceiling: false,
            block: 90,
            field: Field::new(32.0, 73),
            threshold: 0.0,
            depth: 4,
        }];
        let cave = &mut settings.carvers[0];
        (cave.min_y, cave.max_y) = (-2032, 0);
        (cave.threshold, cave.surface_buffer) = (0.5, 32);
        cave.field = Field::new(16.0, 71);
        Generator::new(2026, settings).unwrap()
    };
    let (lifted, lowered) = (with_floor(64), with_floor(-64));
    let mut covered = 0;
    for (x, z) in (-200..200).flat_map(|x| (-200..200).map(move |z| (x * 48, z * 48))) {
        let low = lowered.column(x, z);
        let Some((roof, _)) = low.underworld else {
            continue;
        };
        if roof < low.height - 37 {
            continue;
        }
        for y in roof - 3..=roof {
            let id = lowered.voxel([x, y, z]);
            assert_eq!(id, lifted.voxel([x, y, z]), "{x} {y} {z}, roof {roof}");
            covered += usize::from(id == 90);
        }
    }
    assert!(covered > 100, "{covered}");
}

/// Where the land is high, these skies begin right above the underworld.
#[test]
fn the_air_is_shared_out_where_the_underworld_meets_the_skies() {
    let mut settings = realms();
    settings.realms.highest_land = 500;
    settings.realms.underworld = [-190, -1];
    settings.realms.skies = [4, 400];
    let g = Generator::new(2026, settings).unwrap();
    let mut meetings = 0;
    for (x, z) in (-24..24).flat_map(|x| (-24..24).map(move |z| (x * 96, z * 96))) {
        for y in (-70..10).step_by(5) {
            let air = g.air([x, y, z]);
            assert!(
                air.iter().all(|share| *share >= 0.0),
                "{x} {y} {z}: {air:?}"
            );
            assert!((air.iter().sum::<f64>() - 1.0).abs() < 1e-12);
            let (deep, high) = (air[4] + air[5], air[6] + air[7]);
            meetings += usize::from(deep > 0.1 && high > 0.1);
        }
    }
    assert!(meetings > 20, "{meetings}");
}

#[test]
fn the_player_starts_on_dry_land_in_any_biome_of_the_surface() {
    let mut started = [0; 2];
    for seed in 0..40 {
        let g = Generator::new(seed, realms()).unwrap();
        let [x, y, z] = g.spawn();
        let c = g.column(x, z);
        assert!(
            c.sea.is_none() && c.height > 0 && y > c.height,
            "seed {seed}"
        );
        started[c.land] += 1;
    }
    assert!(started.iter().all(|count| *count > 5), "{started:?}");
}

#[test]
fn a_realm_without_biomes_leaves_its_place_to_the_surface() {
    let mut settings = usual();
    settings.biomes.truncate(1);
    settings.islands = settings.islands.map(|i| Islands {
        threshold: 0.5,
        ..i
    });
    let alone = Generator::new(2026, settings.clone()).unwrap();
    let usual = Generator::new(2026, usual()).unwrap();
    for (x, z) in (-24..24).flat_map(|x| (-24..24).map(move |z| (x * 128, z * 128))) {
        let c = alone.column(x, z);
        assert_eq!(
            (c.land, c.sea, c.underworld, c.island),
            (0, None, None, None)
        );
        assert_eq!(c.height, usual.column(x, z).height);
        assert_eq!(alone.air([x, 700, z]), [1.0]);
        assert_eq!(alone.air([x, -700, z]), [1.0]);
        if c.height < 0 {
            // Soil covers the ground under water, and grass only dry land.
            assert_eq!(alone.voxel([x, c.height, z]), 2);
            assert_eq!(alone.voxel([x, 0, z]), WATER);
        }
    }
    settings.biomes[0].realm = Realm::Ocean;
    assert!(
        Generator::new(1, settings).is_err(),
        "nobody can start in the sea"
    );
}
