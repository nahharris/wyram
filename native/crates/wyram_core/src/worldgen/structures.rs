//! Structures larger than chunks and regions. Every query derives the same placement
//! from the seed, so no chunk depends on another having been generated first.
use super::{Column, Generator, Realm, Structure, noise, runs::Runs};
use crate::BLOCK_COUNT;

#[derive(Clone, Copy, Default)]
pub(super) struct Wear {
    seed: u64,
    amount: f64,
}

impl Wear {
    // Broad pits with slightly chipped edges. Only the depth changes with age.
    fn depth(self, [x, y, z]: [i32; 3], radius: f64) -> f64 {
        let field = super::Field {
            scale: 9.0,
            octaves: 2,
            salt: 0x5745_4152,
        };
        let pit = noise::sample(self.seed, field, [x, y, z].map(f64::from));
        let chip = noise::unit(noise::hash(self.seed, x, y, z));
        // Keep a core through thick shafts. The last block of a taper
        // can still disappear completely.
        let limit = (radius * 0.5).max(1.0);
        self.amount * (10.0 * pit * pit + 0.6 * chip).min(limit)
    }
}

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
    /// Whether the block is inside the part, drawn at least `thickness` in radius.
    fn reaches(&self, p: [i32; 3], thickness: f64, wear: Wear) -> bool {
        let offset: [f64; 3] = std::array::from_fn(|i| f64::from(p[i]) + 0.5 - self.from[i]);
        let dot = |a: [f64; 3], b: [f64; 3]| a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
        let t = if self.length_squared > 0.0 {
            (dot(offset, self.along) / self.length_squared).clamp(0.0, 1.0)
        } else {
            0.0
        };
        let apart = std::array::from_fn(|i| offset[i] - self.along[i] * t);
        let radius = self.radius[0] + (self.radius[1] - self.radius[0]) * t;
        let distance_squared = dot(apart, apart);
        if distance_squared > radius.max(thickness).powi(2) {
            return false;
        }
        // Shrinking a cut would put material back into an opening.
        if self.block == 0 || wear.amount == 0.0 {
            return true;
        }
        // Widen the original outline only. A minimum radius after erosion
        // would fill deep pits back in on distant tiles.
        let loss = wear.depth(p, radius);
        radius > loss && distance_squared <= (radius.max(thickness) - loss).powi(2)
    }
}

pub struct Instance {
    pub realm: Realm,
    pub parts: Vec<Placed>,
    pub(super) wear: Wear,
}
/// Sample the ground once per chunk corner touched by a joint. Linear
/// interpolation keeps shared endpoints together without tracing every stair.
struct Ground<'a> {
    generator: &'a Generator,
    origin: [i32; 3],
    heights: [[i16; 34]; 34],
}
impl Ground<'_> {
    fn height(&mut self, dx: f64, dz: f64) -> f64 {
        let cell = |d: f64| {
            let u = d / 16.0 + 16.0;
            (u.floor() as usize, u.fract())
        };
        let (x, a) = cell(dx);
        let (z, b) = cell(dz);
        let mut sample = |i: usize, j: usize| {
            let height = &mut self.heights[i][j];
            if *height == i16::MIN {
                let sx = self.origin[0] + (i as i32 - 16) * 16;
                let sz = self.origin[2] + (j as i32 - 16) * 16;
                *height = (self.generator.column(sx, sz).height + 1) as i16;
            }
            f64::from(*height)
        };
        let mut row = |j| sample(x, j) * (1.0 - a) + sample(x + 1, j) * a;
        row(z) * (1.0 - b) + row(z + 1) * b
    }
}

