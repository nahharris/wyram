use wyram_core::{
    read_block,
    worldgen::{Field, Generator, Settings, Structure, StructurePart, TILE_CELLS, TileColumns},
};

const BONE: u16 = 9;
const MARROW: u16 = 10;
const HEART: u16 = 11;

fn part(from: [f64; 3], to: [f64; 3], radius: [f64; 2], block: u16) -> StructurePart {
    StructurePart {
        from,
        to,
        radius,
        block,
    }
}

/// A spine 200 blocks long with ribs, crossing at least three regions of 64 blocks.
fn skeleton() -> Structure {
    let mut parts = vec![part(
        [-100.0, 30.0, 0.0],
        [100.0, 24.0, 0.0],
        [6.0, 2.0],
        BONE,
    )];
    for i in 0..8 {
        let x = f64::from(i) * 16.0 - 60.0;
        for side in [-1.0, 1.0] {
            parts.push(part(
                [x, 28.0, 0.0],
                [x, -6.0, side * 28.0],
                [3.0, 1.0],
                BONE,
            ));
        }
    }
    Structure {
        alternatives: vec![],
        hall: None,
        burial: None,
        water_depth: None,
        overgrowth: (0.0, 0),
        search: false,
        follow_ground: false,
        wear: 0.0,
        spacing: 512,
        density: 1.0,
        salt: 5,
        offset: 0,
        scale: [0.8, 1.2],
        max_slope: 1.0,
        parts,
    }
}

fn settings(structure: Structure) -> Settings {
    settings_of(0, structure)
}

/// A world of 512 blocks with a structure in one of its biomes.
fn settings_of(biome: usize, structure: Structure) -> Settings {
    let mut settings = Settings {
        min_y: -192,
        height: 512,
        islands: None,
        ..Settings::default()
    };
    settings.biomes[biome].structures.push(structure);
    settings
}

/// All structure blocks around one anchor, read from whole chunks.
fn collect(g: &Generator) -> Vec<([i32; 3], u16)> {
    let [x, _, z] = g.structure_anchors([-2048, -2048], [2048, 2048])[0];
    let side = 9;
    let (cx, cz) = (x.div_euclid(16), z.div_euclid(16));
    let mut found = vec![];
    for x in cx - side..=cx + side {
        for z in cz - side..=cz + side {
            let keys: Vec<_> = (-12..20).map(|y| [x, y, z]).collect();
            for (key, chunk) in keys.iter().zip(g.chunks(&keys).unwrap()) {
                for (i, id) in chunk.as_chunks::<2>().0.iter().enumerate() {
                    let id = u16::from_le_bytes(*id);
                    if id == BONE || id == MARROW {
                        let i = i as i32;
                        let p = [i % 16, i / 256, i / 16 % 16];
                        found.push((std::array::from_fn(|a| key[a] * 16 + p[a]), id));
                    }
                }
            }
        }
    }
    found
}

#[test]
fn a_structure_is_whole_across_chunks_and_regions_in_any_order() {
    let g = Generator::new(2026, settings(skeleton())).unwrap();
    let found = collect(&g);
    assert!(found.len() > 5_000, "only {} blocks", found.len());
    let extent = |axis: usize| {
        let values = found.iter().map(|(p, _)| p[axis]);
        values.clone().max().unwrap() - values.min().unwrap()
    };
    assert!(extent(0).max(extent(2)) > 128);
    // Chunks generated alone, as part of a column, and per block all agree.
    for (p, id) in found.iter().step_by(97) {
        assert_eq!(g.voxel(*p), *id);
        let key = p.map(|v| v.div_euclid(16));
        let [x, y, z] = p.map(|v| v.rem_euclid(16) as usize);
        assert_eq!(read_block(&g.chunk(key).unwrap(), x, y, z), Ok(*id));
    }
    let key = found[found.len() / 2].0.map(|v| v.div_euclid(16));
    let chunk = g.chunk(key).unwrap();
    for i in (0..4096).step_by(7) {
        let [x, y, z] = [i % 16, i / 256, i / 16 % 16];
        assert_eq!(
            read_block(&chunk, x, y, z).unwrap(),
            g.voxel([
                key[0] * 16 + x as i32,
                key[1] * 16 + y as i32,
                key[2] * 16 + z as i32
            ])
        );
    }
}

#[test]
fn remains_share_a_distance_across_biomes_and_prefer_their_home() {
    let mut home = skeleton();
    home.salt = 501;
    home.search = true;
    home.spacing = 1820;
    let mut world = settings(home);
    let mut away = world.biomes[0].clone();
    world.biomes[0].climate[0] = 0.4;
    away.climate[0] = 0.6;
    away.structures[0].density = 0.15;
    world.biomes.insert(1, away);
    let g = Generator::new(2026, world).unwrap();
    let anchors = g.structure_anchors([-32768; 2], [32768; 2]);
    let mut counts = [0; 2];
    let mut sum = 0.0;
    for &[x, _, z] in &anchors {
        if x.abs().max(z.abs()) > 28_000 {
            continue;
        }
        counts[g.column(x, z).land] += 1;
        let nearest = anchors
            .iter()
            .filter(|[a, _, b]| (*a, *b) != (x, z))
            .map(|[a, _, b]| i64::from(x - a).pow(2) + i64::from(z - b).pow(2))
            .min()
            .unwrap();
        sum += (nearest as f64).sqrt();
    }
    let mean = sum / f64::from(counts[0] + counts[1]);
    println!("mean {mean}, counts {counts:?}");
    assert!(counts[0] > 2 * counts[1] && counts[1] > 30);
    assert!((1170.0..1430.0).contains(&mean));
}

