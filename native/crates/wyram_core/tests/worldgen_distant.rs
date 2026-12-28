use std::collections::HashMap;
mod worlds;
use worlds::{BONE, CEILING, CRYSTAL, FLOOR, places, worlds};
use wyram_core::{
    ChunkData,
    worldgen::{
        Feature, Generator, Realm, Settings, Structure, StructurePart, TILE_CELLS, TileColumns,
    },
};

fn settings() -> Settings {
    let mut settings = worlds::low();
    settings.biomes[0].structures.push(Structure {
        alternatives: vec![],
        hall: None,
        burial: None,
        water_depth: None,
        overgrowth: (0.0, 0),
        search: false,
        follow_ground: false,
        wear: 0.0,
        spacing: 256,
        density: 1.0,
        salt: 5,
        offset: 0,
        scale: [1.0, 1.0],
        max_slope: 1.0,
        parts: vec![
            StructurePart {
                from: [-60.0, 30.0, 0.0],
                to: [60.0, 30.0, 0.0],
                radius: [6.0, 4.0],
                block: BONE,
            },
            StructurePart {
                from: [0.0, 30.0, -8.0],
                to: [0.0, 30.0, 8.0],
                radius: [3.0, 3.0],
                block: 0,
            },
        ],
    });
    settings
}

fn tile(g: &Generator, cell: i32, key: [i32; 2]) -> TileColumns {
    TileColumns::decode(&g.distant_tile(cell, key, &[]).unwrap()).unwrap()
}

/// The block of a run-length column at `y`, or air above its last run.
fn at(runs: &[(i32, u16)], y: i32) -> u16 {
    runs.iter()
        .find(|(top, _)| y <= *top)
        .map_or(0, |(_, id)| *id)
}

#[test]
fn single_blocks_match_the_surface_and_every_block_above_it() {
    let g = Generator::new(2026, settings()).unwrap();
    for key in [[20, 20], [-6, 8], [0, -40]] {
        let tile = tile(&g, 1, key);
        for cx in (0..32).step_by(3) {
            for cz in (0..32).step_by(3) {
                let [x, z] = [key[0] * 32 + cx, key[1] * 32 + cz];
                let runs = tile.column(cx, cz);
                for y in g.column(x, z).height..=g.bounds().1 {
                    assert_eq!(at(runs, y), g.voxel([x, y, z]), "{x} {y} {z}");
                }
            }
        }
    }
}

#[test]
fn a_cell_holds_the_blocks_of_the_column_in_its_middle() {
    let g = Generator::new(2026, settings()).unwrap();
    let (low, high) = g.bounds();
    let (mut trees, mut bones, mut islands, mut holes) = (0, 0, 0, 0);
    for key in [[10, 10], [-3, 4], [12, 9], [0, -20], [11, 12], [13, 13]] {
        let tile = tile(&g, 2, key);
        assert_eq!(tile.low(), low);
        for (cx, cz) in (0..TILE_CELLS).flat_map(|x| (0..TILE_CELLS).map(move |z| (x, z))) {
            if (cx * 7 + cz * 13) % 11 != 0 {
                continue;
            }
            let x = (key[0] * TILE_CELLS + cx) * 2 + 1;
            let z = (key[1] * TILE_CELLS + cz) * 2 + 1;
            let runs = tile.column(cx, cz);
            let ground = g.column(x, z).height;
            islands += i32::from(g.column(x, z).island.is_some());
            for y in low..=high {
                let expected = g.voxel([x, y, z]);
                let found = at(runs, y);
                if y <= ground {
                    // Only the surface matters from afar: caves below it are filled.
                    assert!(expected == 0 || found > 0, "hole at {x} {y} {z}");
                } else {
                    assert_eq!(expected == 0, found == 0, "{x} {y} {z}: {expected} {found}");
                    let covered = y < high && g.voxel([x, y + 1, z]) > 0;
                    if !covered {
                        assert_eq!(expected, found, "top at {x} {y} {z}");
                    }
                    bones += i32::from(found == BONE);
                    trees += i32::from(found > 0 && found != BONE && expected == found);
                }
            }
            holes += i32::from(at(runs, ground + 1) == 0);
        }
    }
    let seen = (trees, bones, islands, holes);
    assert!(
        trees > 100 && bones > 100 && islands > 10 && holes > 300,
        "{seen:?}"
    );
}

