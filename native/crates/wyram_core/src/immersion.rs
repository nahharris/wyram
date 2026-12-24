//! How deep a body is in a liquid, from packed voxels.
use crate::PackedWorld;
use std::collections::HashMap;

/// Less than this is only a rounding error, in blocks.
const TOUCH: f64 = 1e-6;

/// What the handles of liquid blocks mean: which liquid each one is, by the handle of its source,
/// and how much of its cell it fills from below.
pub struct Fills(HashMap<u16, (u16, f64)>);

impl Fills {
    pub fn new(fills: impl Iterator<Item = (u16, u16, f64)>) -> Result<Self, &'static str> {
        let fills: HashMap<_, _> = fills
            .map(|(id, liquid, fill)| (id, (liquid, fill)))
            .collect();
        if fills.values().all(|(_, fill)| (0. ..=1.).contains(fill)) {
            Ok(Self(fills))
        } else {
            Err("invalid liquid fill")
        }
    }
}

impl PackedWorld<'_> {
    /// How much of a body's height is in liquid, in blocks, and in which one. It is the average
    /// over the space below the body, so that a step in the surface doesn't make it jump. A body in
    /// several liquids gets the one it shares the most space with, and the depth in all of them.
    /// Missing terrain counts as dry; the sweep of the body reports it.
    pub fn immersion(
        &self,
        fills: &Fills,
        position: [f64; 3],
        radius: f64,
        height: f64,
    ) -> Result<Option<(u16, f64)>, &'static str> {
        if !position.iter().all(|v| v.abs() < 1.1e6)
            || !(0.1..=2.0).contains(&radius)
            || !(0.1..=8.0).contains(&height)
        {
            return Err("invalid liquid query");
        }
        let low = [position[0] - radius, position[1], position[2] - radius];
        let high = [
            position[0] + radius,
            position[1] + height,
            position[2] + radius,
        ];
        // The part of a cell, filled up to `top`, that the body shares with it along one axis.
        let shared = |axis: usize, cell: i32, top: f64| {
            let start = f64::from(cell);
            (high[axis].min(start + top) - low[axis].max(start)).max(0.)
        };
        let cells = |axis: usize| low[axis].floor() as i32..=high[axis].floor() as i32;
        let mut depths: Vec<(u16, f64)> = Vec::new();
        for x in cells(0) {
            for z in cells(2) {
                let part = shared(0, x, 1.) * shared(2, z, 1.) / (4. * radius * radius);
                if part <= 0. {
                    continue;
                }
                for y in cells(1) {
                    let block = self.block([x, y, z]);
                    let Some(&(liquid, fill)) = block.and_then(|id| fills.0.get(&id)) else {
                        continue;
                    };
                    let depth = part * shared(1, y, fill);
                    match depths.iter_mut().find(|(known, _)| *known == liquid) {
                        Some((_, sum)) => *sum += depth,
                        None => depths.push((liquid, depth)),
                    }
                }
            }
        }
        let total = depths.iter().map(|(_, depth)| depth).sum();
        let most = depths
            .into_iter()
            .max_by(|(a, x), (b, y)| x.total_cmp(y).then(b.cmp(a)));
        Ok(most.and_then(|(liquid, _)| Some((liquid, settled(total, height)?))))
    }
}

/// The depth without the rounding errors of its sum. A body that is all under is exactly as deep as it
/// is tall, and one that only touches a liquid is dry.
pub fn settled(depth: f64, height: f64) -> Option<f64> {
    if depth > height - TOUCH {
        Some(height)
    } else {
        (depth > TOUCH).then_some(depth)
    }
}
