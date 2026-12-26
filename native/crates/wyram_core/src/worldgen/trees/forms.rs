//! The seven woods of a grove. Each has its own way of branching, which can be read without
//! its colors. A form names a few waypoints. Paths between them take one step along one axis
//! at a time, and leaves only grow around a place on such a path, so that nothing floats.
use super::{Crown, Feature, Fringe, Leaves, Limb, Part, REACH, Span, Tree, noise, turn};

pub(super) mod surface;

type Point = [i32; 3];

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub(super) enum Wood {
    Oak,
    Birch,
    Hazel,
    Alder,
    Willow,
    Maple,
    Elm,
}

impl Wood {
    pub fn of(kind: u8) -> Option<Self> {
        Some(match kind {
            7 => Self::Oak,
            8 => Self::Birch,
            9 => Self::Hazel,
            10 => Self::Alder,
            11 => Self::Willow,
            12 => Self::Maple,
            13 => Self::Elm,
            _ => return None,
        })
    }

    /// The lowest and highest mature trees of this wood.
    pub fn heights(self) -> [i32; 2] {
        match self {
            Self::Oak => [14, 22],
            Self::Birch => [10, 17],
            Self::Hazel => [3, 6],
            Self::Alder => [9, 15],
            Self::Willow => [8, 14],
            Self::Maple => [12, 19],
            Self::Elm => [16, 24],
        }
    }

