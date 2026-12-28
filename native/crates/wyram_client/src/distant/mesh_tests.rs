use std::borrow::Borrow;
use std::collections::{BTreeSet, HashSet};

use wyram_core::worldgen::{Generator, Settings, TILE_CELLS, TileColumns};

use super::loose::{self, Quad};
use super::mesh::{TileMesh, build};
use super::packed::Record;
use super::place::{bit, within};
use crate::chunk_mesh::FACES;
use crate::paint::Paint;
use crate::world::{Descriptors, RenderDescriptor};

const WATER: u16 = 9;
const LOW: i32 = -4;

fn descriptors() -> Descriptors {
    let water = RenderDescriptor {
        opacity: 160,
        emissive: false,
        height: 0.875,
        liquid: 1,
        block: 0,
    };
    Descriptors::new([(WATER, water)].into_iter())
}

pub(super) fn columns(column: impl Fn(i32, i32) -> Vec<(i32, u16)>) -> TileColumns {
    columns_from(LOW, column)
}

fn columns_from(low: i32, column: impl Fn(i32, i32) -> Vec<(i32, u16)>) -> TileColumns {
    let mut bytes = (low as i16).to_le_bytes().to_vec();
    for z in -1..=TILE_CELLS {
        for x in -1..=TILE_CELLS {
            let runs = column(x, z);
            bytes.extend((runs.len() as u16).to_le_bytes());
            for (top, id) in runs {
                bytes.extend((top as i16).to_le_bytes());
                bytes.extend(id.to_le_bytes());
            }
        }
    }
    TileColumns::decode(&bytes).unwrap()
}

fn mesh(key: [i32; 3], tile: &TileColumns) -> TileMesh {
    build(key, tile, &descriptors())
}

/// Smallest and largest corner of a quad.
fn span(quad: impl Borrow<Quad>) -> [[f32; 3]; 2] {
    let quad = quad.borrow();
    let pick = |f: fn(f32, f32) -> f32| {
        std::array::from_fn(|i| quad.iter().map(|v| v.position[i]).reduce(f).unwrap())
    };
    [pick(f32::min), pick(f32::max)]
}

/// The corners of some faces of a mesh.
fn quads(mesh: &TileMesh, faces: &[Record]) -> Vec<Quad> {
    let quad = |face: &Record| loose::quad(mesh.tile, *face);
    faces.iter().map(quad).collect()
}

fn faces(mesh: &TileMesh, face: usize) -> Vec<Quad> {
    let mut quads = quads(mesh, &mesh.solid);
    quads.retain(|q| q[0].paint.face() == face);
    quads
}

#[test]
fn cutouts_disappear_and_partial_blocks_keep_their_bounds() {
    use wyram_core::shape::{GROUND_COVER, LAYER, SPRAY, Shapes};
    let mut desc = descriptors();
    desc.shapes = Shapes::new(vec![
        (1, SPRAY, vec![]),
        (2, GROUND_COVER, vec![]),
        (3, LAYER + 1, vec![]),
        (4, 3, vec![5]),
    ])
    .unwrap();
    let tile = columns(|x, z| match (x, z) {
        (0, 0) => vec![(-1, 0), (0, 1), (1, 2), (2, 3), (3, 4)],
        (-1, 0) => vec![(3, 5)],
        _ => vec![],
    });
    let mesh = build([1, -1, 0], &tile, &desc);
    assert_eq!(mesh.solid.len(), 12);
    let top = faces(&mesh, 2);
    assert_eq!(span(top[0]), [[-32., 2.125, 0.], [-31., 2.125, 1.]]);
    assert_eq!(
        span(top[1]),
        [[-32., 3.6875, 0.3125], [-31.3125, 3.6875, 0.6875]]
    );
    assert_eq!(span(faces(&mesh, 3)[1])[0][1], 3.3125);
}