#[test]
fn tripling_the_choices_keeps_each_site_and_the_form_within_each_third() {
    // A small ball with a distinct block per slot makes the selected
    // alternative observable through the real instance and voxel readers.
    for (salt, width) in [(500, 4), (501, 3), (502, 4), (511, 5)] {
        let at = [0.0, 0.5, 0.0];
        let marker = |slot: u16| vec![part(at, at, [1.0; 2], 100 + slot)];
        let world = |count| {
            let s = Structure {
                salt,
                search: true,
                scale: [1.0; 2],
                parts: marker(0),
                alternatives: (1..count).map(marker).collect(),
                ..skeleton()
            };
            Generator::new(2026, settings(s)).unwrap()
        };

        let before = world(width);
        let after = world(3 * width);
        let sites = before.structure_anchors([-4096; 2], [4096; 2]);
        assert_eq!(sites, after.structure_anchors([-4096; 2], [4096; 2]));
        let mut seen = vec![false; usize::from(3 * width)];
        for site in sites {
            let slot = after.voxel(site) - 100;
            seen[usize::from(slot)] = true;
            assert_eq!(before.voxel(site), 100 + slot % width);
        }
        assert!(seen.iter().all(|&present| present));
    }
}

#[test]
fn querying_regions_separately_never_places_a_second_skeleton_in_the_same_cell() {
    let mut remains = skeleton();
    remains.search = true;
    remains.spacing = 1820;
    remains.density = 0.5;
    let g = Generator::new(2026, settings(remains)).unwrap();
    let mut whole = g.structure_anchors([-4096; 2], [4095; 2]);
    assert!(whole.len() > 8);
    let mut split = vec![];
    for x in (-4096..4096).step_by(64) {
        for z in (-4096..4096).step_by(64) {
            split.extend(g.structure_anchors([x, z], [x + 63, z + 63]));
        }
    }
    split.sort_unstable();
    whole.sort_unstable();
    assert_eq!(split, whole);
}

/// A generator remembers what it found. Whoever comes back after a long journey finds the
/// same structures as somebody who never left.
#[test]
fn a_long_journey_changes_no_structure() {
    let world = settings(Structure {
        search: true,
        spacing: 128,
        ..skeleton()
    });
    let traveller = Generator::new(2026, world.clone()).unwrap();
    // Far enough apart for places to take the memory of others, on both sides of zero.
    let stops: Vec<_> = (-24..24).map(|i| [i * 40, (i % 7) * 40]).collect();
    let visit = |g: &Generator, [x, z]: [i32; 2]| {
        let anchors = g.structure_anchors([x * 16, z * 16], [x * 16 + 255, z * 16 + 255]);
        (anchors, g.chunk([x, 3, z]).unwrap())
    };
    let first: Vec<_> = stops.iter().map(|stop| visit(&traveller, *stop)).collect();
    assert!(
        first
            .iter()
            .filter(|(anchors, _)| !anchors.is_empty())
            .count()
            > 24
    );
    for (stop, seen) in stops.iter().zip(&first).rev() {
        assert_eq!(&visit(&traveller, *stop), seen);
        let newcomer = Generator::new(2026, world.clone()).unwrap();
        assert_eq!(&visit(&newcomer, *stop), seen);
    }
}

#[test]
fn structures_reach_into_the_ground_and_never_replace_the_lowest_layer() {
    let mut structure = skeleton();
    structure.offset = -40;
    structure.parts = vec![part([0.0, -190.0, 0.0], [0.0, 60.0, 0.0], [9.0, 9.0], BONE)];
    let g = Generator::new(2026, settings(structure)).unwrap();
    let found = collect(&g);
    assert!(
        found
            .iter()
            .any(|(p, _)| p[1] < g.column(p[0], p[2]).height)
    );
    let low = g.bounds().0;
    assert!(found.iter().all(|(p, _)| p[1] > low));
    assert!(found.iter().any(|(p, _)| p[1] == low + 1));
}

#[test]
fn later_parts_replace_or_remove_earlier_ones_of_the_same_structure() {
    let at = [0.0, 20.0, 0.0];
    let mut structure = skeleton();
    structure.scale = [1.0, 1.0];
    structure.parts = vec![
        part(at, at, [14.0, 14.0], BONE),
        part(at, at, [10.0, 10.0], MARROW),
        part(at, at, [6.0, 6.0], 0),
    ];
    let g = Generator::new(2026, settings(structure)).unwrap();
    let found = collect(&g);
    let count = |id| found.iter().filter(|(_, other)| *other == id).count() as f64;
    let ball = |r: f64| 4.0 / 3.0 * std::f64::consts::PI * r * r * r;
    let ratio = count(BONE) / count(MARROW);
    let expected = (ball(14.0) - ball(10.0)) / (ball(10.0) - ball(6.0));
    assert!((ratio / expected - 1.0).abs() < 0.1, "{ratio} {expected}");
}

