//! What blocks that leave room in their place take up of it.
//!
//! A connecting block occupies one box. Each axis includes the middle and
//! just the ends with a matching neighbor. Their product includes the corners.
//!
//! Sprays, ground cover and layers have fixed aiming boxes. Each entry in the shape table
//! has a code and the blocks that it holds on to:
//!
//! - 1 to 7: a connecting block, with half the width of its core in sixteenths
//! - `SPRAY`: two crossed sheets, which hold on to nothing
//! - `GROUND_COVER`: one horizontal cutout at the floor
//! - `LAYER` + 1 to 7: a layer of that many eighths, which holds on to nothing
use crate::span::Span;

pub const NEIGHBORS: [[i32; 3]; 6] = [
    [1, 0, 0],
    [-1, 0, 0],
    [0, 1, 0],
    [0, -1, 0],
    [0, 0, 1],
    [0, 0, -1],
];

pub const SPRAY: u8 = 8;
pub const GROUND_COVER: u8 = 9;
/// Clear the supporting face in the depth buffer. Aim at this same plane, with no step.
pub const COVER_OFFSET: f32 = 1.0 / 256.0;
pub const LAYER: u8 = 16;

/// Where one aims at a spray, in sixteenths. It is narrower and lower than the sheets, so that
/// what lies behind stays in reach past their margins.
const CLUMP: [[u8; 2]; 3] = [[4, 12], [0, 12], [4, 12]];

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
pub struct Shapes {
    // Compact index by handle. A snapshot with only full blocks allocates nothing.
    index: Vec<u16>,
    rules: Vec<Rule>,
}

#[derive(Clone)]
pub enum Rule {
    Connecting {
        width: u8,
        holds: Vec<u16>,
    },
    Spray,
    GroundCover,
    /// The height in eighths of a block.
    Layer(u8),
}

impl Shapes {
    pub fn new(entries: Vec<(u16, u8, Vec<u16>)>) -> Result<Self, &'static str> {
        let mut index = Vec::new();
        let mut rules = Vec::with_capacity(entries.len());
        for (id, code, mut holds) in entries {
            if id == 0 || holds.contains(&0) {
                return Err("invalid connecting block");
            }
            let rule = match code {
                1..=7 => {
                    holds.sort_unstable();
                    Rule::Connecting { width: code, holds }
                }
                SPRAY if holds.is_empty() => Rule::Spray,
                GROUND_COVER if holds.is_empty() => Rule::GroundCover,
                17..=23 if holds.is_empty() => Rule::Layer(code - LAYER),
                _ => return Err("invalid connecting block"),
            };
            let id = usize::from(id);
            if id >= index.len() {
                index.resize(id + 1, 0);
            }
            if index[id] != 0 {
                return Err("duplicate connecting block");
            }
            rules.push(rule);
            index[id] = rules.len() as u16; // Unique nonzero handles.
        }
        Ok(Self { index, rules })
    }

    pub fn is_empty(&self) -> bool {
        self.index.is_empty()
    }

    #[inline]
    pub fn get(&self, id: u16) -> Option<&Rule> {
        let slot = self.index.get(usize::from(id))?.checked_sub(1)?;
        self.rules.get(usize::from(slot))
    }

    /// The height of a layer in eighths of a block. Nothing else has one.
    #[inline]
    pub fn layer(&self, id: u16) -> Option<u8> {
        match self.get(id)? {
            Rule::Layer(height) => Some(*height),
            _ => None,
        }
    }

    #[inline]
    pub fn is_cutout(&self, id: u16) -> bool {
        matches!(self.get(id), Some(Rule::Spray | Rule::GroundCover))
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

impl Rule {
    /// The box in a cell. Only a connecting block looks at its neighbors, and it has no answer
    /// where one is missing.
    pub fn at(&self, cell: [i32; 3], block: impl Fn([i32; 3]) -> Option<u16>) -> Option<[Span; 3]> {
        let ends = match self {
            Self::Connecting { width, holds } => {
                let mut reaches = [false; 6];
                for (side, at) in neighbors(cell).into_iter().enumerate() {
                    reaches[side] = holds.binary_search(&block(at)?).is_ok();
                }
                bounds(*width, reaches)
            }
            Self::Spray => CLUMP,
            Self::GroundCover => {
                let mut footprint = cell.map(Span::from);
                footprint[1].high = footprint[1].low + f64::from(COVER_OFFSET);
                return Some(footprint);
            }
            Self::Layer(height) => [[0, 16], [0, 2 * height], [0, 16]],
        };
        Some(std::array::from_fn(|i| Span {
            low: f64::from(cell[i]) + f64::from(ends[i][0]) / 16.,
            high: f64::from(cell[i]) + f64::from(ends[i][1]) / 16.,
        }))
    }
}
