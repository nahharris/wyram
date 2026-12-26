//! Trees with roots and branches, on land and on islands. Plan each limb from the trunk,
//! before clipping it to a chunk. Coordinates are relative to the first log.
use super::{Feature, Generator, Realm, caverns::Nearby, layers::SOIL_DEPTH, noise};

mod forms;
mod walk;

#[cfg(kani)]
#[path = "../../../../../verification/kani/trees.rs"]
pub(super) mod proofs;

/// The longest tip reaches the first block of rock beneath the soil.
pub const BURIAL: i32 = SOIL_DEPTH;
pub const REACH: i32 = 5;
pub const SHOULDER: i32 = 3;

struct Span {
    at: [i32; 2],
    low: i32,
    high: i32,
}

impl Span {
    fn contains(&self, [x, y, z]: [i32; 3]) -> bool {
        self.at == [x, z] && (self.low..=self.high).contains(&y)
    }
}

/// A rounded tuft of leaves around one tip.
struct Crown {
    center: [i32; 3],
    width: i32,
    depth: i32,
    rise: i32,
}

impl Crown {
    fn contains(&self, p: [i32; 3]) -> bool {
        let [x, y, z] = std::array::from_fn(|i| (p[i] - self.center[i]).abs());
        let [a, b, c] = [self.width, self.rise, self.depth];
        if x > a || y > b || z > c {
            return false;
        }
        // Half a block of allowance keeps the ends broad, even on small crowns.
        let [a, b, c] = [a, b, c].map(|v| (2 * v + 1).pow(2));
        4 * (x * x * b * c + y * y * a * c + z * z * a * b) <= a * b * c
    }
}

/// A crown and the loose sprays beside and below it.
struct Leaves {
    crown: Crown,
    fringe: Fringe,
}

/// Block 0 leaves the sprays out.
#[derive(Clone, Copy, Default)]
struct Fringe {
    block: u16,
    seed: u64,
}

impl Leaves {
    fn contains(&self, p: [i32; 3]) -> bool {
        self.crown.contains(p)
    }
}

impl From<Crown> for Leaves {
    fn from(crown: Crown) -> Self {
        let fringe = Fringe::default();
        Self { crown, fringe }
    }
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
enum Part {
    /// Logs of the trunk.
    Shaft,
    /// Heavy limbs and fallen trunks, also logs.
    Arm,
    Branch,
    /// A fig root hanging from an arm. It can fill air, never dig into a bank.
    AerialRoot,
    /// Loose leaves that hang from a crown.
    Spray,
}

struct Limb {
    span: Span,
    part: Part,
}

impl Limb {
    fn contains(&self, p: [i32; 3]) -> bool {
        self.span.contains(p)
    }
}

pub struct Tree {
    trunk: i32,
    crowns: Vec<Leaves>,
    /// The trees of a grove also keep their logs here, in the order of `forms::sort`.
    branches: Vec<Limb>,
    roots: Vec<Span>,
    walk: Option<walk::Walk>,
}

/// Turn a path around the trunk in quarter turns.
fn turn(side: i32, along: i32, across: i32) -> [i32; 2] {
    match side % 4 {
        0 => [along, across],
        1 => [-across, along],
        2 => [-along, -across],
        _ => [across, -along],
    }
}

/// Dimensions shared by the trunk and all of its branches.
struct Form {
    height: i32,
    radius: i32,
    rise: i32,
    trunk: i32,
    wide: bool,
    tall: bool,
    count: i32,
    first: i32,
}

impl Form {
    fn new(f: &Feature, seed: u64) -> (Self, Crown) {
        let pick = |i, n| (noise::hash(seed, i, 11, 0) % n as u64) as i32;
        let height = f.height - pick(0, f.height * 2 / 5 + 1).min(f.height - 10);
        let wide = pick(1, 3) == 0;
        let tall = !wide && height >= 16 && pick(6, 2) == 1;
        let radius = (f.radius - pick(2, f.radius / 3 + 1)).max(4);
        let rise = (height / 5).clamp(2, 5);
        let trunk = height - rise - 1;
        let top = Crown {
            center: [0, trunk, 0],
            width: (radius / 2 - i32::from(tall)).max(2),
            depth: (radius / 2 + pick(3, 2) - i32::from(tall)).max(2),
            rise,
        };
        let count = 3 + pick(4, 2) + i32::from(height >= 16);
        let first = pick(5, 4);

        (
            Self {
                height,
                radius,
                rise,
                trunk,
                wide,
                tall,
                count,
                first,
            },
            top,
        )
    }

