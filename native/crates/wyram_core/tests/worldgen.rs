use wyram_core::{
    read_block,
    worldgen::{Generator, Settings, TILE_CELLS, TileColumns},
};

#[test]
fn the_usual_world_reaches_from_minus_1024_to_1023() {
    let generator = Generator::new(2026, Settings::default()).unwrap();
    assert_eq!(generator.bounds(), (-1024, 1023));
    for cy in [-65, 64] {
        assert_eq!(generator.chunk([0, cy, 0]).unwrap(), [0, 0]);
    }
    assert_eq!(
        read_block(&generator.chunk([0, -64, 0]).unwrap(), 0, 0, 0),
        Ok(3)
    );
}

#[test]
fn generation_is_order_independent_and_matches_world_space_sampling_at_seams() {
    let generator = Generator::new(41, Settings::default()).unwrap();
    for key in [[-1, -1, -1], [0, -1, -1], [-1, 0, 0], [0, 12, 0]] {
        let chunk = generator.chunk(key).unwrap();
        for z in [0, 15] {
            for x in [0, 15] {
                for y in [0, 15] {
                    assert_eq!(
                        read_block(&chunk, x, y, z).unwrap(),
                        generator.voxel([
                            key[0] * 16 + x as i32,
                            key[1] * 16 + y as i32,
                            key[2] * 16 + z as i32
                        ])
                    );
                }
            }
        }
        assert_eq!(chunk, generator.chunk(key).unwrap());
    }
    assert_ne!(
        generator.column(0, 0).height,
        Generator::new(99, Settings::default())
            .unwrap()
            .column(0, 0)
            .height
    );
}

#[test]
fn continuous_fields_produce_oceans_mountains_and_normalized_biome_weights() {
    let g = Generator::new(2026, Settings::default()).unwrap();
    let mut low = 1000;
    let mut high = -1000;
    let mut islands = 0;
    let mut weights = 0;
    for z in (-4096..4096).step_by(128) {
        for x in (-4096..4096).step_by(128) {
            let c = g.column(x, z);
            low = low.min(c.height);
            high = high.max(c.height);
            islands += usize::from(c.island.is_some());
            for y in [-900, -130, c.height, 470, 700] {
                let air = g.air([x, y, z]);
                assert!((air.iter().sum::<f64>() - 1.0).abs() < 1e-10);
                assert!(air.iter().all(|weight| *weight >= 0.0));
                weights += air.len();
            }
            // The sea floor falls more steeply than land, down to three times the depth.
            let most = if c.height < 0 { 7 } else { 4 };
            assert!((g.column(x + 1, z).height - c.height).abs() <= most);
            if c.height < -4 {
                assert_eq!(g.voxel([x, 0, z]), 4);
            }
        }
    }
    assert!(low < -30 && high > 80, "height range {low}..{high}");
    assert!(islands > 0 && weights > 0);
}

#[test]
fn carvers_and_features_are_configurable_and_cross_chunk_boundaries() {
    let mut settings = Settings::default();
    settings.biomes[0]
        .features
        .push(wyram_core::worldgen::Feature {
            kind: 0,
            block: 5,
            accent: 6,
            spacing: 16,
            density: 1.0,
            radius: 8,
            height: 32,
            salt: 109,
            support_depth: 0,
            root: 0,
            branch: 0,
            hangs: false,
        });
    let decorated = Generator::new(2, settings.clone()).unwrap();
    settings.biomes[0].features.clear();
    settings.carvers.clear();
    let plain = Generator::new(2, settings).unwrap();
    let mut caves = 0;
    let mut features = 0;
    let [sx, _, sz] = decorated.spawn();
    for z in (sz - 32..sz + 32).step_by(2) {
        for x in (sx - 32..sx + 32).step_by(2) {
            let h = decorated.column(x, z).height;
            for y in -120..(h + 40) {
                let a = decorated.voxel([x, y, z]);
                let b = plain.voxel([x, y, z]);
                caves += usize::from(a == 0 && b == 3);
                features += usize::from(a == 5 || a == 6);
            }
        }
    }
    assert!(caves > 0);
    assert!(features > 0);
    let cx = sx.div_euclid(16);
    let cz = sz.div_euclid(16);
    let cy = (decorated.column(sx, sz).height + 16).div_euclid(16);
    let mut seam_features = 0;
    for key in [[cx - 1, cy, cz], [cx, cy, cz], [cx, cy + 1, cz]] {
        let c = decorated.chunk(key).unwrap();
        for z in 0..16 {
            for x in 0..16 {
                let id = read_block(&c, x, 15, z).unwrap();
                seam_features += usize::from(id == 5 || id == 6);
                assert_eq!(
                    id,
                    decorated.voxel([
                        key[0] * 16 + x as i32,
                        key[1] * 16 + 15,
                        key[2] * 16 + z as i32
                    ])
                );
            }
        }
    }
    assert!(seam_features > 0);
}

