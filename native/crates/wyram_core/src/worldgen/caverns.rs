//! Caves with a plan. A grid holds at most one room for each cell and level. Passages and
//! ramps join some rooms of the same group, and entrances lead from the ground to the
//! uppermost ones. Nothing here crosses from one group to another, so rock lies between.
//!
//! Every part opens at most one stretch of a column. Its floor rises or falls by less than
//! one block from a column to the next, so one can walk along it. The cost of a chunk
//! follows from its columns, not from its blocks.
use super::{
    Column, Generator,
    halls::{self, Bed},
    noise,
    settings::Rooms,
    structures,
    trails::Trail,
};
use std::cell::OnceCell;
use std::f64::consts::{FRAC_PI_2, FRAC_PI_4, TAU};
/// Proofs about private parts of this module, see `verification/README.md`.
#[cfg(kani)]
#[path = "../../../../../verification/kani/caverns.rs"]
mod proofs;

/// Cells along each side of a group.
const GROUP: i32 = 2;
/// Ramps wind around the middle of a cell at this share of its width.
const RING: f64 = 0.3;
/// The middle of a cell moves by up to this share of its width.
const SHIFT: f64 = 1.0 / 24.0;
/// Rooms begin this far above the bottom of their level, at least and at most.
const RAISED: [i32; 2] = [10, 34];
/// Rock between the highest room of a level and its top.
const LID: i32 = 6;
/// The roof of the underworld is uneven by this much.
const UNEVEN: i32 = 16;
/// Blocks that a ramp rises for each block of its length.
const SLOPE: f64 = 0.5;
const STEEP: f64 = 0.62;
const STEEPEST: f64 = 0.8;
/// Half the width of a ramp, and its height.
const RAMP: [f64; 2] = [5.0, 8.0];
/// A ramp is level for this many blocks at both ends, where it meets the way to a room.
const LEVEL_ENDS: f64 = 7.0;
/// Entrances are open to the sky down to about these depths, the least and the most.
const SKY: [f64; 2] = [32.0, 72.0];
/// How steep the walls of a chasm are, from wide bowls to narrow clefts.
const WALL: [f64; 2] = [2.2, 5.0];
/// Rock that nothing opens around a sealed cavern.
pub(super) const SHELL: i32 = 4;
/// How far the widest chasm reaches beyond the line of its ramp.
const CHASM: f64 = 52.0;
/// The ground stays closed this close to the sea or lower.
const SHORE: i32 = 3;
/// Rock that remains above a way that is not open to the sky.
const COVER: i32 = 8;
/// No room, passage or ramp opens more blocks above each other than this. A chasm is the
/// deepest of them.
const DEEPEST: i32 = 96;
/// An entrance looks for the ground after each of these turns, in radians.
const STEP: f64 = 0.1;
const STEP_TURN: [f64; 2] = [0.995_004_165_278_025_8, 0.099_833_416_646_828_15];
/// Ramps start 20 degrees beside the passages.
const START: [f64; 2] = [0.939_692_620_785_908_4, 0.342_020_143_325_668_7];
const DIAGONAL: f64 = std::f64::consts::FRAC_1_SQRT_2;

/// A room, for tools and tests.
#[derive(Clone, Copy, Debug)]
pub struct Room {
    /// The lowest place in its middle.
    pub place: [i32; 3],
    /// It lies within this distance of its middle.
    pub radius: i32,
    /// It is at most this high.
    pub height: i32,
    /// The cells that it can be joined with share this group.
    pub group: [i32; 2],
    /// Where a way from the ground to this room begins.
    pub entrance: Option<[i32; 3]>,
    /// Rock on every side, in any world. Other rooms may be closed by chance.
    pub sealed: bool,
}

/// How deep a chasm is open to the sky, and how steep its walls are.
#[derive(Clone, Copy)]
struct Chasm {
    depth: f64,
    wall: f64,
}

enum Kind {
    Room {
        middle: [f64; 2],
        base: f64,
        radius: f64,
        height: f64,
        sealed: bool,
    },
    /// Level near both ends, and sloping between them.
    Passage {
        from: [f64; 2],
        toward: [f64; 2],
        length: f64,
        levels: [f64; 2],
        level_ends: f64,
        bend: f64,
        half: f64,
    },
    /// At most one turn around the middle of a cell.
    Ramp {
        middle: [f64; 2],
        ring: f64,
        winding: Winding,
        base: f64,
        /// Blocks for each radian.
        rise: f64,
        /// The angles between which this part lies, and where the ramp stops rising.
        angles: [f64; 2],
        end: f64,
        /// Ways from the ground are open to the sky at first.
        chasm: Option<Chasm>,
    },
}

/// One part of a cave, and the corners between which it lies.
pub struct Part {
    kind: Kind,
    low: [i32; 3],
    high: [i32; 3],
}