#[test]
fn a_pitted_surface_keeps_the_same_holes_before_widening() {
    let mut world = settings();
    let s = &mut world.biomes[0].structures[0];
    s.wear = 0.9;
    s.parts.truncate(1);
    s.parts[0].radius = [16.0; 2];
    let g = Generator::new(2026, world).unwrap();
    let [x, y, z] = g.structure_anchors([-2048; 2], [2048; 2])[0];
    for cell in [16, 8, 4, 2] {
        let [cx, cz] = [x, z].map(|v| v.div_euclid(cell));
        let key = [cx, cz].map(|v| v.div_euclid(TILE_CELLS));
        let distant = tile(&g, cell, key);
        let runs = distant.column(cx.rem_euclid(TILE_CELLS), cz.rem_euclid(TILE_CELLS));
        let mut seen = 0;
        for h in y + 10..=y + 50 {
            let p = [cx * cell + cell / 2, h, cz * cell + cell / 2];
            let bone = g.voxel(p) == BONE;
            assert_eq!(at(runs, h) == BONE, bone, "cell {cell}, {p:?}");
            seen += usize::from(bone);
        }
        assert!(
            (1..32).contains(&seen),
            "expected a worn cross section, got {seen}"
        );
    }
}

#[test]
fn even_a_thin_upright_at_a_cell_corner_survives_every_ring() {
    let mut world = settings();
    let s = &mut world.biomes[0].structures[0];
    s.parts = vec![StructurePart {
        from: [0.0, 1.0, 0.0],
        to: [0.0, 16.0, 0.0],
        radius: [0.9; 2],
        block: BONE,
    }];
    let g = Generator::new(2026, world).unwrap();
    let anchors = g.structure_anchors([-4096; 2], [4096; 2]);
    for cell in [1, 2, 4, 8, 16, 32] {
        let &[x, y, z] = anchors
            .iter()
            .find(|[x, _, z]| x.rem_euclid(cell) == 0 && z.rem_euclid(cell) == 0)
            .unwrap();
        let [cx, cz] = [x, z].map(|v| v.div_euclid(cell));
        let key = [cx, cz].map(|v| v.div_euclid(TILE_CELLS));
        let distant = tile(&g, cell, key);
        let runs = distant.column(cx.rem_euclid(TILE_CELLS), cz.rem_euclid(TILE_CELLS));
        assert_eq!(at(runs, y + 8), BONE, "cell {cell}, anchor {x} {z}");
    }
}

/// All blocks above one cell of a chunk column, from the lowest one up.
fn blocks(chunks: &[Vec<u8>], x: usize, z: usize) -> Vec<u16> {
    let read = |chunk: &Vec<u8>| {
        let data = ChunkData::parse(chunk).unwrap();
        (0..16)
            .map(|y| data.get((y * 16 + z) * 16 + x))
            .collect::<Vec<_>>()
    };
    chunks.iter().flat_map(read).collect()
}