#[test]
fn invalid_settings_and_unbounded_coordinates_are_rejected() {
    let settings = Settings {
        height: 513,
        ..Settings::default()
    };
    assert!(Generator::new(0, settings).is_err());
    let g = Generator::new(0, Settings::default()).unwrap();
    assert!(g.chunk([i32::MAX, 0, 0]).is_err());
}

#[test]
fn default_spawn_finds_dry_land_above_sea_level() {
    let g = Generator::new(2026, Settings::default()).unwrap();
    let [x, y, z] = g.spawn();
    assert!(
        g.column(x, z).height > 4,
        "spawn {x},{y},{z} is ocean or shore"
    );
}

#[test]
fn extreme_island_coordinates_are_rejected_without_arithmetic_overflow() {
    let mut s = Settings::default();
    s.islands.as_mut().unwrap().layers = vec![[i32::MIN, i32::MAX]];
    assert!(Generator::new(0, s).is_err());
}

#[test]
fn transition_weights_and_elevation_offsets_blend_continuously() {
    let mut s = Settings::default();
    s.biomes.truncate(1);
    let mut b = s.biomes[0].clone();
    let center = Generator::new(7, s.clone()).unwrap().column(0, 48).climate;
    s.biomes[0].climate = center;
    s.biomes[0].climate[0] = (center[0] - 0.1).max(0.0);
    b.climate = center;
    b.climate[0] = (center[0] + 0.1).min(1.0);
    b.surface = 7;
    b.elevation_offset = 24;
    s.biomes.insert(1, b);
    s.blend = 0.15;
    let g = Generator::new(7, s).unwrap();
    let mut mixed = 0;
    for x in -512..512 {
        let c = g.column(x, 48);
        let weights = g.air([x, 200, 48]);
        assert_eq!(weights.len(), 2);
        assert!((weights.iter().sum::<f64>() - 1.0).abs() < 1e-10);
        assert!((c.height - g.column(x + 1, 48).height).abs() <= 3);
        mixed += usize::from(weights.iter().all(|w| *w > 0.1));
    }
    assert!(mixed > 0);
}

#[test]
fn boulders_fill_sloping_ground_gaps() {
    let mut s = Settings {
        islands: None,
        ..Settings::default()
    };
    s.carvers.clear();
    s.biomes[0].features.push(wyram_core::worldgen::Feature {
        kind: 1,
        block: 5,
        accent: 5,
        spacing: 16,
        density: 1.0,
        radius: 6,
        height: 8,
        salt: 107,
        support_depth: 24,
        root: 0,
        branch: 0,
        hangs: false,
    });
    let decorated = Generator::new(2026, s.clone()).unwrap();
    s.biomes[0].features.clear();
    let bare = Generator::new(2026, s).unwrap();
    let [sx, _, sz] = bare.spawn();
    let mut grounded_columns = 0;
    for z in sz - 32..sz + 32 {
        for x in sx - 32..sx + 32 {
            let ground = bare.column(x, z).height;
            let first = (ground + 1..ground + 32).find(|y| decorated.voxel([x, *y, z]) == 5);
            if let Some(bottom) = first {
                grounded_columns += 1;
                assert_eq!(
                    bottom,
                    ground + 1,
                    "unsupported boulder at {x},{bottom},{z}, ground {ground}"
                );
            }
        }
    }
    assert!(grounded_columns > 100);
}

