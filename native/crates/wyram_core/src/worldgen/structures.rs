//! Structures larger than chunks and regions. Every query derives the same placement
//! from the seed, so no chunk depends on another having been generated first.
use super::{
    Column, Generator, Realm, Structure, caverns,
    halls::{self, Bed, Laid, Lying},
    noise,
    runs::Runs,
};
use crate::BLOCK_COUNT;

mod overgrowth;
pub(super) use overgrowth::{cover_at, cover_chunk, cover_top};
use std::sync::Mutex;

#[cfg(kani)]
#[path = "../../../../../verification/kani/structures.rs"]
mod proofs;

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

    fn in_chunk(&self, origin: [i32; 3]) -> ([i32; 3], [i32; 3]) {
        let low = std::array::from_fn(|i| (self.low[i].floor() as i32 - origin[i]).max(0));
        let high = std::array::from_fn(|i| (self.high[i].ceil() as i32 - origin[i]).min(15));
        (low, high)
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
        self.reaches_inside(p, thickness, 0.0, wear)
    }

    /// The same, `inset` further in from the outline.
    fn reaches_inside(&self, p: [i32; 3], thickness: f64, inset: f64, wear: Wear) -> bool {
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
        // Use one rounded multiplication for each squared boundary.
        let drawn = radius.max(thickness) - inset;
        if drawn < 0.0 || distance_squared > drawn * drawn {
            return false;
        }
        // Shrinking a cut would put material back into an opening.
        if self.block == 0 || wear.amount == 0.0 {
            return true;
        }
        // Widen the original outline only. A minimum radius after erosion
        // would fill deep pits back in on distant tiles.
        let loss = wear.depth(p, radius);
        let remaining = drawn - loss;
        radius > loss && drawn > loss && distance_squared <= remaining * remaining
    }

    /// Candidate heights in a distant column, and the minimum drawing radius.
    fn span(&self, x: i32, z: i32, bottom: i32, thickness: f64) -> Option<(i32, i32, f64)> {
        let grow = if self.block > 0 { thickness } else { 0.0 };
        let near = |axis: usize, at: i32| {
            let at = f64::from(at) + 0.5;
            at >= self.bounds.low[axis] - grow && at <= self.bounds.high[axis] + grow
        };
        if !near(0, x) || !near(2, z) {
            return None;
        }
        // The lowest layer always remains.
        let first = ((self.bounds.low[1] - grow).floor() as i32).max(bottom + 1);
        let last = (self.bounds.high[1] + grow).ceil() as i32;
        Some((first, last, grow))
    }
}