#[test]
fn level_ground_is_one_quad_with_skirts_only_at_seams() {
    let tile = columns(|_, _| vec![(5, 1), (7, 2)]);
    let mesh = mesh([2, 1, -1], &tile);
    let up = faces(&mesh, 2);
    assert_eq!(up.len(), 1);
    assert_eq!(span(up[0]), [[64.0, 8.0, -64.0], [128.0, 8.0, 0.0]]);
    assert_eq!(up[0][0].paint, Paint::block(2, 2, false));
    assert!(faces(&mesh, 3).is_empty() && mesh.liquid.is_empty());
    // Four seams of merged skirts per direction, in the two upper materials.
    for face in [0, 1, 4, 5] {
        let skirts = faces(&mesh, face);
        assert_eq!(skirts.len(), 8);
        let lowest = skirts.iter().map(|q| span(q)[0][1]).reduce(f32::min);
        assert_eq!(lowest, Some(4.0));
    }
    assert_eq!((mesh.low, mesh.high), (4.0, 8.0));
}

#[test]
fn steps_show_walls_and_overhangs_show_their_underside() {
    let tile = columns(|x, z| match (x, z) {
        (3, 3) => vec![(1, 1), (6, 0), (8, 2)],
        (4, 3) => vec![(3, 1)],
        _ => vec![(1, 1)],
    });
    let mesh = mesh([2, 0, 0], &tile);
    let down = faces(&mesh, 3);
    assert_eq!(down.len(), 1);
    assert_eq!(span(down[0]), [[6.0, 7.0, 6.0], [8.0, 7.0, 8.0]]);
    // The step at (4, 3) shows a wall towards (3, 3), under the overhang.
    let west: Vec<_> = faces(&mesh, 1).into_iter().map(span).collect();
    assert!(west.contains(&[[8.0, 2.0, 6.0], [8.0, 4.0, 8.0]]));
    assert!(west.contains(&[[6.0, 7.0, 6.0], [6.0, 9.0, 8.0]]));
}

/// Seen from below, the underside of an island in the next ring can lie a little higher.
#[test]
fn undersides_have_skirts_at_seams_too() {
    let heights = |cell, top| {
        let runs = vec![(-1, 1), (19, 0), (top, 2)];
        let mesh = mesh([cell, 0, 0], &columns(|_, _| runs.clone()));
        let walls = faces(&mesh, 0).into_iter().map(span);
        let heights = walls.map(|[low, high]| [low[1] as i32, high[1] as i32]);
        heights
            .filter(|[low, _]| *low >= 20)
            .collect::<std::collections::BTreeSet<_>>()
    };
    assert_eq!(heights(2, 40), [[20, 24], [37, 41]].into());
    assert_eq!(heights(4, 40), [[20, 28], [33, 41]].into());
    assert_eq!(heights(2, 24), [[20, 25]].into());
}

/// Beside a loaded chunk only a part of the ground may be drawn. Its real height can differ
/// a little, so the ground closes at the border between two chunks.
#[test]
fn ground_that_barely_crosses_a_chunk_border_has_a_lid_there() {
    let heights = |mesh: &TileMesh, face| {
        let mut heights: Vec<_> = faces(mesh, face)
            .iter()
            .map(|q| span(q)[0][1] as i32)
            .collect();
        heights.sort_unstable();
        heights
    };
    let hill = |top| mesh([2, 0, 0], &columns(|_, _| vec![(10, 1), (top, 2)]));
    assert_eq!(heights(&hill(15), 2), [16]);
    assert_eq!(heights(&hill(16), 2), [16, 17]);
    assert_eq!(heights(&hill(19), 2), [16, 20]);
    assert_eq!(heights(&hill(20), 2), [21]);
    // The world ends at the bottom without a face, 4 blocks below a border.
    assert!(heights(&hill(19), 3).is_empty());

    let island = |bottom: i32| {
        let runs = vec![(-1, 1), (bottom - 1, 0), (40, 2)];
        mesh([2, 0, 0], &columns(|_, _| runs.clone()))
    };
    assert_eq!(heights(&island(16), 3), [16]);
    assert_eq!(heights(&island(15), 3), [15, 16]);
    assert_eq!(heights(&island(12), 3), [12, 16]);
    assert_eq!(heights(&island(11), 3), [11]);

    // Coarser rings only meet loaded chunks for moments.
    let coarse = mesh([4, 0, 0], &columns(|_, _| vec![(18, 1)]));
    assert_eq!(heights(&coarse, 2), [19]);
}

