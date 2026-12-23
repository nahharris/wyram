use std::collections::HashMap;

use crate::world::{Descriptors, Vertex};
use wyram_core::CHUNK_SIDE;

pub(crate) const FACES: [([i32; 3], [[f32; 3]; 4], f32); 6] = [
    (
        [1, 0, 0],
        [[1., 0., 0.], [1., 1., 0.], [1., 1., 1.], [1., 0., 1.]],
        0.78,
    ),
    (
        [-1, 0, 0],
        [[0., 0., 1.], [0., 1., 1.], [0., 1., 0.], [0., 0., 0.]],
        0.66,
    ),
    (
        [0, 1, 0],
        [[0., 1., 0.], [0., 1., 1.], [1., 1., 1.], [1., 1., 0.]],
        1.0,
    ),
    (
        [0, -1, 0],
        [[0., 0., 1.], [0., 0., 0.], [1., 0., 0.], [1., 0., 1.]],
        0.45,
    ),
    (
        [0, 0, 1],
        [[1., 0., 1.], [1., 1., 1.], [0., 1., 1.], [0., 0., 1.]],
        0.82,
    ),
    (
        [0, 0, -1],
        [[0., 0., 0.], [0., 1., 0.], [1., 1., 0.], [1., 0., 0.]],
        0.72,
    ),
];

pub(crate) fn read(data: &[u8], p: [usize; 3]) -> u16 {
    let at = ((p[1] * CHUNK_SIDE + p[2]) * CHUNK_SIDE + p[0]) * 2;
    u16::from_le_bytes([data[at], data[at + 1]])
}

/// Whether the face of `id` towards `adjacent` can be seen, and the height within
/// the block where its visible part starts.
fn visible(descriptors: &Descriptors, id: u16, adjacent: u16, offset: [i32; 3]) -> Option<f32> {
    if id == 0 {
        return None;
    }
    let block = descriptors.get(id);
    let other = descriptors.get(adjacent);
    if block.liquid == 0 {
        let hidden = adjacent != 0
            && other.height >= 1.0
            && other.liquid == 0
            && (adjacent == id || other.opacity == 255);
        return (!hidden).then_some(0.0);
    }
    if adjacent != 0 && other.liquid == block.liquid {
        return match offset[1] {
            0 => (other.height < block.height).then_some(other.height),
            1 => (block.height != 1.0).then_some(0.0),
            _ => (other.height != 1.0).then_some(0.0),
        };
    }
    let hidden = adjacent != 0 && other.opacity == 255 && other.height == 1.0;
    (!hidden).then_some(0.0)
}

/// Whether a chunk filled with `id` has no visible faces between neighbors that are
/// each filled with one block, in the order of `FACES`.
pub fn hidden(descriptors: &Descriptors, id: u16, neighbors: [u16; 6]) -> bool {
    FACES.iter().zip(neighbors).all(|((offset, ..), neighbor)| {
        [id, neighbor]
            .into_iter()
            .all(|adjacent| visible(descriptors, id, adjacent, *offset).is_none())
    })
}

/// Equal cells of one layer that form a larger rectangle become one quad.
#[derive(Clone, Copy, Default, PartialEq)]
struct Cell {
    id: u16,
    lower: f32,
    // A partly visible or partly filled block cannot merge with the one above it.
    tall: bool,
}

/// `neighbors` holds the packed data of adjacent chunks in the order of `FACES`.
pub fn build(
    data: &[u8],
    key: [i32; 3],
    colors: &HashMap<u16, [u8; 3]>,
    descriptors: &Descriptors,
    neighbors: [Option<&[u8]>; 6],
) -> Vec<Vertex> {
    if data.iter().all(|byte| *byte == 0) {
        return Vec::new();
    }
    let origin = key.map(|v| v * CHUNK_SIDE as i32);
    let mut vertices = Vec::new();
    for ((offset, corners, shade), neighbor) in FACES.into_iter().zip(neighbors) {
        let axis = offset
            .iter()
            .position(|v| *v != 0)
            .expect("face has a normal");
        let u = (axis + 1) % 3;
        let v = (axis + 2) % 3;
        for layer in 0..CHUNK_SIDE {
            let mut mask = [Cell::default(); CHUNK_SIDE * CHUNK_SIDE];
            let next = layer as i32 + offset[axis];
            let (beside, beside_layer) = if (0..CHUNK_SIDE as i32).contains(&next) {
                (Some(data), next as usize)
            } else {
                (neighbor, next.rem_euclid(CHUNK_SIDE as i32) as usize)
            };
            for j in 0..CHUNK_SIDE {
                for i in 0..CHUNK_SIDE {
                    let mut p = [0; 3];
                    p[axis] = layer;
                    p[u] = i;
                    p[v] = j;
                    let id = read(data, p);
                    if id == 0 {
                        continue;
                    }
                    p[axis] = beside_layer;
                    let adjacent = match beside {
                        Some(data) => read(data, p),
                        // Clear water continues beyond the loaded chunks, so it has no wall there.
                        None if axis != 1 && descriptors.is_clear_liquid(id) => continue,
                        None => 0,
                    };
                    if let Some(lower) = visible(descriptors, id, adjacent, offset) {
                        let tall = lower == 0.0 && descriptors.get(id).top() == 1.0;
                        mask[j * CHUNK_SIDE + i] = Cell { id, lower, tall };
                    }
                }
            }
            for j in 0..CHUNK_SIDE {
                let mut i = 0;
                while i < CHUNK_SIDE {
                    let cell = mask[j * CHUNK_SIDE + i];
                    if cell.id == 0 {
                        i += 1;
                        continue;
                    }
                    let mut width = 1;
                    while (cell.tall || u != 1)
                        && i + width < CHUNK_SIDE
                        && mask[j * CHUNK_SIDE + i + width] == cell
                    {
                        width += 1;
                    }
                    let mut height = 1;
                    while (cell.tall || v != 1)
                        && j + height < CHUNK_SIDE
                        && (0..width).all(|x| mask[(j + height) * CHUNK_SIDE + i + x] == cell)
                    {
                        height += 1;
                    }
                    let descriptor = descriptors.get(cell.id);
                    let mut base = origin.map(|p| p as f32);
                    base[axis] += layer as f32;
                    base[u] += i as f32;
                    base[v] += j as f32;
                    base[1] += cell.lower;
                    let mut extent = [1.0; 3];
                    extent[u] = width as f32;
                    extent[v] = height as f32;
                    if !cell.tall {
                        extent[1] = descriptor.top() - cell.lower;
                    }
                    let shade = if descriptor.emissive { 1.0 } else { shade };
                    let color = colors
                        .get(&cell.id)
                        .copied()
                        .unwrap_or([255, 0, 255])
                        .map(|value| f32::from(value) / 255.0 * shade);
                    // Opaque liquids are back-face culled; add the inside so a submerged
                    // camera sees the liquid instead of looking out through it.
                    let order: &[usize] = if descriptor.liquid != 0 && descriptor.opacity == 255 {
                        &[0, 1, 2, 0, 2, 3, 0, 2, 1, 0, 3, 2]
                    } else {
                        &[0, 1, 2, 0, 2, 3]
                    };
                    vertices.extend(order.iter().map(|&corner| Vertex {
                        position: std::array::from_fn(|d| base[d] + corners[corner][d] * extent[d]),
                        color,
                        opacity: f32::from(descriptor.opacity) / 255.0,
                    }));
                    for y in j..j + height {
                        mask[y * CHUNK_SIDE + i..y * CHUNK_SIDE + i + width].fill(Cell::default());
                    }
                    i += width;
                }
            }
        }
    }
    vertices
}