    fn branch(&self, i: i32, seed: u64, near: bool, mut emit: impl FnMut(Span)) -> Crown {
        let Self {
            height,
            radius,
            rise,
            trunk,
            wide,
            tall,
            count,
            first,
        } = *self;
        let hash = noise::hash(seed, i, 17, 0);
        let roll = |k, n| (noise::hash(hash, k, 0, 0) % n as u64) as i32;
        let side = first + 3 * i;
        let spread = (radius / 3 + roll(1, 2)).clamp(2, 4);
        let length = (radius
            - spread
            - roll(
                2,
                if tall {
                    3
                } else if wide {
                    1
                } else {
                    2
                },
            ))
        .max(2);
        let bend = (1 + roll(3, (length / 2).max(1))) * (2 * roll(4, 2) - 1);
        let first_fork = (height / 3).max(4);
        let fork = first_fork + i * (trunk - first_fork - 1) / count;
        let lift = (2 + roll(5, 3)).min(trunk - fork);
        if near {
            // Climb at the elbows. Each step shares a face with the next.
            let steps = length + bend.abs();
            let mut across: i32 = 0;
            for step in 1..=steps {
                let along = step - across.abs();
                if along > 1 && across != bend && (step % 2 == 1 || along > length) {
                    across += bend.signum();
                }
                emit(Span {
                    at: turn(side, step - across.abs(), across),
                    low: fork + (step - 1) * lift / steps,
                    high: fork + step * lift / steps,
                });
            }
        }
        let [x, z] = turn(side, length, bend);
        let leaf_height = (spread - i32::from(!tall)).max(1).min(rise - 1);
        let width = spread.min(radius - x.abs());
        let depth = spread.min(radius - z.abs());
        Crown {
            center: [x, fork + lift + 1, z],
            width,
            depth,
            rise: leaf_height,
        }
    }
}

impl Tree {
    /// A grove replaces particular species only. Keep every shared species, including
    /// its young, damaged and fallen forms, identical on either side of the boundary.
    pub fn for_profile(f: &Feature, seed: u64, detail: bool, profile: u8) -> Self {
        forms::surface::plan(f, seed, detail, profile).unwrap_or_else(|| Self::new(f, seed, detail))
    }

    /// A crossing needs real central timber. A distant trunk or a passing arm won't do.
    pub fn has_shaft(&self, y: i32) -> bool {
        self.branches
            .iter()
            .any(|limb| limb.part == Part::Shaft && limb.contains([0, y, 0]))
    }

    pub fn new(f: &Feature, seed: u64, near: bool) -> Self {
        if let Some(tree) = forms::plan(f, seed, near) {
            return tree;
        }
        let (form, top) = Form::new(f, seed);
        let mut tree = Self {
            trunk: form.trunk,
            crowns: vec![top.into()],
            branches: vec![],
            walk: None,
            roots: vec![],
        };
        for i in 0..form.count {
            let tuft = form.branch(i, seed, near, |span| {
                let part = Part::Branch;
                tree.branches.push(Limb { span, part });
            });
            tree.crowns.push(tuft.into());
        }
        tree
    }

    /// The passable block of the loose sprays around the crowns of a grove tree. Without it,
    /// or with block 0, their places stay empty. Other trees have no sprays.
    pub fn set_fringe(&mut self, id: u16) {
        for leaves in &mut self.crowns {
            leaves.fringe.block = id;
        }
    }

