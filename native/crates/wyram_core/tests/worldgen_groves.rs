use wyram_core::worldgen::{Feature, Field, Generator, Grove, Realm, Settings};
fn woodland() -> Settings {
    let mut s = Settings::default();
    let land = s
        .biomes
        .iter_mut()
        .find(|b| b.realm == Realm::Surface)
        .unwrap();
    land.grove = Some(Grove {
        profile: 0,
        local: [0; 6],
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

fn neighbors() -> Settings {
    let mut s = woodland();
    let wood = s
        .biomes
        .iter_mut()
        .find(|b| b.realm == Realm::Surface)
        .unwrap();
    wood.grove.as_mut().unwrap().stands.scale = 380.;
    for (i, f) in wood.features.iter_mut().enumerate() {
        f.radius = [9, 5, 4, 6, 7, 7, 8][i];
        f.height = [22, 17, 6, 15, 14, 19, 24][i];
        f.spacing = 17;
        f.salt = [101, 102, 103, 104, 105, 106, 108][i];
    }
    let wood = wood.clone();
    for code in 1..=6 {
        let mut b = wood.clone();
        let grove = b.grove.as_mut().unwrap();
        if code == 6 {
            b.features[6].radius = 11;
        }
        grove.profile = code;
        grove.local = std::array::from_fn(|i| 256 + u16::from(code) * 8 + i as u16);
        s.biomes.push(b);
    }
    s
}

#[test]
fn extra_trunks_follow_forests_and_can_reach_neighboring_edges() {
    // Identify which grid supplied each trunk, even when the two groves
    // would normally plant the same species at this location.
    let mut s = neighbors();
    for (family, b) in s
        .biomes
        .iter_mut()
        .filter(|b| b.realm == Realm::Surface)
        .enumerate()
    {
        for f in &mut b.features {
            f.block = 400 + family as u16;
        }
        b.grove.as_mut().unwrap().lantern = 400 + family as u16;
    }
    let g = Generator::new(2026, s).unwrap();
    let mut visitors = 0;
    let mut probes = [0; 7];
    let mut trunks = [0; 7];
    // The old square centers always leave their corners empty. Probe
    // complete neighborhoods across both positive and negative chunks.
    for i in 0..32768 {
        let x = (i * 113 % 1789 - 894) * 17;
        let z = (i * 251 % 1787 - 893) * 17;
        let c = g.column(x, z);
        if c.land >= 7 || c.height < 5 || probes[c.land] >= 24 {
            continue;
        }
        let mut found = false;
        let mut edge = false;
        for dx in -1..=1 {
            for dz in -1..=1 {
                let col = g.column(x + dx, z + dz);
                if col.land == c.land {
                    let p = [x + dx, col.height + 2, z + dz];
                    let air = g.air(p);
                    // Only the narrowest part of the air blend can exchange trees.
                    edge |= (0..7).any(|i| i != c.land && air[i] > 0.65 * air[c.land]);
                    let id = g.voxel(p);
                    if (400..407).contains(&id) {
                        let from = usize::from(id - 400);
                        assert!(matches!(from, 0 | 2 | 6));
                        if from != c.land {
                            assert!(air[from] > 0.65 * air[c.land], "stray trunk at {p:?}");
                            visitors += 1;
                        }
                        found = true;
                    }
                }
            }
        }
        if edge {
            continue;
        }
        probes[c.land] += 1;
        trunks[c.land] += usize::from(found);
        if probes == [24; 7] {
            break;
        }
    }
    assert_eq!(probes, [24; 7]);
    assert!(visitors > 0, "no trees crossed the climate line");
    for (family, count) in trunks.iter().enumerate() {
        if matches!(family, 0 | 2 | 6) {
            assert!(*count >= 8, "too few new trunks: {trunks:?}");
        } else {
            assert_eq!(*count, 0, "trees in open habitat: {trunks:?}");
        }
    }
}

#[test]
fn borrowed_turf_keeps_its_soil_above_local_rock() {
    let mut s = neighbors();
    // Give every family's terrain its own range of IDs. Shared materials
    // otherwise make a cap from one family on another's soil hard to spot.
    for (i, b) in s
        .biomes
        .iter_mut()
        .filter(|b| b.realm == Realm::Surface)
        .enumerate()
    {
        let base = 1000 + i as u16 * 100;
        b.surface = base;
        b.soil = base + 1;
        b.rock = base + 2;
        b.bands.clear();
        let grove = b.grove.as_mut().unwrap();
        grove.beds = std::array::from_fn(|j| base + 10 + j as u16);
        if i > 0 {
            grove.local = std::array::from_fn(|j| base + 30 + j as u16);
        }
    }
    let g = Generator::new(2026, s).unwrap();
    let mut borrowed = 0;
    for i in 0..2048 {
        let x = (i * 311 % 1789 - 894) * 16;
        let z = (i * 47 % 1787 - 893) * 16 - 1;
        let c = g.column(x, z);
        if c.land >= 7 || c.height < 5 || c.exposed {
            continue;
        }
        let family = |depth| {
            let id = g.voxel([x, c.height - depth, z]);
            (1000..1700)
                .contains(&id)
                .then(|| usize::from(id - 1000) / 100)
        };
        // Skip a cut, a root or a buried structure breaking the layers.
        if let (Some(cap), Some(soil), Some(rock)) = (family(0), family(1), family(4)) {
            assert_eq!(cap, soil, "detached cap at {x},{z}");
            assert_eq!(rock, c.land, "bedrock changed at {x},{z}");
            if cap != c.land {
                let air = g.air([x, c.height, z]);
                assert!(air[cap] > 0.65 * air[c.land]);
                borrowed += 1;
            }
        }
    }
    assert!(borrowed >= 10, "only {borrowed} borrowed columns");
}

#[test]
fn across_the_seven_groves() {
    let g = Generator::new(2026, neighbors()).unwrap();
    let mut hits = [0; 7];
    let mut pools = [0; 7];
    let mut runs = vec![];
    let mut samples = [None; 7];
    let mut woodland_edges = [false; 7];
    for row in -32..32 {
        let z = row * 479;
        let mut last = 7;
        let mut length = 0;
        for x in (-16384..16384).step_by(32) {
            let c = g.column(x, z);
            let family = c.land.min(7);
            if family < 7 {
                hits[family] += 1;
                if c.height < 0 {
                    assert!(matches!(family, 3 | 4));
                    if pools[family] == 0 {
                        assert_eq!(g.voxel([x, 0, z]), g.settings().biomes[family].water);
                    }
                    pools[family] += 1;
                }
                if c.height > 4 && samples[family].is_none() {
                    samples[family] = Some([x, c.height, z]);
                }
            }
            if family != last {
                if last < 7 && family < 7 {
                    // Resolve each sampled change down to neighboring blocks.
                    let mut a = last;
                    for step in x - 31..=x {
                        let b = g.column(step, z).land.min(7);
                        if a != b && a < 7 && b < 7 {
                            if a == 0 || b == 0 {
                                woodland_edges[a.max(b)] = true;
                            } else {
                                assert!(
                                    matches!(
                                        (a.min(b), a.max(b)),
                                        (1, 2 | 4) | (2, 3) | (3, 4 | 6) | (4, 5) | (5, 6)
                                    ),
                                    "abrupt edge {a}/{b} at {step},{z}"
                                );
                            }
                        }
                        a = b;
                    }
                }
                if last < 7 {
                    runs.push(length);
                }
                last = family;
                length = 0;
            }
            length += 32;
        }
        if last < 7 {
            runs.push(length);
        }
    }
    assert!(woodland_edges[1..].iter().all(|&w| w));
    assert!(hits.iter().all(|&n| n > 100));
    assert!(pools[3] > 0 && pools[4] > 0);
    runs.sort_unstable();
    let total: i32 = runs.iter().sum();
    let mut sum = 0;
    let typical = runs
        .iter()
        .find(|&&n| {
            sum += n;
            sum >= total / 2
        })
        .unwrap();
    // Count the distance a player spends in a region, so clipping a
    // corner of a bay doesn't count as much as crossing a whole forest.
    assert!((900..=2400).contains(typical));
    assert!(runs.iter().filter(|&&n| n < 100).sum::<i32>() * 20 < total);
    eprintln!(
        "hits {hits:?} pools {pools:?} average {} median {} player {typical} small {}",
        total / runs.len() as i32,
        runs[runs.len() / 2],
        runs.iter().filter(|&&n| n < 100).sum::<i32>() * 100 / total
    );
    for (i, at) in samples.into_iter().enumerate() {
        let p = at.unwrap();
        let air = g.air(p);
        assert!((air.iter().sum::<f64>() - 1.).abs() < 1e-9);
        assert!(air.iter().all(|&w| w <= air[i]));
        let key = p.map(|v| v.div_euclid(16));
        let keys = [key, [key[0] - 1, key[1], key[2]]];
        let batch = g.chunks(&keys).unwrap();
        for (k, bytes) in keys.into_iter().zip(batch) {
            assert_eq!(bytes, g.chunk(k).unwrap());
            let full = g.computed_chunk(k).unwrap();
            for x in [0, 15] {
                let [cx, cy, cz] = k;
                let y = p[1].rem_euclid(16);
                let off = (2 * (x + 16 * 16 * y)) as usize;
                assert_eq!(
                    g.voxel([cx * 16 + x, cy * 16 + y, cz * 16]),
                    u16::from_le_bytes([full[off], full[off + 1]])
                );
            }
        }
    }
}

fn atlas() -> Settings {
    let mut s = neighbors();
    s.realms.highest_land = 532;
    s.realms.skies[0] = 548;
    s.islands.as_mut().unwrap().layers[0][0] = 548;
    for code in 7..=19 {
        let mut b = s.biomes[0].clone();
        let grove = b.grove.as_mut().unwrap();
        grove.profile = code;
        grove.local = std::array::from_fn(|i| 256 + u16::from(code) * 8 + i as u16);
        if code == 19 {
            // Distinguish shell and quartz from the default surface and soil.
            b.surface = 801;
            b.soil = 802;
        }
        s.biomes.push(b);
    }
    s
}

#[test]
fn the_rift_preserves_buried_bands_in_plain_chunks_and_coarse_tiles() {
    let mut settings = atlas();
    settings.rift_spread = 96;
    let g = Generator::new(2026, settings).unwrap();
    // A separate rift also exposes limestone. It starts eight blocks higher.
    assert_eq!(g.voxel([-3346, 41, -1163]), 106);
    assert_eq!(g.voxel([-3244, 31, -1163]), 106);
    for z in [-1210, -1167, -1130] {
        assert_eq!(g.voxel([3840, 42, z]), 102);
        let key = [240, 2, z.div_euclid(16)];
        assert_eq!(g.chunk(key).unwrap(), g.computed_chunk(key).unwrap());
    }
    // At cell size 32 smoothing must preserve the cap.
    let tile = g.distant_tile(32, [3, -2], &[]).unwrap();
    let tile = wyram_core::worldgen::TileColumns::decode(&tile).unwrap();
    let x = 3856;
    let z = -1168;
    let runs = tile.column(24, 27);
    for y in 41..=46 {
        let id = runs.iter().find(|&&(top, _)| top >= y).unwrap().1;
        assert_eq!(id, g.voxel([x, y, z]));
    }
    assert_eq!(g.voxel([x, 42, z]), 102);
}

#[test]
fn the_rift_offsets_limestone_across_family_boundaries() {
    let mut settings = atlas();
    settings.rift_spread = 96;
    settings.borders = Some(Field::new(28., 211));
    let g = Generator::new(2026, settings).unwrap();
    for (z, base, land) in [(-1238, 33, 4), (-1130, 23, 0)] {
        let x = 3743;
        let column = g.column(x, z);
        let tile = g
            .distant_tile(1, [x.div_euclid(32), z.div_euclid(32)], &[])
            .unwrap();
        let decoded = wyram_core::worldgen::TileColumns::decode(&tile).unwrap();
        let runs = decoded.column(x.rem_euclid(32), z.rem_euclid(32));
        assert_eq!(runs.iter().find(|&&(top, _)| top >= base).unwrap().1, 106);
        assert_eq!(column.land, land);
        assert!((base..base + 5).contains(&column.height));
        assert_eq!(g.voxel([x, column.height, z]), 106);
        assert_eq!(g.voxel([x, base, z]), 106);
        assert_ne!(g.voxel([x, base - 1, z]), 106);
        let key = [x.div_euclid(16), base.div_euclid(16), z.div_euclid(16)];
        let chunk = g.computed_chunk(key).unwrap();
        let offset =
            2 * (x.rem_euclid(16) + z.rem_euclid(16) * 16 + base.rem_euclid(16) * 256) as usize;
        assert_eq!(&chunk[offset..offset + 2], &106u16.to_le_bytes());
    }
}

#[test]
fn a_rift_changes_land_on_both_sides_of_a_signed_chunk_boundary() {
    for seed in [2026, 811] {
        let mut settings = atlas();
        let still = Generator::new(seed, settings.clone()).unwrap();
        settings.rift_spread = 96;
        let moved = Generator::new(seed, settings).unwrap();
        let mut crossing = None;
        'search: for z in (-4096..0).step_by(64) {
            for x in (-4096..0).step_by(16) {
                let drop = |x| still.column(x, z).height - moved.column(x, z).height;
                if drop(x - 1) >= 12 && drop(x) >= 12 {
                    crossing = Some([x, z]);
                    break 'search;
                }
            }
        }
        let [x, z] = crossing.expect("a trough crossing a chunk boundary");
        let y = moved.column(x, z).height.div_euclid(16);
        let a = [x / 16 - 1, y, z / 16];
        let b = [x / 16, y, z / 16];
        let pair = moved.chunks(&[a, b]).unwrap();
        let fresh = Generator::new(seed, moved.settings().clone()).unwrap();
        assert_eq!(pair[1], fresh.chunk(b).unwrap());
        assert_eq!(pair[0], fresh.chunk(a).unwrap());
        assert_eq!(moved.column(0, 0).height, still.column(0, 0).height);
    }
}

#[test]
fn replacing_two_plain_biomes_with_the_atlas_leaves_the_other_realms_in_place() {
    let mut settings = atlas();
    let mut plain = settings.clone();
    plain.biomes.retain(|b| b.realm != Realm::Surface);
    // Give each other realm a choice, with the same two candidates in both worlds.
    for mut b in Settings::default().biomes {
        if b.realm == Realm::Surface {
            plain.biomes.push(b.clone());
        } else {
            b.climate[0] = 0.8;
            settings.biomes.push(b.clone());
        }
        plain.biomes.push(b);
    }
    let full = Generator::new(2026, settings).unwrap();
    let plain = Generator::new(2026, plain).unwrap();
    // The generator sorts by realm, so the indices of all non-Surface biomes shift.
    let shifted = |i: usize| i + (20 - 2);
    let mut visited = [false; 20 + 2 + 2 + 2];
    let mut raised = false;
    for i in 0..32768 {
        let x = (i * 137 % 4093 - 2046) * 16;
        let z = (i * 487 % 4091 - 2045) * 16;
        let a = plain.column(x, z);
        let b = full.column(x, z);
        assert_eq!(a.sea, b.sea);
        assert_eq!(a.island, b.island);
        assert_eq!(a.skies.map(shifted), b.skies);
        assert_eq!(a.underworld.map(|(y, id)| (y, shifted(id))), b.underworld);
        if a.sea.is_some() {
            assert_eq!((a.height, shifted(a.land)), (b.height, b.land));
        }
        visited[b.land] = true;
        if let Some(id) = b.skies {
            visited[id] = true;
        }
        if let Some((roof, id)) = b.underworld {
            visited[id] = true;
            if a.height != b.height {
                assert!(roof <= a.height.min(b.height) - 32);
            }
        }
        raised |= b.height > a.height;
    }
    assert!(visited.iter().all(|seen| *seen), "{visited:?}");
    assert!(raised);
}

#[test]
fn the_full_atlas_reaches_all_families_with_room_above_the_peaks() {
    let g = Generator::new(2026, atlas()).unwrap();
    let mut visits = [0usize; 20];
    let mut peak = 0;
    let mut changes = 0;
    for row in -64..64 {
        let z = row * 601;
        let mut previous = None;
        for x in (-32768..32768).step_by(64) {
            let c = g.column(x, z);
            if c.land >= visits.len() {
                previous = None;
                continue;
            }
            visits[c.land] += 1;
            if let Some(other) = previous {
                changes += usize::from(c.land != other);
                let hot = |i| matches!(i, 10..=13);
                let cold = |i| matches!(i, 7 | 8 | 18);
                assert!(
                    !(cold(other) && hot(c.land) || hot(other) && cold(c.land)),
                    "abrupt climate at {x}, {z}"
                );
            }
            previous = Some(c.land);
            if c.height > peak {
                peak = c.height;
                assert!(peak <= 532);
            }
        }
    }
    assert!(visits.iter().all(|&n| n > 10), "{visits:?}");
    assert!(
        changes * 4 < visits.iter().sum::<usize>(),
        "{changes} changes at 64-block intervals"
    );
    assert!(peak > 500, "highest sample {peak}");
}

#[test]
fn the_wash_carries_coastal_deposits_right_to_sea_level() {
    let g = Generator::new(2026, atlas()).unwrap();
    let mut beaches = std::collections::BTreeSet::new();
    let mut checked = 0;
    for i in 0..65536 {
        let x = (i * 137 % 4093 - 2046) * 16;
        let z = (i * 487 % 4091 - 2045) * 16;
        let c = g.column(x, z);
        if c.land != 19 || c.height != 0 {
            continue;
        }
        let cap = g.voxel([x, 0, z]);
        // Shell, quartz, gravel, cobbles, ice, pumice, black sand, silt or chalk.
        assert!(
            matches!(cap, 801 | 802 | 103 | 107 | 408 | 409 | 411..=413),
            "unexpected wash {cap} at {x}, {z}"
        );
        let key = [x / 16, 0, z / 16];
        let batch = g.chunks(&[key, [key[0] - 1, 0, key[2]]]).unwrap();
        assert_eq!(batch[0][..2], cap.to_le_bytes());
        beaches.insert(cap);
        checked += 1;
        if checked == 64 {
            break;
        }
    }
    assert!(
        checked >= 32 && beaches.len() >= 3,
        "{checked} beaches with {beaches:?}"
    );
}

fn geology() -> Settings {
    let mut s = atlas();
    s.rift_spread = 96;
    s.realms.highest_land = 650;
    s.geology = (900..1045).collect();
    s
}

#[test]
fn elevated_inland_water_is_present_in_voxels_and_chunks() {
    use wyram_core::worldgen::{TILE_CELLS, TileColumns};
    let mut s = geology();
    for b in &mut s.biomes {
        b.water = 777;
    }
    let g = Generator::new(2026, s).unwrap();
    for i in 0..16000 {
        let x = (-20000 + (i * 137 % 8191 - 4095)) | 1;
        let z = (i * 487 % 8191 - 4095) | 1;
        let c = g.column(x, z);
        if c.height <= 6 || c.sea.is_some() {
            continue;
        }
        let y = c.height + 1;
        if g.voxel([x, y, z]) != 777 {
            continue;
        }
        let key = [x >> 4, y >> 4, z >> 4];
        let data = g.computed_chunk(key).unwrap();
        let index = (((y & 15) * 16 + (z & 15)) * 16 + (x & 15)) as usize * 2;
        assert_eq!(&data[index..index + 2], &777u16.to_le_bytes());
        let other = Generator::new(2026, g.settings().clone()).unwrap();
        let [cx, cz] = [x, z].map(|v| v.div_euclid(2));
        let tile_key = [cx, cz].map(|v| v.div_euclid(TILE_CELLS));
        let tile = TileColumns::decode(&other.distant_tile(2, tile_key, &[]).unwrap()).unwrap();
        let runs = tile.column(cx.rem_euclid(TILE_CELLS), cz.rem_euclid(TILE_CELLS));
        let level = c.hydrology().level.unwrap();
        assert!(level >= y);
        assert_eq!(runs.iter().find(|(top, _)| *top >= level).unwrap().1, 777);
        assert_eq!(other.chunk(key).unwrap(), data);
        return;
    }
    panic!("no elevated inland water")
}

#[test]
fn ancient_supply_is_independent_of_the_modern_shoreline() {
    let mut options = geology();
    let present = Generator::new(2026, geology()).unwrap();
    // sea_level moves the entire datum. Change the present continental field instead.
    options.fields[0].salt ^= 0x45444745;
    let shifted = Generator::new(2026, options).unwrap();
    let mut changed = false;
    let mut reversal = false;
    for x in (-10900..11000).step_by(92) {
        let history = present.climate_history(x, -96);
        let other = shifted.climate_history(x, -96);
        assert_eq!(history[..5], other[..5]);
        changed |= (history[5].elevation > 0) != (other[5].elevation > 0);
        reversal |= history[..5].iter().any(|a| a.moisture > 600) && history[5].moisture < 450;
        for age in history {
            assert!(age.moisture <= 1000);
            assert_eq!(age.ice, age.temperature < 0 && age.moisture > 300);
        }
    }
    assert!(changed, "unchanged elevations");
    assert!(
        reversal,
        "no reversal: {:?}",
        present.climate_history(-7776, -96)
    );
}

#[test]
fn geology_open_sea_separates_continents() {
    for seed in [2026, 811] {
        let g = Generator::new(seed, geology()).unwrap();
        let mut sea = 0;
        for i in -64..64 {
            for j in -64..64 {
                let x = i * 917;
                let z = j * 1139;
                sea += usize::from(g.column(x, z).sea.is_some());
                assert!(g.column(10000 + i * 20000, z).sea.is_some());
            }
        }
        eprintln!("ocean {sea}/16384");
        assert!((9011..10650).contains(&sea));
    }
}

#[test]
fn geology_materials_span_the_sea_and_the_deep_rock() {
    let g = Generator::new(2026, geology()).unwrap();
    let mut ids = std::collections::BTreeSet::new();
    for i in -18..18 {
        let x = i * 587 + 19939;
        let z = i * 479;
        let c = g.column(x, z);
        for y in [-801, -416, -214, c.height - 27, c.height - 12] {
            ids.insert(g.voxel([x, y, z]));
        }
    }
    assert!(ids.range(900..988).count() >= 14, "{ids:?}");
    for key in [[1249, -33, -17], [1249, 2, -17], [-1, -1, 0], [244, 2, -73]] {
        let actual = g.chunk(key).unwrap();
        let dense = g.computed_chunk(key).unwrap();
        if actual.len() == 2 {
            assert!(
                dense
                    .as_chunks::<2>()
                    .0
                    .iter()
                    .all(|v| v.as_slice() == actual),
                "{key:?}"
            );
        } else {
            assert_eq!(actual, dense);
        }
    }
}

#[test]
fn geology_placer_grains_are_recoverable_below_river_soil() {
    let g = Generator::new(2026, geology()).unwrap();
    let mut found = std::collections::BTreeSet::new();
    for z in (-2800..2600).step_by(17) {
        for x in (-3200..3200).step_by(19) {
            let c = g.column(x, z);
            if g.settings().biomes[c.land]
                .grove
                .as_ref()
                .is_none_or(|v| v.profile != 4)
            {
                continue;
            }
            for y in c.height - 15..=c.height - 10 {
                let b = g.voxel([x, y, z]);
                if [1000, 1001].contains(&b) {
                    found.insert(b);
                }
            }
            if found.len() == 2 {
                return;
            }
        }
    }
    panic!("missing river silver or gold, found {found:?}");
}

#[test]
fn geology_keeps_a_solid_bottom_without_an_underworld() {
    let mut s = geology();
    s.biomes.retain(|b| b.realm != Realm::Underworld);
    let g = Generator::new(2026, s).unwrap();
    let y = g.bounds().0;
    let bottom = g.voxel([0, y, 0]);
    assert_ne!(bottom, 0);
    let chunk = g.chunk([0, y / 16, 0]).unwrap();
    assert_eq!(&chunk[..2], bottom.to_le_bytes());
    let tile = g.distant_tile(1, [0, 0], &[]).unwrap();
    let tile = wyram_core::worldgen::TileColumns::decode(&tile).unwrap();
    assert_eq!(tile.column(0, 0)[0].1, bottom);
}

#[test]
fn geology_red_desert_uses_broad_ledges_and_ungridded_caps() {
    let g = Generator::new(2026, geology()).unwrap();
    let (mut rough, mut steps, mut grid, mut contacts) = (0, 0, 0, 0);
    for z in (-5910..-5530).step_by(7) {
        let mut last = None;
        let mut previous = None;
        for x in -3340..-3090 {
            let c = g.column(x, z);
            let h = c.height;
            let red = g.settings().biomes[c.land]
                .grove
                .as_ref()
                .is_some_and(|a| a.profile == 11);
            if !red || h < 30 {
                last = None;
                previous = None;
                continue;
            }
            if let Some((a, b)) = previous {
                if i32::abs(h - 2 * b + a) > 2 {
                    rough += 1;
                }
                steps += 1;
            }
            previous = Some((previous.map_or(h, |(_, b)| b), h));
            let rock = g.voxel([x, h - 8, z]);
            if last.is_some_and(|l| l != rock) {
                contacts += 1;
                grid += i32::from(x.rem_euclid(12) == 0);
            }
            last = Some(rock);
        }
    }
    eprintln!("rough {rough}/{steps}, gridded {grid}/{contacts}");
    assert!(steps > 3000 && contacts > 50);
    assert!(grid * 5 < contacts);
    assert!(rough * 40 < steps);
}

#[test]
fn geology_wide_hollows_do_not_leave_one_block_roofs() {
    let g = Generator::new(2026, geology()).unwrap();
    let mut shelled = 0;
    let mut openings = 0;
    for x in (-3560..-3120).step_by(2) {
        for z in (-6496..-5410).step_by(3) {
            let c = g.column(x, z);
            let h = c.height;
            if !(20..100).contains(&h)
                || g.settings().biomes[c.land]
                    .grove
                    .as_ref()
                    .is_none_or(|v| v.profile != 11)
            {
                continue;
            }
            if g.voxel([x, h - 2, z]) == 0 && g.voxel([x, h - 4, z]) == 0 {
                openings += 1;
                shelled += usize::from(g.voxel([x, h, z]) != 0);
            }
        }
    }
    assert!(openings > 0);
    assert_eq!(shelled, 0);
}

#[test]
fn geology_caves_leave_substantial_cliff_faces() {
    let g = Generator::new(2026, geology()).unwrap();
    let mut count = 0;
    let mut slopes = 0;
    for z in (-5850..-5420).step_by(2) {
        for x in -3370..-3130 {
            let c = g.column(x, z);
            let h = c.height;
            if h < 30
                || g.settings().biomes[c.land]
                    .grove
                    .as_ref()
                    .is_none_or(|v| v.profile != 11)
            {
                continue;
            }
            for [dx, dz] in [[1, 0], [0, 1]] {
                let outer = g.column(x + dx, z + dz).height;
                if h < outer + 4 {
                    continue;
                }
                slopes += 1;
                let y = outer + 1;
                let inner = g.column(x - dx, z - dz).height;
                if inner >= y + 8
                    && g.voxel([x, y, z]) != 0
                    && g.voxel([x - dx, y, z - dz]) == 0
                    && g.voxel([x - dx, y + 1, z - dz]) == 0
                    && g.voxel([x - dx * 2, y, z - dz * 2]) == 0
                {
                    if count < 4 {
                        eprintln!("screen {x} {y} {z} {dx} {dz} {inner} {h} {outer}");
                    }
                    count += 1;
                }
            }
        }
    }
    eprintln!("thin faces {count}/{slopes}");
    assert!(slopes > 0);
    assert_eq!(count, 0);
}

#[test]
fn geology_gabbro_outcrop_has_both_cover_and_exposed_rock() {
    let g = Generator::new(2026, geology()).unwrap();
    let mut rock = 0;
    let mut covered = 0;
    for z in -6600..-6480 {
        for x in -3420..-3150 {
            let h = g.column(x, z).height;
            if g.voxel([x, h, z]) == 909 {
                rock += 1;
            } else if g.voxel([x, h - 4, z]) == 909 {
                covered += 1;
            }
        }
    }
    eprintln!("green {rock}, buried {covered}");
    assert!(rock > 100 && covered > 100);
}

#[test]
fn geology_continuity_across_the_starting_archipelago() {
    for seed in [2026, 811, 7] {
        let g = Generator::new(seed, geology()).unwrap();
        // Before the shelf fade, turning off geology recovers the old
        // mesa shape while keeping both the climate and the rift in place.
        let mut old = geology();
        old.geology.clear();
        let old = Generator::new(seed, old).unwrap();
        let (mut grid, mut contacts, mut steps, mut was, mut now) = (0, 0, 0, 0, 0);
        let mut families = std::collections::BTreeSet::new();
        for z in (-6300..6300).step_by(179) {
            for x in (-6300..6300).step_by(173) {
                let c = g.column(x, z);
                let Some(grove) = &g.settings().biomes[c.land].grove else {
                    continue;
                };
                if c.height < 30 {
                    continue;
                }
                let mut last = None;
                let mut a: Option<[i32; 2]> = None;
                let mut b: Option<[i32; 2]> = None;
                for u in x..x + 32 {
                    let col = g.column(u, z);
                    if col.land != c.land {
                        break;
                    }
                    let rock = g.voxel([u, col.height - 8, z]);
                    if last.is_some_and(|r| r != rock) {
                        families.insert(grove.profile);
                        contacts += 1;
                        grid += i32::from(u.rem_euclid(12) == 0);
                    }
                    last = Some(rock);
                    if grove.profile == 11 {
                        let height = [old.column(u, z).height, col.height];
                        if let (Some([l, m]), Some([p, q])) = (a, b) {
                            steps += 1;
                            was += i32::from(i32::abs(height[0] - 2 * p + l) > 2);
                            now += i32::from(i32::abs(height[1] - 2 * q + m) > 2);
                        }
                        a = b;
                        b = Some(height);
                    }
                }
            }
        }
        eprintln!(
            "seed {seed}, {} families, grid {grid}/{contacts}, sharp changes {was} -> {now} of {steps}",
            families.len()
        );
        assert!(families.len() >= 10 && contacts > 200 && grid * 5 < contacts);
        assert!(steps > 100 && now * 2 < was);
    }
}

#[test]
fn flow_crosses_a_chunk_edge_before_either_neighbor_loads() {
    use wyram_core::{
        ChunkData,
        worldgen::{TILE_CELLS, TileColumns},
    };
    let mut s = geology();
    for b in &mut s.biomes {
        b.water = 777;
    }
    let build = || {
        Generator::new(2026, s.clone())
            .unwrap()
            .with_surface_flows(vec![vec![
                777, 8021, 8020, 8019, 8018, 8017, 8016, 8015, 8099,
            ]])
            .unwrap()
    };
    let g = build();
    let [x, y, z] = [-23616i32, 38, -2677i32];
    assert_eq!(g.voxel([x - 1, y, z]), 777);
    assert_eq!(g.voxel([x, y, z]), 8021);
    let from = [(x - 1) >> 4, y >> 4, z >> 4];
    let to = [x >> 4, y >> 4, z >> 4];
    let other = build();
    let data = other.chunk(to).unwrap();
    assert_eq!(data, g.computed_chunk(to).unwrap());
    assert_eq!(data, g.chunks(&[from, to]).unwrap()[1]);
    let index = (((y & 15) * 16 + (z & 15)) * 16 + (x & 15)) as usize;
    assert_eq!(ChunkData::parse(&data).unwrap().get(index), 8021);
    assert_eq!(g.voxel([x, y - 1, z]), 777);
    let key = [x, z].map(|n| n.div_euclid(TILE_CELLS));
    let tile = TileColumns::decode(&g.distant_tile(1, key, &[]).unwrap()).unwrap();
    let runs = tile.column(x.rem_euclid(TILE_CELLS), z.rem_euclid(TILE_CELLS));
    assert_eq!(runs.iter().find(|(top, _)| *top >= y).unwrap().1, 8021);
}
