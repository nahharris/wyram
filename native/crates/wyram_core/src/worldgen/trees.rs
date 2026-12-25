//! Woodland trees. Plan each limb from the trunk, before clipping it to a chunk.
//! Coordinates are relative to the first log.
use super::{Feature, Generator, caverns::Nearby, layers::SOIL_DEPTH, noise};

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

pub struct Tree {
    trunk: i32,
    crowns: Vec<Crown>,
    branches: Vec<Span>,
    roots: Vec<Span>,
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

impl Tree {
    pub fn new(f: &Feature, seed: u64, near: bool) -> Self {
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
        let mut tree = Self {
            trunk,
            crowns: vec![top],
            branches: vec![],
            roots: vec![],
        };
        let count = 3 + pick(4, 2) + i32::from(height >= 16);
        let first = pick(5, 4);
        for i in 0..count {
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
                    tree.branches.push(Span {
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
            tree.crowns.push(Crown {
                center: [x, fork + lift + 1, z],
                width,
                depth,
                rise: leaf_height,
            });
        }
        tree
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
        let reach = f.radius.min(REACH);
        for side in 0..4 {
            let hash = noise::hash(seed, side, 23, 0);
            let length = 3 + (hash % (reach - 2) as u64) as i32;
            let bend = ((hash >> 6) % 3) as i32 - 1;
            let mut previous = -1;
            let start = self.roots.len();
            for step in 1..=length {
                let across = if step > length / 2 { bend } else { 0 };
                let at = turn(side, step - across.abs(), across);
                let [a, b] = [x + at[0], z + at[1]];
                let mut column = g.column(a, b);
                let top = column.height;
                let ground = top - y;
                if column.land != biome
                    || column.exposed
                    || top <= g.settings.sea_level
                    || ground > SHOULDER - 1
                    || ground < 1 - f.support_depth
                    || (ground - previous).abs() > 2
                {
                    break;
                }
                nearby.open([a, b], &mut column);
                // Check the footing too. Do not plug a cave or expose a tip in its roof.
                if (top - BURIAL - 1..=top).any(|h| g.opened([a, h, b], top, &column)) {
                    break;
                }
                let low = ground + 1;
                let mut high = low.max(previous + 1);
                if step == 1 {
                    high = high.max(1 + ((hash >> 8) % 2) as i32);
                } else {
                    if step == 2 && length >= 4 {
                        high = high.max(1);
                    }
                    // On a rise, extend the previous span up to the next one.
                    let last = self.roots.last_mut().unwrap();
                    last.high = last.high.max(low);
                }
                self.roots.push(Span { at, low, high });
                previous = ground;
            }
            if let Some(last) = self.roots[start..].last_mut() {
                let depth = 1 + ((hash >> 10) % BURIAL as u64) as i32;
                last.low = (previous - depth).max(-f.support_depth);
            }
        }
    }

    /// Coarse cells keep the same crown and one trunk. Neither roots nor branches
    /// become thick bars across a whole distant cell.
    pub fn grown(&self, f: &Feature, p: [i32; 3], id: u16, cell: i32, ground: i32) -> u16 {
        let [x, y, z] = p;
        if cell == 1 && y <= SHOULDER && self.roots.iter().any(|root| root.contains(p)) {
            return f.root;
        }
        if id != 0 {
            return id;
        }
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
            return id;
        }
        if cell == 1 && self.branches.iter().any(|branch| branch.contains(p)) {
            return f.branch;
        }
        if self.crowns.iter().any(|c| c.contains(p)) {
            f.accent
        } else {
            id
        }
    }
}