    /// Only a trunk, with one root straight down below it.
    #[cfg(test)]
    pub fn with_a_taproot(depth: i32) -> Self {
        Self {
            trunk: 7,
            crowns: vec![],
            branches: vec![],
            walk: None,
            roots: vec![Span {
                at: [0, 0],
                low: -depth,
                high: 0,
            }],
        }
    }

    pub fn roots(
        &mut self,
        g: &Generator,
        nearby: &Nearby<'_>,
        f: &Feature,
        [x, y, z]: [i32; 3],
        seed: u64,
        biome: usize,
    ) {
        let plot = Plot {
            g,
            nearby,
            anchor: [x, y, z],
            support: f.support_depth,
            biome,
        };
        let profile = g.settings.biomes[biome]
            .grove
            .as_ref()
            .map_or(0, |grove| grove.profile);
        let landing = |at, previous| plot.landing(at, previous);
        self.roots_on(f, seed, profile, landing);
        let fallen = forms::windfall(f, seed, landing);
        if !fallen.is_empty() {
            self.branches.extend(fallen);
            forms::sort(&mut self.branches);
        }
    }

    fn roots_on(
        &mut self,
        f: &Feature,
        seed: u64,
        profile: u8,
        mut landing: impl FnMut([i32; 2], i32) -> Option<i32>,
    ) {
        // A cypress raises its knees only on real root landings. A rejected step
        // above water or a cave must never leave a detached peg beside the tree.
        let cypress = (profile, f.kind) == forms::surface::CYPRESS && self.has_shaft(4);
        for side in 0..4 {
            let hash = noise::hash(seed, side, 23, 0);
            let Some(hash) = forms::root(f, seed, side, hash) else {
                continue;
            };
            let start = self.roots.len();
            Self::root(
                side,
                hash,
                f.radius.min(REACH),
                f.support_depth,
                &mut landing,
                |span| self.roots.push(span),
            );
            let path = &mut self.roots[start..];
            if cypress && path.len() >= 3 {
                let index = (2 + (hash >> 16 & 1) as usize).min(path.len() - 1);
                path[index].high = (path[index].high + 2).min(SHOULDER);
            }
        }
    }

    /// Keep just the unfinished span. The next landing may raise its elbow,
    /// or a refusal may turn it into the buried tip.
    fn root(
        side: i32,
        hash: u64,
        reach: i32,
        support: i32,
        mut landing: impl FnMut([i32; 2], i32) -> Option<i32>,
        mut emit: impl FnMut(Span),
    ) {
        let length = 3 + (hash % (reach - 2) as u64) as i32;
        let bend = ((hash >> 6) % 3) as i32 - 1;
        let mut previous = -1;
        let mut pending: Option<Span> = None;
        for step in 1..=length {
            let across = if step > length / 2 { bend } else { 0 };
            let at = turn(side, step - across.abs(), across);
            let Some(ground) = landing(at, previous) else {
                break;
            };
            let low = ground + 1;
            let mut high = low.max(previous + 1);
            if let Some(mut last) = pending {
                if step == 2 && length >= 4 {
                    high = high.max(1);
                }
                last.high = last.high.max(low);
                emit(last);
            } else {
                high = high.max(1 + ((hash >> 8) % 2) as i32);
            }
            pending = Some(Span { at, low, high });
            previous = ground;
        }
        if let Some(mut last) = pending {
            let depth = 1 + ((hash >> 10) % BURIAL as u64) as i32;
            last.low = (previous - depth).max(-support);
            emit(last);
        }
    }

