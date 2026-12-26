//! Soil catches on the uppermost exposed surface in a column. Use the local
//! biome even when a long structure crosses a boundary. The cap belongs to
//! the structure and is clipped only after finding its support.
use super::{Generator, Instance, Runs, noise};
use crate::worldgen::Field;

pub(super) const HEIGHT: i32 = 3;

struct Patch {
    first: i32,
    blocks: [u16; HEIGHT as usize],
}

impl Patch {
    fn at(&self, y: i32) -> u16 {
        self.blocks
            .get((y - self.first) as usize)
            .copied()
            .unwrap_or(0)
    }

    fn top(&self) -> i32 {
        self.first + self.blocks.iter().rposition(|&b| b != 0).unwrap() as i32
    }
}

// Local thresholds move the edge of the same patches. The center collects
// a second layer of soil and, in places, a plant.
fn patch(g: &Generator, salt: u64, [x, z]: [i32; 2], top: i32) -> Option<Patch> {
    if top <= g.settings.sea_level || top >= g.bounds().1 {
        return None;
    }
    let column = g.column(x, z);
    if column.sea.is_some()
        || top < column.height
        || column
            .island
            .is_some_and(|(bottom, _)| top + HEIGHT >= bottom)
    {
        return None;
    }
    let biome = &g.settings.biomes[column.land];
    let owner = &g.settings.biomes[g.structure_owner(column.land, salt)];
    let (limit, plant) = owner.structures.iter().find(|s| s.salt == salt)?.overgrowth;
    let (soil, surface) = match column.stand {
        Some(stand) if biome.grove.as_ref()?.profile != 0 => {
            (stand.ground.soil, stand.ground.surface)
        }
        _ => (biome.soil, biome.surface),
    };
    if limit == 0.0 {
        return None;
    }
    let field = Field {
        scale: 12.0,
        octaves: 2,
        salt: 0x534f_494c,
    };
    let seed = g.seed ^ salt;
    let depth = limit - noise::sample(seed, field, [f64::from(x), 0.0, f64::from(z)]);
    if depth < 0.0 {
        return None;
    }
    // A sprout needs a full soil block. The wet mud layer leaves an air gap.
    let solid = biome
        .grove
        .as_ref()
        .is_none_or(|grove| surface != grove.beds[8]);
    let shoot = solid && noise::unit(noise::hash(seed, x, top, z)) < depth * 2.0;
    let blocks = if depth > 0.12 {
        [soil, surface, if shoot { plant } else { 0 }]
    } else {
        [surface, 0, 0]
    };
    Some(Patch {
        first: top + 1,
        blocks,
    })
}

impl Instance {
    // Look down only through the spans that meet this column.
    fn patch(&self, g: &Generator, [x, z]: [i32; 2]) -> Option<Patch> {
        let salt = self.planting?;
        let mut top = g.settings.sea_level;
        for part in self.parts.iter().filter(|p| p.block != 0) {
            let Some((low, high, _)) = part.span(x, z, top, 0.0) else {
                continue;
            };
            if let Some(y) = (low..=high)
                .rev()
                .find(|&y| part.reaches([x, y, z], 0.0, self.wear))
            {
                top = y;
            }
        }
        if top <= g.settings.sea_level {
            return None;
        }
        let end = self.part_at([x, top, z])?;
        if end.block == 0 {
            // A cut tapering to a point below its wide end leaves an
            // upward-facing break. Only that face can carry soil. Skip
            // other openings, including a hollow through the break.
            if end.radius[1] != 0.0 || end.along[1] >= 0.0 {
                return None;
            }
            top = (g.settings.sea_level + 1..top)
                .rev()
                .find(|&y| !end.reaches([x, y, z], 0.0, self.wear))?;
            if self.block([x, top, z]) == 0 {
                return None;
            }
        }
        patch(g, salt, [x, z], top)
    }
}

pub(in crate::worldgen) fn cover_top(
    g: &Generator,
    instances: &[Instance],
    at: [i32; 2],
) -> Option<i32> {
    instances
        .iter()
        .filter_map(|i| i.patch(g, at))
        .map(|p| p.top().min(g.bounds().1))
        .max()
}

pub(in crate::worldgen) fn cover_at(
    g: &Generator,
    instances: &[Instance],
    [x, y, z]: [i32; 3],
) -> u16 {
    instances
        .iter()
        .filter_map(|i| i.patch(g, [x, z]))
        .map(|p| p.at(y))
        .find(|&b| b != 0)
        .unwrap_or(0)
}

pub(in crate::worldgen) fn cover_chunk(
    g: &Generator,
    instances: &[Instance],
    origin: [i32; 3],
    blocks: &mut [u16],
) {
    for instance in instances
        .iter()
        .filter(|i| i.planting.is_some() && i.touches(origin, origin.map(|v| v + 15)))
    {
        for z in 0..16 {
            for x in 0..16 {
                let Some(patch) = instance.patch(g, [origin[0] + x, origin[2] + z]) else {
                    continue;
                };
                for (dy, block) in patch.blocks.into_iter().enumerate() {
                    let y = patch.first + dy as i32 - origin[1];
                    if (0..16).contains(&y) {
                        let id = &mut blocks[((y * 16 + z) * 16 + x) as usize];
                        if *id == 0 {
                            *id = block;
                        }
                    }
                }
            }
        }
    }
}

// Distant outlines widen thin parts. Keep soil on that drawn surface.
pub(super) fn cover_column(g: &Generator, salt: u64, at: [i32; 2], own: &Runs, blocks: &mut Runs) {
    let Some(&(top, _)) = own.runs().iter().rev().find(|(_, id)| *id != 0) else {
        return;
    };
    if let Some(cap) = patch(g, salt, at, top) {
        blocks.change(
            cap.first,
            cap.top(),
            |y, old| if old == 0 { cap.at(y) } else { old },
        );
    }
}
