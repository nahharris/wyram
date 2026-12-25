//! The islands of the skies. Each one lies alone in a cell of a grid, so a column belongs to
//! at most one island and finds it without looking at its neighbors. Cells are split into
//! smaller ones for smaller islands. Every island keeps to one layer of the skies, which
//! leaves the heights between the layers free for clouds.
use super::{Field, noise};

/// Proofs about the islands, see `verification/README.md`.
#[cfg(kani)]
#[path = "../../../../../verification/kani/islands.rs"]
pub(super) mod proofs;

/// Radius of the largest island of a cell, as a share of the cell's side.
const WIDEST: f64 = 0.33;
/// The outline lies between these shares of the radius.
const OUTLINE: [f64; 2] = [0.72, 1.28];
/// How far the edge wanders in and out, as a share of the way from the middle.
const WOBBLE: f64 = 0.08;
/// But by no more than about this many blocks.
const WANDER: f64 = 2.5;
/// No block of an island lies further from its middle than this many radii.
const REACH: f64 = OUTLINE[1] * (1.0 + WOBBLE);
/// The underside reaches at most this many times the thickness below the meadow.
const DEEPEST: f64 = 1.65;
/// Islands smaller than this have no brook.
const BROOK_RADIUS: f64 = 18.0;
/// The second brook needs an island this large.
const SECOND_BROOK: f64 = 60.0;
/// A brook bends every so many blocks, and swings this far at most.
const BEND: f64 = 20.0;
const SWAY: f64 = 6.0;
/// The level bank beside the water, and how fast the valley rises beyond it.
const SHORE: f64 = 2.0;
const SLOPE: f64 = 0.3;

#[derive(Clone, Debug)]
pub struct Islands {
    /// Its scale is the side of the cells that hold the largest islands.
    pub field: Field,
    /// The lowest and highest block of each layer. An island lies within one of them.
    pub layers: Vec<[i32; 2]>,
    /// Blocks from the meadow down to the underside of the largest islands.
    pub thickness: i32,
    /// How far the hills of a meadow rise and fall.
    pub relief: i32,
    /// How much of the sky stays empty: 0.62 is usual, more leaves fewer islands.
    pub threshold: f64,
}

/// One island.
#[derive(Clone, Copy, Debug)]
pub struct Isle {
    /// Tells this island from all others.
    pub hash: u64,
    pub center: [f64; 2],
    pub radius: f64,
    /// The lowest and highest block of its layer.
    layer: [i32; 2],
    /// The height around which its top rises and falls.
    meadow: i32,
    thickness: f64,
    relief: f64,
}

/// Water that runs from a pond to the edge of an island, or the dry bed that it left.
#[derive(Clone, Copy, Debug)]
pub struct Brook {
    /// The middle of the pond.
    pub from: [f64; 2],
    /// The way to the edge, one block long.
    pub toward: [f64; 2],
    /// Radius of the pond.
    pub pond: f64,
    /// Half the width of the bed.
    pub width: f64,
    /// The highest block of water. The bed lies below it and the banks above.
    pub level: i32,
    /// How far the bed swings to either side of the straight way, and what tells its
    /// bends from those of other brooks.
    pub sway: f64,
    pub hash: u64,
}

impl Brook {
    /// How far the bed lies beside the straight way to the edge, at some point along it.
    /// It leaves the pond straight and then bends every few blocks.
    fn drift(&self, along: f64) -> f64 {
        let t = along.max(0.0) / BEND;
        let (knot, f) = (t.floor(), t - t.floor());
        let at = |knot: f64| noise::unit(noise::hash(self.hash, knot as i32, 3, 0)) * 2.0 - 1.0;
        let smooth = f * f * (3.0 - 2.0 * f);
        (at(knot) * (1.0 - smooth) + at(knot + 1.0) * smooth) * self.sway * t.min(1.0)
    }

    /// How far a column lies along the brook and beside its bed.
    pub fn along(&self, [x, z]: [i32; 2]) -> [f64; 2] {
        let (dx, dz) = (f64::from(x) - self.from[0], f64::from(z) - self.from[1]);
        let [ux, uz] = self.toward;
        let along = dx * ux + dz * uz;
        [along, (dx * uz - dz * ux - self.drift(along)).abs()]
    }