/// Where a ramp starts, and whether it turns to the left or to the right.
#[derive(Clone, Copy)]
struct Winding {
    quarter: i32,
    hand: i32,
}
impl Winding {
    fn new(hash: u64) -> Self {
        Self {
            quarter: (hash % 4) as i32,
            hand: if hash & 4 == 0 { 1 } else { -1 },
        }
    }
    fn start(self) -> [f64; 2] {
        quarter_turns([START[0], START[1] * f64::from(self.hand)], self.quarter)
    }
    /// The quarter of the circle, between two passages, that lies `ahead` of its start.
    fn quadrant(self, ahead: i32) -> i32 {
        let first = self.quarter - i32::from(self.hand < 0);
        (first + ahead * self.hand).rem_euclid(4)
    }
    /// How far a place lies ahead of the start, from 0 up to a whole turn.
    fn angle(self, [x, z]: [f64; 2]) -> f64 {
        let [sx, sz] = self.start();
        angle(x * sx + z * sz, (z * sx - x * sz) * f64::from(self.hand))
    }
}

fn quarter_turns([x, z]: [f64; 2], quarters: i32) -> [f64; 2] {
    match quarters.rem_euclid(4) {
        0 => [x, z],
        1 => [-z, x],
        2 => [-x, -z],
        _ => [z, -x],
    }
}

/// The angle of a direction from 0 up to a whole turn, within 0.004. It is the same on
/// every computer, unlike the usual functions.
fn angle(x: f64, y: f64) -> f64 {
    let (a, b) = (x.abs(), y.abs());
    if a + b == 0.0 {
        return 0.0;
    }
    let t = a.min(b) / a.max(b);
    let near = t * (FRAC_PI_4 + 0.273 * (1.0 - t));
    let first = if b > a { FRAC_PI_2 - near } else { near };
    match (x < 0.0, y < 0.0) {
        (false, false) => first,
        (true, false) => 2.0 * FRAC_PI_2 - first,
        (true, true) => 2.0 * FRAC_PI_2 + first,
        (false, true) => TAU - first,
    }
}

fn mix([from, to]: [i32; 2], share: f64) -> f64 {
    f64::from(from) + f64::from(to - from) * share
}

/// Smooth noise from 0 to 1 that depends on the place only.
pub(super) fn flat_noise(
    g: &Generator,
    scale: f64,
    octaves: u32,
    salt: u64,
    [x, z]: [i32; 2],
) -> f64 {
    let salt = salt ^ g.settings.caverns.map_or(0, |c| c.salt << 8);
    let field = super::Field {
        scale,
        octaves,
        salt,
    };
    noise::sample(g.seed, field, [f64::from(x), 0.0, f64::from(z)])
}

impl Part {
    fn new(kind: Kind) -> Self {
        let around = |[x, z]: [f64; 2], reach: f64, low: f64, high: f64| {
            (
                [x - reach, low, z - reach].map(|v| v.floor() as i32),
                [x + reach, high, z + reach].map(|v| v.ceil() as i32),
            )
        };
        let (low, high) = match &kind {
            Kind::Room {
                middle,
                base,
                radius,
                height,
                sealed,
            } => {
                let shell = if *sealed { f64::from(SHELL) } else { 0.0 };
                around(*middle, radius + shell, base - shell, base + height + shell)
            }
            Kind::Passage {
                from,
                toward,
                length,
                levels,
                bend,
                half,
                ..
            } => {
                let to = [0, 1].map(|i| from[i] + toward[i] * length);
                let reach = half * 1.25 + bend.abs() + 1.0;
                let bottom = levels[0].min(levels[1]) - 1.0;
                let top = levels[0].max(levels[1]) + half * 2.25 + 1.0;
                let (a, b) = (
                    around(*from, reach, bottom, top),
                    around(to, reach, bottom, top),
                );
                (
                    std::array::from_fn(|i| a.0[i].min(b.0[i])),
                    std::array::from_fn(|i| a.1[i].max(b.1[i])),
                )
            }
            Kind::Ramp {
                middle,
                ring,
                base,
                rise,
                angles,
                chasm,
                ..
            } => {
                let (aside, above) = match chasm {
                    Some(_) => (CHASM, SKY[1] * 2.0),
                    None => (RAMP[0] + 4.0, RAMP[1]),
                };
                let bottom = base + rise * angles[0] - LEVEL_ENDS;
                let top = base + rise * angles[1] + above;
                around(*middle, ring + aside, bottom, top)
            }
        };
        Self { kind, low, high }
    }

    fn touches(&self, min: [i32; 3], max: [i32; 3]) -> bool {
        (0..3).all(|i| self.low[i] <= max[i] && self.high[i] >= min[i])
    }

    /// Whether it may open any place of a column.
    pub fn is_near(&self, [x, z]: [i32; 2]) -> bool {
        (self.low[0]..=self.high[0]).contains(&x) && (self.low[2]..=self.high[2]).contains(&z)
    }

    fn is_sealed(&self) -> bool {
        matches!(self.kind, Kind::Room { sealed: true, .. })
    }

    /// The heights in a column that it closes to all others: a sealed cavern and its shell.
    fn sealed(&self, at: [i32; 2]) -> Option<[i32; 2]> {
        match self.kind {
            Kind::Room {
                middle,
                radius,
                sealed: true,
                ..
            } => {
                let away = apart(at.map(|v| f64::from(v) + 0.5), middle);
                (away <= radius + f64::from(SHELL)).then_some([self.low[1], self.high[1]])
            }
            _ => None,
        }
    }

