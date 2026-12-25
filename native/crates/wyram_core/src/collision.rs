use crate::ChunkData;
use crate::shape::Shapes;
use crate::span::{EPSILON, Span};
use std::collections::{HashMap, HashSet};

/// The world ends this far from its origin on every axis.
pub(crate) const LIMIT: f64 = 1_000_000.0;

pub struct PackedWorld<'a> {
    chunks: HashMap<[i32; 3], ChunkData<'a>>,
    noncolliding: HashSet<u16>,
    shapes: Option<&'a Shapes>,
}

/// A side of a block. North faces -z and east +x.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Side {
    Top,
    Bottom,
    North,
    South,
    East,
    West,
}

/// The block that a body met on one axis.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Touch {
    pub block: u16,
    pub side: Side,
    /// How much of the side the body covers, in square blocks.
    pub area: f64,
}

#[derive(Debug)]
pub struct Sweep {
    pub position: [f64; 3],
    pub blocked: [bool; 3],
    /// Empty where nothing blocked, at the end of the world and inside of blocks.
    pub touched: [Option<Touch>; 3],
    pub unavailable: bool,
}

/// The block that a ray met.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Hit {
    pub block: u16,
    pub cell: [i32; 3],
    /// Empty when the ray started inside of the block.
    pub side: Option<Side>,
}

#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Ray {
    /// Where the ray ended: at the block it met, at missing terrain or where it was going.
    pub position: [f64; 3],
    pub hit: Option<Hit>,
    pub unavailable: bool,
}

/// Follows a straight line from cell to cell until `solid` names a block. It answers 0 where the
/// line can go on, and nothing where terrain is missing.
pub fn ray(from: [f64; 3], by: [f64; 3], solid: impl Fn([i32; 3]) -> Option<u16>) -> Ray {
    ray_with(from, by, |cell| Some((solid(cell)?, None)))
}

/// The usual cell traversal, clipping the line against the actual bounds of partial blocks.
pub fn ray_with(
    from: [f64; 3],
    by: [f64; 3],
    solid: impl Fn([i32; 3]) -> Option<(u16, Option<[Span; 3]>)>,
) -> Ray {
    let mut ray = Ray {
        position: from,
        hit: None,
        unavailable: from.iter().any(|v| v.abs() > LIMIT),
    };
    if ray.unavailable {
        return ray;
    }
    // A line that starts on a side belongs to the cell it goes into.
    let on_side = from.map(|v| v.fract() == 0.0);
    let mut cell: [i32; 3] =
        std::array::from_fn(|i| from[i].floor() as i32 - i32::from(on_side[i] && by[i] < 0.0));
    let mut side = (0..3)
        .find(|i| on_side[*i] && by[*i] != 0.0)
        .map(|i| near_side(i, by[i] > 0.0));
    loop {
        let inside = cell
            .iter()
            .all(|v| (-LIMIT..LIMIT).contains(&f64::from(*v)));
        match solid(cell).filter(|_| inside) {
            None => {
                ray.unavailable = true;
                return ray;
            }
            Some((0, _)) => {}
            Some((block, Some(bounds))) => {
                if let Some((position, side)) = intersect(from, by, bounds) {
                    ray.position = position;
                    ray.hit = Some(Hit { block, cell, side });
                    return ray;
                }
            }
            Some((block, None)) => {
                ray.hit = Some(Hit { block, cell, side });
                return ray;
            }
        }
        let next = crossing(from, by, cell);
        let Some((axis, along)) = next.filter(|(_, along)| *along <= 1.0) else {
            ray.position = std::array::from_fn(|i| from[i] + by[i]);
            return ray;
        };
        ray.position = std::array::from_fn(|i| from[i] + by[i] * along);
        ray.position[axis] = edge(by, cell, axis);
        cell[axis] += if by[axis] > 0.0 { 1 } else { -1 };
        side = Some(near_side(axis, by[axis] > 0.0));
    }
}

