//! Turns the columns of a distant tile into quads.
use std::collections::BTreeMap;
use std::ops::RangeInclusive;

use wyram_core::CHUNK_SIDE;
use wyram_core::worldgen::{TILE_CELLS, TileColumns};

use super::ground::{self, Heights};
use super::packed::{self, Face, Record, first_bits};
use super::place::{TileKey, bit, ring, span, within};
use super::wet::{self, Floor, Wall};
use crate::chunk_mesh::FACES;
use crate::facing::Groups;
use crate::paint::Paint;
use crate::world::Descriptors;

/// Beyond the overhead map the face itself tells which liquid touches it.
fn water(descriptors: &Descriptors, top: i32, id: u16) -> u32 {
    wet::pack(top, id, descriptors.get(id))
}

#[derive(Debug, Default)]
#[cfg_attr(target_arch = "wasm32", derive(serde::Serialize, serde::Deserialize))]
pub struct TileMesh {
    /// What its faces have in common, then the faces. See `packed.rs`.
    pub tile: Record,
    /// Sorted by the way that the faces look.
    pub solid: Vec<Record>,
    pub groups: Groups,
    pub liquid: Vec<Record>,
    /// Heights of the ground, if the cells are small enough.
    pub heights: Vec<Heights>,
    /// Highest non-air material per cell of the innermost ring.
    pub surface: Vec<u16>,
    /// Lowest and highest point of the mesh.
    pub low: f32,
    pub high: f32,
    /// For each chunk column under the tile, in rows along X, the marks of the layers that
    /// hold a block behind one of its faces. See `place::bit`.
    pub faces: Vec<u128>,
}

const UP: usize = 2;
const DOWN: usize = 3;