pub struct Instance {
    pub realm: Realm,
    pub parts: Vec<Placed>,
    pub(super) wear: Wear,
    /// Widening thin parts for distant tiles would bring them back above the bed.
    pub(super) buried: bool,
    /// Salt of the local biome's planting rule for an exposed surface find.
    pub(super) planting: Option<u64>,
    /// What carries it in the underworld and what opens around it, if it has a hall.
    pub(super) bed: Option<Bed>,
}
/// 16 intervals on either side of the origin, plus the two rightmost samples.
const GRID: usize = 34;
/// Sample the ground once per chunk corner touched by a joint. Linear
/// interpolation keeps shared endpoints together without tracing every stair.
struct Ground<'a> {
    generator: &'a Generator,
    origin: [i32; 3],
    heights: [[i16; GRID]; GRID],
}
impl Ground<'_> {
    fn height(&mut self, dx: f64, dz: f64) -> f64 {
        let ([a, b], [left, right, far_left, far_right]) = Self::corners(dx, dz, |i, j| {
            Self::cached(&mut self.heights[i][j], || {
                let sx = self.origin[0] + (i as i32 - 16) * 16;
                let sz = self.origin[2] + (j as i32 - 16) * 16;
                (self.generator.column(sx, sz).height + 1) as i16
            })
        });
        let row = |l, r| l * (1.0 - a) + r * a;
        row(left, right) * (1.0 - b) + row(far_left, far_right) * b
    }

    /// The same for the top of the island that the origin lies on. Where the island ends,
    /// it is as high as at the origin. Meadows rise and fall over fewer blocks than the
    /// ground, so the samples lie `step` blocks apart: 16, or 8 within 128 blocks.
    fn island_top(&mut self, dx: f64, dz: f64, step: i32) -> f64 {
        let finer = f64::from(16 / step);
        let ([a, b], [left, right, far_left, far_right]) =
            Self::corners(dx * finer, dz * finer, |i, j| {
                Self::cached(&mut self.heights[i][j], || {
                    let sx = self.origin[0] + (i as i32 - 16) * step;
                    let sz = self.origin[2] + (j as i32 - 16) * step;
                    let g = self.generator;
                    let islands = g.settings.islands.as_ref();
                    let isle =
                        islands.and_then(|i| i.isle(g.seed, [self.origin[0], self.origin[2]]));
                    let island = isle.and_then(|isle| isle.column([sx, sz]));
                    island.map_or(self.origin[1], |(_, top)| top + 1) as i16
                })
            });
        let row = |l, r| l * (1.0 - a) + r * a;
        row(left, right) * (1.0 - b) + row(far_left, far_right) * b
    }

    fn cached(height: &mut i16, sample: impl FnOnce() -> i16) -> f64 {
        if *height == i16::MIN {
            *height = sample();
        }
        f64::from(*height)
    }

    fn corners(
        dx: f64,
        dz: f64,
        mut sample: impl FnMut(usize, usize) -> f64,
    ) -> ([f64; 2], [f64; 4]) {
        let cell = |d: f64| {
            let u = d / 16.0 + 16.0;
            (u.floor() as usize, u.fract())
        };
        let (x, a) = cell(dx);
        let (z, b) = cell(dz);
        (
            [a, b],
            [
                sample(x, z),
                sample(x + 1, z),
                sample(x, z + 1),
                sample(x + 1, z + 1),
            ],
        )
    }
}

impl Structure {
    fn form(&self, hash: u64) -> &[super::StructurePart] {
        let choice = noise::hash(hash, 7, 0, 0) % (self.alternatives.len() as u64 + 1);
        self.choices().nth(choice as usize).unwrap()
    }
}

// A low ribcage and a high plate need different drops. Use the highest
// solid endpoint of the drawn form, including the radius at that end.
// Both height and radius interpolate linearly between those endpoints.
fn burial_offset(offset: i32, top: i32, cover: i32) -> i32 {
    offset.min(-top - cover)
}

