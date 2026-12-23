//! Turns the columns of a distant tile into quads.
use std::collections::{BTreeMap, HashMap};

use bytemuck::{Pod, Zeroable};
use wyram_core::worldgen::{TILE_CELLS, TileColumns};

use super::coverage::TileKey;
use crate::chunk_mesh::FACES;
use crate::world::Descriptors;

#[repr(C)]
#[derive(Clone, Copy, Debug, PartialEq, Pod, Zeroable)]
pub struct FarVertex {
    pub position: [f32; 3],
    /// Color, then the index in `FACES` for solid faces or the opacity for liquids.
    pub color: [u8; 4],
}

pub type Quad = [FarVertex; 4];

#[derive(Debug, Default)]
pub struct TileMesh {
    pub solid: Vec<Quad>,
    pub liquid: Vec<Quad>,
    /// Lowest and highest point of the mesh.
    pub low: f32,
    pub high: f32,
}

const UP: usize = 2;
const DOWN: usize = 3;

/// Equal faces of one plane. Along X and Z, `at` names the plane in cells.
#[derive(PartialEq, Eq, PartialOrd, Ord)]
struct Wall {
    face: usize,
    at: i32,
    bottom: i32,
    top: i32,
    id: u16,
}

pub fn build(
    key: TileKey,
    tile: &TileColumns,
    colors: &HashMap<u16, [u8; 3]>,
    descriptors: &Descriptors,
) -> TileMesh {
    let solid = |id: u16| id != 0 && descriptors.get(id).liquid == 0;
    let mut floors: BTreeMap<(usize, i32, u16), [u32; TILE_CELLS as usize]> = BTreeMap::new();
    let mut walls: BTreeMap<Wall, u32> = BTreeMap::new();
    let step = seam(key[0]);
    for z in 0..TILE_CELLS {
        for x in 0..TILE_CELLS {
            let runs = tile.column(x, z);
            let mut bottom = tile.low();
            for (i, &(top, id)) in runs.iter().enumerate() {
                let above = runs.get(i + 1).map_or(0, |run| run.1);
                let below = i.checked_sub(1).map(|i| runs[i].1);
                let mut floor = |face, y| {
                    floors.entry((face, y, id)).or_default()[z as usize] |= 1 << x;
                };
                if solid(id) {
                    if !solid(above) {
                        floor(UP, top);
                    }
                    if below.is_some_and(|id| !solid(id)) {
                        floor(DOWN, bottom);
                    }
                } else if id != 0 && above == 0 {
                    floor(UP, top);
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
                        let (at, along) = if offset[0] != 0 { (x, z) } else { (z, x) };
                        for (bottom, top) in open(
                            tile.column(nx, nz),
                            tile.low(),
                            [bottom, top],
                            skirt,
                            &solid,
                        ) {
                            *walls
                                .entry(Wall {
                                    face,
                                    at,
                                    bottom,
                                    top,
                                    id,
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
        low: f32::MAX,
        high: f32::MIN,
        ..TileMesh::default()
    };
    let mut add = |face: usize, id: u16, base: [f32; 3], extent: [f32; 3]| {
        let descriptor = descriptors.get(id);
        let liquid = descriptors.is_clear_liquid(id);
        let shade = if descriptor.emissive {
            1.0
        } else {
            FACES[face].2
        };
        let [r, g, b] = colors
            .get(&id)
            .copied()
            .unwrap_or([255, 0, 255])
            .map(|value| (f32::from(value) * shade).round() as u8);
        let last = if liquid {
            descriptor.opacity
        } else {
            face as u8
        };
        let quad = FACES[face].1.map(|corner| FarVertex {
            position: std::array::from_fn(|i| base[i] + corner[i] * extent[i]),
            color: [r, g, b, last],
        });
        mesh.low = mesh.low.min(base[1]);
        mesh.high = mesh.high.max(base[1] + extent[1]);
        if liquid {
            mesh.liquid.push(quad);
        } else {
            mesh.solid.push(quad);
        }
    };
    let cell = key[0] as f32;
    let origin = [key[1], key[2]].map(|v| (v * TILE_CELLS * key[0]) as f32);
    let place = |x: i32, z: i32| [origin[0] + x as f32 * cell, origin[1] + z as f32 * cell];
    for ((face, y, id), mut rows) in floors {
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
                let [px, pz] = place(first, z);
                add(
                    face,
                    id,
                    [px, y as f32, pz],
                    [width as f32 * cell, height, depth as f32 * cell],
                );
            }
        }
    }
    for (wall, mut cells) in walls {
        while cells != 0 {
            let (first, mask, width) = first_bits(cells);
            cells &= !mask;
            let along_z = FACES[wall.face].0[0] != 0;
            let (x, z) = if along_z {
                (wall.at, first)
            } else {
                (first, wall.at)
            };
            let [px, pz] = place(x, z);
            let long = width as f32 * cell;
            let (dx, dz) = if along_z { (cell, long) } else { (long, cell) };
            let height = (wall.top - wall.bottom + 1) as f32;
            add(
                wall.face,
                wall.id,
                [px, wall.bottom as f32, pz],
                [dx, height, dz],
            );
        }
    }
    mesh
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

/// Parts of a run beside something other than solid blocks, or above `skirt`.
fn open(
    neighbor: &[(i32, u16)],
    low: i32,
    [bottom, top]: [i32; 2],
    skirt: i32,
    solid: &impl Fn(u16) -> bool,
) -> Vec<(i32, i32)> {
    let mut parts: Vec<(i32, i32)> = Vec::new();
    let mut add = |from: i32, to: i32| {
        let (from, to) = (from.max(bottom), to.min(top));
        if from > to {
            return;
        }
        match parts.last_mut() {
            Some(last) if from <= last.1 + 1 => last.1 = last.1.max(to),
            _ => parts.push((from, to)),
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
            add(from.max(skirt), to);
        } else {
            add(from, to);
        }
        if to >= top {
            break;
        }
        from = to + 1;
    }
    parts
}

/// Position, mask and length of the lowest group of set bits.
fn first_bits(bits: u32) -> (i32, u32, u32) {
    let first = bits.trailing_zeros();
    let width = (bits >> first).trailing_ones();
    let mask = (((1u64 << width) - 1) as u32) << first;
    (first as i32, mask, width)
}