pub fn build(key: TileKey, tile: &TileColumns, descriptors: &Descriptors) -> TileMesh {
    let partial = |id| key[0] == 1 && descriptors.shapes.get(id).is_some();
    let solid = |id: u16| id != 0 && descriptors.get(id).liquid == 0 && !partial(id);
    let mut boxes = Vec::new();
    let mut floors = BTreeMap::new();
    let mut walls: BTreeMap<Wall, u32> = BTreeMap::new();
    let step = seam(key[0]);
    let mut materials = Vec::new();
    if key[0] == ground::CELL {
        materials.reserve((TILE_CELLS * TILE_CELLS) as usize);
    }
    for z in 0..TILE_CELLS {
        for x in 0..TILE_CELLS {
            let runs = tile.column(x, z);
            if key[0] == ground::CELL {
                materials.push(
                    runs.iter()
                        .rev()
                        .find(|run| run.1 != 0)
                        .map_or(0, |run| run.1),
                );
            }
            let mut bottom = tile.low();
            for (i, &(top, id)) in runs.iter().enumerate() {
                let above = runs.get(i + 1).map_or(0, |run| run.1);
                let below = i.checked_sub(1).map(|i| runs[i].1);
                let mut floor = |face, y, wet| {
                    let rows = floors
                        .entry(Floor {
                            face,
                            y,
                            id,
                            water: wet,
                        })
                        .or_insert([0u32; TILE_CELLS as usize]);
                    rows[z as usize] |= 1 << x;
                };
                if solid(id) {
                    if !solid(above) {
                        let wet = runs
                            .get(i + 1)
                            .map_or(0, |&(y, id)| water(descriptors, y, id));
                        floor(UP, top, wet);
                    }
                    if let Some(id) = below.filter(|&id| !solid(id)) {
                        floor(DOWN, bottom, water(descriptors, bottom - 1, id));
                    }
                } else if partial(id) {
                    if !descriptors.shapes.is_cutout(id) {
                        for y in bottom..=top {
                            boxes.push(([x, y, z], id));
                        }
                    }
                } else if id != 0 && (above == 0 || partial(above)) {
                    floor(UP, top, 0);
                }
                if solid(id) && key[0] <= 2 {
                    let [up, down] = lids(runs, i, key[0] * 2, &solid);
                    if let Some(y) = up.filter(|y| (bottom..=top).contains(y)) {
                        floor(UP, y, 0);
                    }
                    if let Some(y) = down.filter(|y| (bottom..=top).contains(y)) {
                        floor(DOWN, y, 0);
                    }
                }
                if solid(id) {
                    for face in [0, 1, 4, 5] {
                        let offset = FACES[face].0;
                        let (nx, nz) = (x + offset[0], z + offset[2]);
                        // Terrain beyond a seam may be drawn from finer data.
                        let seam = nx.div_euclid(step) != x.div_euclid(step)
                            || nz.div_euclid(step) != z.div_euclid(step);
                        let depth = if seam { key[0] * 2 } else { 0 };
                        let skirt = surface(&runs[i..], &solid) - depth + 1;
                        // Nothing is seen from below the world, so its bottom needs none.
                        let hem = underside(runs, i, &solid).map_or(i32::MIN, |y| y + depth - 1);
                        let (at, along) = if offset[0] != 0 { (x, z) } else { (z, x) };
                        for (bottom, top, water) in open(
                            tile.column(nx, nz),
                            tile.low(),
                            [bottom, top],
                            [hem, skirt],
                            &solid,
                            descriptors,
                        ) {
                            *walls
                                .entry(Wall {
                                    face,
                                    at,
                                    bottom,
                                    top,
                                    id,
                                    water,
                                })
                                .or_default() |= 1 << along;
                        }
                    }
                }
                bottom = top + 1;
            }
        }
    }
    let mut mesh = TileMesh {
        tile: packed::tile(key, ring(key[0])),
        surface: materials,
        low: f32::MAX,
        high: f32::MIN,
        heights: if key[0] == ground::CELL {
            ground::measure(tile, &solid)
        } else {
            Vec::new()
        },
        faces: vec![0; (key[0] * key[0] * 4) as usize],
        ..TileMesh::default()
    };
    let origin = [key[1], key[2]].map(|v| v * TILE_CELLS * key[0]);
    let mut add = |[face, id]: [usize; 2], water, [first, cells]: [[i32; 2]; 2], low, high| {
        let id = id as u16;
        let liquid = descriptors.is_clear_liquid(id);
        let packed = Face {
            paint: bytemuck::cast(Paint::block(id, face, liquid)),
            water,
            first,
            cells,
            low,
            high,
        }
        .pack();
        let low = low as f32;
        mesh.low = mesh.low.min(low);
        mesh.high = mesh.high.max(high);
        let [x, z] = [0, 1].map(|i| {
            let ends = [first[i], first[i] + cells[i]];
            ends.map(|cell| (origin[i] + cell * key[0]) as f32)
        });
        let ends = [x, [low, high], z];
        let [across, layers, along] = [0, 1, 2].map(|axis| chunks(ends[axis], face, axis));
        let layers = layers.fold(0, |marks, layer| marks | bit(layer));
        for z in along.filter(|z| span(key[0], key[2]).contains(z)) {
            for x in across.clone().filter(|x| span(key[0], key[1]).contains(x)) {
                mesh.faces[within(key, [x, z])] |= layers;
            }
        }
        if liquid {
            mesh.liquid.push(packed);
        } else {
            mesh.solid.push(packed);
        }
    };
    for (Floor { face, y, id, water }, mut rows) in floors {
        // Only the top face of a liquid is lowered; solid blocks are full.
        let height = if face == UP {
            descriptors.get(id).top()
        } else {
            0.0
        };
        for z in 0..TILE_CELLS {
            while rows[z as usize] != 0 {
                let (first, mask, width) = first_bits(rows[z as usize]);
                let depth = rows[z as usize..]
                    .iter()
                    .take_while(|row| **row & mask == mask)
                    .count();
                for row in &mut rows[z as usize..z as usize + depth] {
                    *row &= !mask;
                }
                let place = [[first, z], [width, depth as i32]];
                add([face, id.into()], water, place, y, y as f32 + height);
            }
        }
    }
    for (wall, mut cells) in walls {
        while cells != 0 {
            let (first, mask, width) = first_bits(cells);
            cells &= !mask;
            let along_z = FACES[wall.face].0[0] != 0;
            let place = if along_z {
                [[wall.at, first], [1, width]]
            } else {
                [[first, wall.at], [width, 1]]
            };
            let top = (wall.top + 1) as f32;
            add(
                [wall.face, wall.id.into()],
                wall.water,
                place,
                wall.bottom,
                top,
            );
        }
    }
    // The one-cell margin supplies all six neighbors even at a tile edge.
    for ([x, y, z], id) in boxes {
        let block = |[a, b, c]: [i32; 3]| {
            Some(
                tile.column(a, c)
                    .iter()
                    .find(|r| r.0 >= b)
                    .map_or(0, |r| r.1),
            )
        };
        let bounds = descriptors.shapes.at(id, [x, y, z], block).unwrap();
        let ends = std::array::from_fn(|i| {
            let start = f64::from([x, y, z][i]);
            [bounds[i].low, bounds[i].high].map(|v| ((v - start) * 16.0) as u32)
        });
        mesh.low = mesh.low.min(bounds[1].low as f32);
        mesh.high = mesh.high.max(bounds[1].high as f32);
        mesh.faces[within(
            key,
            [
                (origin[0] + x).div_euclid(16),
                (origin[1] + z).div_euclid(16),
            ],
        )] |= bit(y.div_euclid(16));
        for face in 0..6 {
            let record = Face {
                paint: bytemuck::cast(Paint::block(id, face, false)),
                water: 0,
                first: [x, z],
                cells: [1, 1],
                low: y,
                high: bounds[1].high as f32,
            }
            .pack();
            mesh.solid.push(packed::partial(record, ends));
        }
    }
    let tile = mesh.tile;
    mesh.groups = Groups::sort(&mut mesh.solid, packed::look, |face| {
        packed::corner(tile, face, 0)
    });
    mesh
}

