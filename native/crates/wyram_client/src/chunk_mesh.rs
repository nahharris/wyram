use crate::paint::Paint;
use crate::world::{Descriptors, Vertex};
use wyram_core::shape::{COVER_OFFSET, Rule};
use wyram_core::{CHUNK_SIDE, ChunkData};

/// Direction and corners of the faces. `Paint` and its shader rely on this order.
pub(crate) const FACES: [([i32; 3], [[f32; 3]; 4]); 6] = [
    (
        [1, 0, 0],
        [[1., 0., 0.], [1., 1., 0.], [1., 1., 1.], [1., 0., 1.]],
    ),
    (
        [-1, 0, 0],
        [[0., 0., 1.], [0., 1., 1.], [0., 1., 0.], [0., 0., 0.]],
    ),
    (
        [0, 1, 0],
        [[0., 1., 0.], [0., 1., 1.], [1., 1., 1.], [1., 1., 0.]],
    ),
    (
        [0, -1, 0],
        [[0., 0., 1.], [0., 0., 0.], [1., 0., 0.], [1., 0., 1.]],
    ),
    (
        [0, 0, 1],
        [[1., 0., 1.], [1., 1., 1.], [0., 1., 1.], [0., 0., 1.]],
    ),
    (
        [0, 0, -1],
        [[0., 0., 0.], [0., 1., 0.], [1., 1., 0.], [1., 0., 0.]],
    ),
];

fn read(data: ChunkData<'_>, p: [usize; 3]) -> u16 {
    data.get((p[1] * CHUNK_SIDE + p[2]) * CHUNK_SIDE + p[0])
}

/// What fills a place up to its sides: the block itself, or the liquid around a submerged one.
pub(crate) fn filling(descriptors: &Descriptors, id: u16) -> u16 {
    let place = descriptors.get(id);
    if place.block == 0 { id } else { place.liquid }
}

/// Whether the face of `id` towards `adjacent` can be seen, and the height within
/// the block where its visible part starts.
pub(crate) fn visible(
    descriptors: &Descriptors,
    id: u16,
    adjacent: u16,
    offset: [i32; 3],
    partial: bool,
) -> Option<f32> {
    if id == 0 {
        return None;
    }
    let block = descriptors.get(id);
    let adjacent = filling(descriptors, adjacent);
    let other = descriptors.get(adjacent);
    // Layers meet each other, and what lies under them, with whole sides. Everything else that
    // leaves room can leave part of this face exposed, as even a matching arm does.
    if partial && descriptors.shapes.get(adjacent).is_some() {
        let own = descriptors.shapes.layer(id);
        let hidden = other.opacity == 255 || adjacent == id;
        return match (descriptors.shapes.layer(adjacent), offset[1]) {
            (Some(_), 1) if own.is_none() && hidden => None,
            (Some(height), 0) if hidden && own.is_some_and(|own| own <= height) => None,
            (Some(height), 0) if hidden && own.is_some() => Some(f32::from(height) / 8.0),
            _ => Some(0.),
        };
    }
    // The top of a layer lies below whatever is above it.
    if partial && offset[1] == 1 && descriptors.shapes.layer(id).is_some() {
        return Some(0.);
    }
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
    descriptors.shapes.get(id).is_none()
        && FACES.iter().zip(neighbors).all(|((offset, ..), neighbor)| {
            [id, neighbor]
                .into_iter()
                .all(|adjacent| visible(descriptors, id, adjacent, *offset, true).is_none())
        })
}

/// Blocks between the surface and the lowest face inside the ground at a border.
const SKIRT: i32 = 4;