    /// The lowest and highest place that it opens in a column.
    fn opening(&self, g: &Generator, at: [i32; 2], column: &Column) -> Option<[i32; 2]> {
        if !self.is_near(at) {
            return None;
        }
        let place = at.map(|v| f64::from(v) + 0.5);
        match self.kind {
            Kind::Room {
                middle,
                base,
                radius,
                height,
                sealed,
            } => {
                let away = apart(place, middle) / radius;
                let [low, high] = room(g, at, away, height)?;
                let opening = below_roof([base + low, base + high], column)?;
                (!sealed || is_buried(g, at, opening[1])).then_some(opening)
            }
            Kind::Passage {
                from,
                toward,
                length,
                levels,
                level_ends,
                bend,
                half,
            } => {
                let [x, z] = [place[0] - from[0], place[1] - from[1]];
                let along = x * toward[0] + z * toward[1];
                let beyond = along - along.clamp(0.0, length);
                let sloping = length - 2.0 * level_ends;
                let share = ((along - level_ends) / sloping.max(1.0)).clamp(0.0, 1.0);
                let side = z * toward[0] - x * toward[1] - bend * 4.0 * share * (1.0 - share);
                let rough = 1.0 + 0.5 * (flat_noise(g, 16.0, 2, 5, at) - 0.5);
                let share_of_half = (side * side + beyond * beyond).sqrt() / (half * rough);
                if share_of_half >= 1.0 {
                    return None;
                }
                let floor = levels[0] + (levels[1] - levels[0]) * share;
                let arch = arch(share_of_half);
                let top = floor + half * (0.6 + 1.2 * arch) * rough;
                below_roof([floor, top], column)
            }
            Kind::Ramp {
                middle,
                ring,
                winding,
                base,
                rise,
                angles,
                end,
                chasm,
            } => {
                let offset = [place[0] - middle[0], place[1] - middle[1]];
                let wobble = (flat_noise(g, 48.0, 1, 7, at) - 0.5) * 6.0;
                let side = (apart(place, middle) - ring + wobble).abs();
                if side >= if chasm.is_some() { CHASM } else { RAMP[0] } {
                    return None;
                }
                let turned = angles[0] + winding.angle(offset);
                if turned > angles[1] {
                    return None;
                }
                let level = LEVEL_ENDS / ring;
                let floor = base + rise * (turned.min(end) - level).max(0.0);
                let Some(chasm) = chasm else {
                    let arch = arch(side / RAMP[0]);
                    return below_roof([floor, floor + RAMP[1] * (0.5 + 0.5 * arch)], column);
                };
                let ragged = flat_noise(g, 24.0, 3, 9, at) - 0.5;
                let depth = f64::from(column.height) - floor;
                if may_open_to_the_sky(g, column) && depth < chasm.depth + ragged * 40.0 {
                    // The walls stand back in steps.
                    let wall = (side - RAMP[0] + ragged * 6.0).max(0.0) * chasm.wall;
                    let wall = if side < RAMP[0] { 0.0 } else { wall };
                    let low = (floor + wall).round() as i32;
                    return (low <= column.height).then_some([low, column.height]);
                }
                if side >= RAMP[0] {
                    return None;
                }
                let arch = arch(side / RAMP[0]);
                let top = (floor + RAMP[1] * (0.5 + 0.5 * arch)).round() as i32;
                let opening = [floor.round() as i32, top.min(column.height - COVER)];
                (opening[0] <= opening[1]).then_some(opening)
            }
        }
    }
}

/// The height of a round arch from its middle at 0 to its end at 1.
fn arch(away: f64) -> f64 {
    (1.0 - away * away).sqrt()
}

/// Water would run into ground that is open this close to the sea or lower.
fn may_open_to_the_sky(g: &Generator, column: &Column) -> bool {
    column.height >= g.settings.sea_level + SHORE
}

/// What is left of an opening. Whatever a part asks for, the lowest layer stays whole, and
/// ground that may not open to the sky keeps a lid.
pub(super) fn kept(g: &Generator, [low, high]: [i32; 2], column: &Column) -> Option<[i32; 2]> {
    let lid = if may_open_to_the_sky(g, column) {
        0
    } else {
        COVER
    };
    let opening = [low.max(g.settings.min_y + 1), high.min(column.height - lid)];
    (opening[0] <= opening[1]).then_some(opening)
}

/// Caves below the roof of the underworld end there.
pub(super) fn below_roof([low, high]: [f64; 2], column: &Column) -> Option<[i32; 2]> {
    let (roof, _) = column.underworld?;
    let opening = [low.round() as i32, (high.round() as i32).min(roof)];
    (opening[0] <= opening[1]).then_some(opening)
}

