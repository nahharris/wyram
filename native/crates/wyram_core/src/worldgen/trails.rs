//! The trail to a sealed cavern: veins in the rock that all lead to its middle. More of them
//! begin the closer one is, they draw together, and they get thicker.
//!
//! A vein is an unbroken chain of blocks. Each touches the next with a whole side, so whoever
//! digs out one of them sees the next. The middle of the cavern is open, so every vein that is
//! followed to its end leads into it.
use super::noise::{hash, unit};
/// Proofs about private parts of this module, see `verification/README.md`.
#[cfg(kani)]
#[path = "../../../../../verification/kani/trails.rs"]
mod proofs;

/// A vein begins at least this far within the reach of the trail, because it wanders.
const SPARE: f64 = 9.0;
/// How far a vein wanders from its line along each axis, and how soon it turns.
const WANDER: f64 = 4.0;
const TURN: f64 = 11.0;
/// Halfway along the trail, veins are about this far apart, if all of them reach there.
const APART: f64 = 11.0;

/// The trail around one cavern, which lies within a cylinder.
pub struct Trail {
    /// An open place in its middle.
    pub hub: [f64; 3],
    pub radius: f64,
    /// How far it goes on below and above the hub.
    pub heights: [f64; 2],
    /// Nothing of the trail lies further than this from the cylinder.
    pub reach: f64,
    pub block: u16,
    pub hash: u64,
}

struct Vein {
    hash: u64,
    /// The direction from the hub, one block long.
    toward: [f64; 3],
    /// Where it leaves the cylinder, and where it begins.
    wall: f64,
    length: f64,
}

impl Trail {
    pub fn touches(&self, min: [i32; 3], max: [i32; 3]) -> bool {
        let [below, above] = self.heights;
        let below = [self.radius, below, self.radius];
        let above = [self.radius, above, self.radius];
        (0..3).all(|i| {
            self.hub[i] - below[i] - self.reach <= f64::from(max[i])
                && self.hub[i] + above[i] + self.reach >= f64::from(min[i])
        })
    }

    /// Hands every block of the veins between two corners to `push`, some more than once.
    pub fn blocks(&self, min: [i32; 3], max: [i32; 3], mut push: impl FnMut([i32; 3])) {
        let middle = self.radius + self.reach * 0.5;
        let side = ((middle * std::f64::consts::FRAC_PI_2 / APART) as i32).max(2);
        for cell in 0..6 * side * side {
            let vein = self.vein(
                cell / (side * side),
                [cell / side % side, cell % side],
                side,
            );
            let Some([from, to]) = self.within(&vein, min, max) else {
                continue;
            };
            for step in from..=to {
                self.link(&vein, step, |p| {
                    if (0..3).all(|i| min[i] <= p[i] && p[i] <= max[i]) {
                        push(p);
                    }
                });
            }
        }
    }

    /// One vein for each cell on the faces of a cube around the hub.
    fn vein(&self, face: i32, cell: [i32; 2], side: i32) -> Vein {
        let hash = hash(self.hash, face, cell[0], cell[1]);
        let share = |what| unit(super::noise::hash(hash, what, 0, 0));
        let [u, v] = [0, 1].map(|i| {
            let at = f64::from(cell[i]) + 0.1 + 0.8 * share(i as i32);
            let at = at / f64::from(side) * 2.0 - 1.0;
            // Cells at the corners would else be much narrower than the others.
            at * (0.785 + 0.215 * at * at)
        });
        let long = (1.0 + u * u + v * v).sqrt();
        let sign = if face % 2 == 0 { 1.0 } else { -1.0 };
        let axis = (face / 2) as usize;
        let mut toward = [0.0; 3];
        toward[axis] = sign / long;
        toward[(axis + 1) % 3] = u / long;
        toward[(axis + 2) % 3] = v / long;
        let flat = (toward[0] * toward[0] + toward[2] * toward[2]).sqrt();
        let up = self.heights[usize::from(toward[1] > 0.0)];
        let wall = (self.radius / flat).min(up / toward[1].abs());
        // Most begin far out. Halfway, only one of 16 is missing.
        let length = wall + (self.reach - SPARE) * share(2).sqrt().sqrt();
        Vein {
            hash,
            toward,
            wall,
            length,
        }
    }

    /// The steps of a vein that may touch a box.
    fn within(&self, vein: &Vein, min: [i32; 3], max: [i32; 3]) -> Option<[i32; 2]> {
        // Wandering, rounding, and the thicker end.
        const AROUND: f64 = WANDER + 3.0;
        let (mut from, mut to) = (0.0_f64, vein.length);
        for i in 0..3 {
            let low = f64::from(min[i]) - AROUND - self.hub[i];
            let high = f64::from(max[i]) + AROUND - self.hub[i];
            let speed = vein.toward[i];
            if speed.abs() < 1e-9 {
                if low > 0.0 || high < 0.0 {
                    return None;
                }
                continue;
            }
            let (a, b) = (low / speed, high / speed);
            from = from.max(a.min(b));
            to = to.min(a.max(b));
        }
        (from <= to).then(|| {
            [
                (from as i32 - 1).max(0),
                (to as i32 + 1).min(vein.length as i32),
            ]
        })
    }

    /// The place of a vein so many blocks from the hub.
    fn place(&self, vein: &Vein, step: i32) -> [i32; 3] {
        let away = f64::from(step);
        let turn = away / TURN;
        let knot = turn.floor();
        let part = turn - knot;
        let part = part * part * (3.0 - 2.0 * part);
        // It ends exactly at the hub.
        let wide = WANDER.min(away * 0.12);
        std::array::from_fn(|i| {
            let bend = |knot: f64| unit(hash(vein.hash, 8 + i as i32, knot as i32, 0)) * 2.0 - 1.0;
            let bend = bend(knot) * (1.0 - part) + bend(knot + 1.0) * part;
            (self.hub[i] + vein.toward[i] * away + bend * wide).floor() as i32
        })
    }

    /// The blocks from one step of a vein to the next one outward, one side after the other.
    fn link(&self, vein: &Vein, step: i32, mut push: impl FnMut([i32; 3])) {
        let mut at = self.place(vein, step);
        push(at);
        // 1 at the wall of the cavern, 0 where the trail ends.
        let near = 1.0 - (f64::from(step) - vein.wall) / self.reach;
        for side in 0..3 {
            let hash = hash(vein.hash, 16 + side, step, 0);
            if unit(hash) < (near - 0.4) * 1.2 {
                let mut thick = at;
                let axis = (hash % 3) as usize;
                thick[axis] += if hash & 8 == 0 { 1 } else { -1 };
                push(thick);
            }
        }
        if step >= vein.length as i32 {
            return;
        }
        let next = self.place(vein, step + 1);
        for axis in 0..3 {
            while at[axis] != next[axis] {
                at[axis] += (next[axis] - at[axis]).signum();
                push(at);
            }
        }
    }
}