#[test]
fn liquids_show_their_lowered_surface_and_the_ground_below() {
    let tile = columns(|x, _| {
        if x < 15 {
            vec![(-2, 1), (0, WATER)]
        } else {
            vec![(3, 1)]
        }
    });
    let mesh = mesh([4, 0, 0], &tile);
    let liquid = quads(&mesh, &mesh.liquid);
    assert_eq!(liquid.len(), 1);
    assert_eq!(span(liquid[0]), [[0.0, 0.875, 0.0], [60.0, 0.875, 128.0]]);
    assert_eq!(liquid[0][0].paint, Paint::block(WATER, 2, true));
    let up: HashSet<_> = faces(&mesh, 2)
        .iter()
        .map(|q| span(q)[0][1] as i32)
        .collect();
    assert_eq!(up, HashSet::from([-1, 4]));
    // The shore is continuous down to the sea floor. Only the part
    // alongside the water run needs a water height.
    let shore = faces(&mesh, 1);
    let wall = |low, high| {
        let part = shore
            .iter()
            .find(|q| span(*q) == [[60.0, low, 0.0], [60.0, high, 128.0]]);
        part.unwrap()[0].water
    };
    assert_eq!(wall(-1.0, 1.0) as u16, WATER);
    assert_eq!(wall(1.0, 4.0), 0);
}

/// Area of all faces that point in one direction, by material color.
fn area(mesh: &TileMesh, face: usize) -> f32 {
    faces(mesh, face)
        .iter()
        .map(|quad| {
            let [low, high] = span(quad);
            (0..3)
                .filter(|i| FACES[face].0[*i] == 0)
                .map(|i| high[i] - low[i])
                .product::<f32>()
        })
        .sum()
}

#[test]
fn generated_terrain_is_covered_completely_and_wound_outwards() {
    let g = Generator::new(2026, Settings::default()).unwrap();
    for (cell, x, z) in [
        (2, 10, 10),
        (2, -3, 4),
        (4, 5, 6),
        (8, -2, 2),
        (16, 1, 1),
        (32, -1, 2),
    ] {
        let tile = TileColumns::decode(&g.distant_tile(cell, [x, z], &[]).unwrap()).unwrap();
        let water = Settings::default().biomes[0].water;
        let descriptor = RenderDescriptor {
            opacity: 160,
            emissive: false,
            height: 0.875,
            liquid: 1,
            block: 0,
        };
        let descriptors = Descriptors::new([(water, descriptor)].into_iter());
        let mesh = build([cell, x, z], &tile, &descriptors);
        let solid = |id: u16| id != 0 && id != water;
        let mut tops = 0;
        for (x, z) in (0..TILE_CELLS).flat_map(|x| (0..TILE_CELLS).map(move |z| (x, z))) {
            let runs = tile.column(x, z);
            let mut blocks = Vec::new();
            let mut bottom = tile.low();
            for &(top, id) in runs {
                blocks.extend((bottom..=top).map(|_| solid(id)));
                bottom = top + 1;
            }
            let filled = |y: i32| blocks.get((y - tile.low()) as usize).is_some_and(|b| *b);
            for y in (tile.low()..bottom).filter(|y| filled(*y)) {
                let lid = cell == 2 && (y + 1) % 16 == 0 && (2..=5).any(|up| !filled(y + up));
                tops += usize::from(!filled(y + 1) || lid);
            }
        }
        assert_eq!(area(&mesh, 2), tops as f32 * (cell * cell) as f32);
        assert!(mesh.solid.len() < 6000, "{} quads", mesh.solid.len());
        for quad in quads(&mesh, &mesh.solid) {
            let p = quad.map(|v| glam::Vec3::from_array(v.position));
            let normal = (p[1] - p[0]).cross(p[2] - p[0]).normalize();
            let face = FACES[quad[0].paint.face()].0.map(|v| v as f32);
            assert!((normal - glam::Vec3::from_array(face)).length() < 1e-6);
        }
    }
}