    /// How many of eight places around a crown hold a spray.
    fn sprays(self) -> u64 {
        match self {
            Self::Hazel => 4,
            Self::Birch | Self::Willow => 3,
            _ => 2,
        }
    }
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub(super) enum Age {
    Whole,
    Young,
    /// The tree lost a part that its wood is known by, and shows where.
    Broken,
    /// Only the stump stands. See `windfall`.
    Fallen,
}

fn draw(seed: u64, what: i32, n: i32) -> i32 {
    (noise::hash(seed, what, 29, 0) % n.max(1) as u64) as i32
}

pub(super) fn age(wood: Wood, seed: u64) -> Age {
    match draw(seed, -1, 32) {
        0..=3 => Age::Young,
        4..=6 => Age::Broken,
        7 if wood == Wood::Hazel => Age::Broken,
        7 => Age::Fallen,
        _ => Age::Whole,
    }
}

/// The side of the elbow of an oak, the shelves of an alder, the lean of a willow, a wing of
/// a maple and a fallen trunk.
pub(super) fn facing(seed: u64) -> i32 {
    draw(seed, -2, 4)
}

pub fn grows(kind: u8) -> bool {
    Wood::of(kind).is_some()
}

/// How the root on one side grows, as the hash that `Tree::root` reads, or `None` if this
/// wood has no root there.
pub fn root(f: &Feature, seed: u64, side: i32, hash: u64) -> Option<u64> {
    let Some(wood) = Wood::of(f.kind) else {
        return Some(hash);
    };
    let turns = (side - facing(seed)).rem_euclid(4);
    if turns == 0 && age(wood, seed) == Age::Fallen {
        return None;
    }
    let long = |hash: u64| {
        let lengths = (f.radius.min(REACH) - 2) as u64;
        let longest = (0..lengths).map(|low| hash & !63 | low);
        longest.fold(hash, |found, next| {
            if next % lengths == lengths - 1 {
                next
            } else {
                found
            }
        })
    };
    // This bit raises the shoulder of the root.
    let (high, low) = (|hash| hash | 256, |hash| hash & !256);
    let spare = 1 + 2 * draw(seed, -3, 2);
    match wood {
        Wood::Oak => (turns != spare).then(|| high(long(hash))),
        // A birch straddles what it grows on.
        Wood::Birch => (turns % 2 == 1 || hash >> 20 & 3 == 0).then(|| low(hash)),
        Wood::Hazel => (turns != 0).then_some(hash),
        Wood::Alder => Some(long(hash)),
        // It holds on against the lean.
        Wood::Willow => (turns != 0).then(|| long(hash)),
        Wood::Maple => (turns % 2 == 0).then(|| low(hash)),
        Wood::Elm => Some(high(long(hash))),
    }
}

/// A short trunk on the ground beside its stump. Every log rests on a good landing. Where too
/// few follow each other, only the stump stays.
pub fn windfall(
    f: &Feature,
    seed: u64,
    mut landing: impl FnMut([i32; 2], i32) -> Option<i32>,
) -> Vec<Limb> {
    let mut logs: Vec<Limb> = vec![];
    if Wood::of(f.kind).is_none_or(|wood| age(wood, seed) != Age::Fallen) {
        return logs;
    }
    let mut previous = -1;
    for step in 1..=f.radius.min(REACH) {
        let at = turn(facing(seed), step, 0);
        let ground = landing(at, previous).filter(|ground| (ground - previous).abs() <= 1);
        let Some(ground) = ground else {
            break;
        };
        let low = ground + 1;
        if let Some(last) = logs.last_mut() {
            last.span.high = last.span.high.max(low);
        }
        let high = low.max(previous + 1);
        logs.push(Limb {
            span: Span { at, low, high },
            part: Part::Arm,
        });
        previous = ground;
    }
    if logs.len() < 3 {
        logs.clear();
    }
    logs
}

/// `Tree::form` looks for limbs in this order.
pub fn sort(limbs: &mut [Limb]) {
    limbs.sort_unstable_by_key(|limb| (limb.span.at, limb.span.low));
}

pub fn plan(f: &Feature, seed: u64, near: bool) -> Option<Tree> {
    let wood = Wood::of(f.kind)?;
    let plan = Plan::new(f, wood, age(wood, seed), seed, near);
    Some(plan.finish(match wood {
        Wood::Oak => Plan::oak,
        Wood::Birch => Plan::birch,
        Wood::Hazel => Plan::hazel,
        Wood::Alder => Plan::alder,
        Wood::Willow => Plan::willow,
        Wood::Maple => Plan::maple,
        Wood::Elm => Plan::elm,
    }))
}

struct Plan {
    seed: u64,
    age: Age,
    near: bool,
    side: i32,
    height: i32,
    radius: i32,
    tree: Tree,
}

impl Plan {
    fn new(f: &Feature, wood: Wood, age: Age, seed: u64, near: bool) -> Self {
        let [low, high] = wood.heights();
        let mature = f.height - draw(seed, -4, f.height * (high - low) / high + 1);
        // Leave room for the sprays, unless the crown is small anyway.
        let radius = f.radius - i32::from(f.radius >= 6);
        let (height, radius) = match age {
            Age::Whole | Age::Broken => (mature.max(3), radius),
            Age::Young if wood == Wood::Hazel => (mature.clamp(3, 4), radius),
            Age::Young => {
                let height = f.height * (9 + draw(seed, -5, 4)) / 24;
                (height.max(5), (radius * 2 / 3).max(3))
            }
            Age::Fallen => (5, 3),
        };
        Self::at_size(age, seed, near, height, radius)
    }

    fn at_size(age: Age, seed: u64, near: bool, height: i32, radius: i32) -> Self {
        Self {
            seed,
            age,
            near,
            side: facing(seed),
            height,
            radius,
            tree: Tree {
                trunk: 0,
                crowns: vec![],
                branches: vec![],
                roots: vec![],
                walk: None,
            },
        }
    }

    fn finish(mut self, grow: fn(&mut Plan)) -> Tree {
        self.put(Part::Shaft, [0; 3]);
        if self.age == Age::Fallen {
            self.stump();
        } else {
            grow(&mut self);
        }
        sort(&mut self.tree.branches);
        self.tree
    }

    fn pick(&self, what: i32, n: i32) -> i32 {
        draw(self.seed, what, n)
    }

    /// A place `along` the main side of the tree and `across` it, inside its box.
    fn at(&self, along: i32, across: i32, y: i32) -> Point {
        self.beside(0, along, across, y)
    }

    fn beside(&self, turns: i32, along: i32, across: i32, y: i32) -> Point {
        let edge = self.radius - 1;
        let [x, z] = turn(self.side + turns, along, across).map(|v| v.clamp(-edge, edge));
        [x, y.clamp(0, self.height - 1), z]
    }