#[test]
fn tiles_agree_with_the_chunks_of_every_kind_of_world() {
    // Trunks and thin parts are widened, so they may stand where a chunk has none.
    const WIDENED: [u16; 2] = [5, BONE];
    // What only caves have, which tiles leave out below the surface.
    const HIDDEN: [u16; 4] = [0, CRYSTAL, CEILING, FLOOR];
    let (mut opened, mut islands) = (0, 0);
    for (name, settings) in worlds() {
        let liquid = |id| id == 0 || settings.biomes.iter().any(|b| b.water == id);
        let g = Generator::new(2026, settings.clone()).unwrap();
        let (low, high) = g.bounds();
        for [x, z] in places(11, 12) {
            let keys: Vec<_> = (low / 16..=high / 16).map(|y| [x, y, z]).collect();
            let chunks = g.chunks(&keys).unwrap();
            let tile = tile(&g, 2, [x.div_euclid(4), z.div_euclid(4)]);
            for (cx, cz) in (0..8).flat_map(|x| (0..8).map(move |z| (x, z))) {
                let blocks = blocks(&chunks, cx * 2 + 1, cz * 2 + 1);
                let column = g.column(x * 16 + cx as i32 * 2 + 1, z * 16 + cz as i32 * 2 + 1);
                let runs = tile.column(
                    x.rem_euclid(4) * 8 + cx as i32,
                    z.rem_euclid(4) * 8 + cz as i32,
                );
                // Caves are filled, with the plants in them, below the first block of the ground or of an island.
                let (mut covered, mut above) = (false, 0);
                assert!(runs.windows(2).all(|pair| pair[0].1 != pair[1].1));
                // The surface covers a whole cell, and the usual layers follow below it.
                let mut surface = 0;
                for (i, id) in blocks.into_iter().enumerate().rev() {
                    let y = low + i as i32;
                    let place = format!("{name}: {x} {z}, cell {cx} {cz}, height {y}");
                    let island = column
                        .island
                        .is_some_and(|(b, t)| y > column.height && (b..=t).contains(&y));
                    let inside = y <= column.height || island;
                    covered &= inside;
                    let found = at(runs, y);
                    assert!(id == 0 || found > 0, "hole in {place}");
                    if !covered && (liquid(id) || liquid(above)) && !WIDENED.contains(&found) {
                        assert_eq!(id, found, "{place}");
                    }
                    if surface >= 2 && !HIDDEN.contains(&id) && !WIDENED.contains(&found) {
                        assert_eq!(id, found, "below the surface in {place}");
                    }
                    surface = if liquid(found) { 0 } else { surface + 1 };
                    opened += usize::from(inside && !covered && id == 0);
                    islands += usize::from(island && id > 0);
                    covered |= inside && id > 0;
                    above = id;
                }
            }
        }
    }
    assert!(opened > 500 && islands > 150, "{opened} {islands}");
}

#[test]
fn fifth_ring_samples_the_middle_chunk_column_even_west_of_zero() {
    let mut settings = worlds::low();
    settings.carvers.clear();
    for biome in &mut settings.biomes {
        biome.features.clear();
        biome.structures.clear();
    }
    let g = Generator::new(2026, settings).unwrap();
    let tile = tile(&g, 32, [-1, 0]);
    for [cx, cz] in [[0, 0], [15, 16], [31, 31]] {
        // The center is the first block of the southeast chunk.
        let [x, z] = [2 * (cx - 32) + 1, 2 * cz + 1];
        let y = g.column(x * 16, z * 16).height;
        let chunk = g.chunk([x, y.div_euclid(16), z]).unwrap();
        let id = ChunkData::parse(&chunk)
            .unwrap()
            .get(y.rem_euclid(16) as usize * 256);
        assert_ne!(id, 0);
        assert_eq!(at(tile.column(cx, cz), y), id);
    }
}

#[test]
fn even_the_coarsest_ring_keeps_the_upper_bands_of_the_cliff() {
    let mut settings = worlds::mesas();
    settings.carvers.clear();
    let g = Generator::new(2026, settings).unwrap();
    for cell in [1, 2, 4, 8, 16, 32] {
        let (mut ledges, mut walls) = (0, 0);
        for key in [
            [768 / (32 * cell), 768 / (32 * cell)],
            [1024 / (32 * cell), 640 / (32 * cell)],
        ] {
            let tile = tile(&g, cell, key);
            for i in 0..1024 {
                let (cx, cz) = (i % 32, i / 32);
                let x = (key[0] * 32 + cx) * cell + cell / 2;
                let z = (key[1] * 32 + cz) * cell + cell / 2;
                let column = g.column(x, z);
                if column.height == 96 || column.exposed {
                    ledges += usize::from(column.height == 96);
                    walls += usize::from(column.exposed);
                    for y in column.height - 16..=column.height {
                        assert_eq!(
                            at(tile.column(cx, cz), y),
                            g.voxel([x, y, z]),
                            "cell {cell} at {x} {y} {z}"
                        );
                    }
                }
            }
        }
        assert!(
            ledges > 0 && walls > 0,
            "cell {cell}: {ledges} ledges, {walls} walls"
        );
    }
}