#[test]
fn structures_of_the_ocean_stand_under_water_and_those_of_the_surface_on_land() {
    for biome in [0, 1] {
        let mut structure = skeleton();
        structure.scale = [1.0, 1.0];
        structure.parts = vec![part([0.0; 3], [0.0, 3.0, 0.0], [2.0, 2.0], BONE)];
        let g = Generator::new(2026, settings_of(biome, structure)).unwrap();
        let mut anchors = 0;
        for z in -24..24 {
            for x in -24..24 {
                for p in g.structure_anchors([x * 512, z * 512], [x * 512 + 511, z * 512 + 511]) {
                    anchors += 1;
                    let height = g.column(p[0], p[2]).height;
                    // The sea floor bends more within the length of a structure.
                    let most = if biome == 0 { 1 } else { 3 };
                    assert!((p[1] - height - 1).abs() <= most, "{p:?} above {height}");
                    assert_eq!(height > 0, biome == 0, "biome {biome} at height {height}");
                }
            }
        }
        assert!(anchors > 100);
    }
}

#[test]
fn structures_lean_with_the_ground_below_them() {
    let mut structure = skeleton();
    structure.parts = vec![part([-90.0, 0.0, 0.0], [90.0, 0.0, 0.0], [5.0, 5.0], BONE)];
    let g = Generator::new(2026, settings(structure)).unwrap();
    let (mut leaning, mut level, mut columns) = (0, 0, 0);
    let anchors = g.structure_anchors([0, 0], [2560, 2560]);
    for [x, y, z] in anchors.into_iter().take(6) {
        for (dx, dz) in (-13..=13).flat_map(|dx| (-13..=13).map(move |dz| (dx * 8, dz * 8))) {
            if dx * dx + dz * dz > 110 * 110 {
                continue;
            }
            let ground = g.column(x + dx, z + dz).height;
            let beam = (ground - 60..ground + 60)
                .step_by(4)
                .find(|y| g.voxel([x + dx, *y, z + dz]) == BONE)
                .map(|bottom| bottom + 4);
            if let Some(beam) = beam {
                columns += 1;
                leaning += (beam - ground).abs();
                level += (y - ground).abs();
            }
        }
    }
    assert!(columns > 100);
    assert!(leaning * 4 < level * 3, "{leaning} leaning, {level} level");
}

#[test]
fn scattered_parts_rest_on_local_ground_even_in_a_dip() {
    let mut s = skeleton();
    s.scale = [1.0; 2];
    s.follow_ground = true;
    s.parts = [-96.0, 0.0, 96.0]
        .map(|x| part([x, 0.0, 0.0], [x, 0.0, 0.0], [2.5; 2], BONE))
        .into();
    let g = Generator::new(2026, settings(s)).unwrap();
    let mut supported = 0;
    let mut total = 0;
    for [x, _, z] in g
        .structure_anchors([-2048; 2], [2048; 2])
        .into_iter()
        .take(12)
    {
        // Search the ground along the circle on which either outer part can land.
        let mut hits = [false; 4];
        for i in 0..360 {
            let angle = f64::from(i).to_radians();
            let a = x + (96.0 * angle.cos()).round() as i32;
            let b = z + (96.0 * angle.sin()).round() as i32;
            if g.voxel([a, g.column(a, b).height + 1, b]) == BONE {
                hits[i as usize / 90] = true;
            }
        }
        supported += hits.into_iter().filter(|v| *v).count().min(2);
        total += 2;
    }
    assert!(supported * 5 >= total * 4, "{supported} of {total}");
}

#[test]
fn ground_following_bones_avoid_mesa_edges_even_when_slopes_cancel() {
    let mut bones = skeleton();
    bones.follow_ground = true;
    bones.max_slope = 0.25;
    bones.scale = [1.0; 2];
    let mut world = settings(bones);
    world.biomes[0].mesas = Some((Field::new(112.0, 201), 111));
    let g = Generator::new(2026, world).unwrap();
    let sites = g.structure_anchors([-4096; 2], [4096; 2]);
    assert!(!sites.is_empty());
    // The spine reaches 106 blocks. Its ring samples are 63 blocks out.
    for [x, _, z] in sites {
        let center = g.column(x, z).height;
        for (dx, dz) in [(63, 0), (0, 63), (44, 44), (44, -44)] {
            for sign in [-1, 1] {
                let rise = g.column(x + sign * dx, z + sign * dz).height - center;
                assert!(
                    16 * rise * rise <= dx * dx + dz * dz,
                    "rise of {rise} near {x}, {z}"
                );
            }
        }
    }
}

#[test]
fn burial_uses_the_chosen_scaled_solid_and_keeps_the_same_sites() {
    // A high cut and another form must not drive a short find deep underground.
    let shape = |y, id| {
        let at = [0.0, y, 0.0];
        vec![
            part(at, at, [2.0; 2], id),
            part([0.0, 90.0, 0.0], [0.0, 91.0, 0.0], [3.0; 2], 0),
        ]
    };
    let sites = |biome, chance| {
        let s = Structure {
            parts: shape(4.0, BONE),
            alternatives: vec![shape(18.0, MARROW)],
            scale: [1.5; 2],
            search: true,
            follow_ground: true,
            burial: Some((chance, 3)),
            water_depth: (biome == 1).then_some((8, 40)),
            ..skeleton()
        };
        Generator::new(2026, settings_of(biome, s)).unwrap()
    };

    for biome in [0, 1] {
        let (exposed, mixed, buried) = (sites(biome, 0.0), sites(biome, 0.68), sites(biome, 1.0));
        let survey = |g: &Generator| g.structure_anchors([-4096; 2], [4096; 2]);
        let anchors = survey(&exposed);
        assert_eq!(survey(&buried), anchors);
        assert_eq!(survey(&mixed), anchors);
        let (mut covered, mut short) = (0, 0);
        for &[x, _, z] in &anchors {
            let ground = exposed.column(x, z).height;
            if biome == 1 {
                assert!((8..=40).contains(&-ground));
            }
            let (top, id) = if exposed.voxel([x, ground + 9, z]) == BONE {
                short += 1;
                (ground + 9, BONE)
            } else {
                (ground + 30, MARROW)
            };
            assert_eq!(exposed.voxel([x, top, z]), id);
            assert_eq!(buried.voxel([x, ground - 3, z]), id);
            assert_ne!(buried.voxel([x, ground - 2, z]), id);
            assert_ne!(buried.voxel([x, top, z]), id);
            if mixed.voxel([x, top, z]) != id {
                covered += 1;
                assert_eq!(mixed.voxel([x, ground - 3, z]), id);
            }
        }
        assert!(short > 0 && short < anchors.len());
        assert!(
            covered * 2 > anchors.len() && covered < anchors.len(),
            "{covered}/{}",
            anchors.len()
        );
    }
}