    /// The shaft at a height, or its top.
    fn trunk(&self, y: i32) -> Point {
        let shafts = self.tree.branches.iter();
        let mut found = [0; 3];
        for Limb { span, .. } in shafts.filter(|limb| limb.part == Part::Shaft) {
            let [x, z] = span.at;
            if span.low <= y {
                found = [x, y.min(span.high), z];
            }
        }
        found
    }

    fn put(&mut self, part: Part, [x, y, z]: Point) {
        if let Some(last) = self.tree.branches.last_mut()
            && last.part == part
            && last.span.at == [x, z]
        {
            if y == last.span.high + 1 {
                last.span.high = y;
                return;
            }
            if y == last.span.low - 1 {
                last.span.low = y;
                return;
            }
        }
        let span = Span {
            at: [x, z],
            low: y,
            high: y,
        };
        self.tree.branches.push(Limb { span, part });
    }

    /// Wood from one place, which already holds some, to another. Each step shares a face
    /// with the next. Distant trees leave out thin wood.
    fn grow(&mut self, part: Part, from: Point, to: Point) -> Point {
        if matches!(part, Part::Branch | Part::AerialRoot) && !self.near {
            return to;
        }
        let way: Point = std::array::from_fn(|i| to[i] - from[i]);
        let mut at = from;
        let mut done = [0; 3];
        while at != to {
            // Along the axis that is the furthest behind.
            let ahead = |i: usize, j: usize| (2 * done[i] + 1) * way[j].abs();
            let axis = (0..3)
                .filter(|&i| at[i] != to[i])
                .min_by(|&i, &j| ahead(i, j).cmp(&ahead(j, i)));
            let Some(axis) = axis else { break };
            done[axis] += 1;
            at[axis] += way[axis].signum();
            self.put(part, at);
        }
        to
    }

    /// Dense leaves around a place, `width` along a side and `depth` across it.
    fn leaves(&mut self, turns: i32, center: Point, [width, rise, depth]: [i32; 3]) {
        let [x, y, z] = center;
        let [width, depth] = if (self.side + turns) % 2 == 0 {
            [width, depth]
        } else {
            [depth, width]
        };
        self.tree.crowns.push(Leaves {
            crown: Crown {
                center,
                width: width.min(self.radius - x.abs()),
                depth: depth.min(self.radius - z.abs()),
                rise: rise.min(self.height - 1 - y),
            },
            fringe: Fringe {
                block: 0,
                seed: self.seed,
            },
        });
    }

    /// What a fallen tree leaves, sometimes with a new shoot.
    fn stump(&mut self) {
        let top = 1 + self.pick(0, 2);
        self.grow(Part::Shaft, [0; 3], [0, top, 0]);
        self.tree.trunk = top;
        if self.pick(1, 2) == 0 {
            self.leaves(0, [0, top + 1, 0], [1, 0, 1]);
        }
    }

    /// One long, low elbow that turns up into a lobe of its own, with sky between it and the
    /// broad lobes above.
    fn oak(&mut self) {
        let (h, r) = (self.height, self.radius);
        let fork = (h * 5 / 18).max(3).min(h - 2);
        let rise = (h / 5).clamp(1, 3);
        let crest = h - 1 - rise;
        let away = if h >= 12 { -1 - self.pick(1, 2) } else { 0 };
        // A break takes either the top or the elbow.
        let broken = self.age == Age::Broken;
        let torn = broken && self.pick(2, 2) == 0;
        let waist = [0, (fork + crest) / 2, 0];
        let mut top = self.grow(Part::Shaft, [0; 3], waist);
        if torn || !broken {
            top = self.grow(Part::Shaft, waist, self.at(away, 0, crest));
            self.leaves(0, top, [r / 2 + 1, rise, r / 2 + 1]);
        }
        self.tree.trunk = top[1];

        let elbow = self.trunk(fork);
        if torn {
            self.grow(Part::Arm, elbow, self.at(1 + self.pick(3, 2), 0, fork));
        } else {
            // A crowded oak turns up sooner.
            let crowded = self.pick(4, 3) == 0;
            let reach = if crowded { (r - 2) * 2 / 3 } else { r - 2 }.max(2);
            let bend = self.pick(5, 3) - 1;
            let bent = self.at(reach, bend, fork + self.pick(6, 2));
            self.grow(Part::Arm, elbow, bent);
            let lift = (h / 6).clamp(1, 3);
            let tip = self.grow(Part::Branch, bent, self.at(reach, bend, fork + 1 + lift));
            self.leaves(0, tip, [3, (h / 7).clamp(1, 2), 3]);
        }

        for turns in 1..4 {
            let roll = |what| self.pick(10 * turns + what, 2);
            let low = (crest - 2 - self.pick(10 * turns, 3)).max(fork + 1);
            let from = self.trunk(low);
            let bend = roll(1) * 2 - 1;
            let tip = self.beside(turns, r - 3 - roll(2), bend, from[1] + 1 + roll(3));
            let spread = [3 + roll(4), (h / 7).clamp(1, 2), 4];
            let tip = self.grow(Part::Branch, from, tip);
            self.leaves(turns, tip, spread);
        }
    }