    /// Blocks between a column and the water. It is negative in the water and smallest in
    /// the middle of the pond.
    pub fn bank(&self, at: [i32; 2]) -> f64 {
        let [along, beside] = self.along(at);
        let (dx, dz) = (
            f64::from(at[0]) - self.from[0],
            f64::from(at[1]) - self.from[1],
        );
        let pond = (dx * dx + dz * dz).sqrt() - self.pond;
        if along < 0.0 {
            pond
        } else {
            pond.min(beside - self.width)
        }
    }

    /// The column that a point of the bed lies in.
    pub fn column(&self, along: f64) -> [i32; 2] {
        let [ux, uz] = self.toward;
        let drift = self.drift(along);
        let at = [ux * along + uz * drift, uz * along - ux * drift];
        [0, 1].map(|i| (self.from[i] + at[i]).round() as i32)
    }
}

impl Islands {
    pub(super) fn valid(&self, low: i32, high: i32) -> bool {
        self.field.valid()
            && self.field.scale >= 64.0
            && (1..=8).contains(&self.layers.len())
            && self
                .layers
                .iter()
                .all(|[bottom, top]| low <= *bottom && *bottom + 8 <= *top && *top <= high)
            && (4..=96).contains(&self.thickness)
            && (0..=64).contains(&self.relief)
            && (0.5..=0.9).contains(&self.threshold)
    }

    /// The side of the largest cells.
    fn side(&self) -> i32 {
        (self.field.scale / 4.0).round() as i32 * 4
    }

    /// How much more often than usual a cell holds an island.
    fn plenty(&self) -> f64 {
        (1.0 - self.threshold) / 0.38
    }

    /// The lowest and highest block of the island at a place.
    pub(super) fn at(&self, seed: u64, p: [f64; 3]) -> Option<(i32, i32)> {
        let at = [p[0] as i32, p[2] as i32];
        self.isle(seed, at)?.column(at)
    }

    /// The only island that a column can belong to.
    pub fn isle(&self, seed: u64, at: [i32; 2]) -> Option<Isle> {
        let side = self.side();
        let cell = |side: i32| at.map(|v| v.div_euclid(side));
        self.large(seed, cell(side))
            .or_else(|| self.medium(seed, cell(side / 2)))
            .or_else(|| self.small(seed, cell(side / 4)))
    }

    /// All islands that can reach into an area.
    pub fn isles(&self, seed: u64, min: [i32; 2], max: [i32; 2]) -> Vec<Isle> {
        let side = self.side() / 4;
        let cells = |i: usize| min[i].div_euclid(side)..=max[i].div_euclid(side);
        let mut isles: Vec<Isle> = Vec::new();
        for z in cells(1) {
            for x in cells(0) {
                let isle = self.isle(seed, [x * side, z * side]);
                isles.extend(isle.filter(|isle| isles.iter().all(|i| i.hash != isle.hash)));
            }
        }
        isles
    }

    fn draw(&self, seed: u64, level: i32, [x, z]: [i32; 2]) -> u64 {
        noise::hash(seed ^ self.field.salt ^ 0x49534c45, x, level, z)
    }

    fn large(&self, seed: u64, cell: [i32; 2]) -> Option<Isle> {
        let hash = self.draw(seed, 0, cell);
        (noise::unit(hash) < 0.22 * self.plenty())
            .then(|| self.settle(hash, cell, self.side(), 0.22))
    }

    /// A medium island in a quarter of a cell that holds no large one.
    fn medium(&self, seed: u64, cell: [i32; 2]) -> Option<Isle> {
        let whole = cell.map(|v| v.div_euclid(2));
        if self.large(seed, whole).is_some() {
            return None;
        }
        let hash = self.draw(seed, 1, cell);
        (noise::unit(hash) < 0.3 * self.plenty())
            .then(|| self.settle(hash, cell, self.side() / 2, 0.14))
    }

    /// A small island in a quarter of a quarter that holds no medium one. The draw of the
    /// quarter decides whether it is split at all, so small islands come in groups.
    fn small(&self, seed: u64, cell: [i32; 2]) -> Option<Isle> {
        let quarter = cell.map(|v| v.div_euclid(2));
        let whole = quarter.map(|v| v.div_euclid(2));
        let split = noise::unit(self.draw(seed, 1, quarter));
        let plenty = self.plenty();
        if self.large(seed, whole).is_some() || split < 0.3 * plenty || split >= 0.3 * plenty + 0.4
        {
            return None;
        }
        let hash = self.draw(seed, 2, cell);
        (noise::unit(hash) < 0.5 * plenty).then(|| self.settle(hash, cell, self.side() / 4, 0.1))
    }