#[test]
fn a_rising_bank_swallows_the_end_instead_of_lifting_it() {
    // Compare identical headings and sites, with and without a bank.
    let make = |burial| {
        let ends = [-90.0, 90.0].map(|x| part([x, 0.0, 0.0], [x, 0.0, 0.0], [4.0; 2], BONE));
        let s = Structure {
            scale: [1.0; 2],
            follow_ground: true,
            burial,
            parts: ends.into(),
            ..skeleton()
        };
        Generator::new(2026, settings(s)).unwrap()
    };
    let (draped, banked) = (make(None), make(Some((0.0, 3))));
    let mut uphill = false;
    let mut downhill = false;
    for [x, _, z] in draped.structure_anchors([-4096; 2], [4096; 2]) {
        let center = draped.column(x, z).height;
        for degree in (0..360).step_by(2) {
            let a = f64::from(degree).to_radians();
            let px = x + (90.0 * a.cos()).round() as i32;
            let pz = z + (90.0 * a.sin()).round() as i32;
            let local = draped.column(px, pz).height;
            let p = [px, local, pz];
            if (local - center).abs() > 10 && draped.voxel(p) == BONE {
                if local > center {
                    assert_ne!(banked.voxel(p), BONE);
                    // The end is still there, in the rock, at the level of the center.
                    uphill |= banked.voxel([px, center, pz]) == BONE;
                } else {
                    assert_eq!(banked.voxel(p), BONE);
                    downhill = true;
                }
            }
        }
        if uphill && downhill {
            return;
        }
    }
    panic!("missing uphill or downhill example");
}

#[test]
fn a_thin_buried_find_does_not_resurface_on_distant_tiles() {
    let s = Structure {
        scale: [1.0; 2],
        follow_ground: true,
        burial: Some((1.0, 3)),
        parts: vec![part([0.0; 3], [0.0; 3], [2.0; 2], BONE)],
        ..skeleton()
    };
    let g = Generator::new(2026, settings(s)).unwrap();
    let [x, _, z] = g.structure_anchors([-2048; 2], [2048; 2])[0];
    let top = g.column(x, z).height - 3;
    assert_eq!(g.voxel([x, top, z]), BONE);
    for cell in [2, 4, 8, 16] {
        let [cx, cz] = [x, z].map(|v| v.div_euclid(cell));
        let key = [cx, cz].map(|v| v.div_euclid(TILE_CELLS));
        let tile = TileColumns::decode(&g.distant_tile(cell, key, &[]).unwrap()).unwrap();
        let runs = tile.column(cx.rem_euclid(TILE_CELLS), cz.rem_euclid(TILE_CELLS));
        assert!(runs.iter().all(|&(y, id)| id != BONE || y <= top));
    }
}

#[test]
fn tops_carry_soil_and_plants_across_chunk_boundaries() {
    let make = |chance, overgrowth| {
        let s = Structure {
            scale: [1.0; 2],
            follow_ground: true,
            burial: Some((chance, 4)),
            overgrowth,
            parts: vec![part([0.0, 6.5, 0.0], [0.0, 6.5, 0.0], [2.0; 2], BONE)],
            ..skeleton()
        };
        Generator::new(2026, settings(s)).unwrap()
    };
    let plants = (1.0, 12);
    let (grown, bare, buried) = (make(0.0, plants), make(0.0, (0.0, 0)), make(1.0, plants));
    let mut crossed = false;
    for [x, _, z] in grown.structure_anchors([-8192; 2], [8192; 2]) {
        let top = grown.column(x, z).height + 9;
        if top.rem_euclid(16) != 15 {
            continue;
        }
        assert_eq!(grown.voxel([x, top, z]), BONE);
        assert_eq!(bare.voxel([x, top, z]), BONE);
        assert_eq!(bare.voxel([x, top + 1, z]), 0);
        assert_eq!(buried.voxel([x, top - 13, z]), BONE);
        assert_ne!(buried.voxel([x, top - 12, z]), BONE);
        let above = [x, top + 1, z].map(|v| v.div_euclid(16));
        let chunk = grown.chunk(above).unwrap();
        for dy in 0..3 {
            let p = [x, top + 1 + dy, z];
            assert_eq!(
                grown.voxel(p),
                read_block(
                    &chunk,
                    x.rem_euclid(16) as usize,
                    dy as usize,
                    z.rem_euclid(16) as usize
                )
                .unwrap()
            );
        }
        if grown.voxel([x, top + 3, z]) == 12 {
            assert_eq!(grown.voxel([x, top + 2, z]), 1);
            assert_eq!(grown.voxel([x, top + 1, z]), 2);
            assert_eq!(grown.surface_spawn_height(x, z), top + 4);
            crossed = true;
            break;
        }
    }
    assert!(crossed, "plant above a seam");
}