/// Chunks along one axis that hold a point of a face, as `coverage.wgsl` finds them, for
/// points every half block from one edge to the other. `shift` moves towards the block
/// behind the face.
fn chunks_along(low: f32, high: f32, shift: f32) -> BTreeSet<i32> {
    let steps = ((high - low) * 2.0) as i32;
    (0..=steps)
        .map(|step| ((low + step as f32 / 2.0 + shift) / 16.0).floor() as i32)
        .collect()
}

/// Columns and layers of the blocks behind the faces of a mesh, found point by point.
fn places(mesh: &TileMesh) -> BTreeSet<[i32; 3]> {
    let mut places = BTreeSet::new();
    for quad in [&mesh.solid, &mesh.liquid]
        .map(|part| quads(mesh, part))
        .concat()
    {
        let face = quad[0].paint.face();
        let [low, high] = span(quad);
        let along = |axis: usize| {
            let behind = (face % 2) as f32 - 0.5;
            let shift = if axis == face / 2 { behind } else { 0.0 };
            chunks_along(low[axis], high[axis], shift)
        };
        for x in along(0) {
            for y in along(1) {
                places.extend(along(2).iter().map(|z| [x, y, *z]));
            }
        }
    }
    places
}

/// What `TileMesh::faces` tells: columns and layers of a tile with a block behind a face.
fn told(key: [i32; 3], mesh: &TileMesh) -> BTreeSet<[i32; 3]> {
    let wide = key[0] * 2;
    let mut told = BTreeSet::new();
    for z in key[2] * wide..(key[2] + 1) * wide {
        for x in key[1] * wide..(key[1] + 1) * wide {
            let faces = mesh.faces[within(key, [x, z])];
            told.extend(
                (-64..64)
                    .filter(|y| faces & bit(*y) != 0)
                    .map(|y| [x, y, z]),
            );
        }
    }
    told
}

#[test]
fn a_tile_tells_where_the_blocks_behind_its_faces_are() {
    // Level ground up to 25, a pillar up to 45 and an island from 100 to 103.
    let tile = columns(|x, z| match (x, z) {
        (3, 2) => vec![(45, 1)],
        (20, 21) => vec![(25, 1), (99, 0), (103, 1)],
        _ => vec![(25, 1)],
    });
    let land = mesh([2, -1, 3], &tile);
    assert_eq!(land.faces.len(), 16);
    for (i, faces) in land.faces.iter().enumerate() {
        let more = match i {
            0 => bit(2),
            10 => bit(6),
            _ => 0,
        };
        assert_eq!(*faces, bit(1) | more, "column {i}");
    }
    // A lid lies in the layer below the ground that it closes, and water in its own.
    let lid = mesh([2, 0, 0], &columns(|_, _| vec![(18, 1)]));
    assert!(lid.faces.iter().all(|faces| *faces == bit(0) | bit(1)));
    let sea = mesh([2, 0, 0], &columns(|_, _| vec![(-3, 1), (40, WATER)]));
    assert!(sea.faces.iter().all(|faces| *faces == bit(-1) | bit(2)));
}

#[test]
fn the_faces_of_generated_tiles_lie_where_the_tiles_tell() {
    let g = Generator::new(2026, Settings::default()).unwrap();
    for (cell, x, z) in [
        (2, 10, 10),
        (2, -3, 4),
        (2, 14, 12),
        (4, 5, 6),
        (8, -2, 2),
        (16, 1, 1),
        (32, -1, 2),
    ] {
        let key = [cell, x, z];
        let tile = TileColumns::decode(&g.distant_tile(cell, [x, z], &[]).unwrap()).unwrap();
        let land = mesh(key, &tile);
        let wide = cell * 2;
        assert_eq!(land.faces.len(), (wide * wide) as usize);
        // A point on the border of the tile may belong to the column beyond it.
        let inside = |v: i32, at: i32| (at * wide..(at + 1) * wide).contains(&v);
        let mut places = places(&land);
        places.retain(|[px, _, pz]| inside(*px, x) && inside(*pz, z));
        assert!(!places.is_empty());
        assert_eq!(told(key, &land), places, "{key:?}");
    }
}

