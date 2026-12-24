use super::{Column, Feature, Generator, noise};
pub struct Instance<'a> {
    pub anchor: [i32; 3],
    pub feature: &'a Feature,
}
impl Instance<'_> {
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
    pub fn block(&self, p: [i32; 3], column: &Column) -> u16 {
        self.sampled_block(p, column, 1)
    }
    /// The block that stands for a cell with `p` in its middle. A tree that shows its
    /// crown always shows its trunk, even if the trunk lies between two samples.
    pub fn sampled_block(&self, p: [i32; 3], column: &Column, cell: i32) -> u16 {
        let [x, y, z] = std::array::from_fn(|i| p[i] - self.anchor[i]);
        let base = self.shape([x, 0, z], cell);
        if base > 0 && self.feature.support_depth > 0 {
            let ground = if self.feature.domain == 0 {
                Some(column.height)
            } else {
                column.island.map(|(_, top)| top)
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
    fn shape(&self, offset: [i32; 3], cell: i32) -> u16 {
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
            _ => 0,
        }
    }
}
pub fn instances(g: &Generator, min: [i32; 3], max: [i32; 3]) -> Vec<Instance<'_>> {
    let mut out = vec![];
    for (biome, b) in g.settings.biomes.iter().enumerate() {
        for f in &b.features {
            if f.density == 0.0 {
                continue;
            }
            let s = f.spacing;
            for gz in (min[2] - f.radius).div_euclid(s)..=(max[2] + f.radius).div_euclid(s) {
                for gx in (min[0] - f.radius).div_euclid(s)..=(max[0] + f.radius).div_euclid(s) {
                    let hash = noise::hash(g.seed ^ f.salt, gx, 0, gz);
                    if noise::unit(hash) >= f.density {
                        continue;
                    }
                    let x = gx * s + (noise::hash(hash, 1, 0, 0) % s as u64) as i32;
                    let z = gz * s + (noise::hash(hash, 2, 0, 0) % s as u64) as i32;
                    let column = g.column(x, z);
                    if column.biome != biome {
                        continue;
                    }
                    let y = if f.domain == 0 {
                        if column.height <= g.settings.sea_level + 1 {
                            continue;
                        }
                        column.height + 1
                    } else {
                        let Some((_, top)) = column.island else {
                            continue;
                        };
                        top + 1
                    };
                    if y - f.support_depth > max[1] || y + f.height <= min[1] {
                        continue;
                    }
                    out.push(Instance {
                        anchor: [x, y, z],
                        feature: f,
                    });
                }
            }
        }
    }
    out
}
