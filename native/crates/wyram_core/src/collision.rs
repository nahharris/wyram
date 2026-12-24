use std::collections::{HashMap, HashSet};

const EPSILON: f64 = 1e-9;
/// The world ends this far from its origin on every axis.
const LIMIT: f64 = 1_000_000.0;

pub struct PackedWorld<'a> {
    chunks: HashMap<[i32; 3], &'a [u8]>,
    noncolliding: HashSet<u16>,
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

impl<'a> PackedWorld<'a> {
    pub fn new(chunks: impl Iterator<Item = ([i32; 3], &'a [u8])>) -> Result<Self, &'static str> {
        let mut world = Self {
            chunks: HashMap::new(),
            noncolliding: HashSet::new(),
        };
        for (key, bytes) in chunks {
            if bytes.len() != crate::BYTE_COUNT || world.chunks.len() >= 4096 {
                return Err("invalid collision chunk batch");
            }
            if world.chunks.insert(key, bytes).is_some() {
                return Err("duplicate collision chunk");
            }
        }
        Ok(world)
    }

    pub fn with_noncolliding(mut self, ids: &[u16]) -> Self {
        self.noncolliding.extend(ids.iter().copied());
        self
    }

    /// The block in a cell, or nothing where terrain is missing.
    pub(crate) fn block(&self, cell: [i32; 3]) -> Option<u16> {
        let key = cell.map(|v| v.div_euclid(16));
        let bytes = self.chunks.get(&key)?;
        let [x, y, z] = cell.map(|v| v.rem_euclid(16) as usize);
        let index = ((y * 16 + z) * 16 + x) * 2;
        Some(u16::from_le_bytes([bytes[index], bytes[index + 1]]))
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
        let lower = [-radius, 0.0, -radius];
        let upper = [radius, height, radius];
        let mut result = Sweep {
            position,
            blocked: [false; 3],
            touched: [None; 3],
            unavailable: position.iter().any(|v| v.abs() > LIMIT),
        };
        if result.unavailable {
            return Ok(result);
        }
        let reach: [f64; 3] =
            std::array::from_fn(|i| delta[i].clamp(-LIMIT - position[i], LIMIT - position[i]));
        let mut cells = Vec::new();
        let start: [i32; 3] = std::array::from_fn(|i| {
            (position[i].min(position[i] + reach[i]) + lower[i] + EPSILON).floor() as i32
        });
        let end: [i32; 3] = std::array::from_fn(|i| {
            (position[i].max(position[i] + reach[i]) + upper[i] - EPSILON).floor() as i32
        });
        let count: i64 = (0..3).map(|i| i64::from(end[i] - start[i] + 1)).product();
        if count > 4096 {
            return Err("oversized collision query");
        }
        for x in start[0]..=end[0] {
            for y in start[1]..=end[1] {
                for z in start[2]..=end[2] {
                    let cell = [x, y, z];
                    match self.solid(cell) {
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
        let overlap = |p: [f64; 3], cell: [i32; 3], axis: usize| {
            p[axis] + upper[axis] > f64::from(cell[axis]) + EPSILON
                && p[axis] + lower[axis] < f64::from(cell[axis]) + 1.0 - EPSILON
        };
        if cells
            .iter()
            .any(|(cell, _)| (0..3).all(|i| overlap(position, *cell, i)))
        {
            result.blocked = [true; 3];
            return Ok(result);
        }
        for axis in [0, 2, 1] {
            let mut allowed = reach[axis];
            for (cell, _) in &cells {
                if !(0..3)
                    .filter(|i| *i != axis)
                    .all(|i| overlap(result.position, *cell, i))
                {
                    continue;
                }
                let min = f64::from(cell[axis]);
                let max = min + 1.0;
                let body_max = result.position[axis] + upper[axis];
                let body_min = result.position[axis] + lower[axis];
                if allowed > 0.0 && min >= body_max - EPSILON && min < body_max + allowed {
                    allowed = (min - body_max).max(0.0);
                } else if allowed < 0.0 && max <= body_min + EPSILON && max > body_min + allowed {
                    allowed = (max - body_min).min(0.0);
                }
            }
            result.blocked[axis] = (allowed - delta[axis]).abs() > EPSILON;
            result.position[axis] += allowed;
            if result.blocked[axis] {
                result.touched[axis] = touch(
                    &cells,
                    result.position,
                    lower,
                    upper,
                    axis,
                    delta[axis] > 0.0,
                );
            }
        }
        Ok(result)
    }
}

/// Which of the blocks right against a body on one axis decides how the contact feels: the one the
/// body covers the most of. Of equal ones it is the one with the lowest x, then y, then z, because
/// `cells` come in that order.
fn touch(
    cells: &[([i32; 3], u16)],
    position: [f64; 3],
    lower: [f64; 3],
    upper: [f64; 3],
    axis: usize,
    forward: bool,
) -> Option<Touch> {
    let side = match (axis, forward) {
        (0, true) => Side::West,
        (0, false) => Side::East,
        (1, true) => Side::Bottom,
        (1, false) => Side::Top,
        (_, true) => Side::North,
        (_, false) => Side::South,
    };
    let mut best: Option<Touch> = None;
    for (cell, block) in cells {
        let near = f64::from(cell[axis]);
        let gap = if forward {
            near - (position[axis] + upper[axis])
        } else {
            position[axis] + lower[axis] - (near + 1.0)
        };
        if gap.abs() > EPSILON * 2.0 {
            continue;
        }
        let area: f64 = (0..3)
            .filter(|i| *i != axis)
            .map(|i| {
                let from = f64::from(cell[i]).max(position[i] + lower[i]);
                let to = (f64::from(cell[i]) + 1.0).min(position[i] + upper[i]);
                (to - from).max(0.0)
            })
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