    /// Gives an island its place, size and height within its cell.
    fn settle(&self, hash: u64, cell: [i32; 2], side: i32, narrowest: f64) -> Isle {
        let draw = |n: i32| noise::unit(noise::hash(hash, n, 0, 0));
        let side = f64::from(side);
        // Small islands are more common than large ones.
        let share = narrowest + (WIDEST - narrowest) * draw(1) * draw(1);
        let radius = side * share;
        let room = ((0.5 - REACH * share) * side - 2.0).max(0.0);
        let center = [0, 1]
            .map(|i| (f64::from(cell[i]) + 0.5) * side + (draw(2 + i as i32) * 2.0 - 1.0) * room);
        let layer = self.layers[(noise::hash(hash, 4, 0, 0) % self.layers.len() as u64) as usize];
        let span = f64::from(layer[1] - layer[0]);
        let relief = f64::from(self.relief)
            .min(radius / 6.0)
            .min(span / 8.0)
            .floor();
        let thickness = f64::from(self.thickness)
            .min(radius * 0.42)
            .min((span - 2.0 * relief - 3.0) / DEEPEST)
            .max(1.0);
        let lowest = layer[0] + (thickness * DEEPEST).ceil() as i32 + 1 + relief as i32;
        let highest = layer[1] - relief as i32;
        let room = f64::from((highest - lowest).max(0) + 1);
        Isle {
            hash,
            center,
            radius,
            layer,
            meadow: (lowest + (draw(5) * room) as i32).min(highest),
            thickness,
            relief,
        }
    }
}

impl Isle {
    fn noise(&self, scale: f64, octaves: u32, salt: u64, [x, z]: [f64; 2]) -> f64 {
        let field = Field {
            scale,
            octaves,
            salt,
        };
        noise::sample(self.hash, field, [x, 0.0, z])
    }

    /// No block of the island lies further from its middle.
    pub fn reach(&self) -> f64 {
        self.radius * REACH
    }

    /// Every column closer to the middle than this belongs to the island, whatever its
    /// outline does.
    pub fn inner(&self) -> f64 {
        let wander = WOBBLE.min(WANDER / self.radius);
        self.radius * OUTLINE[0] * (1.0 - wander)
    }

    /// How far a column lies from the middle (0) toward the edge (1) of the island.
    pub fn rim(&self, [x, z]: [i32; 2]) -> Option<f64> {
        let (dx, dz) = (f64::from(x) - self.center[0], f64::from(z) - self.center[1]);
        let distance = (dx * dx + dz * dz).sqrt();
        if distance >= self.reach() {
            return None;
        }
        // The outline depends only on the direction, so every island is one piece.
        let outline = if distance < 1e-6 {
            1.0
        } else {
            let turn = [dx / distance * 0.9 + 64.0, dz / distance * 0.9 + 64.0];
            OUTLINE[0] + (OUTLINE[1] - OUTLINE[0]) * self.noise(1.0, 3, 1, turn)
        };
        // The edge of a large island wanders by as many blocks as that of a small one.
        let wander = WOBBLE.min(WANDER / self.radius);
        let wobble = (self.noise(9.0, 2, 2, [f64::from(x), f64::from(z)]) - 0.5) * 2.0 * wander;
        let rim = distance / (self.radius * outline) + wobble;
        (rim < 1.0).then_some(rim.max(0.0))
    }

    /// Blocks from the meadow down to the underside: steep at the edge, then a cone that
    /// hangs below the middle.
    fn depth(&self, inward: f64, p: [f64; 2]) -> i32 {
        let shape = 0.5 * inward.sqrt() + 0.5 * inward * inward;
        let rough = 0.7 + 0.6 * self.noise(13.0, 2, 4, p);
        let teeth = ((self.noise(4.5, 1, 5, p) - 0.7) / 0.3).max(0.0) * 0.35 * inward;
        (self.thickness * (shape * rough + teeth)).floor() as i32 + 1
    }