/// Whether rock lies beside and above a place in the columns next to it. The roof of the
/// underworld says nothing about them: a rough sea floor can fall below it in one step.
fn is_buried(g: &Generator, [x, z]: [i32; 2], y: i32) -> bool {
    let top = y + SHELL;
    // The ground never lies deeper than this.
    top <= g.settings.sea_level + g.settings.realms.deepest_sea
        || [[1, 0], [-1, 0], [0, 1], [0, -1]]
            .into_iter()
            .all(|[dx, dz]| g.ground_height(x + dx, z + dz) >= top)
}

fn apart(a: [f64; 2], b: [f64; 2]) -> f64 {
    let [x, z] = [a[0] - b[0], a[1] - b[1]];
    (x * x + z * z).sqrt()
}

/// What a room opens in a column, counted from its lowest place. `away` is 0 in its middle
/// and 1 where it ends at the latest.
pub(super) fn room(g: &Generator, at: [i32; 2], away: f64, height: f64) -> Option<[f64; 2]> {
    if away >= 1.0 {
        return None;
    }
    // Bays and corners.
    let edge = away * (1.0 + (flat_noise(g, 36.0, 2, 1, at) - 0.3).max(0.0) * 1.1);
    if edge >= 1.0 {
        return None;
    }
    // Pillars that still carry the ceiling, but none in the middle.
    if edge > 0.35 && flat_noise(g, 18.0, 1, 2, at) > 0.86 {
        return None;
    }
    let rough = flat_noise(g, 16.0, 3, 3, at);
    let dome = arch(edge);
    let vault = flat_noise(g, 40.0, 1, 4, at);
    let high = height * dome * (1.0 - 0.3 * vault * edge.min(0.5) * 2.0)
        - (rough - 0.35).max(0.0) * 14.0 * edge.min(0.6);
    let bank = ((edge - 0.55) / 0.45).max(0.0);
    let bumps = (flat_noise(g, 20.0, 2, 6, at) - 0.52).max(0.0) * 16.0 * (edge * 4.0).min(1.0);
    let low = bank * bank * height.min(24.0) * 0.4 + bumps;
    (high - low >= 3.0).then_some([low, high])
}

/// A chance that grows with a size from 0 to 1. It is `share` on average, if all sizes are as
/// likely: the power of the size that has this average.
fn more_often(size: f64, share: f64) -> f64 {
    if share >= 1.0 {
        return 1.0;
    }
    // Between two whole powers, so that it is the same on every computer.
    let power = (1.0 / share - 1.0).floor();
    let [lower, higher] = [1.0 / (power + 1.0), 1.0 / (power + 2.0)];
    let part = (lower - share) / (lower - higher);
    let (mut product, mut square, mut left) = (1.0, size, power as u32);
    while left > 0 {
        if left % 2 == 1 {
            product *= square;
        }
        square *= square;
        left /= 2;
    }
    product * (1.0 - part + part * size)
}

/// One cell of the grid seen from above.
struct Site<'a> {
    key: [i32; 2],
    hash: u64,
    middle: [f64; 2],
    roof: i32,
    rooms: &'a Rooms,
}

struct Placed {
    base: i32,
    radius: f64,
    height: f64,
    sealed: bool,
}

/// The way from the ground down to a room.
struct Entrance {
    winding: Winding,
    /// Where it meets the ground, in radians from its start below.
    end: f64,
    ground: [i32; 3],
}

struct Plan<'a> {
    g: &'a Generator,
    spacing: i32,
    level: i32,
    closed: f64,
    seed: u64,
}

impl<'a> Plan<'a> {
    fn new(g: &'a Generator) -> Option<Self> {
        // Without rooms the grid costs nothing.
        let mut biomes = g.settings.biomes.iter();
        let caverns = g
            .settings
            .caverns
            .filter(|_| biomes.any(|b| b.rooms.is_some()))?;
        Some(Self {
            g,
            spacing: caverns.spacing,
            level: caverns.level,
            closed: caverns.closed,
            seed: g.seed ^ caverns.salt ^ 0x4341_5645_524e,
        })
    }

    fn ring(&self) -> f64 {
        f64::from(self.spacing) * RING
    }

    /// Levels count from the roof of the underworld below dry land.
    fn bottom(&self, level: i32) -> i32 {
        let s = &self.g.settings;
        s.sea_level + s.realms.underworld[1] - UNEVEN - self.level * (level + 1)
    }

    fn levels(&self) -> i32 {
        let s = &self.g.settings;
        let lowest = (s.sea_level + s.realms.underworld[0]).max(s.min_y + 1);
        ((self.bottom(-1) - lowest) / self.level).max(0)
    }