impl Instance {
    fn new(g: &Generator, structure: &Structure, site: Site, hash: u64) -> Self {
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
        let mut ground = Ground {
            generator: g,
            origin: anchor,
            heights: [[i16::MIN; 34]; 34],
        };
        let mut place = |[x, y, z]: [f64; 3]| {
            let (dx, dz) = ((x * cos - z * sin) * scale, (x * sin + z * cos) * scale);
            let base = if structure.follow_ground && matches!(realm, Realm::Surface | Realm::Ocean)
            {
                ground.height(dx, dz)
            } else {
                f64::from(anchor[1]) + slope[0] * dx + slope[1] * dz
            };
            [
                f64::from(anchor[0]) + 0.5 + dx,
                base + f64::from(structure.offset) + y * scale,
                f64::from(anchor[2]) + 0.5 + dz,
            ]
        };
        let choice = noise::hash(hash, 7, 0, 0) % (structure.alternatives.len() as u64 + 1);
        let parts = structure
            .choices()
            .nth(choice as usize)
            .unwrap()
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
        Self {
            realm,
            parts,
            wear: Wear {
                seed: hash,
                amount: structure.wear,
            },
        }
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
            .find(|part| part.reaches(p, 0.0, self.wear))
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
            // Opposing cliffs can cancel in the plane fit. A structure that
            // follows the ground bends over each of them independently.
            if structure.follow_ground {
                let limit = structure.max_slope * f64::from(dx * dx + dz * dz).sqrt();
                if [ahead, behind]
                    .iter()
                    .any(|h| (h - f64::from(ground)).abs() > limit)
                {
                    return None;
                }
            }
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

/// One placement grid per realm, distance and salt. Cache the largest reach here
/// so a query far from a landmark never has to walk its thousands of segments.
pub(super) struct Population {
    realm: Realm,
    salt: u64,
    spacing: i32,
    search: bool,
    reach: i32,
    members: Vec<(usize, usize)>,
}

pub(super) fn populations(biomes: &[super::Biome]) -> Vec<Population> {
    let mut out: Vec<Population> = Vec::new();
    for (i, b) in biomes.iter().enumerate() {
        for (j, s) in b.structures.iter().enumerate() {
            let reach = s.reach().ceil() as i32 + 1;
            if s.search
                && let Some(group) = out.iter_mut().find(|p| {
                    p.search && p.realm == b.realm && p.salt == s.salt && p.spacing == s.spacing
                })
            {
                group.members.push((i, j));
                group.reach = group.reach.max(reach);
            } else {
                out.push(Population {
                    realm: b.realm,
                    salt: s.salt,
                    spacing: s.spacing,
                    search: s.search,
                    reach,
                    members: vec![(i, j)],
                });
            }
        }
    }
    out
}

impl Population {
    fn candidate(&self, seed: u64, gx: i32, gz: i32, attempt: i32) -> ([i32; 2], u64) {
        let s = self.spacing;
        let inset = if self.search { s / 10 } else { 0 };
        let salt = if self.search { self.realm.salt() } else { 0 };
        let hash = noise::hash(seed ^ self.salt ^ salt ^ 0x5354_5255_4354, gx, attempt, gz);
        let draw = |i| inset + (noise::hash(hash, i, 0, 0) % (s - 2 * inset) as u64) as i32;
        ([gx * s + draw(1), gz * s + draw(2)], hash)
    }

    fn choose<'a>(
        &self,
        g: &'a Generator,
        pos: [i32; 2],
        hash: u64,
    ) -> Option<(&'a Structure, Site)> {
        let chance = noise::unit(hash);
        let column = g.column(pos[0], pos[1]);
        let &(i, j) = self.members.iter().find(|(i, _)| column.has(*i))?;
        let structure = &g.settings.biomes[i].structures[j];
        if chance >= structure.density {
            return None;
        }
        let site = Site::find(g, structure, self.realm, pos, &column, hash)?;
        Some((structure, site))
    }
}

/// Resolve the *same* winner for the entire cell before clipping to a query.
/// A rejected candidate outside a chunk can precede the one inside it.
fn anchors<'a>(
    g: &'a Generator,
    min: [i32; 2],
    max: [i32; 2],
    include_parts: bool,
    mut visit: impl FnMut(&'a Structure, Site, u64),
) {
    for p in &g.populations {
        let s = p.spacing;
        let m = if include_parts { p.reach } else { 0 };
        let near = |[x, z]: [i32; 2]| {
            x + m >= min[0] && x - m <= max[0] && z + m >= min[1] && z - m <= max[1]
        };
        for gz in (min[1] - m).div_euclid(s)..=(max[1] + m).div_euclid(s) {
            for gx in (min[0] - m).div_euclid(s)..=(max[0] + m).div_euclid(s) {
                let attempts = if p.search { 32 } else { 1 };
                let draws = (0..attempts).map(|i| p.candidate(g.seed, gx, gz, i));
                if !draws.clone().any(|(pos, _)| near(pos)) {
                    continue;
                }
                for (pos, hash) in draws {
                    if let Some((structure, site)) = p.choose(g, pos, hash) {
                        if near(pos) {
                            visit(structure, site, hash);
                        }
                        break;
                    }
                }
            }
        }
    }
}

pub fn instances(g: &Generator, min: [i32; 3], max: [i32; 3]) -> Vec<Instance> {
    let mut out = vec![];
    let area = ([min[0], min[2]], [max[0], max[2]]);
    anchors(g, area.0, area.1, true, |structure, site, hash| {
        let instance = Instance::new(g, structure, site, hash);
        if instance.touches(min, max) {
            out.push(instance);
        }
    });
    out
}

/// Anchors inside a horizontal area.
pub fn anchors_in(g: &Generator, min: [i32; 2], max: [i32; 2]) -> Vec<[i32; 3]> {
    let mut out = vec![];
    anchors(g, min, max, false, |_, site, _| out.push(site.anchor));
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
    // A cell's farthest column is half a diagonal from its sample.
    let thickness = f64::from(cell) * std::f64::consts::FRAC_1_SQRT_2;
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
                if part.reaches([x, y, z], grow, instance.wear) {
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
                        if part.reaches(
                            [origin[0] + x, origin[1] + y, origin[2] + z],
                            0.0,
                            instance.wear,
                        ) {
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
