//! Structures larger than chunks and regions. Every query derives the same placement
//! from the seed, so no chunk depends on another having been generated first.
use super::{Column, Generator, Realm, Structure, noise, runs::Runs};
use crate::BLOCK_COUNT;

#[derive(Clone, Copy)]
struct Bounds {
    low: [f64; 3],
    high: [f64; 3],
}
impl Bounds {
    fn touches(&self, min: [i32; 3], max: [i32; 3]) -> bool {
        (0..3).all(|i| self.low[i] <= f64::from(max[i]) + 1.0 && self.high[i] >= f64::from(min[i]))
    }
}

/// A tapered capsule in world space.
pub struct Placed {
    from: [f64; 3],
    along: [f64; 3],
    length_squared: f64,
    radius: [f64; 2],
    block: u16,
    bounds: Bounds,
}
impl Placed {
    fn contains(&self, p: [i32; 3]) -> bool {
        self.reaches(p, 0.0)
    }
    /// Whether the block is inside the part, drawn at least `thickness` in radius.
    fn reaches(&self, p: [i32; 3], thickness: f64) -> bool {
        let offset: [f64; 3] = std::array::from_fn(|i| f64::from(p[i]) + 0.5 - self.from[i]);
        let dot = |a: [f64; 3], b: [f64; 3]| a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
        let t = if self.length_squared > 0.0 {
            (dot(offset, self.along) / self.length_squared).clamp(0.0, 1.0)
        } else {
            0.0
        };
        let apart = std::array::from_fn(|i| offset[i] - self.along[i] * t);
        let radius = self.radius[0] + (self.radius[1] - self.radius[0]) * t;
        let radius = radius.max(thickness);
        dot(apart, apart) <= radius * radius
    }
}

pub struct Instance {
    pub realm: Realm,
    pub parts: Vec<Placed>,
}
impl Instance {
    fn new(structure: &Structure, site: Site, hash: u64) -> Self {
        let Site {
            anchor,
            slope,
            realm,
        } = site;
        let random = |n| noise::unit(noise::hash(hash, n, 0, 0));
        let scale = structure.scale[0] + (structure.scale[1] - structure.scale[0]) * random(3);
        // A normalized vector turns the structure without platform-dependent trigonometry.
        let (a, b) = (random(4) * 2.0 - 1.0, random(5) * 2.0 - 1.0);
        let length = (a * a + b * b).sqrt();
        let (cos, sin) = if length > 0.001 {
            (a / length, b / length)
        } else {
            (1.0, 0.0)
        };
        let place = |[x, y, z]: [f64; 3]| {
            let (dx, dz) = ((x * cos - z * sin) * scale, (x * sin + z * cos) * scale);
            [
                f64::from(anchor[0]) + 0.5 + dx,
                f64::from(anchor[1] + structure.offset) + y * scale + slope[0] * dx + slope[1] * dz,
                f64::from(anchor[2]) + 0.5 + dz,
            ]
        };
        let parts = structure
            .parts
            .iter()
            .map(|part| {
                let (from, to) = (place(part.from), place(part.to));
                let radius = part.radius.map(|r| r * scale);
                let along: [f64; 3] = std::array::from_fn(|i| to[i] - from[i]);
                let reach = radius[0].max(radius[1]);
                Placed {
                    from,
                    along,
                    length_squared: along.iter().map(|v| v * v).sum(),
                    radius,
                    block: part.block,
                    bounds: Bounds {
                        low: std::array::from_fn(|i| from[i].min(to[i]) - reach),
                        high: std::array::from_fn(|i| from[i].max(to[i]) + reach),
                    },
                }
            })
            .collect();
        Self { realm, parts }
    }

    pub fn touches(&self, min: [i32; 3], max: [i32; 3]) -> bool {
        self.parts
            .iter()
            .any(|part| part.block > 0 && part.bounds.touches(min, max))
    }