    fn site(&self, key: [i32; 2]) -> Option<Site<'a>> {
        let hash = noise::hash(self.seed, key[0], 0, key[1]);
        let middle = [0, 1].map(|i| {
            let shift = noise::unit(noise::hash(hash, 1 + i as i32, 0, 0)) * 2.0 - 1.0;
            f64::from(self.spacing) * (f64::from(key[i]) + 0.5 + shift * SHIFT)
        });
        let column = self.g.column(middle[0] as i32, middle[1] as i32);
        let (roof, biome) = column.underworld?;
        Some(Site {
            key,
            hash,
            middle,
            roof,
            rooms: self.g.settings.biomes[biome].rooms.as_ref()?,
        })
    }

    fn has_entrance(&self, site: &Site<'_>) -> bool {
        self.chance(site.hash, 4, 0) < site.rooms.entrances
    }

    fn chance(&self, hash: u64, what: i32, level: i32) -> f64 {
        noise::unit(noise::hash(hash, what, level, 0))
    }

    fn room(&self, site: &Site<'_>, level: i32) -> Option<Placed> {
        if !(0..self.levels()).contains(&level) || self.bottom(level) + self.level > site.roof {
            return None;
        }
        let rooms = site.rooms;
        let wanted = level == 0 && self.has_entrance(site);
        if !wanted && self.chance(site.hash, 3, level) >= rooms.density {
            return None;
        }
        let size = self.chance(site.hash, 5, level);
        let tall = size * 0.7 + self.chance(site.hash, 6, level) * 0.3;
        let raised = noise::hash(site.hash, 7, level, 0) % (RAISED[1] - RAISED[0] + 1) as u64;
        Some(Placed {
            base: self.bottom(level) + RAISED[0] + raised as i32,
            radius: mix(rooms.radius, size),
            height: mix(rooms.height, tall),
            sealed: !wanted && self.is_sealed(site, level, size),
        })
    }

    /// A room that ways may lead to.
    fn joined_room(&self, site: &Site<'_>, level: i32) -> Option<Placed> {
        self.room(site, level).filter(|room| !room.sealed)
    }

    /// The larger a room, from 0 to 1, the more often it is sealed. `distance` decides how
    /// often that happens on average.
    fn is_sealed(&self, site: &Site<'_>, level: i32, size: f64) -> bool {
        // How far the nearest of many random points is on average, if there is one in each
        // unit of space, and a little more, because the underworld is not endlessly deep.
        const NEAREST: f64 = 0.62;
        let Some(sealed) = &site.rooms.sealed else {
            return false;
        };
        let cell = f64::from(self.spacing) * f64::from(self.spacing) * f64::from(self.level);
        let wanted = cell * (NEAREST / f64::from(sealed.distance)).powi(3);
        let share = wanted / site.rooms.density;
        let hash = noise::hash(site.hash ^ sealed.salt << 8, 22, level, 0);
        noise::unit(hash) < more_often(size, share)
    }

    /// The trail that leads to a sealed room.
    fn trail(&self, site: &Site<'_>, level: i32, room: &Placed) -> Option<Trail> {
        let sealed = site.rooms.sealed.as_ref().filter(|s| s.trail > 0)?;
        // Hardly anything rises or hangs so far in the middle of a room, see `leads_inside`.
        let up = room.height * 0.45;
        let [x, z] = site.middle;
        Some(Trail {
            hub: [x, f64::from(room.base) + up, z],
            radius: room.radius,
            heights: [up, room.height - up],
            reach: f64::from(sealed.reach),
            block: sealed.trail,
            hash: noise::hash(site.hash ^ sealed.salt << 8, 23, level, 0),
        })
    }

    fn group(key: [i32; 2]) -> [i32; 2] {
        key.map(|v| v.div_euclid(GROUP))
    }

    fn winding(&self, site: &Site<'_>, level: i32) -> Winding {
        Winding::new(noise::hash(site.hash, 8, level, 0))
    }

    /// The ramp from a level up to the room above it: how many quarters it turns.
    fn turns(&self, site: &Site<'_>, level: i32, climb: f64) -> Option<(f64, f64)> {
        let (own, above) = (self.winding(site, level), self.winding(site, level - 1));
        let options = |steepest: f64| {
            (1..=3).find_map(|quarters| {
                // It ends between two passages of the upper room, away from its next ramp.
                let end = (25.0 + 90.0 * f64::from(quarters)) / 180.0 * std::f64::consts::PI;
                let rise = climb / (end - 2.0 * LEVEL_ENDS / self.ring());
                let free = own.quadrant(quarters) != above.quadrant(0);
                (free && rise / self.ring() <= steepest).then_some((end, rise))
            })
        };
        options(STEEP).or_else(|| options(STEEPEST))
    }

    fn entrance(&self, site: &Site<'_>, room: &Placed) -> Option<Entrance> {
        let first = self.winding(site, 0);
        let entrance = (0..4).find_map(|i| {
            let winding = Winding {
                quarter: first.quarter + i,
                hand: if i % 2 == 0 { first.hand } else { -first.hand },
            };
            self.climb(site, room, winding)
        });
        entrance.filter(|_| !self.lies_below_a_structure(site))
    }

    /// Structures follow the ground as if nothing were open, so they would hang over a chasm.
    fn lies_below_a_structure(&self, site: &Site<'_>) -> bool {
        let settings = &self.g.settings;
        let reach = self.ring() + CHASM;
        let [x, z] = site.middle;
        let lowest = settings.sea_level;
        let highest = lowest + settings.realms.highest_land;
        let low = [(x - reach) as i32, lowest, (z - reach) as i32];
        let high = [(x + reach) as i32, highest, (z + reach) as i32];
        !structures::instances(self.g, low, high).is_empty()
    }

    /// Follows a ramp until it comes out on dry land.
    fn climb(&self, site: &Site<'_>, room: &Placed, winding: Winding) -> Option<Entrance> {
        let sea = f64::from(self.g.settings.sea_level);
        let [mut x, mut z] = winding.start();
        let [cos, sin] = [STEP_TURN[0], STEP_TURN[1] * f64::from(winding.hand)];
        let ring = self.ring();
        for i in 1..200 {
            [x, z] = [x * cos - z * sin, x * sin + z * cos];
            let end = f64::from(i) * STEP;
            let floor = f64::from(room.base) + SLOPE * (ring * end - LEVEL_ENDS).max(0.0);
            // Deeper down, only the deepest sea could be in the way.
            if floor < sea - 48.0 && i % 4 != 0 {
                continue;
            }
            let at = [site.middle[0] + x * ring, site.middle[1] + z * ring];
            let at = at.map(|v| v.floor() as i32);
            let ground = self.g.ground_height(at[0], at[1]);
            let dry = ground > self.g.settings.sea_level + SHORE;
            if floor >= f64::from(ground) {
                let ground = [at[0], ground, at[1]];
                return dry.then_some(Entrance {
                    winding,
                    end,
                    ground,
                });
            }
            if !dry && floor + RAMP[1] + f64::from(COVER) > f64::from(ground) {
                return None;
            }
        }
        None
    }

    /// The sites whose parts may reach a box, in rows along X, and the first of them.
    fn sites(&self, min: [i32; 3], max: [i32; 3]) -> Vec<Vec<Option<Site<'a>>>> {
        let rooms = self
            .g
            .settings
            .biomes
            .iter()
            .filter_map(|b| b.rooms.as_ref());
        let trail = |r: &Rooms| Some(r.radius[1] + r.sealed.as_ref()?.reach);
        let trail = rooms.filter_map(trail).max().unwrap_or(0);
        let reach = trail.max((self.ring() + CHASM) as i32) + self.spacing / 16;
        let cells = |i: usize| {
            // Passages lead to the next cell along an axis.
            let half = self.spacing / 2;
            let first = (min[i] - reach.max(half) - half).div_euclid(self.spacing);
            first..=(max[i] + reach.max(half) - half).div_euclid(self.spacing) + 1
        };
        let row = |z: i32| cells(0).map(|x| self.site([x, z])).collect();
        cells(2).map(row).collect()
    }

    /// All parts that a site brings: its rooms, its ramps, and the passages to the next
    /// cells along both axes.
    fn add(
        &self,
        site: &Site<'a>,
        next: [Option<&Site<'a>>; 2],
        top: i32,
        wanted: impl Fn(&Part) -> bool,
        (parts, trails): (&mut Vec<Part>, &mut Vec<(Trail, Part)>),
    ) {
        let mut push = |kind: Kind| {
            let part = Part::new(kind);
            if wanted(&part) {
                parts.push(part);
            }
        };
        let ring = self.ring();
        let spoke = |toward: [f64; 2], level: f64| Kind::Passage {
            from: site.middle,
            toward,
            length: ring,
            levels: [level; 2],
            level_ends: 0.0,
            bend: 0.0,
            half: 4.0,
        };
        for level in 0..self.levels() {
            let Some(room) = self.room(site, level) else {
                continue;
            };
            let base = f64::from(room.base);
            let cavern = || Kind::Room {
                middle: site.middle,
                base,
                radius: room.radius,
                height: room.height,
                sealed: room.sealed,
            };
            push(cavern());
            if room.sealed {
                let trail = self.trail(site, level, &room);
                trails.extend(trail.map(|trail| (trail, Part::new(cavern()))));
                continue;
            }
            for (axis, next) in (0..).zip(&next) {
                let joins = |next: &&&Site<'a>| {
                    Self::group(next.key) == Self::group(site.key)
                        && self.chance(site.hash, 10 + axis, level) < site.rooms.passages
                };
                let Some(next) = next.as_ref().filter(joins) else {
                    continue;
                };
                let Some(other) = self.joined_room(next, level) else {
                    continue;
                };
                let length = apart(site.middle, next.middle);
                let wide = self.chance(site.hash, 12 + axis, level);
                let bend = self.chance(site.hash, 14 + axis, level) * 2.0 - 1.0;
                push(Kind::Passage {
                    from: site.middle,
                    toward: [0, 1].map(|i| (next.middle[i] - site.middle[i]) / length),
                    length,
                    levels: [base, f64::from(other.base)],
                    level_ends: ring + 8.0,
                    bend: bend * 7.0,
                    half: 3.5 + wide * 1.5,
                });
            }
            let winding = self.winding(site, level);
            if level == 0 {
                if top >= room.base
                    && self.has_entrance(site)
                    && let Some(entrance) = self.entrance(site, &room)
                {
                    push(spoke(entrance.winding.start(), base));
                    let share = |what, [least, most]: [f64; 2]| {
                        least + (most - least) * self.chance(site.hash, what, 0)
                    };
                    let chasm = Chasm {
                        depth: share(20, SKY),
                        wall: share(21, WALL),
                    };
                    for turn in 0..=(entrance.end / TAU) as i32 {
                        let from = f64::from(turn) * TAU;
                        push(Kind::Ramp {
                            middle: site.middle,
                            ring,
                            winding: entrance.winding,
                            base,
                            rise: SLOPE * ring,
                            angles: [from, entrance.end.min(from + TAU)],
                            end: entrance.end,
                            chasm: Some(chasm),
                        });
                    }
                }
                continue;
            }
            let [gx, gz] = Self::group(site.key);
            let between = noise::hash(self.seed, gx, level, gz);
            if self.chance(between, 9, 0) < self.closed
                || self.chance(site.hash, 9, level) >= site.rooms.ramps
            {
                continue;
            }
            let Some(above) = self.joined_room(site, level - 1) else {
                continue;
            };
            let climb = f64::from(above.base - room.base);
            if let Some((end, rise)) = self.turns(site, level, climb) {
                push(spoke(winding.start(), base));
                let quarters = ((end / TAU * 360.0 - 25.0) / 90.0).round() as i32;
                let toward = quarter_turns([DIAGONAL, DIAGONAL], winding.quadrant(quarters));
                push(spoke(toward, f64::from(above.base)));
                push(Kind::Ramp {
                    middle: site.middle,
                    ring,
                    winding,
                    base,
                    rise,
                    angles: [0.0, end],
                    end: end - LEVEL_ENDS / ring,
                    chasm: None,
                });
            }
        }
    }
}

