//! Recognizes chunks that certainly hold one kind of block, before any block is computed.
//! Whatever is not certain is left to the full computation.
use super::{
    Area, Column, Generator,
    features::Instance,
    layers::{Ground, SOIL_DEPTH},
    noise,
};

/// What fills the part of a column that lies in a chunk.
#[derive(Clone, Copy, PartialEq)]
enum Filling {
    Rock(u16),
    /// Water, or air if the block is 0.
    Open(u16),
}

/// The block that fills the chunk between two corners.
pub fn block(g: &Generator, min: [i32; 3], max: [i32; 3], area: &Area<'_>) -> Option<u16> {
    let heights = [min[1], max[1]];
    let mut fillings = area.columns.iter().map(|c| filling(g, heights, c));
    let first = fillings.next()??;
    if !fillings.all(|other| other == Some(first))
        || area.structures.iter().any(|s| s.touches(min, max))
    {
        return None;
    }
    match first {
        Filling::Rock(id) => (!may_carve(g, min, max, &area.columns)).then_some(id),
        // Plants fill only empty places, and those of the ocean water.
        Filling::Open(id) => {
            let grows = |f: &Instance<'_>| (id == 0 || f.in_water()) && f.touches(min, max);
            (!area.features.iter().any(grows)).then_some(id)
        }
    }
}

fn filling(g: &Generator, [low, high]: [i32; 2], column: &Column) -> Option<Filling> {
    let layers = g.layers(column);
    let rock =
        |ground: Ground| (high <= ground.top - SOIL_DEPTH).then_some(Filling::Rock(ground.rock));
    if high <= layers.roof {
        return Some(Filling::Rock(layers.deep));
    }
    if low <= layers.roof && layers.deep != layers.ground.rock {
        return None;
    }
    if low <= column.height {
        return rock(layers.ground);
    }
    if let Some((bottom, island)) = layers.island
        && low <= island.top
        && high >= bottom
    {
        return if low >= bottom { rock(island) } else { None };
    }
    if high <= g.settings.sea_level {
        return Some(Filling::Open(layers.water));
    }
    (low > g.settings.sea_level).then_some(Filling::Open(0))
}

/// Whether a carver could open any place between two corners inside solid ground.
fn may_carve(g: &Generator, min: [i32; 3], max: [i32; 3], columns: &[Column]) -> bool {
    // Sums may round differently than in the computation of a single block.
    const MARGIN: f64 = 1e-9;
    let top = |c: &Column| match c.island {
        Some((_, top)) if min[1] > c.height => top,
        _ => c.height,
    };
    let top = columns.iter().map(top).max().unwrap_or(max[1]);
    g.settings.carvers.iter().any(|c| {
        let low = min[1].max(c.min_y);
        let high = max[1].min(c.max_y).min(top - c.surface_buffer);
        if low > high {
            return false;
        }
        let flat = c.kind != 0;
        let corner = |p: [i32; 3], y: i32| [p[0], if flat { 0 } else { y }, p[2]].map(f64::from);
        let (least, most) = noise::limits(g.seed, c.field, corner(min, low), corner(max, high));
        if flat {
            let width = (1.0 - c.threshold) * 0.08 + MARGIN;
            least < 0.5 + width && most > 0.5 - width
        } else {
            most > c.threshold - MARGIN
        }
    })
}