#[test]
fn terrain_has_buildable_patches_and_visible_local_relief() {
    let g = Generator::new(2026, Settings::default()).unwrap();
    let mut land = 0;
    let mut flat = 0;
    let mut rough = 0;
    for z in (-2048..2048).step_by(64) {
        for x in (-2048..2048).step_by(64) {
            if g.column(x, z).height <= 8 {
                continue;
            }
            land += 1;
            let heights: Vec<_> = (0..12)
                .flat_map(|dz| (0..12).map(move |dx| (dx, dz)))
                .map(|(dx, dz)| g.column(x + dx, z + dz).height)
                .collect();
            let range = heights.iter().max().unwrap() - heights.iter().min().unwrap();
            flat += usize::from(range <= 2);
            let near: Vec<_> = (0..3)
                .flat_map(|dz| (0..3).map(move |dx| (dx, dz)))
                .map(|(dx, dz)| g.column(x + dx, z + dz).height)
                .collect();
            rough += usize::from(near.iter().max().unwrap() - near.iter().min().unwrap() >= 3);
        }
    }
    eprintln!("land {land}, buildable {flat}, locally rugged {rough}");
    assert!(flat * 10 > land, "too few buildable 12x12 patches");
    assert!(rough * 12 > land, "too little local relief");
}

#[test]
fn support_opt_out_keeps_gaps_and_enabled_support_preserves_buried_cavities_and_seams() {
    let mut s = Settings {
        islands: None,
        ..Settings::default()
    };
    s.biomes[0].features.push(wyram_core::worldgen::Feature {
        kind: 1,
        block: 5,
        accent: 5,
        spacing: 16,
        density: 1.0,
        radius: 6,
        height: 8,
        salt: 107,
        support_depth: 0,
        root: 0,
        branch: 0,
        hangs: false,
    });
    let suspended = Generator::new(2026, s.clone()).unwrap();
    s.biomes[0].features[0].support_depth = 24;
    let supported = Generator::new(2026, s.clone()).unwrap();
    s.biomes[0].features.clear();
    let bare = Generator::new(2026, s).unwrap();
    let [sx, _, sz] = bare.spawn();
    let mut gaps = 0;
    let mut lower_chunk_supports = 0;
    for z in sz - 24..sz + 24 {
        for x in sx - 24..sx + 24 {
            let h = bare.column(x, z).height;
            for y in [h - 4, h - 16, h - 32] {
                assert_eq!(supported.voxel([x, y, z]), bare.voxel([x, y, z]));
            }
            if suspended.voxel([x, h + 1, z]) != 0 {
                continue;
            }
            if (h + 2..h + 20).any(|y| suspended.voxel([x, y, z]) == 5) {
                gaps += 1;
                let base = (h + 2..h + 20)
                    .find(|y| suspended.voxel([x, *y, z]) == 5)
                    .unwrap();
                lower_chunk_supports += usize::from(base.div_euclid(16) > (h + 1).div_euclid(16));
                assert_eq!(supported.voxel([x, h + 1, z]), 5);
                let key = [x.div_euclid(16), (h + 1).div_euclid(16), z.div_euclid(16)];
                let chunk = supported.chunk(key).unwrap();
                assert_eq!(
                    read_block(
                        &chunk,
                        x.rem_euclid(16) as usize,
                        (h + 1).rem_euclid(16) as usize,
                        z.rem_euclid(16) as usize
                    )
                    .unwrap(),
                    5
                );
            }
        }
    }
    assert!(gaps > 10);
    assert!(lower_chunk_supports > 0);
}