/// The parts near a box, which are found only once somebody asks for them. It reaches far
/// enough for all plants that touch the box. With them come the trails to sealed caverns and
/// the beds of structures, which keep and open rock as well.
pub struct Nearby<'a> {
    g: &'a Generator,
    min: [i32; 3],
    max: [i32; 3],
    /// How much further up and down it knows sealed caverns.
    shells: i32,
    found: OnceCell<(Vec<Part>, Vec<Trail>, Vec<Bed>)>,
}
impl<'a> Nearby<'a> {
    pub fn new(g: &'a Generator, min: [i32; 3], max: [i32; 3]) -> Self {
        // The widest plant, and the highest one with the search for a floor below it.
        let far = [17, 256, 17];
        Self {
            g,
            min: std::array::from_fn(|i| min[i] - far[i]),
            max: std::array::from_fn(|i| max[i] + far[i]),
            shells: DEEPEST.max(structures::highest_hall(g)),
            found: OnceCell::new(),
        }
    }
    fn found(&self) -> &(Vec<Part>, Vec<Trail>, Vec<Bed>) {
        self.found.get_or_init(|| {
            let (parts, trails) = parts(self.g, self.min, self.max, |part| self.wants(part));
            (parts, trails, structures::beds(self.g, self.min, self.max))
        })
    }
    /// Whether it has to know a part: one that can open a place in the box, or a sealed
    /// cavern that can close such an opening. An opening that meets the rock around one is
    /// lost as a whole, so the cavern may lie as far beyond the box as an opening is high.
    fn wants(&self, part: &Part) -> bool {
        let further = if part.is_sealed() { self.shells } else { 0 };
        let ([west, low, north], [east, high, south]) = (self.min, self.max);
        part.touches([west, low - further, north], [east, high + further, south])
    }
    fn parts(&self) -> &[Part] {
        &self.found().0
    }
    fn beds(&self) -> &[Bed] {
        &self.found().2
    }
    /// Hands the blocks of all trails to sealed caverns between two corners, which must lie
    /// within the box, to `push`. The lowest layer of the world stays as it is.
    pub fn trails(&self, mut min: [i32; 3], max: [i32; 3], mut push: impl FnMut([i32; 3], u16)) {
        min[1] = min[1].max(self.g.settings.min_y + 1);
        for trail in self.found().1.iter().filter(|t| t.touches(min, max)) {
            trail.blocks(min, max, |p| push(p, trail.block));
        }
    }
    /// Whether any part may open a place in a column.
    pub fn reaches(&self, at: [i32; 2]) -> bool {
        (!self.g.settings.geology.is_empty()
            && super::geology::near_hollow(self.g.seed, at[0], at[1]).is_some())
            || self.parts().iter().any(|part| part.is_near(at))
            || self.beds().iter().any(|bed| bed.opens_near(at))
    }
    /// Whether any place in the box belongs to a sealed cavern.
    pub fn has_sealed(&self) -> bool {
        let sealed = |part: &Part| part.is_sealed() && part.touches(self.min, self.max);
        self.parts().iter().any(sealed)
    }
    /// Finds what is open in a column.
    pub fn open(&self, at: [i32; 2], column: &mut Column) {
        open(self.g, self.parts(), at, column);
        halls::lay(self.g, self.beds(), at, column);
        if let Some(h) = column.profile.as_ref().and_then(|p| p.hollow) {
            let [lo, hi] = h.interval;
            // Leave the walking floors of existing passages and sealed shells intact.
            if !column.sealed.iter().any(|&[a, b]| lo <= b && hi >= a)
                && !column.openings.iter().any(|&[a, _]| lo < a && hi >= a - 3)
            {
                column.openings.push(h.interval);
            }
        }
    }
    pub fn open_all(&self, columns: &mut [([i32; 2], Column)]) {
        if !self.g.settings.geology.is_empty()
            || !self.parts().is_empty()
            || !self.beds().is_empty()
        {
            for (at, column) in columns {
                self.open(*at, column);
            }
        }
    }
}

