use super::{
    Column, Feature, Generator, Realm,
    caverns::Nearby,
    distant::misses,
    groves, kelp, noise, structures,
    trees::{self, Tree},
    waterfalls,
};
pub struct Instance<'a> {
    pub anchor: [i32; 3],
    pub feature: &'a Feature,
    pub realm: Realm,
    pub sea_level: i32,
    pub tree: Option<Box<Tree>>,
    pub kelp: Option<Box<kelp::Plant>>,
    pub lantern: u16,
    /// Seed and local bedrock sampled once for the entire outcrop.
    pub outcrop: Option<(u64, super::formations::Form)>,
    /// The brook that a waterfall belongs to.
    pub water: Option<waterfalls::Water>,
}
/// Features fill air, ocean plants also water, and roots the upper layers of ground.
pub fn may_grow(id: u16, p: [i32; 3], column: &Column) -> bool {
    id == 0
        || (p[1] > column.height && column.sea == Some(id))
        || (column.height - trees::BURIAL..=column.height).contains(&p[1])
        || column
            .island
            .is_some_and(|(_, top)| (top - trees::BURIAL..=top).contains(&p[1]))
}
/// The block at a place after features have grown there. The first of them wins.
pub fn grow<'a>(
    features: impl IntoIterator<Item = &'a Instance<'a>>,
    id: u16,
    p: [i32; 3],
    column: &Column,
) -> u16 {
    let grown = |f: &Instance<'_>| Some(f.grown(id, p, column, 1)).filter(|new| *new != id);
    features.into_iter().find_map(grown).unwrap_or(id)
}
fn heights(f: &Feature, anchor: i32) -> [i32; 2] {
    if f.hangs {
        [anchor - f.height + 1, anchor]
    } else {
        [anchor - f.support_depth, anchor + f.height - 1]
    }
}
impl Instance<'_> {
    pub fn in_water(&self) -> bool {
        self.realm == Realm::Ocean
    }
    /// The block that replaces `id` in a cell with `p` in its middle. Features stay in
    /// their realm: those of the ocean below its surface, those of the underworld below
    /// its roof.
    pub fn grown(&self, id: u16, p: [i32; 3], column: &Column, cell: i32) -> u16 {
        if let Some(tree) = &self.tree {
            if !self.touches(p, p) {
                return id;
            }
            let offset = std::array::from_fn(|i| p[i] - self.anchor[i]);
            // Beside its island a cell shows the trunk down to the foot.
            let (bottom, ground) = match self.realm {
                Realm::Skies => column
                    .island
                    .unwrap_or((self.anchor[1], self.anchor[1] - 1)),
                _ => (i32::MIN, column.height),
            };
            // The land and the sea below an island are not its ground.
            if id != 0 && p[1] < bottom {
                return id;
            }
            let grown = tree.grown(self.feature, offset, id, cell, ground - self.anchor[1]);
            if self.lantern != 0 && grown == self.feature.block && id == 0 {
                return self.lantern;
            }
            return grown;
        }
        let here = match self.realm {
            Realm::Ocean => {
                let in_sea = p[1] > column.height && p[1] <= self.sea_level;
                in_sea && column.sea.is_some_and(|water| id == 0 || id == water)
            }
            Realm::Underworld => id == 0 && column.underworld.is_some_and(|(roof, _)| p[1] <= roof),
            Realm::Surface | Realm::Skies => id == 0,
        };
        if !here {
            return id;
        }
        match self.sampled_block(p, column, cell) {
            0 => id,
            new => new,
        }
    }
    /// Whether any block of the feature can lie between two corners.
    pub fn touches(&self, min: [i32; 3], max: [i32; 3]) -> bool {
        let f = self.feature;
        let beside =
            |i: usize| self.anchor[i] + f.radius >= min[i] && self.anchor[i] - f.radius <= max[i];
        beside(0) && beside(2) && self.heights()[0] <= max[1] && self.heights()[1] >= min[1]
    }
    /// The lowest and highest place that it can reach.
    pub fn heights(&self) -> [i32; 2] {
        heights(self.feature, self.anchor[1])
    }
    /// The block that stands for a cell with `p` in its middle. A tree that shows its
    /// crown always shows its trunk, even if the trunk lies between two samples.
    pub fn sampled_block(&self, p: [i32; 3], column: &Column, cell: i32) -> u16 {
        let [x, y, z] = std::array::from_fn(|i| p[i] - self.anchor[i]);
        if let Some(water) = &self.water {
            let f = self.feature;
            let near = y >= 0 && y < f.height && x.abs() <= f.radius && z.abs() <= f.radius;
            return if near {
                water.block(f, p, column, cell)
            } else {
                0
            };
        }
        if self.feature.hangs {
            return self.shape([x, -y, z], cell);
        }
        if let Some(plant) = &self.kelp {
            return plant.block(self.feature, [x, y, z]);
        }
        let base = self.shape([x, 0, z], cell);
        if base > 0 && self.feature.support_depth > 0 {
            let ground = match self.realm {
                Realm::Surface | Realm::Ocean => Some(column.height),
                Realm::Skies => column.island.map(|(_, top)| top),
                Realm::Underworld => None,
            };
            let Some(ground) = ground else {
                return 0;
            };
            // Trim unsupported footprint columns at cliffs instead of leaving floating bases.
            if self.anchor[1] - ground - 1 > self.feature.support_depth {
                return 0;
            }
            if y < 0 && y >= -self.feature.support_depth && p[1] > ground {
                return base;
            }
        }
        self.shape([x, y, z], cell)
    }
    /// The block at an offset from the anchor, wherever the ground is.
    pub fn shape(&self, offset: [i32; 3], cell: i32) -> u16 {
        let [x, y, z] = offset;
        let f = self.feature;
        if y < 0 || y >= f.height || x.abs() > f.radius || z.abs() > f.radius {
            return 0;
        }
        if let Some((seed, form)) = self.outcrop {
            if matches!(form, super::formations::Form::Cactus) {
                return if x.abs() <= 2 && z.abs() <= 2 && self.cactus(offset, cell) > 0 {
                    f.accent
                } else {
                    0
                };
            }
            return form.block(f, seed, offset, cell);
        }
        let r = f64::from(f.radius);
        let h = f64::from(f.height);
        let d = f64::from(x * x + z * z);
        // One cell holds the middle of the trunk.
        let middle = |v: i32| v * 2 > -cell && v * 2 <= cell;
        let trunk = (x.abs() <= 1 && z.abs() <= 1) || (middle(x) && middle(z) && d <= r * r);
        match f.kind {
            0 if trunk && y < f.height - f.height / 4 => f.block,
            0 if y >= f.height / 2
                && d / r.powi(2) + (f64::from(y) - h * 0.72).powi(2) / (h * 0.3).powi(2) <= 1.0 =>
            {
                f.accent
            }
            1 if d / r.powi(2) + (f64::from(y) / h).powi(2) <= 1.0 => f.block,
            2 if f64::from(x.abs() + z.abs()) <= r * (1.0 - f64::from(y) / h) => {
                if (x + z).rem_euclid(3) == 0 {
                    f.accent
                } else {
                    f.block
                }
            }
            3 => self.cactus(offset, cell),
            4 => self.cluster([x, y, z]),
            _ => 0,
        }
    }
    /// Slender shards that lean out from one place, the tallest in the middle.
    fn cluster(&self, [x, y, z]: [i32; 3]) -> u16 {
        // Where the tips of the others point, spread around the middle.
        const TIPS: [[f64; 2]; 5] = [
            [1.0, 0.15],
            [0.35, 0.95],
            [-0.8, 0.6],
            [-0.75, -0.65],
            [0.4, -0.9],
        ];
        let f = self.feature;
        let [ax, ay, az] = self.anchor;
        let hash = noise::hash(f.salt ^ 0x0053_4841_5244, ax, ay, az);
        let turned = |side: i32, v: f64| if hash >> side & 1 == 0 { v } else { -v };
        let (radius, height) = (f64::from(f.radius), f64::from(f.height));
        let shard = |i: usize| {
            let share = |what| noise::unit(noise::hash(hash, i as i32, what, 0));
            let (tip, long, wide) = match i.checked_sub(1) {
                None => ([0.5 - share(1), 0.5 - share(2)], 1.0, 0.26),
                Some(i) => (TIPS[i], 0.35 + 0.4 * share(1), 0.13 + 0.09 * share(2)),
            };
            let long = height * long;
            // Leaning further or thinner than this, a shard would break into pieces.
            let lean = (radius - 1.0).min(long * 0.5);
            let tip = [turned(0, tip[0]) * lean, turned(1, tip[1]) * lean];
            let within = |rise: f64| {
                let up = (f64::from(y) + rise) / long;
                let wide = (radius * wide * ((1.0 - up) * 2.0).min(1.0)).max(0.8);
                let dx = (f64::from(x) - tip[0] * up).abs();
                let dz = (f64::from(z) - tip[1] * up).abs();
                up <= 1.0 && dx.max(dz) + dx.min(dz) * 0.4 <= wide
            };
            // All that it passes on its way through this layer.
            let inside = [0.0, 0.5, 1.0].into_iter().any(within);
            inside.then_some(if f64::from(y) > long * 0.6 {
                f.accent
            } else {
                f.block
            })
        };
        (0..=TIPS.len()).find_map(shard).unwrap_or(0)
    }

    /// One ribbed stem. Taller plants turn one or two elbows up toward the sun.
    fn cactus(&self, [x, y, z]: [i32; 3], cell: i32) -> u16 {
        let f = self.feature;
        let [ax, ay, az] = self.anchor;
        let shape = noise::hash(f.salt, ax, ay, az);
        let height = f.height - (shape % (f.height as u64 / 2 + 1)) as i32;
        if x == 0 && z == 0 {
            return match height - y {
                1 => f.accent,
                2.. => f.block,
                _ => 0,
            };
        }
        // A coarse sample cannot show a thin arm without its stem.
        if cell > 1 || height < 5 || f.radius < 2 {
            return 0;
        }
        let (along, across) = if shape & 256 == 0 { (x, z) } else { (z, x) };
        let first = (along < 0) == (shape & 512 == 0);
        if across != 0 || (!first && (height < 6 || shape & 1024 == 0)) {
            return 0;
        }
        let elbow = if first { height / 3 } else { height / 2 };
        let tip = height - if first { 2 } else { 1 };
        if y == elbow
            || (along.abs() == if f.kind == 1 { 2 } else { f.radius } && (elbow..=tip).contains(&y))
        {
            if y == tip { f.accent } else { f.block }
        } else {
            0
        }
    }
}
pub fn instances<'a>(
    g: &'a Generator,
    min: [i32; 3],
    max: [i32; 3],
    nearby: &Nearby<'_>,
) -> Vec<Instance<'a>> {
    instances_where(g, min, max, nearby, 1, |_| true)
}
/// The features of some realms that can reach between two corners.
pub fn instances_where<'a>(
    g: &'a Generator,
    min: [i32; 3],
    max: [i32; 3],
    nearby: &Nearby<'_>,
    cell: i32,
    wanted: impl Fn(Realm) -> bool,
) -> Vec<Instance<'a>> {
    let mut out = vec![];
    // Groves share anchor candidates. Only evaluate the climate and
    // ground once when several profiles visit the same planting square.
    let shared = g.realms[Realm::Surface as usize].len() > 1;
    let regional = shared && wanted(Realm::Surface) && g.region_ids().is_some();
    let clearings = if regional {
        structures::clearings(g, min, max)
    } else {
        vec![]
    };
    let mut anchors = std::collections::HashMap::new();
    for (biome, b) in g.settings.biomes.iter().enumerate() {
        if !wanted(b.realm) {
            continue;
        }
        // What grows only in sealed caverns comes first, so that nothing smaller hides it.
        let sealed = b.rooms.as_ref().and_then(|rooms| rooms.sealed.as_ref());
        let sealed = sealed.filter(|_| nearby.has_sealed());
        let sealed = sealed.into_iter().flat_map(|s| &s.features);
        let all = sealed.map(|f| (f, true));
        let all = all.chain(b.features.iter().map(|f| (f, false)));
        let grids = all
            .filter(|(f, _)| {
                f.kind == groves::SPREADING || (f.kind < groves::SPREADING && f.density > 0.0)
            })
            .flat_map(|(f, sealed)| {
                // Forests get a second draw near the corner between four planting
                // squares. The original tree, its shape and the open families keep
                // their original draws. Only the original row can carry a fig walk.
                let infill = regional
                    && f.kind == groves::SPREADING
                    && f.spacing >= 17
                    && b.grove.as_ref().is_some_and(|g| g.infill());
                std::iter::once((f, sealed, false)).chain(infill.then_some((f, sealed, true)))
            });
        for (f, only_sealed, infill) in grids {
            // Both parts of kelp are submerged. Distant runs keep the water.
            if f.kind == kelp::KIND && (cell > 1 || min[1] > g.settings.sea_level) {
                continue;
            }
            if f.kind == waterfalls::KIND {
                waterfalls::instances(g, biome, f, min, max, &mut out);
                continue;
            }
            let s = f.spacing;
            let reach = groves::radius(b, f);
            let pad = reach + i32::from(infill);
            for gz in (min[2] - pad).div_euclid(s)..=(max[2] + pad).div_euclid(s) {
                for gx in (min[0] - pad).div_euclid(s)..=(max[0] + pad).div_euclid(s) {
                    let hash = noise::hash(g.seed ^ f.salt, gx, i32::from(infill), gz);
                    // Each floor of the caves draws for itself.
                    let in_caves = b.realm == Realm::Underworld;
                    if f.kind == kelp::KIND {
                        if !kelp::sprouts(g.seed, &b.features, f, gx, gz) {
                            continue;
                        }
                    } else if !in_caves
                        && f.kind != groves::SPREADING
                        && noise::unit(hash) >= f.density
                    {
                        continue;
                    }
                    // Keep the blades of neighboring stalks and the roots of trees apart.
                    let margin = if f.kind == kelp::KIND {
                        (f.radius - 1).max(1)
                    } else if f.root == 0 {
                        0
                    } else {
                        f.radius.min(trees::REACH)
                    };
                    let offset = |axis| {
                        let draw = noise::hash(hash, axis, 0, 0);
                        if infill {
                            (draw % 3) as i32 - 1
                        } else {
                            margin + (draw % (s - 2 * margin) as u64) as i32
                        }
                    };
                    let square = [gx * s, gz * s];
                    let x = square[0] + offset(1);
                    let z = square[1] + offset(2);
                    if x < min[0] - reach
                        || x > max[0] + reach
                        || z < min[2] - reach
                        || z > max[2] + reach
                    {
                        continue;
                    }
                    // Most plants stand between the samples of a coarse tile. Drop them
                    // before looking up their ground and climate.
                    let unseen = |reach| misses(x, reach, cell) || misses(z, reach, cell);
                    if unseen(reach) {
                        continue;
                    }
                    if f.kind == groves::SPREADING
                        && clearings.iter().any(|&([a, b], r)| {
                            (x - a).abs() <= r
                                && (z - b).abs() <= r
                                && (x - a).pow(2) + (z - b).pow(2) <= r * r
                        })
                    {
                        continue;
                    }
                    if in_caves && !g.may_have_caves([x, z], [min[1], max[1]], nearby) {
                        continue;
                    }
                    // Trees follow the planting patch across the climate line.
                    // A position still has exactly one owner, even on the second grid.
                    let owns = |c: &Column| {
                        if f.kind == groves::SPREADING {
                            c.stand.is_some_and(|s| s.biome == biome)
                        } else {
                            c.has(biome)
                        }
                    };
                    let mut column = if shared && b.grove.is_some() {
                        let at = anchors.entry([x, z]).or_insert_with(|| g.column(x, z));
                        if !owns(at) {
                            continue;
                        }
                        at.clone()
                    } else {
                        g.column(x, z)
                    };
                    if !owns(&column) {
                        continue;
                    }
                    // Only one species wins each planting position.
                    let (f, hash) = if f.kind == groves::SPREADING {
                        let Some(tree) = groves::choose(g, b, &column, nearby, [x, z], hash) else {
                            continue;
                        };
                        if noise::unit(hash) >= tree.density
                            || unseen(tree.radius)
                            || (x - min[0]).min(max[0] - x) < -tree.radius
                            || (z - min[2]).min(max[2] - z) < -tree.radius
                        {
                            continue;
                        }
                        (tree, noise::hash(hash ^ tree.salt, x, 0, z))
                    } else {
                        (f, hash)
                    };
                    let outcrop = column
                        .stand
                        .filter(|_| f.kind == 1)
                        .zip(b.grove.as_ref())
                        .map(|(s, grove)| (hash, s.formation(grove, s.biome == biome, hash)));
                    let mut stand = |y: i32| {
                        let [low, high] = heights(f, y);
                        if low <= max[1] && high >= min[1] {
                            out.push(Instance {
                                anchor: [x, y, z],
                                feature: f,
                                realm: b.realm,
                                sea_level: g.settings.sea_level,
                                tree: (f.root != 0).then(|| {
                                    let mut tree = Tree::for_profile(
                                        f,
                                        hash,
                                        cell == 1,
                                        b.grove.as_ref().map_or(0, |g| g.profile),
                                    );
                                    if f.kind >= groves::SPREADING
                                        && let Some(grove) = &b.grove
                                    {
                                        if cell == 1
                                            && !infill
                                            && grove.profile == 6
                                            && f.kind == groves::VASE
                                        {
                                            tree.set_walk(f, [x, y, z], hash, grove.local);
                                        }
                                        tree.set_fringe(
                                            grove.fringe[usize::from(f.kind - groves::SPREADING)],
                                        );
                                    }
                                    // Even a tip beyond this chunk needs the same cave data as
                                    // the trunk. Two root lengths fit in Nearby's 17-block margin.
                                    let near = |v: i32, i: usize| {
                                        v >= min[i] - trees::REACH && v <= max[i] + trees::REACH
                                    };
                                    if cell == 1
                                        && near(x, 0)
                                        && near(z, 2)
                                        && min[1] <= y + trees::SHOULDER
                                    {
                                        tree.roots(g, nearby, f, [x, y, z], hash, biome);
                                    }
                                    Box::new(tree)
                                }),
                                kelp: (f.kind == kelp::KIND)
                                    .then(|| kelp::Plant::grow(g, f, [x, y, z], square, hash)),
                                lantern: groves::lantern(g, b, f, x, z, hash),
                                outcrop,
                                water: None,
                            });
                        }
                    };
                    let near_ground = min[1] <= column.height + f.height;
                    if in_caves || (b.realm == Realm::Surface && near_ground) {
                        nearby.open([x, z], &mut column);
                    }
                    match b.realm {
                        // Nothing stands above a chasm.
                        Realm::Surface if column.opening(column.height).is_some() => {}
                        Realm::Surface
                            if f.root != 0
                                && (column.height + f.height > g.bounds().1
                                    || g.opened([x, column.height, z], column.height, &column)) => {
                        }
                        Realm::Surface
                            if !column.exposed && column.height > column.water_level(g) + 1 =>
                        {
                            stand(column.height + 1);
                        }
                        Realm::Surface => {}
                        Realm::Ocean => stand(column.height + 1),
                        Realm::Skies => {
                            let top = column.island.map(|(_, top)| top);
                            let top =
                                top.filter(|top| f.root == 0 || g.holds([x, *top, z], f, &column));
                            top.into_iter().for_each(|top| stand(top + 1));
                        }
                        Realm::Underworld => {
                            ends(g, f, [x, z], &column, hash, [min[1], max[1]])
                                .filter(|y| !only_sealed || column.is_sealed(*y))
                                .for_each(stand);
                        }
                    }
                }
            }
        }
    }
    out
}
impl Generator {
    /// Whether a tree with roots can stand on the top of an island: on ground that nothing
    /// opens, beside the brooks, and with its crown in the world.
    fn holds(&self, at: [i32; 3], f: &Feature, column: &Column) -> bool {
        let [x, top, z] = at;
        top + f.height <= self.bounds().1
            && self.brook_level([x, z]).is_some_and(|level| top > level)
            && !self.opened(at, top, column)
    }
    /// The height of the water in the brooks of the island at a place, even if it has none.
    pub(super) fn brook_level(&self, at: [i32; 2]) -> Option<i32> {
        let islands = self.settings.islands.as_ref()?;
        Some(islands.isle(self.seed, at)?.level())
    }
    /// Whether anything may open a column of the underworld near two heights.
    fn may_have_caves(&self, at: [i32; 2], [low, high]: [i32; 2], nearby: &Nearby<'_>) -> bool {
        // As far as `ends` looks.
        let far = |c: &super::Carver| c.min_y <= high + 256 && c.max_y >= low - 256;
        self.settings.carvers.iter().any(far) || nearby.reaches(at)
    }
}
/// Where a feature of the underworld stands or hangs in one column: at the lowest or the
/// highest places of caves, at most one for each `spacing` of height. Only those from which
/// it can reach the heights between `low` and `high` count.
fn ends<'a>(
    g: &'a Generator,
    f: &'a Feature,
    [x, z]: [i32; 2],
    column: &'a Column,
    hash: u64,
    [low, high]: [i32; 2],
) -> impl Iterator<Item = i32> + use<'a> {
    let s = f.spacing;
    let open = move |y: i32| g.opened([x, y, z], column.height, column);
    let roof = column.underworld.map_or(i32::MIN, |(roof, _)| roof);
    let lowest = (g.settings.sea_level + g.settings.realms.underworld[0]).max(g.bounds().0 + 1);
    let from = lowest.max(low.saturating_sub(f.height));
    let to = roof.min(high.saturating_add(s + if f.hangs { f.height } else { 0 }));
    (from.div_euclid(s)..=to.div_euclid(s)).filter_map(move |level| {
        let hash = noise::hash(hash, 3, level, 0);
        let start = level * s + (noise::hash(hash, 4, 0, 0) % s as u64) as i32;
        if noise::unit(hash) >= f.density || start > roof {
            return None;
        }
        // The first one below a place chosen at random.
        let mut above = open(start);
        (start - s + 1..=start).rev().find_map(|y| {
            let below = open(y - 1);
            let found = if f.hangs {
                below && !above
            } else {
                above && !below
            };
            above = below;
            let place = if f.hangs { y - 1 } else { y };
            (found && place >= lowest).then_some(place)
        })
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::worldgen::Settings;

    #[test]
    fn a_tree_on_an_island_leaves_the_land_and_the_sea_below_it_alone() {
        let g = Generator::new(2026, Settings::default()).unwrap();
        let tree = Feature {
            kind: 0,
            block: 5,
            accent: 6,
            root: 7,
            branch: 8,
            radius: 5,
            height: 13,
            support_depth: 6,
            salt: 1,
            spacing: 24,
            density: 1.0,
            hangs: false,
        };
        let mut column = g.column(0, 0);
        let foot = 40;
        // An island three blocks thick, close above other ground.
        column.island = Some((foot - 3, foot - 1));
        let instance = Instance {
            anchor: [0, foot, 0],
            feature: &tree,
            realm: Realm::Skies,
            sea_level: 0,
            // Even a root that would come out below the island.
            tree: Some(Box::new(Tree::with_a_taproot(6))),
            kelp: None,
            lantern: 0,
            outcrop: None,
            water: None,
        };
        for y in foot - 6..foot {
            let new = instance.grown(3, [0, y, 0], &column, 1);
            assert_eq!(new, if y < foot - 3 { 3 } else { 7 }, "{y}");
        }
        column.island = None;
        assert_eq!(instance.grown(3, [0, foot - 1, 0], &column, 1), 3);
    }
}
