//! Face-connected shoots from a common foot. Each shoot bends one step at a
//! time, and only where there is water. Only the tips of leaves can be clipped.
use super::{Feature, Field, Generator, Realm, noise};

mod growth;
pub use growth::Plant;
use growth::Tip;
#[cfg(kani)]
pub(super) use growth::proofs;

pub const KIND: u8 = 6;
const RADIUS: i32 = 3;
const SIDE: usize = (2 * RADIUS + 1) as usize;
type Place = [i32; 2];

pub fn valid(f: &Feature, realm: Realm) -> bool {
    realm == Realm::Ocean
        && (1..=RADIUS).contains(&f.radius)
        && f.spacing > 2 * f.radius
        && f.support_depth == 0
}

/// Tall plants share a draw over several squares, leaving clearings for
/// smaller fans. Equal grids share a site, even across a chunk boundary.
pub fn sprouts(seed: u64, features: &[Feature], f: &Feature, x: i32, z: i32) -> bool {
    let chosen = |other: &Feature| {
        let seed = seed ^ other.salt;
        let single = noise::unit(noise::hash(seed, x, 0, z));
        let draw = if other.height <= 6 {
            single
        } else {
            let patch = Field {
                scale: 4.0,
                octaves: 2,
                salt: 0x4b45_4c50,
            };
            let together = noise::sample(seed, patch, [f64::from(x), 0.0, f64::from(z)]);
            0.8 * together + 0.2 * single
        };
        draw < other.density
    };
    wins(features, f, chosen)
}

fn wins(features: &[Feature], f: &Feature, chosen: impl Fn(&Feature) -> bool) -> bool {
    features
        .iter()
        .filter(|other| other.kind == KIND && other.spacing == f.spacing)
        .find(|other| chosen(other))
        .is_some_and(|winner| winner.salt == f.salt)
}

fn index([x, z]: Place) -> usize {
    (x + RADIUS) as usize + (z + RADIUS) as usize * SIDE
}

impl Plant {
    pub fn grow(
        g: &Generator,
        f: &Feature,
        [x, base, z]: [i32; 3],
        square: Place,
        hash: u64,
    ) -> Box<Self> {
        let (mut plant, foot) = Self::start(f, base, g.settings.sea_level);
        let Some(foot) = foot else { return plant };
        let room = foot.room();
        let mut bed = Bed {
            g,
            f,
            root: [x, z],
            square,
            base,
            floor: [None; SIDE * SIDE],
        };
        if f.height <= 6 {
            plant.fan(&mut bed, foot, hash);
        } else {
            // Nearby crowns drift together. The tallest reach all the way up.
            let current = (noise::hash(g.seed, x.div_euclid(32), 0, z.div_euclid(32)) & 3) as i32;
            let height = if hash & 3 == 0 { room - room / 3 } else { room };
            for shoot in 0..=2 {
                let dice = noise::hash(hash, shoot, 0, 0);
                let length = match shoot {
                    0 => height,
                    1 => height - (dice % (height as u64 / 2 + 1)) as i32,
                    _ => (2 + (dice % (height as u64 / 2 + 1)) as i32).min(height),
                };
                plant.shoot(&mut bed, foot, length, current, shoot, dice);
            }
        }
        plant
    }

    fn shoot(
        &mut self,
        bed: &mut Bed,
        mut at: Tip,
        length: i32,
        current: i32,
        shoot: i32,
        dice: u64,
    ) {
        let side = if shoot == 1 { current + 1 } else { current - 1 };
        let mut drift = current;
        let mut bend = 3 + (dice % 4) as i32;
        for y in 0..length {
            if y > 0 {
                self.rise(&mut at);
            }
            if shoot != 0 && y == 1 {
                for _ in 0..2 {
                    if !self.bend(bed, &mut at, side) {
                        break;
                    }
                }
            }
            if y == bend {
                self.bend(bed, &mut at, drift);
                drift += 2;
                bend += 4 + (noise::hash(dice, 0, y, 0) % 5) as i32;
            }
            let leaf = (dice as i32 & 3) + if dice & 4 == 0 { y } else { -y };
            if y > 0 {
                self.blade(bed, at, leaf);
                if y + 4 >= length {
                    self.blade(bed, at, leaf + 2);
                }
            }
        }
        if length >= 5 {
            for arm in 0..4 {
                let mut tip = at;
                let reach = if shoot == 0 {
                    3
                } else if arm == current {
                    2
                } else {
                    1
                };
                for _ in 0..reach {
                    if !self.bend(bed, &mut tip, arm) {
                        break;
                    }
                    self.blade(bed, tip, arm + 1);
                    self.blade(bed, tip, arm - 1);
                }
            }
        }
    }