    /// A bright shaft with a slight change of direction at each fork, and small crowns that
    /// take turns around it.
    fn birch(&mut self) {
        let h = self.height;
        let rise = if h >= 12 { 2 } else { 1 };
        let crest = h - 1 - rise;
        let first = (h * 2 / 7).max(3);
        let mut forks = vec![];
        // A short one keeps its crowns closer together.
        let apart = if crest - first < 6 { 2 } else { 3 };
        let (mut top, mut aside) = ([0; 3], 0);
        for (i, y) in (first..crest - 1).step_by(apart).enumerate() {
            let i = i as i32;
            forks.push((i, self.grow(Part::Shaft, top, self.at(0, aside, y))));
            top = self.at(0, aside, y);
            if i > 0 && self.pick(10 * i, 3) > 0 {
                aside = 1 - aside;
                let next = self.at(0, aside, y);
                top = self.grow(Part::Shaft, top, next);
            }
        }
        let top = self.grow(Part::Shaft, top, self.at(0, aside, crest));
        self.tree.trunk = crest;
        self.leaves(0, top, [2, rise, 2]);
        for (i, from) in forks {
            // The wind takes the lower forks and leaves their stubs.
            let torn = self.age == Age::Broken && i < 2;
            let turns = [0, 2, 1, 3][i as usize % 4];
            let reach = if torn {
                1
            } else {
                2 + self.pick(10 * i + 1, 2)
            };
            let out = turn(self.side + turns, reach, 0);
            let edge = self.radius - 1;
            let tip = [
                (from[0] + out[0]).clamp(-edge, edge),
                from[1] + i32::from(!torn),
                (from[2] + out[1]).clamp(-edge, edge),
            ];
            let tip = self.grow(Part::Branch, from, tip);
            if !torn {
                self.leaves(turns, tip, [2, 1, 1 + self.pick(10 * i + 2, 2)]);
            }
        }
    }

    /// Several canes that lean out from one woody base, with a small roof on each.
    fn hazel(&mut self) {
        const AROUND: [[i32; 2]; 8] = [
            [1, 0],
            [1, 1],
            [0, 1],
            [-1, 1],
            [-1, 0],
            [-1, -1],
            [0, -1],
            [1, -1],
        ];
        let rise = i32::from(self.height >= 4);
        let crest = self.height - 1 - rise;
        let count = match self.age {
            Age::Young => 3,
            _ => 3 + self.pick(1, 5),
        };
        self.grow(Part::Shaft, [0; 3], [0, 1, 0]);
        self.tree.trunk = 1;
        for i in 0..count {
            let [along, across] = AROUND[(self.pick(2, 8) + i * 8 / count) as usize % 8];
            let foot = self.grow(Part::Arm, [0; 3], self.at(along, across, 0));
            let part = if i % 3 == 0 { Part::Arm } else { Part::Branch };
            if self.age == Age::Broken && i > count / 2 {
                self.grow(part, foot, [foot[0], 1, foot[2]]);
                continue;
            }
            let low = if i == 0 { 0 } else { self.pick(10 * i + 3, 2) };
            let spread = 3 - along.abs() * across.abs();
            let y = (crest - low).max(2.min(crest));
            // Even the heaviest cane ends in thin wood.
            let bent = [foot[0], (y - 1).max(1), foot[2]];
            let bent = self.grow(part, foot, bent);
            let tip = self.at(along * spread, across * spread, y);
            let tip = self.grow(Part::Branch, bent, tip);
            let wide = 1 + self.pick(10 * i + 4, 2);
            self.leaves(0, tip, [wide, rise, wide]);
        }
    }