// Intersect the three intervals of time spent between opposite faces. Like the
// grid walk, a start on a face counts only when entering, and the endpoint counts.
pub fn intersect(
    from: [f64; 3],
    by: [f64; 3],
    bounds: [Span; 3],
) -> Option<([f64; 3], Option<Side>)> {
    // A nonzero distance divided by a long step can round to signed zero.
    // Keep its side of the start, so an interior start cannot become an exit
    // at time zero or be assigned a face it already crossed.
    let time = |i: usize, plane: f64| {
        let t = (plane - from[i]) / by[i];
        if t == 0. && plane != from[i] {
            f64::from_bits(1).copysign(t)
        } else {
            t
        }
    };
    let (enter, face) = first_face(from, by, bounds, time)?;
    let mut position = std::array::from_fn(|i| from[i] + enter * by[i]);
    let side = face.map(|(axis, near)| {
        position[axis] = near;
        near_side(axis, by[axis] > 0.)
    });
    Some((position, side))
}

// Compare the crossing times separately from the rounding of division.
// A parallel line has the same half-open ownership as floor in ray_with.
fn first_face(
    from: [f64; 3],
    by: [f64; 3],
    bounds: [Span; 3],
    time: impl Fn(usize, f64) -> f64,
) -> Option<(f64, Option<(usize, f64)>)> {
    let mut enter = 0.;
    let mut exit = f64::INFINITY;
    let mut face = None;
    for i in 0..3 {
        let Span { low, high } = bounds[i];
        if by[i] == 0. {
            if !(low..high).contains(&from[i]) {
                return None;
            }
            continue;
        }
        let (near, far) = if by[i] > 0. { (low, high) } else { (high, low) };
        let t = time(i, near);
        if t > enter || (t == enter && face.is_none()) {
            enter = t;
            face = Some((i, near));
        }
        exit = exit.min(time(i, far));
    }
    if enter > 1. || enter >= exit {
        return None;
    }
    Some((enter, face))
}

/// Where a line comes to the end of a cell on an axis that it moves along.
fn edge(by: [f64; 3], cell: [i32; 3], axis: usize) -> f64 {
    f64::from(cell[axis] + i32::from(by[axis] > 0.0))
}

/// The axis on which a line leaves a cell, and the part of the line up to there. A line without a
/// length never leaves.
pub fn crossing(from: [f64; 3], by: [f64; 3], cell: [i32; 3]) -> Option<(usize, f64)> {
    (0..3)
        .filter(|i| by[*i] != 0.0)
        .map(|i| (i, (edge(by, cell, i) - from[i]) / by[i]))
        .min_by(|a, b| a.1.total_cmp(&b.1))
}

/// The side of a block that something meets when it moves along an axis.
fn near_side(axis: usize, forward: bool) -> Side {
    match (axis, forward) {
        (0, true) => Side::West,
        (0, false) => Side::East,
        (1, true) => Side::Bottom,
        (1, false) => Side::Top,
        (_, true) => Side::North,
        (_, false) => Side::South,
    }
}