    /// The lowest and highest block of the island in a column.
    pub fn column(&self, at: [i32; 2]) -> Option<(i32, i32)> {
        let inward = 1.0 - self.rim(at)?;
        let p = at.map(f64::from);
        let hills = self.noise(26.0 + self.radius * 0.2, 2, 3, p) * 2.0 - 1.0;
        let hills = hills * self.relief;
        let natural = self.meadow + hills.round() as i32;
        let depth = self.depth(inward, p);
        // The lower of the meadow and the valleys, as one smooth ground: rounding each on
        // its own would leave single blocks standing where they meet.
        let top = self
            .brooks()
            .fold(f64::from(self.meadow) + hills, |top, brook| {
                top.min(brook.valley(at))
            })
            .round() as i32;
        // Two blocks at least, so every bed has a floor.
        let bottom = (natural - depth).min(top - 1).max(self.layer[0]);
        let top = top.min(self.layer[1]);
        (bottom <= top).then_some((bottom, top))
    }

    /// The highest block of water in the brooks. The meadow lies above it everywhere, and
    /// only their beds lie below.
    pub fn level(&self) -> i32 {
        self.meadow - self.relief as i32 - 1
    }

    /// The beds that water has cut into the meadow, whether it still runs or not.
    pub fn brooks(&self) -> impl Iterator<Item = Brook> + use<> {
        let isle = *self;
        let draw = move |n: i32| noise::unit(noise::hash(isle.hash, n, 1, 0));
        let count = if isle.radius < BROOK_RADIUS || draw(0) >= 0.75 {
            0
        } else if isle.radius >= SECOND_BROOK && draw(1) < 0.5 {
            2
        } else {
            1
        };
        (0..count).map(move |index| {
            let (a, b) = (draw(10 + index) * 2.0 - 1.0, draw(20 + index) * 2.0 - 1.0);
            let length = (a * a + b * b).sqrt();
            let toward = if length < 0.05 {
                [1.0, 0.0]
            } else {
                [a / length, b / length]
            };
            Brook {
                from: [0, 1].map(|i| isle.center[i] + toward[i] * isle.radius * 0.3),
                toward,
                pond: (isle.radius * 0.18).min(5.0),
                width: 1.0,
                // Below every hill of the meadow, so the water never stands above its banks.
                level: isle.level(),
                sway: (isle.radius * 0.1).min(SWAY),
                hash: noise::hash(isle.hash, index, 2, 0),
            }
        })
    }

    /// Where the brooks of this island leave it, counted along each from its pond.
    pub fn exit(&self, brook: &Brook) -> f64 {
        // The pond lies well inside, and the edge at least this far from it.
        let mut along = (self.radius * 0.3).floor();
        while self.rim(brook.column(along)).is_some() {
            along += 0.5;
        }
        along
    }

    /// The lowest corner of the two by two columns in which the water of a brook falls.
    /// They lie beyond the edge, and none of them belongs to the island.
    pub fn fall(&self, brook: &Brook) -> [i32; 2] {
        let free = |[x, z]: [i32; 2]| (0..4).all(|i| self.rim([x + i % 2, z + i / 2]).is_none());
        // First the corner that puts the columns on the side that the brook runs to.
        let [x, z] = [0, 1].map(|i| i32::from(brook.toward[i] < 0.0));
        let corners = [[x, z], [1 - x, z], [x, 1 - z], [1 - x, 1 - z]];
        let mut along = self.exit(brook);
        loop {
            let edge = brook.column(along);
            let fits = |corner: &[i32; 2]| free([edge[0] - corner[0], edge[1] - corner[1]]);
            if let Some(corner) = corners.iter().find(|corner| fits(corner)) {
                return [edge[0] - corner[0], edge[1] - corner[1]];
            }
            along += 0.5;
        }
    }
}

impl Brook {
    /// The height that the valley of the brook leaves in a column.
    fn valley(&self, at: [i32; 2]) -> f64 {
        let bank = self.bank(at);
        if bank >= 0.0 {
            // The lowest bank still stands one block above the water. A few blocks of it
            // are level, then the valley rises gently to the meadow.
            f64::from(self.level + 1) + (bank - SHORE).max(0.0) * SLOPE
        } else if bank < -2.0 {
            f64::from(self.level - 2)
        } else {
            f64::from(self.level - 1)
        }
    }
}