/// Chunks along one axis that hold the blocks behind a face between these two places, as
/// `coverage.wgsl` finds them. Its edges count too, although hardly any pixel lies on them.
fn chunks([low, high]: [f32; 2], face: usize, axis: usize) -> RangeInclusive<i32> {
    let chunk = |at: f32| (at / CHUNK_SIDE as f32).floor() as i32;
    if axis != face / 2 {
        return chunk(low)..=chunk(high);
    }
    // Across this axis the face lies at one end, with its block behind it.
    let behind = if face.is_multiple_of(2) {
        high - 0.5
    } else {
        low + 0.5
    };
    chunk(behind)..=chunk(behind)
}

/// Cells between the places where finer terrain may meet this ring: single chunk
/// columns beside loaded chunks, and whole tiles of the next finer ring.
fn seam(cell: i32) -> i32 {
    if cell == 2 { 8 } else { TILE_CELLS / 2 }
}

/// Top of the solid blocks that the first run belongs to.
fn surface(runs: &[(i32, u16)], solid: &impl Fn(u16) -> bool) -> i32 {
    runs.iter()
        .take_while(|run| solid(run.1))
        .last()
        .map_or(i32::MIN / 2, |run| run.0)
}

/// Bottom of the solid blocks that a run belongs to, unless they reach the bottom of the world.
fn underside(runs: &[(i32, u16)], run: usize, solid: &impl Fn(u16) -> bool) -> Option<i32> {
    let below = runs[..run].iter().rfind(|run| !solid(run.1));
    below.map(|run| run.0 + 1)
}

/// Blocks inside the ground that need a face at a border between chunks. The chunk on the
/// other side may be loaded, with a surface that lies a little lower or an underside that
/// lies a little higher than here. This returns the block below the border next to the
/// surface and the one above the border next to the underside, if they are that close.
fn lids(
    runs: &[(i32, u16)],
    run: usize,
    depth: i32,
    solid: &impl Fn(u16) -> bool,
) -> [Option<i32>; 2] {
    let side = CHUNK_SIDE as i32;
    let surface = surface(&runs[run..], solid);
    let border = surface.div_euclid(side) * side;
    let up = (surface + 1 - border <= depth).then_some(border - 1);
    // Nothing is seen from below the world.
    let down = underside(runs, run, solid).and_then(|underside| {
        let border = (underside.div_euclid(side) + 1) * side;
        (border - underside <= depth).then_some(border)
    });
    [up, down]
}

/// Parts of a run beside something other than solid blocks, up to `hem` or from `skirt` on.
fn open(
    neighbor: &[(i32, u16)],
    low: i32,
    [bottom, top]: [i32; 2],
    [hem, skirt]: [i32; 2],
    solid: &impl Fn(u16) -> bool,
    descriptors: &Descriptors,
) -> Vec<(i32, i32, u32)> {
    let mut parts: Vec<(i32, i32, u32)> = Vec::new();
    let mut add = |from: i32, to: i32, wet: u32| {
        let (from, to) = (from.max(bottom), to.min(top));
        if from > to {
            return;
        }
        match parts.last_mut() {
            Some(last) if wet::extends(last, from, wet) => last.1 = last.1.max(to),
            _ => parts.push((from, to, wet)),
        }
    };
    let mut from = low;
    let sky = std::iter::once(&(i32::MAX, 0));
    for &(to, id) in neighbor.iter().chain(sky) {
        if to < bottom {
            from = to + 1;
            continue;
        }
        if solid(id) {
            add(from, to.min(hem), 0);
            add(from.max(skirt), to, 0);
        } else {
            add(from, to, water(descriptors, to, id));
        }
        if to >= top {
            break;
        }
        from = to + 1;
    }
    parts
}
