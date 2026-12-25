//! A connecting block occupies one box. Each axis includes the middle and
//! just the ends with a matching neighbor. Their product includes the corners.
use crate::span::Span;

pub const NEIGHBORS: [[i32; 3]; 6] = [
    [1, 0, 0],
    [-1, 0, 0],
    [0, 1, 0],
    [0, -1, 0],
    [0, 0, 1],
    [0, 0, -1],
];

pub fn neighbors(cell: [i32; 3]) -> [[i32; 3]; 6] {
    NEIGHBORS.map(|offset| std::array::from_fn(|i| cell[i] + offset[i]))
}

/// Exact in sixteenths of a block, including odd widths in pixels.
pub fn bounds(width: u8, reaches: [bool; 6]) -> [[u8; 2]; 3] {
    std::array::from_fn(|axis| {
        [
            if reaches[2 * axis + 1] { 0 } else { 8 - width },
            if reaches[2 * axis] { 16 } else { 8 + width },
        ]
    })
}

/// These are rules from the catalog, never connections from a chunk.
#[derive(Default, Clone)]
pub struct Shapes(Vec<(u16, Connecting)>);

#[derive(Clone)]
pub struct Connecting {
    width: u8,
    holds: Vec<u16>,
}

impl Shapes {
    pub fn new(entries: Vec<(u16, u8, Vec<u16>)>) -> Result<Self, &'static str> {
        let mut shapes = Vec::with_capacity(entries.len());
        for (id, width, mut holds) in entries {
            if id == 0 || !(1..=7).contains(&width) || holds.contains(&0) {
                return Err("invalid connecting block");
            }
            holds.sort_unstable();
            shapes.push((id, Connecting { width, holds }));
        }
        Ok(Self(shapes))
    }

    pub fn is_empty(&self) -> bool {
        self.0.is_empty()
    }

    pub fn get(&self, id: u16) -> Option<&Connecting> {
        self.0
            .iter()
            .find(|(key, _)| *key == id)
            .map(|(_, rule)| rule)
    }

    pub fn at(
        &self,
        id: u16,
        cell: [i32; 3],
        block: impl Fn([i32; 3]) -> Option<u16>,
    ) -> Option<[Span; 3]> {
        match self.get(id) {
            None => Some(cell.map(Span::from)),
            Some(rule) => rule.at(cell, block),
        }
    }
}

impl Connecting {
    pub fn at(&self, cell: [i32; 3], block: impl Fn([i32; 3]) -> Option<u16>) -> Option<[Span; 3]> {
        let mut reaches = [false; 6];
        for (side, at) in neighbors(cell).into_iter().enumerate() {
            reaches[side] = self.holds.binary_search(&block(at)?).is_ok();
        }
        let ends = bounds(self.width, reaches);
        Some(std::array::from_fn(|i| Span {
            low: f64::from(cell[i]) + f64::from(ends[i][0]) / 16.,
            high: f64::from(cell[i]) + f64::from(ends[i][1]) / 16.,
        }))
    }
}