impl<'a> PackedWorld<'a> {
    pub fn new(chunks: impl Iterator<Item = ([i32; 3], &'a [u8])>) -> Result<Self, &'static str> {
        let mut world = Self {
            chunks: HashMap::new(),
            noncolliding: HashSet::new(),
            shapes: None,
        };
        for (key, bytes) in chunks {
            const INVALID: &str = "invalid collision chunk batch";
            let data = ChunkData::parse(bytes).map_err(|_| INVALID)?;
            if world.chunks.len() >= 4096 {
                return Err(INVALID);
            }
            if world.chunks.insert(key, data).is_some() {
                return Err("duplicate collision chunk");
            }
        }
        Ok(world)
    }

    pub fn with_shapes(mut self, shapes: &'a Shapes) -> Self {
        self.shapes = (!shapes.is_empty()).then_some(shapes);
        self
    }

    pub fn with_noncolliding(mut self, ids: &[u16]) -> Self {
        self.noncolliding.extend(ids.iter().copied());
        self
    }

    /// The block in a cell, or nothing where terrain is missing.
    pub(crate) fn block(&self, cell: [i32; 3]) -> Option<u16> {
        let key = cell.map(|v| v.div_euclid(16));
        let data = self.chunks.get(&key)?;
        let [x, y, z] = cell.map(|v| v.rem_euclid(16) as usize);
        Some(data.get(crate::index(x, y, z).ok()?))
    }

    /// The block that fills a cell, or 0 if a body can pass. Missing terrain has no answer.
    fn solid(&self, cell: [i32; 3]) -> Option<u16> {
        let id = self.block(cell)?;
        Some(if self.noncolliding.contains(&id) {
            0
        } else {
            id
        })
    }

    /// Looks along a line of at most 8 blocks per axis. It passes what bodies pass.
    pub fn ray(&self, from: [f64; 3], by: [f64; 3]) -> Result<Ray, &'static str> {
        if !from.iter().all(|v| v.is_finite())
            || !by.iter().all(|v| v.is_finite() && v.abs() <= 8.0)
        {
            return Err("invalid collision query");
        }
        if let Some(shapes) = self.shapes {
            return Ok(ray_with(from, by, |cell| {
                let id = self.solid(cell)?;
                let bounds = match shapes.get(id) {
                    Some(rule) => Some(rule.at(cell, |p| self.block(p))?),
                    None => None,
                };
                Some((id, bounds))
            }));
        }
        Ok(ray(from, by, |cell| self.solid(cell)))
    }

    /// Query packed voxels only: this does not select gameplay actions or advance time.
    /// The end of the world blocks like a wall, and terrain past it is unavailable.
    pub fn sweep(
        &self,
        position: [f64; 3],
        delta: [f64; 3],
        radius: f64,
        height: f64,
    ) -> Result<Sweep, &'static str> {
        if !position.iter().all(|v| v.is_finite())
            || !delta.iter().all(|v| v.is_finite() && v.abs() <= 8.0)
            || !radius.is_finite()
            || !(0.1..=2.0).contains(&radius)
            || !height.is_finite()
            || !(0.1..=8.0).contains(&height)
        {
            return Err("invalid collision query");
        }
        let side = Span {
            low: -radius,
            high: radius,
        };
        let upright = Span {
            low: 0.0,
            high: height,
        };
        sweep_by(
            position,
            delta,
            [side, upright, side],
            |cell| self.solid(cell),
            self.shapes,
            |cell| self.block(cell),
        )
    }
}

/// Moves a body along x, then z, then y, as far as the blocks that `solid` names let it. It answers 0
/// where a body can pass, and nothing where terrain is missing. `body` holds what the body takes up
/// along each axis.
pub fn sweep(
    position: [f64; 3],
    delta: [f64; 3],
    body: [Span; 3],
    solid: impl Fn([i32; 3]) -> Option<u16>,
) -> Result<Sweep, &'static str> {
    sweep_by(position, delta, body, &solid, None, &solid)
}