#[test]
fn neighboring_tiles_share_the_cells_along_their_border() {
    let g = Generator::new(2026, settings()).unwrap();
    for cell in [1, 2, 4, 8, 16, 32] {
        let west = tile(&g, cell, [3, 2]);
        let east = tile(&g, cell, [4, 2]);
        for z in -1..=TILE_CELLS {
            assert_eq!(west.column(TILE_CELLS, z), east.column(0, z));
            assert_eq!(west.column(TILE_CELLS - 1, z), east.column(-1, z));
        }
    }
}

#[test]
fn the_surface_block_covers_a_whole_cell_so_gentle_slopes_do_not_show_soil() {
    let g = Generator::new(2026, worlds::low()).unwrap();
    let tile = tile(&g, 16, [1, 1]);
    let mut land = 0;
    for x in 0..TILE_CELLS {
        for z in 0..TILE_CELLS {
            let runs = tile.column(x, z);
            let (x, z) = ((TILE_CELLS + x) * 16 + 8, (TILE_CELLS + z) * 16 + 8);
            let ground = g.column(x, z).height;
            if ground > 0 && g.voxel([x, ground, z]) > 0 {
                land += 1;
                assert_eq!(at(runs, ground), at(runs, ground - 15));
                assert_eq!(at(runs, ground), g.voxel([x, ground, z]));
            }
        }
    }
    assert!(land > 100);
}

#[test]
fn invalid_tiles_are_rejected() {
    let g = Generator::new(1, Settings::default()).unwrap();
    assert!(g.distant_tile(3, [0, 0], &[]).is_err());
    assert!(g.distant_tile(64, [0, 0], &[]).is_err());
    assert!(g.distant_tile(2, [1_000_000, 0], &[]).is_err());
    assert!(g.distant_tile(16, [0, i32::MIN], &[]).is_err());
    let bytes = g.distant_tile(2, [0, 0], &[]).unwrap();
    assert!(TileColumns::decode(&bytes[..bytes.len() - 1]).is_none());
    assert!(TileColumns::decode(&[&bytes[..], &[0]].concat()).is_none());
    assert!(TileColumns::decode(&[]).is_none());
}

const BRICK: u16 = 20;
const PLANK: u16 = 21;

/// One chunk above or at the ground, its full generated data, and the surface height.
fn site(g: &Generator, above: i32) -> ([i32; 3], Vec<u8>) {
    let ground = g.column(808, 760).height;
    let key = [50, ground.div_euclid(16) + above, 47];
    (key, full(g, key))
}

fn full(g: &Generator, key: [i32; 3]) -> Vec<u8> {
    ChunkData::parse(&g.chunk(key).unwrap()).unwrap().to_vec()
}

fn set(data: &mut [u8], [x, y, z]: [usize; 3], id: u16) {
    let at = ((y * 16 + z) * 16 + x) * 2;
    data[at..at + 2].copy_from_slice(&id.to_le_bytes());
}

/// Blocks of every cell of the edited chunk at one height within it.
fn cells(g: &Generator, cell: i32, key: [i32; 3], data: &[u8], y: i32) -> Vec<u16> {
    let width = cell * 2;
    let tile_key = [key[0].div_euclid(width), key[2].div_euclid(width)];
    let bytes = g.distant_tile(cell, tile_key, &[(key, data)]).unwrap();
    let tile = TileColumns::decode(&bytes).unwrap();
    let first = [0, 1].map(|i| key[i * 2].rem_euclid(width) * 16 / cell);
    (0..16 / cell)
        .flat_map(|z| (0..16 / cell).map(move |x| (x, z)))
        .map(|(x, z)| at(tile.column(first[0] + x, first[1] + z), key[1] * 16 + y))
        .collect()
}