    /// Coarse cells keep the same crown and one trunk. Neither roots nor branches
    /// become thick bars across a whole distant cell.
    pub fn grown(&self, f: &Feature, p: [i32; 3], id: u16, cell: i32, ground: i32) -> u16 {
        // Only the ground can give way to a root. Landings always lie above the sea.
        if id != 0 && p[1] > ground {
            return id;
        }
        if cell == 1 && p[1] <= SHOULDER && self.root_at(p) {
            return f.root;
        }
        if id != 0 {
            return id;
        }
        let block = self.canopy(f, p, cell, ground);
        if let Some(walk) = &self.walk
            && block != f.block
            && block != f.root
            && let Some(upper) = walk.block(p)
        {
            return upper;
        }
        block
    }

    fn root_at(&self, p: [i32; 3]) -> bool {
        self.roots.iter().any(|root| root.contains(p))
    }

    fn canopy(&self, f: &Feature, p: [i32; 3], cell: i32, ground: i32) -> u16 {
        if forms::grows(f.kind) {
            return self.form(f, p, cell, ground);
        }
        let [x, y, z] = p;
        let middle = |v: i32| 2 * v > -cell && 2 * v <= cell;
        if middle(x) && middle(z) {
            // The ground and crown at the sampled column can both miss the
            // real trunk. Keep its cap and seat it on the sampled slope.
            if y > ground && y <= self.trunk && ground >= -f.support_depth - 1 {
                return f.block;
            }
            if cell > 1 && y > self.trunk && self.crowns[0].contains([0, y, 0]) {
                return f.accent;
            }
        }
        if y < 0 {
            return 0;
        }
        if cell == 1 && self.branches.iter().any(|branch| branch.contains(p)) {
            return f.branch;
        }
        if self.crowns.iter().any(|c| c.contains(p)) {
            f.accent
        } else {
            0
        }
    }
}

/// The place of one tree, which its roots ask about every column that they come to.
struct Plot<'a, 'b> {
    g: &'a Generator,
    nearby: &'a Nearby<'b>,
    /// The first log.
    anchor: [i32; 3],
    support: i32,
    biome: usize,
}

impl Plot<'_, '_> {
    /// The ground of a column beside the trunk, if a root can go on there from ground at
    /// `previous`. On an island its top is the ground, its brooks are the sea, and the air
    /// below it is as open as a cave.
    fn landing(&self, at: [i32; 2], previous: i32) -> Option<i32> {
        let Self { g, .. } = self;
        let [x, y, z] = self.anchor;
        let [x, z] = [x + at[0], z + at[1]];
        let mut column = g.column(x, z);
        let on_island = g.settings.biomes[self.biome].realm == Realm::Skies;
        let (bottom, top, water) = if on_island {
            let (bottom, top) = column.island?;
            (bottom, top, g.brook_level([x, z])?)
        } else {
            (g.bounds().0, column.height, g.settings.sea_level)
        };
        let bed = Bed {
            ground: top - y,
            sea: water - y,
            same_land: column.has(self.biome)
                || column.stand.is_some_and(|s| s.biome == self.biome),
            exposed: column.exposed && !on_island,
        };
        if !bed.accepts(previous, self.support) {
            return None;
        }
        self.nearby.open([x, z], &mut column);
        bed.landing(|h| y + h < bottom || g.opened([x, y + h, z], top, &column))
    }
}

/// One prospective landing. Heights are relative to the first log.
struct Bed {
    ground: i32,
    sea: i32,
    same_land: bool,
    exposed: bool,
}

impl Bed {
    fn accepts(&self, previous: i32, support: i32) -> bool {
        self.same_land
            && !self.exposed
            && self.ground > self.sea
            && self.ground < SHOULDER
            && self.ground >= 1 - support
            && (self.ground - previous).abs() <= 2
    }

    fn landing(&self, open: impl FnMut(i32) -> bool) -> Option<i32> {
        // Check the footing too. Do not plug a cave or expose a tip in its roof.
        let mut column = self.ground - BURIAL - 1..=self.ground;
        (!column.any(open)).then_some(self.ground)
    }
}

#[cfg(test)]
mod tests;