fn sweep_by(
    position: [f64; 3],
    delta: [f64; 3],
    body: [Span; 3],
    solid: impl Fn([i32; 3]) -> Option<u16>,
    shapes: Option<&Shapes>,
    block: impl Fn([i32; 3]) -> Option<u16>,
) -> Result<Sweep, &'static str> {
    let mut result = Sweep {
        position,
        blocked: [false; 3],
        touched: [None; 3],
        unavailable: position.iter().any(|v| v.abs() > LIMIT),
    };
    if result.unavailable {
        return Ok(result);
    }
    let reach: [f64; 3] = std::array::from_fn(|i| within_world(position[i], delta[i]));
    let [xs, ys, zs]: [_; 3] = std::array::from_fn(|i| body[i].cells(position[i], reach[i]));
    let count: i64 = [&xs, &ys, &zs]
        .map(|cells| i64::from(cells.end() - cells.start() + 1))
        .iter()
        .product();
    if count > 4096 {
        return Err("oversized collision query");
    }
    let mut cells = Vec::new();
    for x in xs {
        for y in ys.clone() {
            for z in zs.clone() {
                let cell = [x, y, z];
                match solid(cell) {
                    None => {
                        result.unavailable = true;
                        return Ok(result);
                    }
                    Some(0) => {}
                    Some(block) => cells.push((cell, block)),
                }
            }
        }
    }
    // Keep compact integer cells and the original sweep unless a queried
    // block actually needs its neighbors.
    if let Some(shapes) = shapes
        && cells.iter().any(|&(_, id)| shapes.get(id).is_some())
    {
        let mut boxes = Vec::with_capacity(cells.len());
        for (cell, id) in cells {
            let Some(bounds) = shapes.at(id, cell, &block) else {
                result.unavailable = true;
                return Ok(result);
            };
            boxes.push((bounds, id));
        }
        move_body(&mut result, delta, reach, body, &boxes);
    } else {
        move_body(&mut result, delta, reach, body, &cells);
    }
    Ok(result)
}

fn move_body<C: Copy + Into<Span>>(
    result: &mut Sweep,
    delta: [f64; 3],
    reach: [f64; 3],
    body: [Span; 3],
    cells: &[([C; 3], u16)],
) {
    if cells
        .iter()
        .any(|(cell, _)| (0..3).all(|i| body[i].overlaps(result.position[i], cell[i])))
    {
        result.blocked = [true; 3];
        return;
    }
    for axis in [0, 2, 1] {
        let at = result.position;
        let allowed = cells
            .iter()
            .filter(|(cell, _)| beside(body, at, *cell, axis))
            .fold(reach[axis], |by, (cell, _)| {
                body[axis].limit(at[axis], by, cell[axis])
            });
        result.blocked[axis] = (allowed - delta[axis]).abs() > EPSILON;
        result.position[axis] += allowed;
        if result.blocked[axis] {
            result.touched[axis] = touch(cells, result.position, body, axis, delta[axis] > 0.0);
        }
    }
}

/// The part of a way along one axis that ends at the end of the world.
pub fn within_world(at: f64, by: f64) -> f64 {
    by.clamp(-LIMIT - at, LIMIT - at)
}

/// Whether a body would meet a cell when it moves along an axis.
fn beside<C: Copy + Into<Span>>(body: [Span; 3], at: [f64; 3], cell: [C; 3], axis: usize) -> bool {
    (0..3)
        .filter(|i| *i != axis)
        .all(|i| body[i].overlaps(at[i], cell[i]))
}

/// Which of the blocks right against a body on one axis decides how the contact feels: the one the
/// body covers the most of. Of equal ones it is the one with the lowest x, then y, then z, because
/// `cells` come in that order.
fn touch<C: Copy + Into<Span>>(
    cells: &[([C; 3], u16)],
    at: [f64; 3],
    body: [Span; 3],
    axis: usize,
    forward: bool,
) -> Option<Touch> {
    let side = near_side(axis, forward);
    let mut best: Option<Touch> = None;
    for (cell, block) in cells {
        if !body[axis].touches(at[axis], cell[axis], forward) || !beside(body, at, *cell, axis) {
            continue;
        }
        let area: f64 = (0..3)
            .filter(|i| *i != axis)
            .map(|i| body[i].covers(at[i], cell[i]))
            .product();
        // Less than the rounding of positions is no difference.
        if best.is_none_or(|other| area > other.area + 1e-6) {
            best = Some(Touch {
                block: *block,
                side,
                area,
            });
        }
    }
    best
}

#[cfg(kani)]
#[path = "../../../../verification/kani/box_ray.rs"]
mod box_ray;