#[test]
fn saved_chunks_without_a_difference_leave_the_tile_alone() {
    let g = Generator::new(2026, worlds::low()).unwrap();
    let (key, data) = site(&g, 0);
    for cell in [1, 2, 4, 8, 16, 32] {
        let tile = [key[0], key[2]].map(|v| v.div_euclid(cell * 2));
        assert_eq!(
            g.distant_tile(cell, tile, &[(key, &data)]).unwrap(),
            g.distant_tile(cell, tile, &[]).unwrap()
        );
    }
}

#[test]
fn a_submerged_block_shows_only_its_liquid_from_afar() {
    let grown = worlds::realms();
    let mut bare = worlds::realms();
    for biome in &mut bare.biomes {
        if biome.realm == Realm::Ocean {
            biome.features.clear();
        }
    }
    let [grown, bare] = [grown, bare].map(|settings| Generator::new(2026, settings).unwrap());
    let (none, submerged) = (
        HashMap::new(),
        HashMap::from([(worlds::KELP, worlds::WATER)]),
    );
    let mut covered = 0;
    for key in [[0, 0], [10, 10], [-3, 4], [12, 9], [0, -20], [-14, 7]] {
        for cell in [2, 4, 8, 16] {
            let show = |g: &Generator, submerged| g.distant_tile_in(cell, key, &[], submerged);
            let sea = show(&bare, &none).unwrap();
            covered += usize::from(show(&grown, &none).unwrap() != sea);
            // Not even the ground under it looks different.
            assert_eq!(
                show(&grown, &submerged).unwrap(),
                sea,
                "{key:?} with {cell}"
            );
        }
    }
    assert!(covered > 3, "{covered}");

    // So do those that players put there.
    let (key, mut data) = site(&bare, 4);
    (0..256).for_each(|i| set(&mut data, [i % 16, 3, i / 16], worlds::KELP));
    let tile = [key[0], key[2]].map(|v| v.div_euclid(4));
    let edits = [(key, &data[..])];
    let bytes = bare.distant_tile_in(2, tile, &edits, &submerged).unwrap();
    let [x, z] = [key[0], key[2]].map(|v| v.rem_euclid(4) * 8 + 3);
    let tile = TileColumns::decode(&bytes).unwrap();
    assert_eq!(at(tile.column(x, z), key[1] * 16 + 3), worlds::WATER);
}

#[test]
fn thin_walls_stay_visible_in_every_ring_but_poles_do_not_swell() {
    let g = Generator::new(2026, worlds::low()).unwrap();
    let (key, empty) = site(&g, 4);
    assert!(empty.iter().all(|b| *b == 0));
    let mut wall = empty.clone();
    (0..16).for_each(|x| set(&mut wall, [x, 5, 6], BRICK));
    let mut pole = empty;
    set(&mut pole, [4, 5, 6], BRICK);
    for cell in [1, 2, 4, 8, 16] {
        let count = |data: &[u8]| {
            let layer = cells(&g, cell, key, data, 5);
            layer.iter().filter(|id| **id == BRICK).count()
        };
        assert_eq!(count(&wall), 16 / cell as usize, "cells of {cell}");
        assert_eq!(count(&pole), usize::from(cell <= 2), "cells of {cell}");
    }
}

#[test]
fn a_fifth_ring_wall_can_cross_a_chunk_boundary() {
    let g = Generator::new(2026, worlds::low()).unwrap();
    let y = g.bounds().1.div_euclid(16);
    let [a, b] = [[-2, y, -1], [-1, y, -1]];
    let mut left = full(&g, a);
    let mut right = full(&g, b);
    for x in 0..8 {
        set(&mut left, [8 + x, 5, 0], BRICK);
        set(&mut right, [x, 5, 0], BRICK);
    }
    let show = |edits: &[([i32; 3], &[u8])]| {
        let bytes = g.distant_tile(32, [-1, -1], edits).unwrap();
        let tile = TileColumns::decode(&bytes).unwrap();
        at(tile.column(31, 31), y * 16 + 5)
    };
    assert_eq!(show(&[(a, &left)]), 0);
    assert_eq!(show(&[(b, &right), (a, &left)]), BRICK);
}