/// Whether ground at the border of a chunk needs a face although the next chunk hides it.
/// Until that one is drawn too, distant terrain takes its place, and its surface may lie a
/// little lower. The face closes the crack. Ceilings need the same.
fn closes_crack(
    data: ChunkData<'_>,
    neighbors: [Option<ChunkData<'_>>; 6],
    descriptors: &Descriptors,
    p: [usize; 3],
    face: usize,
) -> bool {
    let solid = |id: u16| {
        let block = descriptors.get(id);
        id != 0 && block.liquid == 0 && block.opacity == 255 && descriptors.shapes.get(id).is_none()
    };
    let side = CHUNK_SIDE as i32;
    let open = |y: i32| {
        let chunk = match y.div_euclid(side) {
            0 => Some(data),
            1 => neighbors[2],
            _ => neighbors[3],
        };
        let place = [p[0], y.rem_euclid(side) as usize, p[2]];
        chunk.is_some_and(|chunk| !solid(read(chunk, place)))
    };
    // Above and below, the next block is already known to be solid.
    let (first, way) = match face {
        2 => (2, 1),
        3 => (2, -1),
        _ => (1, 1),
    };
    let y = p[1] as i32;
    solid(read(data, p)) && (first..first + SKIRT).any(|step| open(y + step * way))
}

/// Equal cells of one layer that form a larger rectangle become one quad.
#[derive(Clone, Copy, Default, PartialEq)]
struct Cell {
    id: u16,
    lower: f32,
    // A partly visible or partly filled block cannot merge with the one above it.
    tall: bool,
    // A solid face against a clear liquid. The light on it has crossed that liquid.
    wet: bool,
}

/// `neighbors` holds the adjacent chunks in the order of `FACES`.
pub fn build(
    data: ChunkData<'_>,
    key: [i32; 3],
    descriptors: &Descriptors,
    neighbors: [Option<ChunkData<'_>>; 6],
) -> Vec<Vertex> {
    if matches!(data, ChunkData::Single(0)) {
        return Vec::new();
    }
    // Specialize the greedy inner loop for whole chunks. At their boundary
    // only the adjacent block can still be one that leaves room.
    let partial = !descriptors.shapes.is_empty()
        && match data {
            ChunkData::Single(id) => descriptors.shapes.get(id).is_some(),
            ChunkData::Full(_) => data.blocks().any(|id| descriptors.shapes.get(id).is_some()),
        };
    if partial {
        layers::<true>(data, key, descriptors, neighbors)
    } else {
        layers::<false>(data, key, descriptors, neighbors)
    }
}

fn layers<const PARTIAL: bool>(
    data: ChunkData<'_>,
    key: [i32; 3],
    descriptors: &Descriptors,
    neighbors: [Option<ChunkData<'_>>; 6],
) -> Vec<Vertex> {
    let origin = key.map(|v| v * CHUNK_SIDE as i32);
    let top = |id| {
        if PARTIAL {
            descriptors.top(id)
        } else {
            descriptors.get(id).top()
        }
    };
    let mut vertices = Vec::new();
    for (face, ((offset, corners), neighbor)) in FACES.into_iter().zip(neighbors).enumerate() {
        let axis = offset
            .iter()
            .position(|v| *v != 0)
            .expect("face has a normal");
        let u = (axis + 1) % 3;
        let v = (axis + 2) % 3;
        for layer in 0..CHUNK_SIDE {
            #[cfg(diagnostics)]
            crate::stacks::sample();
            let mut mask = [Cell::default(); CHUNK_SIDE * CHUNK_SIDE];
            let next = layer as i32 + offset[axis];
            let inside = (0..CHUNK_SIDE as i32).contains(&next);
            let (beside, beside_layer) = if inside {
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
                    let mut id = read(data, p);
                    if id == 0 {
                        continue;
                    }
                    if PARTIAL && let Some(rule) = descriptors.shapes.get(id) {
                        let around = filling(descriptors, id);
                        // Layers in air merge like full blocks. Those in a liquid leave the
                        // mask to it.
                        if around != id || !matches!(rule, Rule::Layer(_)) {
                            if face == 0 {
                                match rule {
                                    Rule::Spray | Rule::GroundCover => {
                                        cutout(&mut vertices, descriptors, id, origin, p, rule)
                                    }
                                    _ => boxed(
                                        &mut vertices,
                                        descriptors,
                                        id,
                                        rule,
                                        origin,
                                        p,
                                        (data, neighbors),
                                    ),
                                }
                            }
                            // The liquid around it is drawn as if nothing stood in it.
                            if around == id {
                                continue;
                            }
                            id = around;
                        }
                    }
                    p[axis] = beside_layer;
                    let adjacent = match beside {
                        Some(data) => read(data, p),
                        // Clear water continues beyond the loaded chunks, so it has no wall or
                        // floor there. Only the highest chunk is drawn without the one above.
                        None if offset[1] != 1 && descriptors.is_clear_liquid(id) => continue,
                        None => 0,
                    };
                    let lower = visible(descriptors, id, adjacent, offset, PARTIAL || !inside)
                        .or_else(|| {
                            p[axis] = layer;
                            (!inside && closes_crack(data, neighbors, descriptors, p, face))
                                .then_some(0.0)
                        });
                    if let Some(lower) = lower {
                        let tall = lower == 0.0 && top(id) == 1.0;
                        let wet = descriptors.get(id).liquid == 0
                            && descriptors.is_clear_liquid(filling(descriptors, adjacent));
                        mask[j * CHUNK_SIDE + i] = Cell {
                            id,
                            lower,
                            tall,
                            wet,
                        };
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
                        extent[1] = top(cell.id) - cell.lower;
                    }
                    let paint = Paint::block(cell.id, face, descriptor.opacity < 255);
                    let paint = if cell.wet { paint.wet() } else { paint };
                    // Opaque liquids are back-face culled; add the inside so a submerged
                    // camera sees the liquid instead of looking out through it. Both
                    // windings share corners 0 and 2 for the indexed terrain draws.
                    let order: &[usize] = if descriptor.liquid != 0 && descriptor.opacity == 255 {
                        &[0, 1, 2, 0, 2, 3, 0, 3, 2, 0, 2, 1]
                    } else {
                        &[0, 1, 2, 0, 2, 3]
                    };
                    vertices.extend(order.iter().map(|&corner| Vertex {
                        position: std::array::from_fn(|d| base[d] + corners[corner][d] * extent[d]),
                        paint,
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

/// The block that stands in a place, and how the liquid around it changes its paint.
fn standing(descriptors: &Descriptors, id: u16) -> (u16, impl Fn(Paint) -> Paint) {
    let inside = descriptors.get(id).block;
    let wet = descriptors.is_clear_liquid(filling(descriptors, id));
    let paint = move |paint: Paint| match (inside != 0, wet) {
        (true, true) => paint.submerged().wet(),
        (true, false) => paint.submerged(),
        _ => paint,
    };
    (if inside == 0 { id } else { inside }, paint)
}

/// Each sheet is one quad in the two-sided cutout pass. It never hides a neighbor.
fn cutout(
    vertices: &mut Vec<Vertex>,
    descriptors: &Descriptors,
    id: u16,
    origin: [i32; 3],
    p: [usize; 3],
    rule: &Rule,
) {
    let (id, around) = standing(descriptors, id);
    let (faces, offset): (&[usize], f32) = match rule {
        Rule::GroundCover => (&[2], COVER_OFFSET),
        Rule::Spray => (&[0, 4], 0.5),
        _ => unreachable!(),
    };
    for &face in faces {
        let (_, corners) = FACES[face];
        let paint = around(Paint::block(id, face, false).cutout());
        vertices.extend([0, 1, 2, 0, 2, 3].map(|corner| Vertex {
            position: std::array::from_fn(|i| {
                let within = if i == face / 2 {
                    offset
                } else {
                    corners[corner][i]
                };
                (origin[i] + p[i] as i32) as f32 + within
            }),
            paint,
        }));
    }
}

// Only the six face neighbors are needed. A missing chunk leaves a cap until
// it arrives and invalidates the mesh. Partial neighbors never hide a full face.
fn boxed(
    vertices: &mut Vec<Vertex>,
    descriptors: &Descriptors,
    id: u16,
    rule: &Rule,
    origin: [i32; 3],
    p: [usize; 3],
    (data, neighbors): (ChunkData<'_>, [Option<ChunkData<'_>>; 6]),
) {
    let side = CHUNK_SIDE as i32;
    let cell = p.map(|x| x as i32);
    let adjacent = |at: [i32; 3]| {
        let chunk = match at.iter().position(|&x| !(0..side).contains(&x)) {
            None => Some(data),
            Some(axis) => neighbors[axis * 2 + usize::from(at[axis] < 0)],
        };
        chunk.map_or(0, |c| read(c, at.map(|x| x.rem_euclid(side) as usize)))
    };
    // A submerged block looks as it does in air.
    let (id, around) = standing(descriptors, id);
    let spans = rule
        .at(cell, |at| Some(adjacent(at)))
        .expect("missing neighbors are air");
    for (face, (offset, corners)) in FACES.into_iter().enumerate() {
        let axis = face / 2;
        let plane = spans[axis];
        let reaches = if face % 2 == 0 {
            plane.high == f64::from(cell[axis] + 1)
        } else {
            plane.low == f64::from(cell[axis])
        };
        if reaches {
            // Two layers in the same water still hide the sides between them.
            let other = adjacent(std::array::from_fn(|i| cell[i] + offset[i]));
            let (other, _) = standing(descriptors, other);
            if visible(descriptors, id, other, offset, true).is_none() {
                continue;
            }
        }
        let paint = around(Paint::block(id, face, descriptors.get(id).opacity < 255));
        vertices.extend([0, 1, 2, 0, 2, 3].map(|corner| Vertex {
            position: std::array::from_fn(|i| {
                let edge = if corners[corner][i] == 0. {
                    spans[i].low
                } else {
                    spans[i].high
                };
                origin[i] as f32 + edge as f32
            }),
            paint,
        }));
    }
}