#[test]
fn farther_water_keeps_a_lake_bed_separate_from_dry_ground_below_an_island() {
    let tile = columns(|x, _| match x {
        ..16 => vec![(-2, 1), (24, WATER)],
        _ => vec![(-2, 1), (15, 0), (18, 2), (24, WATER)],
    });
    let mesh = mesh([4, 8, 0], &tile);
    let bed: Vec<_> = faces(&mesh, 2)
        .into_iter()
        .filter(|q| q[0].paint.id() == 1)
        .collect();
    assert_eq!(
        bed.len(),
        2,
        "wet and dry floor need different light outside the map"
    );
    for quad in bed {
        let wet = span(quad)[0][0] < 1088.0;
        for v in quad {
            if wet {
                assert_eq!(v.water as u16, WATER);
                assert_eq!(v.water >> 16, 25 * 4);
            } else {
                assert_eq!(v.water, 0);
            }
        }
    }
}

#[test]
fn distant_water_keeps_signed_heights_and_all_handle_bits() {
    use super::wet;
    for top in [-4096, -2, -1, 0, 4095] {
        assert_eq!(wet::pack(top, 0, RenderDescriptor::default()), 0);
        for level in 1..=8 {
            for part in 1..=level {
                let fill = part as f32 / level as f32;
                let liquid = RenderDescriptor {
                    height: fill,
                    opacity: 254,
                    liquid: WATER,
                    ..Default::default()
                };
                let opaque = RenderDescriptor {
                    opacity: 255,
                    ..liquid
                };
                assert_eq!(wet::pack(top, WATER, opaque), 0);
                let word = wet::pack(top, u16::MAX, liquid);
                assert_eq!(word as u16, u16::MAX);
                let surface = (word as i32 >> 16) as f32 * 0.25;
                assert!((surface - top as f32 - fill).abs() <= 0.125);
            }
        }
    }
}

#[test]
fn map_reads_the_top_visible_material_including_water() {
    let tile = columns(|x, z| {
        if x == 1 && z == 0 {
            vec![(0, 1), (2, WATER), (4, 0)]
        } else {
            vec![(1, 2), (4, 0)]
        }
    });
    let near = mesh([2, -1, 0], &tile);
    assert_eq!(&near.surface[..2], &[2, WATER]);
    assert_eq!(near.surface.len(), 1024);
    assert!(mesh([4, -1, 0], &tile).surface.is_empty());
}

/// Read the native generator's packets from bench/view_tiles.exs without a window.
#[test]
#[cfg(not(target_arch = "wasm32"))]
#[ignore = "requires a view-tiles capture"]
fn view_mesh_bytes() {
    use std::{collections::HashMap, fs, mem::size_of_val, path::PathBuf};

    let root = PathBuf::from(std::env::var_os("WYRAM_DATA_DIR").unwrap()).join("view-tiles");
    let blocks: HashMap<u16, RenderDescriptor> =
        serde_json::from_slice(&fs::read(root.join("blocks.json")).unwrap()).unwrap();
    let descriptors = Descriptors::new(blocks.into_iter());
    for rings in [3, 5] {
        let bytes = fs::read(root.join(format!("{rings}.bin"))).unwrap();
        let mut rest = bytes.as_slice();
        let (mut count, mut vertices, mut extra) = (0, 0, 0);
        while !rest.is_empty() {
            let len = u32::from_be_bytes(super::take(&mut rest).unwrap()) as usize;
            let (packet, tail) = rest.split_at(len);
            rest = tail;
            for tile in super::decode(packet).unwrap() {
                let mesh = build(tile.key, &tile.columns, &descriptors);
                count += 1;
                vertices += (1 + mesh.solid.len() + mesh.liquid.len()) * size_of::<Record>();
                extra += size_of_val(mesh.faces.as_slice())
                    + size_of_val(mesh.surface.as_slice())
                    + size_of_val(mesh.heights.as_slice());
            }
        }
        assert!(count > 0 && vertices > 0);
        println!("rings={rings} tiles={count} vertices={vertices} extra={extra}");
    }
}