#[test]
fn a_cell_shows_its_most_common_block_and_ignores_air() {
    let g = Generator::new(2026, worlds::low()).unwrap();
    let (key, mut data) = site(&g, 4);
    for z in 0..16 {
        for x in 0..16 {
            let id = match (x + z) % 4 {
                0 => PLANK,
                1 => 0,
                _ => BRICK,
            };
            set(&mut data, [x, 3, z], id);
        }
    }
    for cell in [4, 8, 16] {
        assert!(cells(&g, cell, key, &data, 3).iter().all(|id| *id == BRICK));
    }
}

#[test]
fn digging_opens_a_cell_once_half_of_it_is_gone() {
    let g = Generator::new(2026, worlds::low()).unwrap();
    let (mut key, _) = site(&g, 0);
    key[1] -= 1;
    let solid = full(&g, key);
    let dig = |blocks: usize| {
        let mut data = solid.clone();
        for i in 0..blocks {
            set(&mut data, [i % 16, 15, i / 16], 0);
        }
        cells(&g, 16, key, &data, 15)[0]
    };
    assert!(dig(0) > 0);
    assert!(dig(100) > 0);
    assert_eq!(dig(160), 0);
}

#[test]
fn edits_of_neighboring_tiles_reach_the_cells_along_the_border() {
    let g = Generator::new(2026, worlds::low()).unwrap();
    let key = [52, 15, 47];
    let mut data = vec![0; 8192];
    (0..16).for_each(|z| set(&mut data, [0, 2, z], BRICK));
    let edits = [(key, &data[..])];
    let west = TileColumns::decode(&g.distant_tile(2, [12, 11], &edits).unwrap()).unwrap();
    assert_eq!(at(west.column(TILE_CELLS, 30), 242), BRICK);
    assert!(g.distant_tile(2, [12, 11], &[(key, &data[1..])]).is_err());
}

const WOOD: u16 = 30;
const LEAVES: u16 = 31;

fn tree() -> Feature {
    Feature {
        kind: 0,
        block: WOOD,
        accent: LEAVES,
        spacing: 48,
        density: 1.0,
        radius: 6,
        height: 18,
        salt: 3,
        support_depth: 16,
        root: 0,
        branch: 0,
        hangs: false,
    }
}

#[test]
fn woodland_tiles_keep_leafy_trunks_without_widening_thin_limbs() {
    let g = Generator::new(2026, worlds::forest()).unwrap();
    let mut limbs = 0;
    for offset in 0..3 {
        let fine = tile(&g, 1, [20 + offset, 20]);
        for x in 0..32 {
            for z in 0..32 {
                for &(y, id) in fine.column(x, z) {
                    if matches!(id, worlds::ROOT | worlds::BRANCH) {
                        let p = [640 + offset * 32 + x, y, 640 + z];
                        assert_eq!(g.voxel(p), id, "{p:?}");
                        limbs += 1;
                    }
                }
            }
        }
    }
    assert!(limbs > 0);
    for cell in [2, 4, 8, 16, 32] {
        let mut trunks = 0;
        for offset in 0..3 {
            let key = [640 / (32 * cell) + offset, 640 / (32 * cell)];
            let tile = tile(&g, cell, key);
            for x in 0..32 {
                for z in 0..32 {
                    let runs = tile.column(x, z);
                    assert!(
                        !runs
                            .iter()
                            .any(|r| matches!(r.1, worlds::ROOT | worlds::BRANCH))
                    );
                    for (i, &(_, id)) in runs.iter().enumerate() {
                        if id == 5 {
                            trunks += 1;
                            assert_eq!(
                                runs.get(i + 1).map(|r| r.1),
                                Some(6),
                                "missing crown at cell {cell}: {runs:?}"
                            );
                            assert_ne!(runs[i - 1].1, 0, "floating trunk at cell {cell}: {runs:?}");
                        }
                    }
                }
            }
        }
        assert!(trunks > 0, "no woodland at cell {cell}");
    }
}