impl Instance {
    fn new(g: &Generator, structure: &Structure, site: Site, hash: u64) -> Self {
        let Site {
            anchor,
            slope,
            realm,
            lying,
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
            heights: [[i16::MIN; GRID]; GRID],
        };
        let chosen = structure.form(hash);
        let ceiling = structure.burial.map(|_| ground.height(0.0, 0.0));
        // Its own draw keeps burial independent of form (7) and hall (8).
        let cover = burial(structure, hash);
        let offset = if let Some((_, cover)) = cover {
            let top = chosen
                .iter()
                .filter(|p| p.block != 0)
                .map(|p| (p.from[1] + p.radius[0]).max(p.to[1] + p.radius[1]))
                .reduce(f64::max)
                .unwrap_or(0.0);
            burial_offset(structure.offset, (top * scale).ceil() as i32, cover)
        } else {
            structure.offset
        };
        let mut place = |[x, y, z]: [f64; 3]| {
            let (dx, dz) = ((x * cos - z * sin) * scale, (x * sin + z * cos) * scale);
            let base = if structure.follow_ground && matches!(realm, Realm::Surface | Realm::Ocean)
            {
                // Follow drops for support. A rising bank can enclose one end.
                let local = ground.height(dx, dz);
                local.min(ceiling.unwrap_or(local))
            } else if structure.follow_ground && realm == Realm::Skies {
                ground.island_top(dx, dz, if structure.reach() <= 120.0 { 8 } else { 16 })
            } else {
                f64::from(anchor[1]) + slope[0] * dx + slope[1] * dz
            };
            [
                f64::from(anchor[0]) + 0.5 + dx,
                base + f64::from(offset) + y * scale,
                f64::from(anchor[2]) + 0.5 + dz,
            ]
        };
        let bed = structure
            .hall
            .as_ref()
            .zip(lying)
            .and_then(|(hall, lying)| {
                // The corners between which the solid parts lie before they are turned.
                let (mut low, mut high) = ([f64::INFINITY; 2], [f64::NEG_INFINITY; 2]);
                let (mut bottom, mut top) = (0.0, 0.0);
                let solid = chosen.iter().filter(|part| part.block > 0);
                for (end, radius) in
                    solid.flat_map(|p| [(p.from, p.radius[0]), (p.to, p.radius[1])])
                {
                    for (i, axis) in [0, 2].into_iter().enumerate() {
                        low[i] = low[i].min((end[axis] - radius) * scale);
                        high[i] = high[i].max((end[axis] + radius) * scale);
                    }
                    bottom = f64::min(bottom, (end[1] - radius) * scale);
                    top = f64::max(top, (end[1] + radius) * scale);
                }
                let height = |above: f64| anchor[1] + structure.offset + above as i32;
                let (bottom, top) = (height(bottom.floor()), height(top.ceil()));
                low[0].is_finite().then(|| {
                    Bed::new(
                        hall,
                        Laid {
                            anchor,
                            turn: [cos, sin],
                            low,
                            high,
                            bottom,
                            top,
                            lying,
                            hash,
                        },
                    )
                })
            });
        let parts = chosen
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
            buried: cover.is_some(),
            planting: (cover.is_none() && structure.overgrowth.0 > 0.0).then_some(structure.salt),
            wear: Wear {
                seed: hash,
                amount: structure.wear,
            },
            bed,
        }
    }

    pub fn touches(&self, mut min: [i32; 3], max: [i32; 3]) -> bool {
        // A patch can enter a chunk even when its support is in the one below.
        if self.planting.is_some() {
            min[1] -= overgrowth::HEIGHT;
        }
        self.parts
            .iter()
            .any(|part| part.block > 0 && part.bounds.touches(min, max))
    }

    fn part_at(&self, p: [i32; 3]) -> Option<&Placed> {
        self.parts
            .iter()
            .rev()
            .find(|part| part.reaches(p, 0.0, self.wear))
    }

    fn block(&self, p: [i32; 3]) -> u16 {
        self.part_at(p).map_or(0, |part| part.block)
    }

    // Wear is keyed by the world position, even for chunk-local writes.
    fn chunk_hit(&self, part: &Placed, origin: [i32; 3], [x, y, z]: [i32; 3]) -> bool {
        part.reaches(
            [origin[0] + x, origin[1] + y, origin[2] + z],
            0.0,
            self.wear,
        )
    }

    fn column_block(&self, part: &Placed, [x, z]: [i32; 2], grow: f64, y: i32, old: u16) -> u16 {
        if part.reaches([x, y, z], grow, self.wear) {
            part.block
        } else {
            old
        }
    }

    /// Whether a part inside another shows in a distant cell: only a whole cell deep.
    fn shows_inside(&self, part: &Placed, p: [i32; 3], grow: f64, cell: i32) -> bool {
        part.reaches_inside(p, grow, f64::from(cell), self.wear)
    }

    /// What one part leaves at one height of a distant column. Over an earlier solid
    /// block of the same structure, another block shows only a whole cell deep. A
    /// neighbour outside the earlier part is at most a cell away, so the cells at
    /// its surface keep its block, however thin that layer is.
    fn column_step(
        &self,
        part: &Placed,
        [x, z]: [i32; 2],
        grow: f64,
        cell: i32,
        y: i32,
        old: u16,
    ) -> u16 {
        let new = self.column_block(part, [x, z], grow, y, old);
        let layer = old > 0 && new > 0 && new != old;
        if layer && !self.shows_inside(part, [x, y, z], grow, cell) {
            old
        } else {
            new
        }
    }
}

