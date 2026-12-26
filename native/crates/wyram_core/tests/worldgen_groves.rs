use wyram_core::worldgen::{Feature, Field, Generator, Grove, Realm, Settings};
fn woodland() -> Settings {
    let mut s = Settings::default();
    let land = s
        .biomes
        .iter_mut()
        .find(|b| b.realm == Realm::Surface)
        .unwrap();
    land.grove = Some(Grove {
        stands: Field::new(320., 717),
        magic: Field::new(640., 719),
        fringe: [71, 72, 73, 74, 75, 76, 77],
        floor: [81, 82, 83, 84, 85, 86, 87, 88, 89, 90, 91],
        beds: [101, 102, 103, 104, 105, 106, 107, 108, 109, 111, 112],
        lantern: 110,
    });
    land.features = (7..=13)
        .map(|kind: u8| Feature {
            kind,
            block: u16::from(kind) + 10,
            accent: u16::from(kind) + 20,
            root: u16::from(kind) + 30,
            branch: u16::from(kind) + 40,
            spacing: 19,
            density: 0.8,
            radius: if kind == 9 { 4 } else { 8 },
            height: if kind == 9 { 6 } else { 18 },
            salt: u64::from(kind) + 40,
            support_depth: 8,
            hangs: false,
        })
        .collect();
    s
}

#[test]
fn a_grove_has_one_complete_set_of_forms_on_a_shared_grid() {
    let valid = woodland();
    assert!(Generator::new(1, valid.clone()).is_ok());
    for n in 0..6 {
        let mut bad = valid.clone();
        let b = bad
            .biomes
            .iter_mut()
            .find(|b| b.realm == Realm::Surface)
            .unwrap();
        match n {
            0 => b.features[0].spacing += 1,
            1 => b.features[0].kind = b.features[1].kind,
            2 => b.grove.as_mut().unwrap().floor[3] = 0,
            3 => b.grove = None,
            4 => b.features[2].height = 3,
            _ => b.features[0].root = 0,
        }
        assert!(Generator::new(1, bad).is_err(), "accepted bad grove {n}");
    }
}

#[test]
fn a_plant_above_a_chunk_border_survives_plain_detection_and_batching() {
    let g = Generator::new(2026, woodland()).unwrap();
    let mut plants = 0;
    let mut seams = 0;
    for x in 34..=68 {
        for z in 34..=68 {
            let y = g.column(x * 16, z * 16).height + 1;
            if y <= 0 || y.rem_euclid(16) > 2 {
                continue;
            }
            let key = [x, y.div_euclid(16), z];
            let data = g.computed_chunk(key).unwrap();
            if !data
                .as_chunks::<2>()
                .0
                .iter()
                .take(256)
                .any(|b| (81..=91).contains(&u16::from_le_bytes([b[0], b[1]])))
            {
                continue;
            }
            let keys = [key, [x, key[1] - 1, z], [x, key[1] + 1, z]];
            let batch = g.chunks(&keys).unwrap();
            assert_eq!(batch[0], data);
            assert_eq!(g.chunk(key).unwrap(), data);
            for (i, b) in data.as_chunks::<2>().0.iter().take(256).enumerate() {
                let id = u16::from_le_bytes([b[0], b[1]]);
                if (81..=91).contains(&id) {
                    let p = [x * 16 + i as i32 % 16, key[1] * 16, z * 16 + i as i32 / 16];
                    assert_eq!(g.voxel(p), id);
                    assert_ne!(g.voxel([p[0], p[1] - 1, p[2]]), 0);
                    plants += 1;
                }
            }
            seams += 1;
            if seams >= 4 {
                break;
            }
        }
        if seams >= 4 {
            break;
        }
    }
    assert!(
        plants > 0 && seams >= 2,
        "generated {plants} plants on {seams} seams"
    );
}

#[test]
fn an_outcrop_keeps_its_rock_across_a_negative_chunk_boundary() {
    let mut settings = woodland();
    let land = settings
        .biomes
        .iter_mut()
        .find(|b| b.realm == Realm::Surface)
        .unwrap();
    for tree in &mut land.features {
        tree.density = 0.;
    }
    // A conspicuous fallback catches a boulder that ignores its anchor's bed.
    land.features.push(Feature {
        kind: 1,
        block: 150,
        accent: 150,
        root: 0,
        branch: 0,
        spacing: 32,
        density: 1.,
        radius: 7,
        height: 8,
        salt: 107,
        support_depth: 24,
        hangs: false,
    });
    let g = Generator::new(2026, settings).unwrap();
    for cx in -96i32..0 {
        let x = cx * 16;
        let z = (cx * 37).rem_euclid(128) * 16 - 1024;
        let foot = g.column(x, z + 8).height;
        if foot < 3 {
            continue;
        }
        for cy in foot.div_euclid(16)..=(foot + 12).div_euclid(16) {
            let keys = [[cx - 1, cy, z / 16], [cx, cy, z / 16]];
            let chunks = g.chunks(&keys).unwrap();
            let at = |side: usize, y: i32, dz: i32| {
                let chunk = &chunks[side];
                let i = if chunk.len() == 2 {
                    0
                } else {
                    2 * ((y * 16 + dz) as usize * 16 + (1 - side) * 15)
                };
                u16::from_le_bytes([chunk[i], chunk[i + 1]])
            };
            for dz in 0..16 {
                let ground = g
                    .column(x, z + dz)
                    .height
                    .max(g.column(x - 1, z + dz).height);
                for dy in 0..16 {
                    let y = cy * 16 + dy;
                    let id = at(0, dy, dz);
                    if y <= ground || !matches!(id, 102 | 105 | 106) || id != at(1, dy, dz) {
                        continue;
                    }
                    assert_eq!(g.voxel([x - 1, y, z + dz]), id);
                    assert_eq!(g.voxel([x, y, z + dz]), id);
                    let reverse = g.chunks(&[keys[1], keys[0]]).unwrap();
                    assert_eq!(chunks[0], reverse[1]);
                    assert_eq!(chunks[1], reverse[0]);
                    return;
                }
            }
        }
    }
    panic!("no local rock spanned the test seam");
}

#[test]
fn lantern_bark_only_replaces_the_logs_of_suitable_oaks() {
    let mut settings = woodland();
    let glowing = Generator::new(2026, settings.clone()).unwrap();
    let land = settings
        .biomes
        .iter_mut()
        .find(|b| b.realm == Realm::Surface)
        .unwrap();
    let oak = land.features[0].block;
    let palette = land.grove.as_mut().unwrap();
    let lantern = palette.lantern;
    palette.lantern = oak;
    let ordinary = Generator::new(2026, settings).unwrap();
    let mut found = 0;
    for cx in -120i32..120 {
        let z = (cx * 41).rem_euclid(113) - 56;
        let h = glowing.column(cx * 16, z * 16).height;
        if h < 2 {
            continue;
        }
        let keys = [0, 1].map(|dy| [cx, h / 16 + dy, z]);
        let scene = glowing.chunks(&keys).unwrap();
        for (key, mut data) in keys.into_iter().zip(scene) {
            let mut changed = false;
            for id in data.as_chunks_mut::<2>().0 {
                if *id == lantern.to_le_bytes() {
                    *id = oak.to_le_bytes();
                    changed = true;
                }
            }
            if changed {
                assert_eq!(data, ordinary.chunk(key).unwrap());
                found += 1;
            }
        }
        if found >= 2 {
            break;
        }
    }
    assert!(found >= 2, "no amber trunks in the sampled stands");
}