    /// Flat shelves above each other, with daylight between them. On a long-exposed edge they
    /// all reach over the same side.
    fn alder(&mut self) {
        let (h, r) = (self.height, self.radius);
        let top = h - 3;
        let first = (h / 4).max(3).min(top);
        let count = if h >= 11 { 3 } else { 2 };
        let exposed = self.pick(1, 2) == 0;
        let trunk = self.grow(Part::Shaft, [0; 3], [0, top, 0]);
        self.tree.trunk = top;
        let near = r / 2;
        let shelf = |plan: &mut Self, turns, [x, y, z]: Point, wide: i32| {
            plan.leaves(turns, [x, y + 1, z], [wide, 0, 3]);
            plan.leaves(turns, [x, y + 2, z], [wide - 1, 0, 2]);
        };
        for i in 0..count - 1 {
            let y = first + i * (top - first) / (count - 1);
            let bend = self.pick(10 * i + 2, 3) - 1;
            for turns in [0, 2] {
                let from = [0, y, 0];
                if self.age == Age::Broken && i == count - 2 {
                    self.grow(Part::Branch, from, self.beside(turns, 2, 0, y));
                } else if turns == 0 || !exposed {
                    let tip = self.beside(turns, near, bend, y);
                    let tip = self.grow(Part::Branch, from, tip);
                    shelf(self, turns, tip, r - near);
                }
            }
        }
        if exposed {
            let tip = self.grow(Part::Branch, trunk, self.at(1, 0, top));
            shelf(self, 0, tip, r - 1);
        } else {
            shelf(self, 0, trunk, r - 1);
        }
    }

    /// A short, tilted trunk and a few sweeping arms. A curtain hangs from the outer tips of
    /// all but one of them, which leaves a way in.
    fn willow(&mut self) {
        let (h, r) = (self.height, self.radius);
        let rise = if h >= 8 { 2 } else { 1 };
        let crest = h - 1 - rise;
        let fork = (h * 3 / 11).max(2).min(crest);
        let lean = (r / 3).max(1);
        let low = self.grow(Part::Shaft, [0; 3], self.at(0, 0, fork - 1));
        let bent = self.grow(Part::Shaft, low, self.at(lean, 0, fork + 1));
        let top = self.grow(Part::Shaft, bent, self.at(lean, 0, crest));
        self.tree.trunk = crest;
        self.leaves(0, top, [3, rise, 3]);

        let gap = self.pick(1, 4);
        let sheltered = self.pick(2, 3) > 0;
        for i in 0..4 {
            let sway = self.pick(10 * i + 3, 3) - 1;
            let y = (crest - 1 - self.pick(10 * i + 4, 2)).max((rise + 3).min(crest));
            let from = self.trunk((fork + 1 + i % 2).min(crest));
            let far = r - 2;
            let [along, across] =
                [[far, sway], [lean, far], [lean - far, sway], [lean, -far]][i as usize];
            if self.age == Age::Broken && i == 1 + 2 * self.pick(3, 2) {
                self.grow(Part::Arm, from, self.at(lean, across.signum(), from[1]));
                continue;
            }
            let half = self.at((along + lean) / 2, across / 2, (y + 1).min(crest));
            let half = self.grow(Part::Branch, from, half);
            let tip = self.grow(Part::Branch, half, self.at(along, across, y));
            self.leaves(0, tip, [2, rise, 2]);
            if i != gap {
                let out = [tip[0] - from[0], tip[2] - from[2]];
                self.curtain(out, sheltered);
            }
        }
    }

