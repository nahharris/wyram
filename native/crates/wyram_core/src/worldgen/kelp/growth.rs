//! Only a stem that has already been planted can grow. Branching copies
//! its tip, including its height. Even a refused bend leaves a valid tip.
use super::{Bed, Feature, Place, SIDE, index};

#[cfg(kani)]
#[path = "../../../../../../verification/kani/kelp.rs"]
pub(crate) mod proofs;

#[derive(Clone, Copy)]
pub(super) struct Tip {
    at: Place,
    y: i32,
    room: i32,
}

impl Tip {
    pub(super) fn room(self) -> i32 {
        self.room
    }
}

// One bit per height. A vertical chunk can start halfway up a shoot.
pub struct Plant {
    stems: [u64; SIDE * SIDE],
    blades: [u64; SIDE * SIDE],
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

    pub(super) fn start(f: &Feature, base: i32, sea: i32) -> (Box<Self>, Option<Tip>) {
        let mut plant = Box::new(Self {
            stems: [0; SIDE * SIDE],
            blades: [0; SIDE * SIDE],
        });
        let room = f.height.min(sea - base + 1);
        let foot = (room > 0).then(|| {
            let tip = Tip {
                at: [0, 0],
                y: 0,
                room,
            };
            plant.stem(tip);
            tip
        });
        (plant, foot)
    }

    fn stem(&mut self, tip: Tip) {
        self.stems[index(tip.at)] |= 1 << tip.y;
    }

    pub(super) fn rise(&mut self, tip: &mut Tip) {
        if tip.y + 1 < tip.room {
            tip.y += 1;
            self.stem(*tip);
        }
    }

    pub(super) fn blade(&mut self, bed: &Bed, tip: Tip, side: i32) {
        let next = step(tip.at, side);
        if bed.fits(next) {
            self.blades[index(next)] |= 1 << tip.y;
        }
    }

    pub(super) fn bend(&mut self, bed: &mut Bed, tip: &mut Tip, side: i32) -> bool {
        let next = step(tip.at, side);
        if !bed.open(next, tip.y) {
            return false;
        }
        tip.at = next;
        self.stem(*tip);
        true
    }
}