    // A fan forks low, then sends smaller branches out of its plane.
    // Stagger their heights to leave water between the fingers.
    fn fan(&mut self, bed: &mut Bed, foot: Tip, hash: u64) {
        let room = foot.room();
        let height = room - (hash % (room as u64 / 2 + 1)) as i32;
        let mut center = foot;
        for _ in 1..height {
            self.rise(&mut center);
        }
        if height == 1 {
            return;
        }
        let first = (hash & 3) as i32;
        for i in 0..=1 {
            let arm = first + i * 2;
            let dice = noise::hash(hash, i, 0, 0);
            let turn = if dice & 4 == 0 { arm + 1 } else { arm - 1 };
            let mut at = foot;
            let y = if height > 2 { i } else { 0 };
            if y == 1 {
                self.rise(&mut at);
            }
            if !self.bend(bed, &mut at, arm) {
                continue;
            }
            if height > 2 {
                self.bend(bed, &mut at, arm);
            }
            let end = (height - (dice & 1) as i32).max(y + 1);
            for up in y + 1..end {
                self.rise(&mut at);
                if up == y + 1 && height > 2 {
                    // A short spur and a longer finger diverge here.
                    let mut spur = at;
                    if bed.f.height >= 4 && self.bend(bed, &mut spur, turn) && up + 1 < height {
                        self.rise(&mut spur);
                    }
                    if dice & 2 != 0 || i == 0 {
                        self.bend(bed, &mut at, if i == 0 { arm } else { turn + 2 });
                    }
                }
            }
        }
    }
}
// Sample only columns entered by a stem, once. A ridge stops a bend
// even when the ridge and the root lie outside the requested chunk.
struct Bed<'a> {
    g: &'a Generator,
    f: &'a Feature,
    root: Place,
    // Lower corner of the grid square that supplied this anchor.
    square: Place,
    base: i32,
    floor: [Option<i32>; SIDE * SIDE],
}

impl Bed<'_> {
    fn fits(&self, at: Place) -> bool {
        // Anchors can be off-center but neighboring plants never overlap.
        (0..2).all(|i| {
            at[i].abs() <= self.f.radius
                && (0..self.f.spacing).contains(&(self.root[i] + at[i] - self.square[i]))
        })
    }

    fn open(&mut self, at: Place, y: i32) -> bool {
        if !self.fits(at) {
            return false;
        }
        let height = self.floor[index(at)].get_or_insert_with(|| {
            self.g
                .ground_height(self.root[0] + at[0], self.root[1] + at[1])
        });
        *height < self.base + y
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::worldgen::Settings;

    #[test]
    fn a_ridge_or_the_next_square_stops_a_bend_without_moving_the_tip() {
        let g = Generator::new(2026, Settings::default()).unwrap();
        let f = Feature {
            kind: KIND,
            block: 1,
            accent: 2,
            root: 0,
            branch: 0,
            height: 64,
            radius: 3,
            spacing: 7,
            density: 1.0,
            salt: 4,
            hangs: false,
            support_depth: 0,
        };
        let mut bed = Bed {
            g: &g,
            f: &f,
            root: [-3, -3],
            square: [-7, -7],
            base: -63,
            floor: [Some(-64); SIDE * SIDE],
        };
        bed.floor[index([1, 0])] = Some(-62);
        let (mut plant, foot) = Plant::start(&f, bed.base, 0);
        let mut at = foot.unwrap();
        plant.rise(&mut at);
        assert!(!plant.bend(&mut bed, &mut at, 0));
        plant.rise(&mut at);
        assert_eq!(plant.block(&f, [0, 2, 0]), 1);
        assert!(plant.bend(&mut bed, &mut at, 0));
        assert_eq!(plant.block(&f, [1, 2, 0]), 1);
        assert!(plant.bend(&mut bed, &mut at, 0));
        assert!(!plant.bend(&mut bed, &mut at, 0));
        plant.blade(&bed, at, 0);
        assert_eq!(plant.block(&f, [3, 2, 0]), 0);
        for _ in 3..=64 {
            plant.rise(&mut at);
        }
        plant.blade(&bed, at, 1);
        assert_eq!(plant.block(&f, [2, 63, 0]), 1);
        assert_eq!(plant.block(&f, [2, 63, 1]), 2);
        assert_eq!(plant.block(&f, [2, 64, 0]), 0);
    }
}