    /// Strands below the outer half of the last crown. Each hangs from a dense leaf.
    fn curtain(&mut self, out: [i32; 2], sheltered: bool) {
        let Some(leaves) = self.tree.crowns.last().filter(|_| self.near) else {
            return;
        };
        let Crown {
            center: [x, y, z],
            width,
            depth,
            rise,
        } = leaves.crown;
        let mut strands = vec![];
        for dz in -depth..=depth {
            for dx in -width..=width {
                let at = [x + dx, z + dz];
                let hash = noise::hash(self.seed, at[0], 31, at[1]);
                if dx * out[0] + dz * out[1] <= 0 || hash.is_multiple_of(3) {
                    continue;
                }
                let bottom = (y - rise..=y).find(|&y| leaves.contains([at[0], y, at[1]]));
                let Some(high) = bottom.map(|y| y - 1) else {
                    continue;
                };
                let some = (hash >> 8) as i32 & 1;
                let low = if sheltered { 1 + some } else { high - some };
                let span = Span {
                    at,
                    low: low.max(1),
                    high,
                };
                if span.low <= high {
                    strands.push(Limb {
                        span,
                        part: Part::Spray,
                    });
                }
            }
        }
        self.tree.branches.extend(strands);
    }

    /// Two arms that part at one height and open a deep notch between two wings.
    fn maple(&mut self) {
        let (h, r) = (self.height, self.radius);
        let fork = (h / 4).max(3).min(h - 3);
        let rise = (h / 5).clamp(1, 3);
        let crest = h - 1 - rise;
        let from = self.grow(Part::Shaft, [0; 3], [0, fork, 0]);
        let half = (fork + crest) / 2 + 1;
        self.tree.trunk = half.min(crest);
        // Neighbors take the light of one arm.
        let shaded = self.pick(1, 3) == 0 && h >= 12;
        for turns in [0, 2] {
            let lost = turns == 2;
            if lost && self.age == Age::Broken {
                self.grow(Part::Arm, from, self.beside(turns, 2, 0, fork + 1));
                continue;
            }
            let short = i32::from(lost && shaded);
            let bent = self.beside(turns, (r / 2).max(2), 0, half.min(crest));
            let bent = self.grow(Part::Arm, from, bent);
            let low = (h / 7).clamp(0, 2);
            self.leaves(turns, bent, [(r / 2 - 1).max(1), low, 3]);
            let tip = self.beside(turns, r - 2 - short, 0, crest - 2 * short);
            let tip = self.grow(Part::Branch, bent, tip);
            self.leaves(turns, tip, [2, rise, 3 + self.pick(2, 2)]);
            // Small forks also come in facing pairs.
            if r >= 5 && h >= 12 {
                for across in [3 - r, r - 3] {
                    let twig = self.beside(turns, r / 2, across, bent[1] + 1);
                    let twig = self.grow(Part::Branch, bent, twig);
                    self.leaves(turns, twig, [2, 1, 2]);
                }
            }
        }
    }