#[test]
fn trees_never_lose_their_trunks_in_coarse_cells() {
    let mut settings = worlds::low();
    settings.biomes[0].features = vec![tree()];
    let g = Generator::new(2026, settings).unwrap();
    for cell in [4, 8, 16, 32] {
        let tiles: Vec<_> = (0..4).map(|x| tile(&g, cell, [x, 32 / cell])).collect();
        let mut trees = 0;
        for (tile, x, z) in tiles
            .iter()
            .flat_map(|tile| (0..900).map(move |i| (tile, 1 + i % 30, 1 + i / 30)))
        {
            let has = |x: i32, z: i32, id| tile.column(x, z).iter().any(|run| run.1 == id);
            if has(x, z, LEAVES) {
                trees += 1;
                let reach = 6 / cell + 1;
                let mut around = (-reach..=reach)
                    .flat_map(|dx| (-reach..=reach).map(move |dz| (x + dx, z + dz)))
                    .filter(|(x, z)| (-1..=32).contains(x) && (-1..=32).contains(z));
                // On a steep slope the crown may rest on the hill that hides the trunk.
                let grounded = |x: i32, z: i32| {
                    let runs = tile.column(x, z);
                    let rests = |pair: &[(i32, u16)]| pair[0].1 > 0 && pair[1].1 == LEAVES;
                    has(x, z, WOOD) || runs.windows(2).any(rests)
                };
                assert!(around.any(|(x, z)| grounded(x, z)), "{cell}: {x} {z}");
            }
        }
        assert!(trees > 5, "{cell}: {trees}");
    }
}

/// The same land with much more rock below it and air above it.
fn taller(settings: &Settings) -> Settings {
    let Settings { min_y, height, .. } = Settings::default();
    Settings {
        min_y,
        height,
        ..settings.clone()
    }
}

#[test]
fn more_rock_below_and_air_above_leave_a_tile_unchanged() {
    let usual = Generator::new(2026, settings()).unwrap();
    let tall = Generator::new(2026, taller(&settings())).unwrap();
    for (cell, key) in [(2, [10, 10]), (4, [6, 5]), (8, [-3, 1]), (16, [0, -1])] {
        let (usual, tall) = (tile(&usual, cell, key), tile(&tall, cell, key));
        assert_eq!((usual.low(), tall.low()), (-192, -1024));
        for (x, z) in (-1..=TILE_CELLS).flat_map(|x| (-1..=TILE_CELLS).map(move |z| (x, z))) {
            assert_eq!(usual.column(x, z), tall.column(x, z), "{cell}: {x} {z}");
        }
    }
}

#[test]
#[ignore = "prints how long a tile takes; run it with --release and --nocapture"]
fn benchmark_tiles_of_usual_and_taller_worlds() {
    let mut content = settings();
    content.biomes[0].features.push(tree());
    let worlds = [("512", content.clone()), ("2048", taller(&content))]
        .map(|(name, settings)| (name, Generator::new(2026, settings).unwrap()));
    for cell in [2, 4, 8, 16] {
        let mut times = [vec![], vec![]];
        for round in 0..12 {
            for (times, (_, g)) in times.iter_mut().zip(&worlds) {
                let start = std::time::Instant::now();
                for x in 0..8 {
                    std::hint::black_box(g.distant_tile(cell, [x, round % 3], &[]).unwrap());
                }
                times.push(start.elapsed().as_secs_f64() * 1000.0 / 8.0);
            }
        }
        for (times, (name, _)) in times.iter_mut().zip(&worlds) {
            times.sort_by(f64::total_cmp);
            println!(
                "cell={cell} height={name} median_ms={:.3} fastest_ms={:.3}",
                times[times.len() / 2],
                times[0]
            );
        }
    }
}