/// Notes in a column what parts open and what they seal.
fn open(g: &Generator, parts: &[Part], at: [i32; 2], column: &mut Column) {
    column.sealed = parts.iter().filter_map(|part| part.sealed(at)).collect();
    column.openings = openings(g, parts, at, column);
}

/// Whether the veins of a trail meet in an open place of their cavern. In a very low one the
/// floor may rise above it.
fn leads_inside(g: &Generator, trail: &Trail, cavern: &Part) -> bool {
    let [x, y, z] = trail.hub.map(|v| v.floor() as i32);
    let mut column = g.column(x, z);
    open(g, std::slice::from_ref(cavern), [x, z], &mut column);
    column.opening(y).is_some()
}

/// What parts open in a column, each from its lowest to its highest place.
fn openings(g: &Generator, parts: &[Part], at: [i32; 2], column: &Column) -> Vec<[i32; 2]> {
    let open = |part| opened_by(part, g, at, column);
    parts.iter().filter_map(open).collect()
}

/// What one part opens. Everything keeps away from sealed caverns. Should another part come
/// near one, it ends there.
fn opened_by(part: &Part, g: &Generator, at: [i32; 2], column: &Column) -> Option<[i32; 2]> {
    let [low, high] = kept(g, part.opening(g, at, column)?, column)?;
    let own = part.sealed(at);
    let meets = |[from, to]: &&[i32; 2]| *from <= high && *to >= low;
    let mut met = column.sealed.iter().filter(meets);
    met.all(|other| Some(*other) == own).then_some([low, high])
}