    /// A clear, narrow shaft whose limbs sweep up and out into a high vase, open in its
    /// middle.
    fn elm(&mut self) {
        let (h, r) = (self.height, self.radius);
        let fork = (h * 7 / 20).max(3).min(h - 3);
        let rise = if h >= 10 { 2 } else { 1 };
        let crest = h - 1 - rise;
        let from = self.grow(Part::Shaft, [0; 3], [0, fork, 0]);
        let inner = (crest - 3).max(fork + 1).min(crest);
        self.tree.trunk = inner;
        for turns in 0..4 {
            let foot = self.beside(turns, 1, 0, fork);
            let foot = self.grow(Part::Arm, from, foot);
            // A split crown still has its waist.
            if self.age == Age::Broken && (turns == 1 || turns == 2) {
                self.grow(Part::Arm, foot, self.beside(turns, 1, 0, fork + turns));
                continue;
            }
            let low = if turns == 0 {
                0
            } else {
                self.pick(10 * turns, 3).min(crest - inner)
            };
            let bend = self.pick(10 * turns + 1, 3) - 1;
            let steep = self.beside(turns, 1, 0, fork + (inner - fork) / 4);
            let steep = self.grow(Part::Arm, foot, steep);
            let bent = self.beside(turns, (r / 2).max(2), bend, inner);
            let bent = self.grow(Part::Arm, steep, bent);
            if h >= 14 {
                self.leaves(turns, bent, [1, 1, 2]);
            }
            let tip = self.beside(turns, r - 2, 2 * bend, crest - low);
            let tip = self.grow(Part::Branch, bent, tip);
            self.leaves(turns, tip, [2, rise, 3 + self.pick(10 * turns + 2, 2)]);
        }
    }
}

impl Leaves {
    /// Whether a place just outside the crown touches its side or its bottom. The top stays
    /// firm underfoot.
    fn borders(&self, p: Point) -> bool {
        let Crown {
            center,
            width,
            depth,
            rise,
        } = self.crown;
        let [x, y, z] = std::array::from_fn(|i| p[i] - center[i]);
        if x.abs() > width + 1 || z.abs() > depth + 1 || y > rise || y < -rise - 1 {
            return false;
        }
        // Crowns only get wider toward their middle, so no other neighbor can be inside.
        [
            [x.signum(), 0, 0],
            [0, y.signum().min(0), 0],
            [0, 0, z.signum()],
        ]
        .into_iter()
        .any(|step| step != [0; 3] && self.contains(std::array::from_fn(|i| p[i] - step[i])))
    }
}

impl Tree {
    /// The limbs in a cell around a place. It is one block wide nearby.
    fn limbs(&self, [x, z]: [i32; 2], cell: i32) -> impl Iterator<Item = &Limb> {
        let within = move |v: i32, at: i32| 2 * (v - at) > -cell && 2 * (v - at) <= cell;
        let after = move |limb: &Limb| 2 * (x - limb.span.at[0]) > cell;
        let first = self.branches.partition_point(after);
        self.branches[first..]
            .iter()
            .take_while(move |limb| within(x, limb.span.at[0]))
            .filter(move |limb| within(z, limb.span.at[1]))
    }

    /// `canopy` for the trees of a grove. Distant cells show the same dense crowns. Those of
    /// 2 and 4 blocks also follow the bends of the logs. Wider ones only get a straight trunk
    /// up into the crown, since a bend would become a wall.
    pub(super) fn form(&self, f: &Feature, p: Point, cell: i32, ground: i32) -> u16 {
        let [x, y, z] = p;
        if x.abs() > f.radius || z.abs() > f.radius || y >= f.height {
            return 0;
        }
        let middle = |v: i32| 2 * v > -cell && 2 * v <= cell;
        let trunk = cell > 1 && middle(x) && middle(z);
        // A sample beside a cliff may be far below the foot.
        let reached = ground >= -f.support_depth - 1;
        let mut spray = false;
        if cell > 4 {
            if trunk && reached && y > ground && y <= self.trunk {
                return f.block;
            }
        } else if cell == 1 || reached {
            let mut branch = false;
            for Limb { span, part } in self.limbs([x, z], cell) {
                let logs = matches!(part, Part::Shaft | Part::Arm);
                // A foot, stool or hanging pillar can reach down to nearby ground.
                let seat = (logs || *part == Part::AerialRoot)
                    && span.low <= 0
                    && reached
                    && y > ground
                    && y < span.low;
                if !seat && !(span.low..=span.high).contains(&y) {
                    continue;
                }
                match part {
                    Part::Shaft | Part::Arm => return f.block,
                    Part::Branch => branch |= cell == 1,
                    Part::AerialRoot if cell == 1 && y > ground => return f.root,
                    Part::AerialRoot => {}
                    Part::Spray => spray |= cell == 1,
                }
            }
            if branch {
                return f.branch;
            }
        }
        if y < 0 {
            return 0;
        }
        // The sample can miss a crown right above the trunk.
        let inside = |c: &Leaves| c.contains(p) || (trunk && c.contains([0, y, 0]));
        if self.crowns.iter().any(inside) {
            return f.accent;
        }
        let Some(Fringe { block, seed }) = self.crowns.first().map(|c| c.fringe) else {
            return 0;
        };
        if cell > 1 || block == 0 {
            return 0;
        }
        let share = Wood::of(f.kind).map_or(0, Wood::sprays);
        let loose = || noise::hash(seed, x, y, z) % 8 < share;
        if spray || (loose() && self.crowns.iter().any(|c| c.borders(p))) {
            block
        } else {
            0
        }
    }
}
