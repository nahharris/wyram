use wyram_core::worldgen::{
    Generator, Settings, Structure, StructurePart, TILE_CELLS, TileColumns,
};

const BONE: u16 = 9;

fn settings() -> Settings {
    let mut settings = Settings::default();
    settings.biomes[0].structures.push(Structure {
        spacing: 256,
        density: 1.0,
        salt: 5,
        domain: 0,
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
    TileColumns::decode(&g.distant_tile(cell, key).unwrap()).unwrap()
}

/// The block of a run-length column at `y`, or air above its last run.
fn at(runs: &[(i32, u16)], y: i32) -> u16 {
    runs.iter()
        .find(|(top, _)| y <= *top)
        .map_or(0, |(_, id)| *id)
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
fn neighboring_tiles_share_the_cells_along_their_border() {
    let g = Generator::new(2026, settings()).unwrap();
    for cell in [2, 4, 8, 16] {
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
    let g = Generator::new(2026, Settings::default()).unwrap();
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
    assert!(g.distant_tile(3, [0, 0]).is_err());
    assert!(g.distant_tile(32, [0, 0]).is_err());
    assert!(g.distant_tile(2, [1_000_000, 0]).is_err());
    assert!(g.distant_tile(16, [0, i32::MIN]).is_err());
    let bytes = g.distant_tile(2, [0, 0]).unwrap();
    assert!(TileColumns::decode(&bytes[..bytes.len() - 1]).is_none());
    assert!(TileColumns::decode(&[&bytes[..], &[0]].concat()).is_none());
    assert!(TileColumns::decode(&[]).is_none());
}