#[test]
fn soil_rests_on_a_broken_trunk_but_not_across_its_hollow() {
    let s = Structure {
        scale: [1.0; 2],
        follow_ground: true,
        overgrowth: (1.0, 12),
        parts: vec![
            part([0., 0., 0.], [0., 24., 0.], [8.; 2], BONE),
            part([0., 0., 0.], [0., 24., 0.], [6.; 2], HEART),
            // A flat break across all the layers, followed by the shaft.
            part([0., 24., 0.], [0., 23.99, 0.], [10., 0.], 0),
            part([0., -3., 0.], [0., 27., 0.], [2.; 2], 0),
        ],
        ..skeleton()
    };
    let g = Generator::new(2026, settings(s)).unwrap();
    let [x, _, z] = g.structure_anchors([-2048; 2], [2048; 2])[0];
    let top = g.column(x, z).height + 24;
    assert_eq!(g.voxel([x, top, z]), 0);
    assert_eq!(g.voxel([x, top + 1, z]), 0);
    assert_eq!(g.voxel([x + 4, top, z]), HEART);
    let above = [x + 4, top + 1, z];
    let soil = g.voxel(above);
    assert!(matches!(soil, 1 | 2));
    let chunk = g.chunk(above.map(|n| n.div_euclid(16))).unwrap();
    let [a, b, c] = above.map(|n| n.rem_euclid(16) as usize);
    assert_eq!(read_block(&chunk, a, b, c), Ok(soil));
}

#[test]
fn places_steeper_than_the_limit_have_no_structure() {
    let anchors = |max_slope| {
        let mut structure = skeleton();
        structure.max_slope = max_slope;
        let g = Generator::new(2026, settings(structure)).unwrap();
        g.structure_anchors([-4096, -4096], [4096, 4096])
    };
    let (gentle, all) = (anchors(0.1), anchors(1.0));
    assert!(!gentle.is_empty() && gentle.len() < all.len());
    assert!(gentle.iter().all(|anchor| all.contains(anchor)));
}

#[test]
fn the_player_spawns_on_open_ground_beside_structures() {
    let mut structure = skeleton();
    structure.spacing = 128;
    structure.parts = vec![part(
        [-60.0, 90.0, 0.0],
        [60.0, 90.0, 0.0],
        [30.0, 30.0],
        BONE,
    )];
    let g = Generator::new(2026, settings(structure)).unwrap();
    let [x, y, z] = g.spawn();
    assert!((y..=g.bounds().1).all(|y| g.voxel([x, y, z]) != BONE));
}

#[test]
fn wear_only_takes_blocks_from_the_surface_and_never_fills_an_opening() {
    let mut s = skeleton();
    let at = [0.0, 48.5, 0.0];
    s.parts = vec![part(at, at, [12.0; 2], BONE), part(at, at, [5.0; 2], 0)];
    s.scale = [1.0; 2];
    let world = |wear| Generator::new(2026, settings(Structure { wear, ..s.clone() })).unwrap();
    let intact = world(0.0);
    let [x, y, z] = intact.structure_anchors([-2048; 2], [2048; 2])[0];
    let center = [x, y + 48, z];
    let mut keys = vec![];
    let around = |v: i32| (v - 12).div_euclid(16)..=(v + 12).div_euclid(16);
    for a in around(x) {
        for b in around(center[1]) {
            for c in around(z) {
                keys.push([a, b, c]);
            }
        }
    }
    let mut previous = std::collections::HashSet::new();
    for wear in [0.0, 0.25, 0.6, 1.0] {
        let g = world(wear);
        let mut found = std::collections::HashSet::new();
        keys.reverse();
        for (key, data) in keys.iter().zip(g.chunks(&keys).unwrap()) {
            let chunk = wyram_core::ChunkData::parse(&data).unwrap();
            for i in 0..4096 {
                let offset = [i % 16, i / 256, i / 16 % 16];
                let p = std::array::from_fn(|a| key[a] * 16 + offset[a] as i32);
                let distance: i32 = (0..3).map(|a| (p[a] - center[a]).pow(2)).sum();
                let bone = chunk.get(i) == BONE;
                if wear == 0.0 {
                    assert_eq!(bone, (26..=144).contains(&distance), "{p:?}");
                }
                if i % 211 == 0 {
                    assert_eq!(bone, g.voxel(p) == BONE);
                }
                if bone {
                    found.insert(p);
                }
            }
        }
        assert!(!found.is_empty());
        if wear > 0.0 {
            assert!(found.len() < previous.len() && found.is_subset(&previous));
        }
        previous = found;
    }
}

