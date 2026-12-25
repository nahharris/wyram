//! Face-connected shoots from a common foot. Each shoot bends one step at a
//! time, and only where there is water. Only the tips of leaves can be clipped.
use super::{Feature, Field, Generator, Realm, noise};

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
    let chosen = |other: &&Feature| {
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
    features
        .iter()
        .filter(|other| other.kind == KIND && other.spacing == f.spacing)
        .find(chosen)
        .is_some_and(|winner| winner.salt == f.salt)
}

// One bit per height. A vertical chunk can start halfway up a shoot.
pub struct Plant {
    stems: [u64; SIDE * SIDE],
    blades: [u64; SIDE * SIDE],
}

fn index([x, z]: Place) -> usize {
    (x + RADIUS) as usize + (z + RADIUS) as usize * SIDE
}

fn step([x, z]: Place, side: i32) -> Place {
    match side.rem_euclid(4) {
        0 => [x + 1, z],
        1 => [x, z + 1],
        2 => [x - 1, z],
        _ => [x, z - 1],
    }
}

impl Plant {
    pub fn block(&self, f: &Feature, [x, y, z]: [i32; 3]) -> u16 {
        if y < 0 || y >= f.height || x.abs().max(z.abs()) > f.radius {
            return 0;
        }
        let i = index([x, z]);
        if self.stems[i] & (1 << y) != 0 {
            f.block
        } else if self.blades[i] & (1 << y) != 0 {
            f.accent
        } else {
            0
        }
    }

    pub fn grow(g: &Generator, f: &Feature, [x, base, z]: [i32; 3], hash: u64) -> Box<Self> {
        let mut plant = Box::new(Self {
            stems: [0; SIDE * SIDE],
            blades: [0; SIDE * SIDE],
        });
        let room = f.height.min(g.settings.sea_level - base + 1);
        if room <= 0 {
            return plant;
        }
        let mut bed = Bed {
            g,
            f,
            root: [x, z],
            base,
            floor: [None; SIDE * SIDE],
        };
        if f.height <= 6 {
            plant.fan(&mut bed, room, hash);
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
                plant.shoot(&mut bed, length, current, shoot, dice);
            }
        }
        plant
    }

    fn stem(&mut self, at: Place, y: i32) {
        self.stems[index(at)] |= 1 << y;
    }

    fn blade(&mut self, bed: &Bed, at: Place, y: i32, side: i32) {
        let tip = step(at, side);
        if bed.fits(tip) {
            self.blades[index(tip)] |= 1 << y;
        }
    }

    fn bend(&mut self, bed: &mut Bed, at: &mut Place, y: i32, side: i32) -> bool {
        let next = step(*at, side);
        if !bed.open(next, y) {
            return false;
        }
        *at = next;
        self.stem(next, y);
        true
    }

    fn shoot(&mut self, bed: &mut Bed, length: i32, current: i32, shoot: i32, dice: u64) {
        let side = if shoot == 1 { current + 1 } else { current - 1 };
        let mut at = [0, 0];
        let mut drift = current;
        let mut bend = 3 + (dice % 4) as i32;
        for y in 0..length {
            self.stem(at, y);
            if shoot != 0 && y == 1 {
                for _ in 0..2 {
                    if !self.bend(bed, &mut at, y, side) {
                        break;
                    }
                }
            }
            if y == bend {
                self.bend(bed, &mut at, y, drift);
                drift += 2;
                bend += 4 + (noise::hash(dice, 0, y, 0) % 5) as i32;
            }
            let leaf = (dice as i32 & 3) + if dice & 4 == 0 { y } else { -y };
            if y > 0 {
                self.blade(bed, at, y, leaf);
                if y + 4 >= length {
                    self.blade(bed, at, y, leaf + 2);
                }
            }
        }
        if length >= 5 {
            let y = length - 1;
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
                    if !self.bend(bed, &mut tip, y, arm) {
                        break;
                    }
                    self.blade(bed, tip, y, arm + 1);
                    self.blade(bed, tip, y, arm - 1);
                }
            }
        }
    }

    // A fan forks low, then sends smaller branches out of its plane.
    // Stagger their heights to leave water between the fingers.
    fn fan(&mut self, bed: &mut Bed, room: i32, hash: u64) {
        let height = room - (hash % (room as u64 / 2 + 1)) as i32;
        for y in 0..height {
            self.stem([0, 0], y);
        }
        if height == 1 {
            return;
        }
        let first = (hash & 3) as i32;
        for i in 0..=1 {
            let arm = first + i * 2;
            let dice = noise::hash(hash, i, 0, 0);
            let turn = if dice & 4 == 0 { arm + 1 } else { arm - 1 };
            let mut at = [0, 0];
            let y = if height > 2 { i } else { 0 };
            if !self.bend(bed, &mut at, y, arm) {
                continue;
            }
            if height > 2 {
                self.bend(bed, &mut at, y, arm);
            }
            let end = (height - (dice & 1) as i32).max(y + 1);
            for up in y + 1..end {
                self.stem(at, up);
                if up == y + 1 && height > 2 {
                    // A short spur and a longer finger diverge here.
                    let mut spur = at;
                    if bed.f.height >= 4 && self.bend(bed, &mut spur, up, turn) && up + 1 < height {
                        self.stem(spur, up + 1);
                    }
                    if dice & 2 != 0 || i == 0 {
                        self.bend(bed, &mut at, up, if i == 0 { arm } else { turn + 2 });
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
    base: i32,
    floor: [Option<i32>; SIDE * SIDE],
}

impl Bed<'_> {
    fn fits(&self, at: Place) -> bool {
        // Anchors can be off-center but neighboring plants never overlap.
        (0..2).all(|i| {
            at[i].abs() <= self.f.radius
                && (0..self.f.spacing).contains(&(self.root[i].rem_euclid(self.f.spacing) + at[i]))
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