    fn block(&self, p: [i32; 3]) -> u16 {
        self.parts
            .iter()
            .rev()
            .find(|part| part.contains(p))
            .map_or(0, |part| part.block)
    }
}

/// Where a structure stands, and how much the ground rises there along X and Z.
#[derive(Clone, Copy)]
struct Site {
    realm: Realm,
    anchor: [i32; 3],
    slope: [f64; 2],
}
impl Site {
    /// Fits a plane to the ground around the anchor. Floating islands end too abruptly
    /// for that, so structures stay level on them. In the underworld they lie level at any
    /// depth, inside the rock and its caves.
    fn find(
        g: &Generator,
        structure: &Structure,
        realm: Realm,
        [x, z]: [i32; 2],
        column: &Column,
        hash: u64,
    ) -> Option<Self> {
        let level = g.settings.sea_level;
        let at = |y| Self {
            realm,
            anchor: [x, y, z],
            slope: [0.0; 2],
        };
        let ground = match realm {
            Realm::Surface if column.height > level => column.height,
            Realm::Ocean if column.height < level => column.height,
            Realm::Skies => return Some(at(column.island?.1 + 1)),
            Realm::Underworld => {
                let lowest = (level + g.settings.realms.underworld[0]).max(g.bounds().0 + 1);
                let highest = column.underworld?.0 - structure.rise();
                let room = u64::try_from(highest - lowest + 1)
                    .ok()
                    .filter(|r| *r > 0)?;
                return Some(at(lowest + (noise::hash(hash, 6, 0, 0) % room) as i32));
            }
            _ => return None,
        };
        let far = (structure.reach() * 0.6).max(1.0) as i32;
        let near = (far * 7 / 10).max(1);
        let ring = [(far, 0), (0, far), (near, near), (near, -near)];
        let (mut total, mut rise, mut run) = (f64::from(ground), [0.0; 2], 0.0);
        for (dx, dz) in ring {
            let ahead = f64::from(g.column(x + dx, z + dz).height);
            let behind = f64::from(g.column(x - dx, z - dz).height);
            total += ahead + behind;
            rise[0] += (ahead - behind) * f64::from(dx);
            rise[1] += (ahead - behind) * f64::from(dz);
            // The ring is symmetric, so both axes have the same total.
            run += f64::from(dx * dx + dz * dz);
        }
        let slope = rise.map(|r| r / run);
        let steepness = (slope[0] * slope[0] + slope[1] * slope[1]).sqrt();
        (steepness <= structure.max_slope).then(|| Self {
            realm,
            anchor: [x, (total / 9.0).round() as i32 + 1, z],
            slope,
        })
    }
}

/// Calls `visit` with the site of every structure that can reach the area.
fn anchors<'a>(
    g: &'a Generator,
    min: [i32; 2],
    max: [i32; 2],
    margin: impl Fn(&Structure) -> i32,
    mut visit: impl FnMut(&'a Structure, Site, u64),
) {
    for (biome, b) in g.settings.biomes.iter().enumerate() {
        for structure in &b.structures {
            let s = structure.spacing;
            let m = margin(structure);
            for gz in (min[1] - m).div_euclid(s)..=(max[1] + m).div_euclid(s) {
                for gx in (min[0] - m).div_euclid(s)..=(max[0] + m).div_euclid(s) {
                    let hash = noise::hash(g.seed ^ structure.salt ^ 0x5354_5255_4354, gx, 0, gz);
                    if noise::unit(hash) >= structure.density {
                        continue;
                    }
                    let x = gx * s + (noise::hash(hash, 1, 0, 0) % s as u64) as i32;
                    let z = gz * s + (noise::hash(hash, 2, 0, 0) % s as u64) as i32;
                    if x + m < min[0] || x - m > max[0] || z + m < min[1] || z - m > max[1] {
                        continue;
                    }
                    let column = g.column(x, z);
                    if !column.has(biome) {
                        continue;
                    }
                    let site = Site::find(g, structure, b.realm, [x, z], &column, hash);
                    if let Some(site) = site {
                        visit(structure, site, hash);
                    }
                }
            }
        }
    }
}