/// All corners of a face as the mesher made them before faces were packed.
fn expected(
    [cell, tx, tz]: [i32; 3],
    face: usize,
    [x, z]: [[i32; 2]; 2],
    y: [f32; 2],
) -> [[f32; 3]; 4] {
    let ends = |tile: i32, ends: [i32; 2]| ends.map(|at| ((tile * TILE_CELLS + at) * cell) as f32);
    let ends = [ends(tx, x), y, ends(tz, z)];
    FACES[face]
        .1
        .map(|corner| std::array::from_fn(|axis| ends[axis][corner[axis] as usize]))
}

/// Packets hold heights of 16 bits, and a world may reach from -4096 to 4095.
#[test]
fn faces_at_the_ends_of_their_range_keep_every_corner() {
    const FLOWING: u16 = u16::MAX;
    for (low, high) in [(-4096, 4095), (i16::MIN.into(), i16::MAX.into())] {
        for cell in [1, 2, 4, 8, 16, 32] {
            for tile in [
                -1_000_000 / (cell * TILE_CELLS),
                0,
                1_000_000 / (cell * TILE_CELLS),
            ] {
                let key = [cell, tile, -tile];
                // A full tile of rock with one opening from the bottom of the world to the top,
                // and a liquid on the ground of it that fills five sevenths of a block.
                let columns = columns_from(low, |x, z| match (x, z) {
                    (31, 31) => vec![(low, 7), (low + 1, FLOWING)],
                    _ => vec![(high, 7)],
                });
                let liquid = RenderDescriptor {
                    opacity: 160,
                    height: 5.0 / 7.0,
                    liquid: FLOWING,
                    ..Default::default()
                };
                let mesh = build(
                    key,
                    &columns,
                    &Descriptors::new([(FLOWING, liquid)].into_iter()),
                );
                let has = |part: &[Record], face, cells, y| {
                    let corners = expected(key, face, cells, y);
                    let mut quads = quads(&mesh, part).into_iter();
                    quads.any(|quad| quad.map(|v| v.position) == corners)
                };
                let [bottom, top] = [low as f32, (high + 1) as f32];
                let surface = bottom + 1.0 + 5.0 / 7.0;
                assert!(has(&mesh.liquid, 2, [[31, 32]; 2], [bottom + 1.0, surface]));
                assert!(has(&mesh.solid, 2, [[0, 32], [0, 31]], [high as f32, top]));
                assert!(has(
                    &mesh.solid,
                    0,
                    [[30, 31], [31, 32]],
                    [bottom + 2.0, top]
                ));
                assert!(has(
                    &mesh.solid,
                    4,
                    [[31, 32], [30, 31]],
                    [bottom + 2.0, top]
                ));
            }
        }
    }
}

#[test]
fn the_shaders_know_the_corners_of_every_direction() {
    let table = crate::faces::CORNERS.map(|corners| format!("{corners}u"));
    let table = format!("array<u32, 6>({})", table.join(", "));
    assert!(include_str!("../faces.wgsl").contains(&table), "{table}");
}

/// `packed.rs` leaves room for exactly the paint that the mesher uses.
#[test]
fn paint_fits_beside_the_size_of_a_face() {
    let all: [u32; 6] = std::array::from_fn(|face| bytemuck::cast(Paint::block(!0, face, true)));
    assert_eq!(
        all.iter().fold(0, |all, paint| all | paint),
        super::packed::PAINT
    );
}
