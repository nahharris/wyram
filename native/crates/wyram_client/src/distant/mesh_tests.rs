use std::collections::HashSet;

use wyram_core::worldgen::{Generator, Settings, TILE_CELLS, TileColumns};

use super::mesh::{Quad, TileMesh, build};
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
    };
    Descriptors::new([(WATER, water)].into_iter())
}

fn columns(column: impl Fn(i32, i32) -> Vec<(i32, u16)>) -> TileColumns {
    let mut bytes = (LOW as i16).to_le_bytes().to_vec();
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
fn span(quad: &Quad) -> [[f32; 3]; 2] {
    let pick = |f: fn(f32, f32) -> f32| {
        std::array::from_fn(|i| quad.iter().map(|v| v.position[i]).reduce(f).unwrap())
    };
    [pick(f32::min), pick(f32::max)]
}

fn faces(mesh: &TileMesh, face: usize) -> Vec<&Quad> {
    mesh.solid
        .iter()
        .filter(|q| q[0].paint.face() == face)
        .collect()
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
    assert_eq!(mesh.liquid.len(), 1);
    assert_eq!(
        span(&mesh.liquid[0]),
        [[0.0, 0.875, 0.0], [60.0, 0.875, 128.0]]
    );
    assert_eq!(mesh.liquid[0][0].paint, Paint::block(WATER, 2, true));
    let up: HashSet<_> = faces(&mesh, 2)
        .iter()
        .map(|q| span(q)[0][1] as i32)
        .collect();
    assert_eq!(up, HashSet::from([-1, 4]));
    // The shore is a wall down to the sea floor.
    assert!(
        faces(&mesh, 1)
            .iter()
            .any(|q| span(q) == [[60.0, -1.0, 0.0], [60.0, 4.0, 128.0]])
    );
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
    for (cell, x, z) in [(2, 10, 10), (2, -3, 4), (4, 5, 6), (8, -2, 2), (16, 1, 1)] {
        let tile = TileColumns::decode(&g.distant_tile(cell, [x, z], &[]).unwrap()).unwrap();
        let water = Settings::default().biomes[0].water;
        let descriptor = RenderDescriptor {
            opacity: 160,
            emissive: false,
            height: 0.875,
            liquid: 1,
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
        for quad in &mesh.solid {
            let p = quad.map(|v| glam::Vec3::from_array(v.position));
            let normal = (p[1] - p[0]).cross(p[2] - p[0]).normalize();
            let face = FACES[quad[0].paint.face()].0.map(|v| v as f32);
            assert!((normal - glam::Vec3::from_array(face)).length() < 1e-6);
        }
    }
}