#[test]
fn a_worn_layer_can_reveal_an_opening_or_an_earlier_material() {
    let mut s = skeleton();
    let center = [0.0, 48.5, 0.0];
    let edge = [0.0, 54.5, 0.0];
    s.scale = [1.0; 2];
    s.parts = vec![
        part(center, center, [12.0; 2], BONE),
        part(center, center, [5.0; 2], 0),
        part(center, center, [0.0; 2], MARROW),
        part(edge, edge, [0.0; 2], MARROW),
    ];
    let intact = Generator::new(2026, settings(s.clone())).unwrap();
    let [x, y, z] = intact.structure_anchors([-2048; 2], [2048; 2])[0];
    s.wear = 1.0;
    let worn = Generator::new(2026, settings(s)).unwrap();
    for (h, expected) in [(y + 48, 0), (y + 54, BONE)] {
        let p = [x, h, z];
        assert_eq!(intact.voxel(p), MARROW);
        assert_eq!(worn.voxel(p), expected);
        let bytes = worn.chunk(p.map(|v| v.div_euclid(16))).unwrap();
        let offset = p.map(|v| v.rem_euclid(16) as usize);
        let i = offset[1] * 256 + offset[2] * 16 + offset[0];
        assert_eq!(
            wyram_core::ChunkData::parse(&bytes).unwrap().get(i),
            expected
        );
    }
}

#[test]
fn wear_breaks_thin_ends_without_severing_the_middle_of_a_thick_arch() {
    let mut s = skeleton();
    s.parts = vec![part([0.0, 0.5, 0.0], [0.0, 120.5, 0.0], [4.0, 0.25], BONE)];
    s.scale = [1.0; 2];
    let intact = Generator::new(2026, settings(s.clone())).unwrap();
    s.wear = 1.0;
    let worn = Generator::new(2026, settings(s)).unwrap();
    let [x, y, z] = intact.structure_anchors([-2048; 2], [2048; 2])[0];
    let mut broken = 0;
    for h in 0..=120 {
        let p = [x, y + h, z];
        assert_eq!(intact.voxel(p), BONE);
        if h <= 64 {
            assert_eq!(worn.voxel(p), BONE, "lost the core at {p:?}");
        } else if worn.voxel(p) != BONE {
            broken += 1;
        }
    }
    assert!(broken > 0);
}

/// A trunk of three layers. Its top is taken off by a cut that tapers to
/// nothing over a hundredth of a block, which is half a ball with a flat face.
fn trunk(wear: f64) -> Structure {
    let layer = |r, block| part([0.0, -12.0, 0.0], [0.0, 60.0, 0.0], [r, r], block);
    Structure {
        scale: [1.0; 2],
        wear,
        parts: vec![
            layer(20.0, BONE),
            layer(17.0, MARROW),
            layer(5.0, HEART),
            part([0.0, 60.0, 0.0], [0.0, 59.99, 0.0], [26.0, 0.0], 0),
        ],
        ..skeleton()
    }
}

#[test]
fn a_tapered_cut_breaks_a_trunk_off_flat_and_wear_keeps_its_layers_nested() {
    let g = Generator::new(2026, settings(trunk(0.3))).unwrap();
    let [ax, ay, az] = g.structure_anchors([-2048; 2], [2048; 2])[0];
    let layers = [HEART, MARROW, BONE];
    let (mut counts, mut bare) = ([0; 3], 0);
    for dx in -24..=24 {
        for dz in -24..=24 {
            let (x, z) = (ax + dx, az + dz);
            let apart = (f64::from(dx).powi(2) + f64::from(dz).powi(2)).sqrt();
            // Nothing stays above the break, not even the rounded end of the trunk.
            for y in ay + 60..ay + 104 {
                assert_eq!(g.voxel([x, y, z]), 0, "above the break at {dx} {dz}");
            }
            for y in [ay + 30, ay + 59] {
                let found = g.voxel([x, y, z]);
                // Wear moves every layer inward and never past the next one.
                let inner = [5.0, 17.0, 20.0];
                match layers.iter().position(|id| *id == found) {
                    Some(layer) => {
                        assert!(apart <= inner[layer] + 0.71, "{found} at {dx} {dz}");
                        counts[layer] += 1;
                    }
                    None => assert!(found == 0 || apart > 20.0, "{found} at {dx} {dz}"),
                }
                assert!(found != 0 || apart > 16.0, "a hole at {dx} {dz}");
                assert!(found == HEART || apart > 3.5, "no heart at {dx} {dz}");
                let open = [[1, 0], [-1, 0], [0, 1], [0, -1]]
                    .iter()
                    .any(|[a, b]| g.voxel([x + a, y, z + b]) == 0);
                bare += usize::from(found == MARROW && open);
            }
            // The face of the break is whole: one can walk across it.
            assert!(apart > 15.0 || g.voxel([x, ay + 59, z]) > 0);
        }
    }
    assert!(counts.iter().all(|count| *count > 50), "{counts:?}");
    // The bark stays between the wood and the air around the trunk.
    assert!(bare * 200 < counts[1], "{bare} of {} bare", counts[1]);

    // Chunks agree with single places across the break.
    let key = [ax, ay + 59, az].map(|v| v.div_euclid(16));
    let data = g.chunk(key).unwrap();
    let chunk = wyram_core::ChunkData::parse(&data).unwrap();
    for i in 0..4096 {
        let offset = [i % 16, i / 256, i / 16 % 16];
        let p = std::array::from_fn(|a| key[a] * 16 + offset[a] as i32);
        assert_eq!(chunk.get(i), g.voxel(p), "{p:?}");
    }

    // Every ring of distant tiles shows the same break at the same height.
    for cell in [2, 4, 8, 16] {
        let [cx, cz] = [ax, az].map(|v| v.div_euclid(cell));
        let key = [cx, cz].map(|v| v.div_euclid(TILE_CELLS));
        let tile = TileColumns::decode(&g.distant_tile(cell, key, &[]).unwrap()).unwrap();
        let runs = tile.column(cx.rem_euclid(TILE_CELLS), cz.rem_euclid(TILE_CELLS));
        let at = |y| {
            runs.iter()
                .find(|(top, _)| y <= *top)
                .map_or(0, |(_, id)| *id)
        };
        let p = |y| [cx * cell + cell / 2, y, cz * cell + cell / 2];
        for y in ay + 40..ay + 104 {
            assert_eq!(at(y) > 0, g.voxel(p(y)) > 0, "cell {cell}, {:?}", p(y));
        }
        assert!(at(ay + 59) > 0 && at(ay + 60) == 0, "cell {cell}");
    }
}