/// The wanted parts of caves near two corners, and the trails that reach between them.
fn parts(
    g: &Generator,
    min: [i32; 3],
    max: [i32; 3],
    wanted: impl Fn(&Part) -> bool,
) -> (Vec<Part>, Vec<Trail>) {
    let (mut parts, mut trails) = (vec![], vec![]);
    let Some(plan) = Plan::new(g).filter(|plan| plan.levels() > 0) else {
        return (vec![], vec![]);
    };
    let sites = plan.sites(min, max);
    for (z, row) in sites.iter().enumerate() {
        for (x, site) in row.iter().enumerate() {
            let Some(site) = site else { continue };
            let next = [
                row.get(x + 1).and_then(Option::as_ref),
                sites.get(z + 1).and_then(|row| row[x].as_ref()),
            ];
            plan.add(site, next, max[1], &wanted, (&mut parts, &mut trails));
        }
    }
    trails.retain(|(trail, cavern)| trail.touches(min, max) && leads_inside(g, trail, cavern));
    (parts, trails.into_iter().map(|(trail, _)| trail).collect())
}

/// The rooms whose middle lies within a horizontal area.
pub fn rooms_in(g: &Generator, min: [i32; 2], max: [i32; 2]) -> Vec<Room> {
    let Some(plan) = Plan::new(g) else {
        return vec![];
    };
    let cells = |i: usize| {
        let cell = |v: i32| v.div_euclid(plan.spacing);
        cell(min[i])..=cell(max[i])
    };
    let mut rooms = vec![];
    for site in cells(1).flat_map(|z| cells(0).map(move |x| [x, z])) {
        let Some(site) = plan.site(site) else {
            continue;
        };
        let middle = site.middle.map(|v| v.floor() as i32);
        if (0..2).any(|i| middle[i] < min[i] || middle[i] > max[i]) {
            continue;
        }
        for level in 0..plan.levels() {
            let Some(room) = plan.room(&site, level) else {
                continue;
            };
            let entrance = (level == 0 && plan.has_entrance(&site))
                .then(|| plan.entrance(&site, &room))
                .flatten();
            rooms.push(Room {
                place: [middle[0], room.base, middle[1]],
                radius: room.radius.ceil() as i32,
                height: room.height.ceil() as i32,
                group: Plan::group(site.key),
                entrance: entrance.map(|entrance| entrance.ground),
                sealed: room.sealed,
            });
        }
    }
    rooms
}

/// The lowest places of the rooms in the cell around a column that ways may lead to.
pub(super) fn floors_near(g: &Generator, at: [i32; 2]) -> Vec<i32> {
    let Some(plan) = Plan::new(g) else {
        return vec![];
    };
    let Some(site) = plan.site(at.map(|v| v.div_euclid(plan.spacing))) else {
        return vec![];
    };
    let rooms = (0..plan.levels()).filter_map(|level| plan.joined_room(&site, level));
    rooms.map(|room| room.base).collect()
}

/// The highest rooms that fit between two levels.
pub(super) fn highest_room(level: i32) -> i32 {
    level - RAISED[1] - LID
}

/// The widest rooms that stay inside the ramps around them.
pub(super) fn widest_room(spacing: i32) -> i32 {
    (f64::from(spacing) * RING - RAMP[0] - 4.0) as i32
}