pub fn instances(g: &Generator, min: [i32; 3], max: [i32; 3]) -> Vec<Instance> {
    let mut out = vec![];
    let margin = |structure: &Structure| structure.reach().ceil() as i32 + 1;
    let area = ([min[0], min[2]], [max[0], max[2]]);
    anchors(g, area.0, area.1, margin, |structure, site, hash| {
        let instance = Instance::new(structure, site, hash);
        if instance.touches(min, max) {
            out.push(instance);
        }
    });
    out
}

/// Anchors inside a horizontal area.
pub fn anchors_in(g: &Generator, min: [i32; 2], max: [i32; 2]) -> Vec<[i32; 3]> {
    let mut out = vec![];
    anchors(g, min, max, |_| 0, |_, site, _| out.push(site.anchor));
    out
}

pub fn block(instances: &[Instance], p: [i32; 3]) -> u16 {
    instances
        .iter()
        .map(|instance| instance.block(p))
        .find(|id| *id > 0)
        .unwrap_or(0)
}

/// Lays the structures over the blocks at `x` and `z`. Parts thinner than a cell are
/// widened, so they do not break up into separate pieces. `own` is scratch space.
pub fn add_column(
    instances: &[Instance],
    [x, z]: [i32; 2],
    cell: i32,
    own: &mut Runs,
    blocks: &mut Runs,
) {
    let thickness = f64::from(cell) * 0.5;
    // Later instances never replace earlier ones.
    for instance in instances.iter().rev() {
        own.clear_like(blocks);
        for part in &instance.parts {
            let grow = if part.block > 0 { thickness } else { 0.0 };
            let near = |axis: usize, at: i32| {
                let at = f64::from(at) + 0.5;
                at >= part.bounds.low[axis] - grow && at <= part.bounds.high[axis] + grow
            };
            if !near(0, x) || !near(2, z) {
                continue;
            }
            // The lowest layer always remains.
            let first = ((part.bounds.low[1] - grow).floor() as i32).max(blocks.low() + 1);
            let last = (part.bounds.high[1] + grow).ceil() as i32;
            own.change(first, last, |y, id| {
                if part.reaches([x, y, z], grow) {
                    part.block
                } else {
                    id
                }
            });
        }
        blocks.cover(own);
    }
}

/// Structure blocks of one chunk, or nothing if no structure reaches it. Each part
/// visits only the blocks inside its own bounds.
pub fn chunk(instances: &[Instance], origin: [i32; 3]) -> Option<Vec<u16>> {
    let max = origin.map(|v| v + 15);
    let mut blocks: Option<Vec<u16>> = None;
    for instance in instances.iter().filter(|i| i.touches(origin, max)) {
        let mut own = vec![0; BLOCK_COUNT];
        for part in instance
            .parts
            .iter()
            .filter(|p| p.bounds.touches(origin, max))
        {
            let low: [i32; 3] =
                std::array::from_fn(|i| (part.bounds.low[i].floor() as i32 - origin[i]).max(0));
            let high: [i32; 3] =
                std::array::from_fn(|i| (part.bounds.high[i].ceil() as i32 - origin[i]).min(15));
            for y in low[1]..=high[1] {
                for z in low[2]..=high[2] {
                    for x in low[0]..=high[0] {
                        if part.contains([origin[0] + x, origin[1] + y, origin[2] + z]) {
                            own[((y * 16 + z) * 16 + x) as usize] = part.block;
                        }
                    }
                }
            }
        }
        match &mut blocks {
            None => blocks = Some(own),
            Some(blocks) => blocks
                .iter_mut()
                .zip(own)
                .filter(|(block, _)| **block == 0)
                .for_each(|(block, id)| *block = id),
        }
    }
    blocks
}
