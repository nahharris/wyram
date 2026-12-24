//! What a body takes up along one axis, and how the cells of blocks limit it there.
use std::ops::RangeInclusive;

/// Closer than this, a body touches a block and shares no space with it.
pub(crate) const EPSILON: f64 = 1e-9;

/// The two ends of a body along one axis, counted from its position.
#[derive(Clone, Copy, Debug)]
pub struct Span {
    pub low: f64,
    pub high: f64,
}

impl Span {
    /// The cells that the body shares space with anywhere on a way from `at`.
    pub fn cells(self, at: f64, by: f64) -> RangeInclusive<i32> {
        let first = (at.min(at + by) + self.low + EPSILON).floor() as i32;
        let last = (at.max(at + by) + self.high - EPSILON).floor() as i32;
        first..=last
    }

    /// Whether the body shares space with a cell.
    pub fn overlaps(self, at: f64, cell: i32) -> bool {
        at + self.high > f64::from(cell) + EPSILON
            && at + self.low < f64::from(cell) + 1.0 - EPSILON
    }

    /// How far a body beside a block in `cell` gets on its way. It comes to rest against the block.
    pub fn limit(self, at: f64, by: f64, cell: i32) -> f64 {
        let min = f64::from(cell);
        let max = min + 1.0;
        let (body_min, body_max) = (at + self.low, at + self.high);
        if by > 0.0 && min >= body_max - EPSILON && min < body_max + by {
            (min - body_max).max(0.0)
        } else if by < 0.0 && max <= body_min + EPSILON && max > body_min + by {
            (max - body_min).min(0.0)
        } else {
            by
        }
    }

    /// Whether the side of a cell that a body meets on its way is right against the body.
    pub fn touches(self, at: f64, cell: i32, forward: bool) -> bool {
        let near = f64::from(cell);
        let gap = if forward {
            near - (at + self.high)
        } else {
            at + self.low - (near + 1.0)
        };
        gap.abs() <= EPSILON * 2.0
    }

    /// How much of the length of a cell the body covers.
    pub fn covers(self, at: f64, cell: i32) -> f64 {
        let from = f64::from(cell).max(at + self.low);
        let to = (f64::from(cell) + 1.0).min(at + self.high);
        (to - from).max(0.0)
    }
}