/// Where a structure stands, and how much the ground rises there along X and Z.
#[derive(Clone, Copy)]
struct Site {
    realm: Realm,
    anchor: [i32; 3],
    slope: [f64; 2],
    /// How it lies in the underworld, if it has a hall.
    lying: Option<Lying>,
}
impl Site {
    /// Fits a plane to the ground around the anchor. Floating islands end too abruptly
    /// for that, so structures stay level on them, and only where the island certainly
    /// reaches below all of their parts. In the underworld they lie level at any depth,
    /// inside the rock and its caves. One with a hall lies on the floor of a room that
    /// ways lead to, if there is one around it, so that its hall opens into that room.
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
            lying: None,
        };
        let ground = match realm {
            Realm::Surface if column.height > level => column.height,
            Realm::Ocean if column.height < level => {
                let depth = level - column.height;
                if structure
                    .water_depth
                    .is_some_and(|(low, high)| !(low..=high).contains(&depth))
                {
                    return None;
                }
                column.height
            }
            Realm::Skies => {
                let (_, top) = column.island?;
                let isle = g.settings.islands.as_ref()?.isle(g.seed, [x, z])?;
                let [dx, dz] = [f64::from(x) - isle.center[0], f64::from(z) - isle.center[1]];
                // A part reaches into columns that begin almost a block further out.
                let furthest = (dx * dx + dz * dz).sqrt() + structure.reach() + 1.0;
                return (furthest <= isle.inner()).then(|| at(top + 1));
            }
            Realm::Underworld => {
                let lying = structure.hall.as_ref().map(|hall| Lying::draw(hall, hash));
                // Rock stays below a bed, and a hall has its ceiling below the roof.
                let (below, above) = match (&structure.hall, lying) {
                    (Some(_), Some(Lying::Buried)) => (caverns::SHELL, caverns::SHELL),
                    (Some(hall), _) => (caverns::SHELL, hall.headroom[1]),
                    _ => (0, 0),
                };
                let lowest =
                    (level + g.settings.realms.underworld[0]).max(g.bounds().0 + 1) + below;
                let highest = column.underworld?.0 - structure.rise() - above;
                let room = u64::try_from(highest - lowest + 1)
                    .ok()
                    .filter(|r| *r > 0)?;
                let anywhere = lowest + (noise::hash(hash, 6, 0, 0) % room) as i32;
                let mut floors = match lying {
                    Some(Lying::Open | Lying::Partly) => caverns::floors_near(g, [x, z]),
                    _ => vec![],
                };
                floors.retain(|floor| (lowest..=highest).contains(floor));
                let pick = noise::hash(hash, 12, 0, 0) % floors.len().max(1) as u64;
                let y = floors.get(pick as usize).copied().unwrap_or(anywhere);
                return Some(Self { lying, ..at(y) });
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
            lying: None,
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
    /// How far the beds of its structures reach, if any of them has a hall.
    beds: Option<i32>,
    /// How high the halls of its structures are at most.
    halls: i32,
    members: Vec<(usize, usize)>,
    memory: Memory,
}

/// The structure that stands in one cell of a population, by its place in the settings.
#[derive(Clone, Copy)]
struct Found {
    member: (usize, usize),
    site: Site,
    hash: u64,
}

/// What the last search of a cell found. Many chunks ask for the same cells, and one search
/// samples the ground up to 288 times. A cell always gives the same answer, so another one
/// may take its slot at any time. The table never grows.
struct Memory(Vec<Mutex<Option<Remembered>>>);
type Remembered = ([i32; 2], Option<Found>);
/// Rows and columns of neighboring cells that never share a slot.
const REMEMBERED: i32 = 16;
impl Memory {
    fn new() -> Self {
        let slots = REMEMBERED * REMEMBERED;
        Self((0..slots).map(|_| Mutex::new(None)).collect())
    }
    /// Where the answer for a cell is kept. Many cells share a slot.
    fn slot(cell: [i32; 2]) -> usize {
        let [x, z] = cell.map(|v| v.rem_euclid(REMEMBERED));
        (z * REMEMBERED + x) as usize
    }
    /// The answer for a cell, from `search` if it is not known. Two threads may search the
    /// same cell at once, so none waits for the search of another.
    fn recall(&self, cell: [i32; 2], search: impl FnOnce() -> Option<Found>) -> Option<Found> {
        let slot = &self.0[Self::slot(cell)];
        if let Some((_, found)) = slot.lock().unwrap().filter(|(at, _)| *at == cell) {
            return found;
        }
        let found = search();
        *slot.lock().unwrap() = Some((cell, found));
        found
    }
}

pub(super) fn populations(biomes: &[super::Biome]) -> Vec<Population> {
    let mut out: Vec<Population> = Vec::new();
    for (i, b) in biomes.iter().enumerate() {
        for (j, s) in b.structures.iter().enumerate() {
            let reach = s.reach().ceil() as i32 + 1;
            let beds = s.hall.as_ref().map(|hall| halls::reach(s.reach(), hall));
            let hall = s.hall.as_ref();
            let hall = hall.map_or(0, |hall| halls::highest(s.rise(), hall));
            if s.search
                && let Some(group) = out.iter_mut().find(|p| {
                    p.search && p.realm == b.realm && p.salt == s.salt && p.spacing == s.spacing
                })
            {
                group.members.push((i, j));
                group.reach = group.reach.max(reach);
                group.beds = group.beds.max(beds);
                group.halls = group.halls.max(hall);
            } else {
                out.push(Population {
                    realm: b.realm,
                    salt: s.salt,
                    spacing: s.spacing,
                    search: s.search,
                    reach,
                    beds,
                    halls: hall,
                    members: vec![(i, j)],
                    memory: Memory::new(),
                });
            }
        }
    }
    out
}

/// No hall opens more blocks above each other than this.
pub(super) fn highest_hall(g: &Generator) -> i32 {
    g.populations.iter().map(|p| p.halls).max().unwrap_or(0)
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

    fn choose(&self, g: &Generator, pos: [i32; 2], hash: u64) -> Option<Found> {
        let chance = noise::unit(hash);
        let column = g.column(pos[0], pos[1]);
        let owner = g.structure_owner(column.land, self.salt);
        let &member = self
            .members
            .iter()
            .find(|(i, _)| column.has(*i) || owner == *i)?;
        let (i, j) = member;
        let structure = &g.settings.biomes[i].structures[j];
        if chance >= structure.density {
            return None;
        }
        let site = Site::find(g, structure, self.realm, pos, &column, hash)?;
        Some(Found { member, site, hash })
    }

    /// The structure of a cell, wherever in the cell it stands.
    fn found(&self, g: &Generator, [gx, gz]: [i32; 2]) -> Option<Found> {
        self.memory.recall([gx, gz], || {
            let anywhere = winner(
                self.search,
                |i| self.candidate(g.seed, gx, gz, i),
                |_| true,
                |pos, hash| self.choose(g, pos, hash),
            );
            anywhere.map(|(found, _)| found)
        })
    }
}

/// Resolve the same winner for the entire cell before clipping to a query.
/// A suitable candidate outside a chunk can precede the one inside it.
fn winner<T>(
    search: bool,
    draw: impl Fn(i32) -> ([i32; 2], u64),
    near: impl Fn([i32; 2]) -> bool,
    choose: impl Fn([i32; 2], u64) -> Option<T>,
) -> Option<(T, u64)> {
    let attempts = if search { 32 } else { 1 };
    if !(0..attempts).any(|i| near(draw(i).0)) {
        return None;
    }
    for i in 0..attempts {
        let (pos, hash) = draw(i);
        if let Some(site) = choose(pos, hash) {
            return near(pos).then_some((site, hash));
        }
    }
    None
}

fn cells(
    low: i32,
    high: i32,
    margin: i32,
    index: impl Fn(i32) -> i32,
) -> std::ops::RangeInclusive<i32> {
    index(low - margin)..=index(high + margin)
}

fn near([x, z]: [i32; 2], min: [i32; 2], max: [i32; 2], m: i32) -> bool {
    x + m >= min[0] && x - m <= max[0] && z + m >= min[1] && z - m <= max[1]
}

/// Visits the anchors of every population for which `reach` gives a distance: all those
/// that lie no further from the area.
fn anchors<'a>(
    g: &'a Generator,
    min: [i32; 2],
    max: [i32; 2],
    reach: impl Fn(&Population) -> Option<i32>,
    mut visit: impl FnMut(&'a Structure, Site, u64),
) {
    for p in &g.populations {
        let index = |at: i32| at.div_euclid(p.spacing);
        let Some(m) = reach(p) else { continue };
        for gz in cells(min[1], max[1], m, index) {
            for gx in cells(min[0], max[0], m, index) {
                let found = winner(
                    p.search,
                    |i| p.candidate(g.seed, gx, gz, i),
                    |pos| near(pos, min, max, m),
                    |_, hash| p.found(g, [gx, gz]).filter(|found| found.hash == hash),
                );
                if let Some((Found { member, site, .. }, hash)) = found {
                    let (biome, structure) = member;
                    visit(&g.settings.biomes[biome].structures[structure], site, hash);
                }
            }
        }
    }
}

fn burial(structure: &Structure, hash: u64) -> Option<(f64, i32)> {
    structure
        .burial
        .filter(|&(chance, _)| noise::unit(noise::hash(hash, 15, 0, 0)) < chance)
}

/// Leave a window into exposed remains. Use the same winner and burial draw
/// as the actual structure, including for trunks rooted outside this chunk.
pub(super) fn clearings(g: &Generator, min: [i32; 3], max: [i32; 3]) -> Vec<([i32; 2], i32)> {
    const MAX: i32 = 36;
    let mut out = vec![];
    anchors(
        g,
        [min[0], min[2]],
        [max[0], max[2]],
        |p| {
            (p.realm == Realm::Surface
                && p.members
                    .iter()
                    .any(|&(i, j)| g.settings.biomes[i].structures[j].burial.is_some()))
            .then_some(MAX + 16)
        },
        |s, site, hash| {
            if s.burial.is_some() && burial(s, hash).is_none() {
                let [x, _, z] = site.anchor;
                let radius = (s.reach() * 0.32).clamp(16., f64::from(MAX)) as i32;
                out.push(([x, z], radius));
            }
        },
    );
    out
}

pub fn instances(g: &Generator, min: [i32; 3], max: [i32; 3]) -> Vec<Instance> {
    let mut out = vec![];
    let area = ([min[0], min[2]], [max[0], max[2]]);
    anchors(
        g,
        area.0,
        area.1,
        |p| Some(p.reach),
        |structure, site, hash| {
            let instance = Instance::new(g, structure, site, hash);
            if instance.touches(min, max) {
                out.push(instance);
            }
        },
    );
    out
}

/// The beds of structures with a hall that keep or open anything between two corners.
pub fn beds(g: &Generator, min: [i32; 3], max: [i32; 3]) -> Vec<Bed> {
    let mut out = vec![];
    let area = ([min[0], min[2]], [max[0], max[2]]);
    anchors(
        g,
        area.0,
        area.1,
        |p| p.beds,
        |structure, site, hash| {
            if site.lying.is_none() {
                return;
            }
            let bed = Instance::new(g, structure, site, hash).bed;
            out.extend(bed.filter(|bed| bed.touches(min, max)));
        },
    );
    out
}

/// How the structures with a hall lie whose anchors are inside a horizontal area.
pub fn lying_in(g: &Generator, min: [i32; 2], max: [i32; 2]) -> Vec<([i32; 3], Lying)> {
    let mut out = vec![];
    anchors(
        g,
        min,
        max,
        |p| p.beds.map(|_| 0),
        |_, site, _| {
            out.extend(site.lying.map(|lying| (site.anchor, lying)));
        },
    );
    out
}

/// Anchors inside a horizontal area.
pub fn anchors_in(g: &Generator, min: [i32; 2], max: [i32; 2]) -> Vec<[i32; 3]> {
    let mut out = vec![];
    anchors(g, min, max, |_| Some(0), |_, site, _| out.push(site.anchor));
    out
}

pub fn block(instances: &[Instance], p: [i32; 3]) -> u16 {
    instances
        .iter()
        .map(|instance| instance.block(p))
        .find(|id| *id > 0)
        .unwrap_or(0)
}

/// A cell's farthest column is half a diagonal from its sample.
fn minimum_radius(cell: i32) -> f64 {
    f64::from(cell) * std::f64::consts::FRAC_1_SQRT_2
}

/// Lays the structures over the blocks at `x` and `z`. Parts thinner than a cell are
/// widened, so they do not break up into separate pieces. A cut is never widened,
/// so one that takes off the end of a part must be as wide as the part is drawn.
/// A part of another block inside an earlier one shows only a whole cell deep.
/// `own` is scratch space.
pub fn add_column(
    g: &Generator,
    instances: &[Instance],
    [x, z]: [i32; 2],
    cell: i32,
    own: &mut Runs,
    blocks: &mut Runs,
) {
    // Later instances never replace earlier ones.
    for instance in instances.iter().rev() {
        let thickness = if cell == 1 || instance.buried {
            0.0
        } else {
            minimum_radius(cell)
        };
        own.clear_like(blocks);
        for part in &instance.parts {
            let Some((first, last, grow)) = part.span(x, z, blocks.low(), thickness) else {
                continue;
            };
            own.change(first, last, |y, id| {
                if cell == 1 {
                    // As in a chunk, the last part that hits this block wins.
                    instance.column_block(part, [x, z], 0.0, y, id)
                } else {
                    instance.column_step(part, [x, z], grow, cell, y, id)
                }
            });
        }
        if let Some(salt) = instance.planting {
            overgrowth::cover_column(g, salt, [x, z], own, blocks);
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
            let (low, high) = part.bounds.in_chunk(origin);
            for y in low[1]..=high[1] {
                for z in low[2]..=high[2] {
                    for x in low[0]..=high[0] {
                        if instance.chunk_hit(part, origin, [x, y, z]) {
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

#[test]
fn a_world_knows_its_highest_hall_also_among_structures_that_share_places() {
    let hall = super::Hall {
        open: 1.0,
        partly: 0.0,
        margin: [8, 8],
        headroom: [4, 9],
    };
    let tower = |high: f64, salt, hall| Structure {
        parts: vec![super::StructurePart {
            from: [0.0; 3],
            to: [0.0, high, 0.0],
            radius: [2.0; 2],
            block: 1,
        }],
        alternatives: vec![],
        salt,
        spacing: 512,
        density: 1.0,
        offset: -3,
        scale: [1.0, 2.0],
        max_slope: 0.3,
        wear: 0.0,
        search: true,
        follow_ground: false,
        burial: None,
        water_depth: None,
        overgrowth: (0.0, 0),
        hall,
    };
    let mut biome = super::Settings::default().biomes.remove(0);
    biome.realm = Realm::Underworld;
    biome.structures = vec![
        tower(20.0, 1, Some(hall)),
        tower(150.0, 1, Some(hall)),
        tower(250.0, 2, None),
    ];
    let halls: Vec<_> = populations(&[biome]).iter().map(|p| p.halls).collect();
    // Twice 152 blocks, less 3 for the offset, the block of the anchor and the headroom.
    assert_eq!(halls, [304 - 3 + 1 + 9, 0]);
}

#[test]
fn a_joint_has_one_height_at_the_limit_of_the_ground_grid() {
    let generator = Generator::new(2026, super::Settings::default()).unwrap();
    let mut ground = Ground {
        generator: &generator,
        origin: [-59, 0, 13],
        heights: [[i16::MIN; GRID]; GRID],
    };
    for (x, z) in [(256, 0), (-256, 0), (0, 256), (0, -256)] {
        let expected = generator.column(x - 59, z + 13).height + 1;
        assert_eq!(
            ground.height(f64::from(x), f64::from(z)),
            f64::from(expected)
        );
    }
    let joint = ground.height(-3.25, 47.125);
    ground.height(15.25, 51.0);
    assert_eq!(ground.height(-3.25, 47.125).to_bits(), joint.to_bits());
}