#[test]
fn shaping_controls_can_disable_local_relief_and_reject_nonfinite_settings() {
    let mut s = Settings::default();
    let shaped = Generator::new(2026, s.clone()).unwrap();
    s.terrain.roughness = 0.0;
    s.terrain.valley_depth = 0.0;
    s.terrain.shelf_strength = 0.0;
    let smooth = Generator::new(2026, s.clone()).unwrap();
    assert!(
        (-2048..2048)
            .step_by(64)
            .any(|x| shaped.column(x, 512).height != smooth.column(x, 512).height)
    );
    s.terrain.roughness = f64::NAN;
    assert!(Generator::new(0, s.clone()).is_err());
    s.terrain.roughness = 0.0;
    s.biomes[0].features.push(wyram_core::worldgen::Feature {
        kind: 1,
        block: 5,
        accent: 5,
        spacing: 16,
        density: 1.0,
        radius: 6,
        height: 8,
        salt: 107,
        support_depth: 65,
        root: 0,
        branch: 0,
        hangs: false,
    });
    assert!(Generator::new(0, s).is_err());
}

/// The lowest height and the number of blocks of small, usual and tall worlds.
const HEIGHTS: [(i32, i32); 5] = [
    (-32, 64),
    (-192, 512),
    (-1024, 2048),
    (-4096, 2048),
    (3584, 512),
];

/// The usual content in a world of another height. Its sea lies 32 blocks above the
/// lowest layer if zero is outside, and islands stay where they fit.
fn of_height(min_y: i32, height: i32) -> Settings {
    let usual = Settings::default();
    let fits = |y: i32| y >= min_y && y < min_y + height;
    Settings {
        min_y,
        height,
        sea_level: if fits(8) && fits(-8) { 0 } else { min_y + 32 },
        islands: usual
            .islands
            .clone()
            .filter(|i| i.layers.iter().all(|l| fits(l[1]))),
        ..usual
    }
}

#[test]
fn worlds_of_any_height_end_exactly_at_their_bounds() {
    for (min_y, height) in HEIGHTS {
        let g = Generator::new(2026, of_height(min_y, height)).unwrap();
        let high = min_y + height - 1;
        assert_eq!(g.bounds(), (min_y, high));
        for x in [0, 100, 3000] {
            // Nothing opens the lowest layer, also where carvers may reach further down.
            assert_eq!(g.voxel([x, min_y, 0]), 3, "{min_y} {height}");
            assert_eq!(g.voxel([x, min_y - 1, 0]), 0);
            assert_eq!(g.voxel([x, high + 1, 0]), 0);
            let land = g.column(x, 0).height;
            assert!(land >= min_y + 4 && land <= high - 2, "{land}");
        }
        let (low, top) = (min_y.div_euclid(16), high.div_euclid(16));
        let chunks = g.chunks(&[[0, low - 1, 0], [0, top + 1, 0]]).unwrap();
        assert_eq!(chunks, [[0, 0], [0, 0]]);
        let lowest = g.chunk([0, low, 0]).unwrap();
        assert_eq!(read_block(&lowest, 0, 0, 0), Ok(3));
        let [x, y, z] = g.spawn();
        assert!(y > g.column(x, z).height && y <= high, "spawn at {y}");
    }
    for (min_y, height) in [
        (-1024, 48),
        (-1024, 2064),
        (-1024, 2049),
        (-4112, 512),
        (3584, 528),
    ] {
        assert!(Generator::new(0, of_height(min_y, height)).is_err());
    }
}

#[test]
fn climate_and_land_do_not_depend_on_the_height_of_the_world() {
    let with_biomes = |min_y, height| {
        let mut s = of_height(min_y, height);
        let mut high = s.biomes[0].clone();
        // Prefers land that lies higher than the first biome does.
        high.climate[4] = 0.6;
        s.biomes[0].climate[4] = 0.3;
        high.surface = 7;
        s.biomes.insert(1, high);
        Generator::new(2026, s).unwrap()
    };
    let usual = with_biomes(-192, 512);
    let mut biomes = [0; 2];
    for (min_y, height) in [(-1024, 2048), (-256, 1024)] {
        let other = with_biomes(min_y, height);
        for (x, z) in (-16..16).flat_map(|x| (-16..16).map(move |z| (x * 128, z * 128))) {
            let (a, b) = (usual.column(x, z), other.column(x, z));
            assert_eq!(a.climate, b.climate);
            // The deepest sea has no room in the lower world.
            assert_eq!((a.height, a.land), (b.height.max(-188), b.land));
            if a.sea.is_none() {
                biomes[a.land] += 1;
            }
        }
    }
    assert!(biomes.iter().all(|count| *count > 20), "{biomes:?}");
}