/// The bark is three blocks thick and a distant cell up to 32 blocks wide. A cell that
/// samples the wood behind the bark would paint the side of the trunk with wood.
#[test]
fn distant_cells_at_the_surface_of_a_layered_trunk_show_its_outer_layer() {
    let g = Generator::new(2026, settings(trunk(0.0))).unwrap();
    let [ax, ay, az] = g.structure_anchors([-2048; 2], [2048; 2])[0];
    for cell in [1, 2, 4, 8, 16, 32] {
        let mut tiles = std::collections::HashMap::new();
        let mut at = |cx: i32, cz: i32, y: i32| {
            let key = [cx, cz].map(|v| v.div_euclid(TILE_CELLS));
            let tile = tiles.entry(key).or_insert_with(|| {
                TileColumns::decode(&g.distant_tile(cell, key, &[]).unwrap()).unwrap()
            });
            tile.column(cx.rem_euclid(TILE_CELLS), cz.rem_euclid(TILE_CELLS))
                .iter()
                .find(|(top, _)| y <= *top)
                .map_or(0, |(_, id)| *id)
        };
        let [mx, mz] = [ax, az].map(|v| v.div_euclid(cell));
        let reach = 48 / cell;
        let (mut surface, mut inside) = (0, 0);
        for cx in mx - reach..=mx + reach {
            for cz in mz - reach..=mz + reach {
                for y in [ay + 30, ay + 44, ay + 58] {
                    let found = at(cx, cz, y);
                    if cell == 1 {
                        assert_eq!(found, g.voxel([cx, y, cz]), "single block at {cx} {y} {cz}");
                    }
                    if ![BONE, MARROW, HEART].contains(&found) {
                        continue;
                    }
                    let open = [[1, 0], [-1, 0], [0, 1], [0, -1]]
                        .iter()
                        .any(|[a, b]| at(cx + a, cz + b, y) == 0);
                    if open {
                        assert_eq!(found, BONE, "cell {cell} at {cx} {cz} {y}");
                        surface += 1;
                    } else {
                        inside += usize::from(found != BONE);
                    }
                }
            }
        }
        // At 32 blocks a single column can represent the entire trunk.
        let minimum = if cell == 32 { 3 } else { 12 };
        assert!(
            surface >= minimum,
            "cell {cell}: {surface} cells at the surface"
        );
        // The layers behind still show on the break, until a cell is as wide as they are.
        assert!(
            cell > 8 || inside > 0,
            "cell {cell}: only the outer layer is left"
        );
    }
}

/// A distant cell draws a thin trunk wider than it is, up to 11.32 blocks through
/// ring four, and a cut never wider. A cut of 10 blocks would leave the widened
/// end of the trunk above the break. One of 12 reaches around it through ring four.
#[test]
fn distant_cells_show_nothing_above_a_break_wider_than_their_drawing() {
    let layer = |r, block| part([0.0, -12.0, 0.0], [0.0, 60.0, 0.0], [r, r], block);
    let thin = Structure {
        parts: vec![
            layer(8.0, BONE),
            layer(6.0, MARROW),
            layer(2.0, HEART),
            part([0.0, 60.0, 0.0], [0.0, 59.99, 0.0], [12.0, 0.0], 0),
        ],
        ..trunk(0.0)
    };
    let g = Generator::new(2026, settings(thin)).unwrap();
    let [ax, ay, az] = g.structure_anchors([-2048; 2], [2048; 2])[0];
    for cell in [2, 4, 8, 16] {
        let [mx, mz] = [ax, az].map(|v| v.div_euclid(cell));
        let mut seen = 0;
        for cx in mx - 2..=mx + 2 {
            for cz in mz - 2..=mz + 2 {
                let key = [cx, cz].map(|v| v.div_euclid(TILE_CELLS));
                let tile = TileColumns::decode(&g.distant_tile(cell, key, &[]).unwrap()).unwrap();
                let runs = tile.column(cx.rem_euclid(TILE_CELLS), cz.rem_euclid(TILE_CELLS));
                let at = |y| {
                    runs.iter()
                        .find(|(top, _)| y <= *top)
                        .map_or(0, |(_, id)| *id)
                };
                for y in ay + 60..ay + 90 {
                    assert_eq!(at(y), 0, "cell {cell} at {cx} {cz}, {} up", y - ay);
                }
                seen += usize::from(at(ay + 50) > 0);
            }
        }
        // The trunk itself is still there, also where it is thinner than a cell.
        assert!(seen > 0, "cell {cell}: the trunk is gone");
    }
}

