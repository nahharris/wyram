use super::{Column, Feature, Generator, Realm, noise, waterfalls};
pub struct Instance<'a> {
    pub anchor: [i32; 3],
    pub feature: &'a Feature,
    pub realm: Realm,
    pub sea_level: i32,
    /// The brook that a waterfall belongs to.
    pub water: Option<waterfalls::Water>,
}
/// Whether any feature may take the place of a block: they fill air, and those of the
/// ocean also its water.
pub fn may_grow(id: u16, p: [i32; 3], column: &Column) -> bool {
    id == 0 || (p[1] > column.height && column.sea == Some(id))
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
impl Instance<'_> {
    pub fn in_water(&self) -> bool {
        self.realm == Realm::Ocean
    }
    /// The block that replaces `id` in a cell with `p` in its middle. Features stay in
    /// their realm: those of the ocean below its surface, those of the underworld below
    /// its roof.
    pub fn grown(&self, id: u16, p: [i32; 3], column: &Column, cell: i32) -> u16 {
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
        beside(0)
            && beside(2)
            && self.anchor[1] - f.support_depth <= max[1]
            && self.anchor[1] + f.height > min[1]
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
            _ => 0,
        }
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
        if y == elbow || (along.abs() == f.radius && (elbow..=tip).contains(&y)) {
            if y == tip { f.accent } else { f.block }
        } else {
            0
        }
    }
}
pub fn instances(g: &Generator, min: [i32; 3], max: [i32; 3]) -> Vec<Instance<'_>> {
    instances_where(g, min, max, |_| true)
}
/// The features of some realms that can reach between two corners.
pub fn instances_where(
    g: &Generator,
    min: [i32; 3],
    max: [i32; 3],
    wanted: impl Fn(Realm) -> bool,
) -> Vec<Instance<'_>> {
    let mut out = vec![];
    for (biome, b) in g.settings.biomes.iter().enumerate() {
        if !wanted(b.realm) {
            continue;
        }
        for f in b.features.iter().filter(|f| f.density > 0.0) {
            if f.kind == waterfalls::KIND {
                waterfalls::instances(g, biome, f, min, max, &mut out);
                continue;
            }
            let s = f.spacing;
            for gz in (min[2] - f.radius).div_euclid(s)..=(max[2] + f.radius).div_euclid(s) {
                for gx in (min[0] - f.radius).div_euclid(s)..=(max[0] + f.radius).div_euclid(s) {
                    let hash = noise::hash(g.seed ^ f.salt, gx, 0, gz);
                    // Each floor of the caves draws for itself.
                    let in_caves = b.realm == Realm::Underworld;
                    if !in_caves && noise::unit(hash) >= f.density {
                        continue;
                    }
                    let x = gx * s + (noise::hash(hash, 1, 0, 0) % s as u64) as i32;
                    let z = gz * s + (noise::hash(hash, 2, 0, 0) % s as u64) as i32;
                    let column = g.column(x, z);
                    if !column.has(biome) {
                        continue;
                    }
                    let mut stand = |y: i32| {
                        if y - f.support_depth <= max[1] && y + f.height > min[1] {
                            out.push(Instance {
                                anchor: [x, y, z],
                                feature: f,
                                realm: b.realm,
                                sea_level: g.settings.sea_level,
                                water: None,
                            });
                        }
                    };
                    match b.realm {
                        Realm::Surface
                            if !column.exposed && column.height > g.settings.sea_level + 1 =>
                        {
                            stand(column.height + 1);
                        }
                        Realm::Surface => {}
                        Realm::Ocean => stand(column.height + 1),
                        Realm::Skies => column.island.iter().for_each(|i| stand(i.1 + 1)),
                        Realm::Underworld => {
                            cave_floors(g, f, [x, z], &column, hash, [min[1], max[1]])
                                .for_each(stand);
                        }
                    }
                }
            }
        }
    }
    out
}
/// Where a feature of the underworld stands in one column: on the floors of caves, at most
/// one for each `spacing` of height. Only floors from which it can reach the heights
/// between `low` and `high` count.
fn cave_floors<'a>(
    g: &'a Generator,
    f: &'a Feature,
    [x, z]: [i32; 2],
    column: &Column,
    hash: u64,
    [low, high]: [i32; 2],
) -> impl Iterator<Item = i32> + use<'a> {
    let s = f.spacing;
    let surface = column.height;
    let open = move |y: i32| g.carved([x, y, z], surface);
    let roof = column.underworld.map_or(i32::MIN, |(roof, _)| roof);
    let lowest = (g.settings.sea_level + g.settings.realms.underworld[0]).max(g.bounds().0 + 1);
    let from = lowest.max(low.saturating_sub(f.height));
    let to = roof.min(high.saturating_add(s));
    (from.div_euclid(s)..=to.div_euclid(s)).filter_map(move |level| {
        let hash = noise::hash(hash, 3, level, 0);
        let start = level * s + (noise::hash(hash, 4, 0, 0) % s as u64) as i32;
        if noise::unit(hash) >= f.density || start > roof {
            return None;
        }
        // The first floor below a place chosen at random.
        let mut above = open(start);
        (start - s + 1..=start).rev().find(|y| {
            let below = open(y - 1);
            let floor = above && !below;
            above = below;
            floor && *y >= lowest
        })
    })
}