#[test]
fn elevation_grows_by_one_in_512_blocks_and_is_the_same_at_every_sea() {
    let elevation = |sea_level| {
        let mut s = of_height(-1024, 2048);
        s.islands = None;
        s.sea_level = sea_level;
        let g = Generator::new(2026, s).unwrap();
        (0..64)
            .map(|x| (g.column(x * 64, 0).climate[4] * 512.0).floor() as i32 - 192)
            .collect()
    };
    let (low, high): (Vec<i32>, Vec<i32>) = (elevation(0), elevation(300));
    let g = Generator::new(2026, of_height(-1024, 2048)).unwrap();
    let above_sea: Vec<_> = (0..64).map(|x| g.column(x * 64, 0).height).collect();
    // Rounding may differ by one. The sea is stretched to its depth after the climate.
    let on_land = low
        .iter()
        .zip(&above_sea)
        .filter(|(_, height)| **height >= 0);
    assert!(on_land.clone().count() > 10);
    assert!(on_land.into_iter().all(|(a, b)| (a - b).abs() <= 1));
    assert!(low.iter().zip(&high).all(|(a, b)| (a - b).abs() <= 1));
}

#[test]
fn limits_of_carvers_beyond_the_world_open_no_more_than_the_world() {
    let world = |kind, min_y, max_y| {
        let mut s = of_height(-32, 64);
        s.carvers[0] = wyram_core::worldgen::Carver {
            kind,
            threshold: 0.55,
            surface_buffer: 0,
            min_y,
            max_y,
            ..s.carvers[0].clone()
        };
        Generator::new(5, s)
    };
    let lowest_opened = |g: &Generator, tile: &[u8], key: i32| {
        let columns = TileColumns::decode(tile).unwrap();
        let mut opened = 0;
        for (x, z) in (0..TILE_CELLS).flat_map(|x| (0..TILE_CELLS).map(move |z| (x, z))) {
            let runs = columns.column(x, z);
            let solid = runs.first().is_some_and(|run| ![0, 4].contains(&run.1));
            assert!(solid, "open below: {runs:?}");
            opened += usize::from(g.voxel([(key * 32 + x) * 2 + 1, -31, z * 2 + 1]) == 0);
        }
        opened
    };
    let mut opened = 0;
    for kind in [0, 1] {
        let inside = world(kind, -31, 31).unwrap();
        let beyond = world(kind, -4096, 4095).unwrap();
        for x in -2..2 {
            let tile = beyond.distant_tile(2, [x, 0], &[]).unwrap();
            let same = inside.distant_tile(2, [x, 0], &[]).unwrap();
            assert!(tile == same, "tile {x} differs");
            opened += lowest_opened(&beyond, &tile, x);
            for key in [[x, -2, 0], [x, -1, 0], [x, 0, 0], [x, 1, 0]] {
                assert_eq!(beyond.chunk(key).unwrap(), inside.chunk(key).unwrap());
            }
        }
        // Entirely below or above the world, it opens nothing.
        for (low, high) in [(-900, -500), (500, 900)] {
            let away = world(kind, low, high).unwrap();
            assert_ne!(away.voxel([0, -31, 0]), 0);
        }
        assert!(world(kind, -4097, 0).is_err() && world(kind, 0, 4096).is_err());
        assert!(world(kind, 10, 9).is_err());
    }
    assert!(opened > 0, "no carver came near the lowest layer");
}