/// Two layers of one trunk, each built alone at the same place. At full wear the inner
/// one is left only where the outer one is left too. So wear moves the layers in
/// together and never lays the inner one bare.
#[test]
fn at_full_wear_an_inner_layer_is_left_only_where_the_outer_one_is() {
    for (outer, inner) in [(20.0, 17.0), (7.0, 6.0), (3.0, 2.0)] {
        let alone = |radius: f64| {
            let parts = vec![
                part([0.0, -12.0, 0.0], [0.0, 60.0, 0.0], [radius; 2], BONE),
                // The same reach for both, so both find the same place.
                part([60.0, 0.0, 0.0], [60.0, 4.0, 0.0], [1.0; 2], BONE),
            ];
            Generator::new(
                2026,
                settings(Structure {
                    parts,
                    ..trunk(1.0)
                }),
            )
            .unwrap()
        };
        let (around, within) = (alone(outer), alone(inner));
        let [ax, ay, az] = around.structure_anchors([-2048; 2], [2048; 2])[0];
        assert_eq!(
            [ax, ay, az],
            within.structure_anchors([-2048; 2], [2048; 2])[0]
        );
        let reach = outer as i32 + 2;
        let (mut left, mut worn) = (0, 0);
        for dx in -reach..=reach {
            for dz in -reach..=reach {
                let apart = (f64::from(dx).powi(2) + f64::from(dz).powi(2)).sqrt();
                for y in ay + 30..ay + 56 {
                    let p = [ax + dx, y, az + dz];
                    let (a, b) = (around.voxel(p) == BONE, within.voxel(p) == BONE);
                    assert!(a || !b, "radius {inner} outside {outer} at {dx} {dz}");
                    left += usize::from(b);
                    worn += usize::from(!a && apart < outer - 0.75);
                }
            }
        }
        assert!(
            left > 0 && worn > 0,
            "{outer}: {left} left, {worn} worn away"
        );
    }
}

#[test]
fn unbounded_structures_are_rejected() {
    let reject = |change: fn(&mut Structure)| {
        let mut structure = skeleton();
        change(&mut structure);
        assert!(Generator::new(1, settings(structure)).is_err());
    };
    reject(|s| s.parts.clear());
    reject(|s| s.parts = vec![s.parts[0].clone(); 1025]);
    reject(|s| s.parts[0].to[0] = f64::NAN);
    reject(|s| s.parts[0].to[0] = 260.0);
    reject(|s| s.parts[0].radius[0] = -1.0);
    reject(|s| s.scale = [1.0, 3.0]);
    reject(|s| s.scale = [1.2, 0.8]);
    reject(|s| s.spacing = 64);
    reject(|s| s.density = 1.5);
    reject(|s| s.offset = 500);
    reject(|s| s.max_slope = 1.5);
    reject(|s| s.wear = -0.1);
    reject(|s| s.wear = 1.1);
    reject(|s| s.wear = f64::NAN);
    reject(|s| s.burial = Some((0.5, 3)));
    reject(|s| {
        s.follow_ground = true;
        s.burial = Some((f64::NAN, 3));
    });
    reject(|s| s.water_depth = Some((1, 48)));
    reject(|s| s.overgrowth = (1.2, 0));
    reject(|s| s.overgrowth = (0.0, 5));
}

#[test]
fn biome_borders_are_coherent_and_solid_away_from_the_border() {
    let mut s = Settings {
        blend: 0.2,
        ..Settings::default()
    };
    let mut other = s.biomes[0].clone();
    s.biomes[0].climate[0] = 0.4;
    other.climate[0] = 0.6;
    s.biomes.insert(1, other);
    let changes = |borders| {
        let g = Generator::new(
            2026,
            Settings {
                borders,
                ..s.clone()
            },
        )
        .unwrap();
        let mut changed = 0;
        let mut counts = [0; 2];
        for x in -1024..1024 {
            for z in (-1024..1024).step_by(64) {
                let column = g.column(x, z);
                let next = g.column(x + 1, z);
                if column.sea.is_some() || next.sea.is_some() {
                    continue;
                }
                counts[column.land] += 1;
                changed += usize::from(column.land != next.land);
                if borders.is_some() && g.air([x, 200, z])[column.land] < 0.05 {
                    panic!("a biome appears where it has almost no weight");
                }
            }
        }
        assert!(counts.iter().all(|count| *count > 2_000), "{counts:?}");
        changed as f64 / (counts[0] + counts[1]) as f64
    };
    let scattered = changes(None);
    let coherent = changes(Some(Field::new(96.0, 67)));
    assert!(scattered > 0.2, "{scattered}");
    assert!(coherent < 0.02, "{coherent}");
}

#[test]
fn six_independent_populations_fit_beside_the_woodland_but_a_seventh_is_refused() {
    let mut world = settings(skeleton());
    for salt in 6..=10 {
        world.biomes[0]
            .structures
            .push(Structure { salt, ..skeleton() });
    }
    let g = Generator::new(2026, world.clone()).expect("six populations");
    let area = |g: &Generator| g.structure_anchors([-1024, -1024], [1024, 1024]);
    let mut expected = vec![];
    for population in &world.biomes[0].structures {
        let anchors = area(&Generator::new(2026, settings(population.clone())).unwrap());
        assert!(!anchors.is_empty());
        expected.extend(anchors);
    }
    assert_eq!(area(&g), expected);
    world.biomes[0].structures.push(Structure {
        salt: 11,
        ..skeleton()
    });
    assert!(Generator::new(2026, world).is_err());
}
