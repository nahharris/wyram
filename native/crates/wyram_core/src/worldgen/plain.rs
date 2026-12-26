//! Recognizes chunks that certainly hold one kind of block, before any block is computed.
//! Whatever is not certain is left to the full computation.
use super::{
    Area, Carver, Column, Generator,
    features::Instance,
    layers::{Ground, SOIL_DEPTH},
    noise,
};

/// What fills the part of a column that lies in a chunk.
#[derive(Clone, Copy, PartialEq)]
pub enum Filling {
    Rock(u16),
    /// Water, or air if the block is 0.
    Open(u16),
}

/// What fills the chunk's part of some columns, and the highest top of the ground or
/// island there.
pub type Part = (Filling, i32);

/// The block that fills the chunk between two corners.
pub fn block(g: &Generator, min: [i32; 3], max: [i32; 3], area: &Area<'_>) -> Option<u16> {
    let heights = [min[1], max[1]];
    let mut parts = area.columns.iter().map(|c| part(g, heights, c));
    let first = parts.next()??;
    let (filling, top) = parts.try_fold(first, join)?;
    decide(g, min, max, area, filling, top)
}

/// What fills two parts, and the higher of their tops, if both have the same filling.
pub fn join((filling, top): Part, other: Option<Part>) -> Option<Part> {
    let (other, other_top) = other?;
    (filling == other).then_some((filling, top.max(other_top)))
}

/// What fills the chunk's part of a column, and the top of the ground or island there.
pub fn part(g: &Generator, heights: [i32; 2], column: &Column) -> Option<Part> {
    let top = match column.island {
        Some((_, top)) if heights[0] > column.height => top,
        _ => column.height,
    };
    Some((filling(g, heights, column)?, top))
}

/// Whether nothing changes a chunk with the same filling in every column. No ground or
/// island in it reaches higher than `top`.
pub fn decide(
    g: &Generator,
    min: [i32; 3],
    max: [i32; 3],
    area: &Area<'_>,
    filling: Filling,
    top: i32,
) -> Option<u16> {
    if area.structures.iter().any(|s| s.touches(min, max)) {
        return None;
    }
    match filling {
        Filling::Rock(id) => {
            // A taproot can pass through the soil into the first bed of rock.
            if area
                .features
                .iter()
                .any(|f| f.feature.root != 0 && f.touches(min, max))
            {
                return None;
            }
            let near = g.cover_depth();
            let (below, above) = (min[1] - near, max[1] + near);
            let (min, max) = ([min[0], below, min[2]], [max[0], above, max[2]]);
            (!may_carve(g, min, max, top)).then_some(id)
        }
        // Plants fill only empty places, and those of the ocean water.
        Filling::Open(id) => {
            let grows = |f: &Instance<'_>| (id == 0 || f.in_water()) && f.touches(min, max);
            (!area.features.iter().any(grows)).then_some(id)
        }
    }
}

fn filling(g: &Generator, [low, high]: [i32; 2], column: &Column) -> Option<Filling> {
    // The first cell of air can carry an understory even in a chunk with no trees.
    if column.stand.is_some() && low == column.height + 1 {
        return None;
    }
    let layers = g.layers(column);
    // Rock next to a cave may be covered with something else.
    let near = g.cover_depth();
    let opens = |[from, to]: &[i32; 2]| *from <= high + near && *to >= low - near;
    let whole = low > column.height || !column.openings.iter().any(opens);
    // So may rock near a sealed cavern, wherever its trail passes.
    let trail = column.trail.iter().any(|(y, _)| (low..=high).contains(y));
    let whole = whole && !trail;
    let rock = |ground: Ground| {
        (whole && high <= ground.top - SOIL_DEPTH).then_some(Filling::Rock(ground.rock))
    };
    if high <= layers.roof {
        return whole.then_some(Filling::Rock(layers.deep));
    }
    if low <= column.height {
        let (id, end) = layers.bed(low.max(layers.roof + 1));
        if high > end || (low <= layers.roof && layers.deep != id) {
            return None;
        }
        return (whole && high <= layers.rock_top()).then_some(Filling::Rock(id));
    }
    if let Some((bottom, island)) = layers.island
        && low <= island.top
        && high >= bottom
    {
        // Plants of the ocean would grow through an island of the same block as its water.
        let solid = low >= bottom && island.rock != layers.water;
        return if solid { rock(island) } else { None };
    }
    if high <= g.settings.sea_level {
        return Some(Filling::Open(layers.water));
    }
    (low > g.settings.sea_level).then_some(Filling::Open(0))
}

/// Whether a carver could open any place between two corners, in solid ground that
/// reaches no higher than `top`.
pub fn may_carve(g: &Generator, min: [i32; 3], max: [i32; 3], top: i32) -> bool {
    let mut carvers = g.settings.carvers.iter();
    carvers.any(|c| may_open(g, c, min, max, top))
}

/// `may_carve` for one carver.
pub fn may_open(g: &Generator, c: &Carver, min: [i32; 3], max: [i32; 3], top: i32) -> bool {
    // Sums may round differently than in the computation of a single block.
    const MARGIN: f64 = 1e-9;
    let low = min[1].max(c.min_y);
    let high = max[1].min(c.max_y).min(top - c.surface_buffer);
    if low > high {
        return false;
    }
    let flat = c.kind != 0;
    let corner = |p: [i32; 3], y: i32| [p[0], if flat { 0 } else { y }, p[2]].map(f64::from);
    let (least, most) = noise::limits(g.seed, c.field, corner(min, low), corner(max, high));
    if flat {
        let width = c.rift_width() + MARGIN;
        least < 0.5 + width && most > 0.5 - width
    } else {
        most > c.threshold - MARGIN
    }
}
