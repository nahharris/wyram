//! What lies around a structure of the underworld that has a hall. The rock below it always
//! stays whole, so the structure rests on ground. Around most of them a cave opens, which
//! takes its shape from the rooms of `caverns`. A few stay in rock that nothing ever opens.
use super::{Column, Generator, Hall, caverns, noise};

#[cfg(kani)]
#[path = "../../../../../verification/kani/halls.rs"]
pub(super) mod proofs;

/// Rock that stays below a structure, and around one that is buried.
const SHELL: i32 = caverns::SHELL;
/// A hall is at least this high in its middle.
const LOWEST: f64 = 10.0;
/// Where only one end lies in the hall, the hall holds this share of the length.
const END: f64 = 0.45;
/// The walls of a hall come nearer and stand back over about this many blocks.
const LOBE: f64 = 56.0;

/// A little more than the square root of two: how much further than its sides the corners
/// of a square lie from its middle.
const DIAGONAL: f64 = 1.42;

/// No bed keeps or opens anything further from the anchor of a structure that reaches
/// `reach` blocks, with a hall that has the widest margin. The outline of a bed is a
/// rectangle around all parts, so its corners can lie that much further out than the parts,
/// whichever way the structure is turned. `Halls.lean` shows that this is enough.
pub fn reach(reach: f64, hall: &Hall) -> i32 {
    blocks(DIAGONAL * (reach + f64::from(SHELL + hall.margin[1])))
}

/// No hall opens more blocks above each other than this, if its structure rises at most
/// `rise` blocks above the anchor.
pub fn highest(rise: i32, hall: &Hall) -> i32 {
    (rise + 1 + hall.headroom[1]).max(LOWEST as i32)
}

/// The whole blocks from an anchor within which the box of its bed ends, if no corner of
/// the bed lies further than `far` from the middle of the anchor's block along either axis.
fn blocks(far: f64) -> i32 {
    far.ceil() as i32 + 2
}

/// The first and the last block of a box along one axis, if its corners lie from `least`
/// to `most`. A block more on each side leaves room for the wandering walls of a hall.
fn around(least: f64, most: f64) -> [i32; 2] {
    [least.floor() as i32 - 1, most.ceil() as i32 + 1]
}

/// How a structure lies in the rock.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord)]
pub enum Lying {
    /// A hall holds all of it.
    Open,
    /// A hall holds one end. The rest sticks out of the rock.
    Partly,
    /// Rock on every side.
    Buried,
}

impl Lying {
    pub fn draw(hall: &Hall, hash: u64) -> Self {
        let draw = noise::unit(noise::hash(hash, 8, 0, 0));
        if draw < hall.open {
            Self::Open
        } else if draw < hall.open + hall.partly {
            Self::Partly
        } else {
            Self::Buried
        }
    }
}

/// The cave of a bed, in the frame of its structure.
#[derive(Clone, Copy, Debug)]
struct Vault {
    middle: [f64; 2],
    /// Half the length of what it holds along both axes. The walls stand further out.
    half: [f64; 2],
    /// Blocks between what it holds and the walls, the least and the most.
    margin: [f64; 2],
    height: f64,
}

/// The place of one structure: what carries it, and what opens around it.
#[derive(Clone, Debug)]
pub struct Bed {
    /// The place that the structure was laid out around, and the heading that it was turned
    /// to: the cosine and the sine.
    origin: [f64; 2],
    turn: [f64; 2],
    /// The corners between which its solid parts lie before they are turned, with the rock
    /// that stays around them.
    low: [f64; 2],
    high: [f64; 2],
    /// The lowest height that may be open: the structure lies on the rock below it.
    base: i32,
    /// The lowest height that stays closed: the rock below the structure, also where a
    /// part of it reaches deeper than the height that it lies on.
    ground: i32,
    /// The highest block of the structure.
    top: i32,
    lying: Lying,
    vault: Option<Vault>,
    /// The corners between which the bed keeps, opens or closes anything. It has no lower
    /// end: an opening that reaches into the kept rock ends on it, however deep it began.
    min: [i32; 3],
    max: [i32; 3],
}

/// What `Bed::new` needs to know about a structure that has been laid out.
pub struct Laid {
    /// The anchor, on whose height the structure lies.
    pub anchor: [i32; 3],
    /// The cosine and the sine of its heading.
    pub turn: [f64; 2],
    /// The corners between which its solid parts lie, counted from the anchor before the
    /// structure is turned.
    pub low: [f64; 2],
    pub high: [f64; 2],
    /// Its lowest and highest block.
    pub bottom: i32,
    pub top: i32,
    pub lying: Lying,
    pub hash: u64,
}

impl Bed {
    pub fn new(hall: &Hall, laid: Laid) -> Self {
        let Laid {
            anchor,
            turn,
            low,
            high,
            bottom,
            top,
            lying,
            hash,
        } = laid;
        let shell = f64::from(SHELL);
        let (low, high) = (low.map(|v| v - shell), high.map(|v| v + shell));
        let draw = |n: i32, [least, most]: [i32; 2]| {
            f64::from(least) + f64::from(most - least) * noise::unit(noise::hash(hash, n, 1, 0))
        };
        let base = anchor[1];
        let ground = base.min(bottom) - SHELL;
        let middle = [0, 1].map(|i| (low[i] + high[i]) / 2.0);
        let half = [0, 1].map(|i| (high[i] - low[i]) / 2.0);
        let margin = hall.margin.map(f64::from);
        let height = (f64::from(top - base + 1) + draw(10, hall.headroom)).max(LOWEST);
        let vault = match lying {
            Lying::Open => Some(Vault {
                middle,
                half,
                margin,
                height,
            }),
            Lying::Partly => {
                // Around one end of the longer side.
                let long = usize::from(half[1] > half[0]);
                let end = if noise::hash(hash, 11, 1, 0) & 1 == 0 {
                    1.0
                } else {
                    -1.0
                };
                let mut vault = Vault {
                    middle,
                    half,
                    margin,
                    height,
                };
                vault.middle[long] += end * half[long] * (1.0 - END);
                vault.half[long] = half[long] * END;
                Some(vault)
            }
            Lying::Buried => None,
        };
        let origin = [f64::from(anchor[0]) + 0.5, f64::from(anchor[2]) + 0.5];
        let mut bed = Self {
            origin,
            turn,
            low,
            high,
            base,
            ground,
            top,
            lying,
            vault,
            min: [0; 3],
            max: [0; 3],
        };
        // Every corner of what it keeps or opens, turned to the world.
        let mut corners = vec![];
        let mut add = |low: [f64; 2], high: [f64; 2]| {
            for (x, z) in [
                (low[0], low[1]),
                (low[0], high[1]),
                (high[0], low[1]),
                (high[0], high[1]),
            ] {
                corners.push(bed.world([x, z]));
            }
        };
        add(low, high);
        if let Some(vault) = vault {
            let far = [0, 1].map(|i| vault.half[i] + vault.margin[1]);
            add(
                [0, 1].map(|i| vault.middle[i] - far[i]),
                [0, 1].map(|i| vault.middle[i] + far[i]),
            );
        }
        let least = |i: usize| corners.iter().map(|c| c[i]).fold(f64::INFINITY, f64::min);
        let most = |i: usize| {
            corners
                .iter()
                .map(|c| c[i])
                .fold(f64::NEG_INFINITY, f64::max)
        };
        let above = vault.map_or(top + SHELL, |v| (base + v.height.ceil() as i32).max(top));
        let ([west, east], [north, south]) = (around(least(0), most(0)), around(least(1), most(1)));
        bed.min = [west, i32::MIN, north];
        bed.max = [east, above, south];
        bed
    }

    fn world(&self, [x, z]: [f64; 2]) -> [f64; 2] {
        let [cos, sin] = self.turn;
        [
            self.origin[0] + x * cos - z * sin,
            self.origin[1] + x * sin + z * cos,
        ]
    }

    /// A column in the frame of the structure.
    fn local(&self, at: [i32; 2]) -> [f64; 2] {
        let [cos, sin] = self.turn;
        let x = f64::from(at[0]) + 0.5 - self.origin[0];
        let z = f64::from(at[1]) + 0.5 - self.origin[1];
        [x * cos + z * sin, z * cos - x * sin]
    }

    pub fn touches(&self, min: [i32; 3], max: [i32; 3]) -> bool {
        (0..3).all(|i| self.min[i] <= max[i] && self.max[i] >= min[i])
    }

    /// Whether it may keep or open any place of a column.
    pub fn is_near(&self, [x, z]: [i32; 2]) -> bool {
        (self.min[0]..=self.max[0]).contains(&x) && (self.min[2]..=self.max[2]).contains(&z)
    }

    /// Whether a hall may open in a column.
    pub fn opens_near(&self, at: [i32; 2]) -> bool {
        self.vault.is_some() && self.is_near(at)
    }

    /// How far a column lies from the middle of the hall (0) toward its walls (1), to the
    /// third power. The floor of a room stays level and its ceiling high until close to
    /// the walls that way, where a room would already rise and fall.
    fn away(&self, g: &Generator, at: [i32; 2]) -> Option<f64> {
        let vault = self.vault?;
        let place = self.local(at);
        // The walls come nearer and stand back in wide bays, each of its own depth.
        let lobe = (caverns::flat_noise(g, LOBE, 2, 31, at) - 0.25) * 2.0;
        let margin = vault.margin[0] + (vault.margin[1] - vault.margin[0]) * lobe.clamp(0.0, 1.0);
        let [u, v] =
            [0, 1].map(|i| ((place[i] - vault.middle[i]) / (vault.half[i] + margin)).abs());
        // Between an ellipse and a rectangle, so that the corners of the structure fit.
        Some(u * u * u + v * v * v)
    }

    /// The heights that nothing opens in a column: the ground that the structure lies on,
    /// and all of the rock around one that is buried.
    pub fn kept(&self, g: &Generator, at: [i32; 2]) -> Option<[i32; 2]> {
        if !self.is_near(at) {
            return None;
        }
        let place = self.local(at);
        let under = (0..2).all(|i| self.low[i] <= place[i] && place[i] <= self.high[i]);
        if self.lying == Lying::Buried {
            return under.then_some([self.ground, self.top + SHELL]);
        }
        (under || self.away(g, at).is_some_and(|away| away < 1.0))
            .then_some([self.ground, self.base - 1])
    }

    /// The lowest and highest place that the hall opens in a column, before `caverns::kept`.
    pub fn opening(&self, g: &Generator, at: [i32; 2], column: &Column) -> Option<[i32; 2]> {
        if !self.opens_near(at) {
            return None;
        }
        let away = self.away(g, at).filter(|away| *away < 1.0)?;
        let [low, high] = caverns::room(g, at, away, self.vault?.height)?;
        let base = f64::from(self.base);
        caverns::below_roof([base + low, base + high], column)
    }
}

/// What the hall of a bed opens in a column: what `caverns::kept` leaves of it. Sealed
/// caverns stay sealed, so a hall that would meet one or the rock around it opens nothing
/// in that column.
fn hall(g: &Generator, bed: &Bed, at: [i32; 2], column: &Column) -> Option<[i32; 2]> {
    let hall = bed.opening(g, at, column)?;
    let [low, high] = caverns::kept(g, hall, column)?;
    let mut sealed = column.sealed.iter();
    (!sealed.any(|[from, to]| *from <= high && *to >= low)).then_some([low, high])
}

/// What the rock that beds keep leaves of an opening. Whatever is open ends on the ground
/// of a structure, however deep it began.
fn ends_on(opening: [i32; 2], kept: &[[i32; 2]]) -> Option<[i32; 2]> {
    kept.iter().try_fold(opening, |[low, high], [from, to]| {
        if low > *to || high < *from {
            return Some([low, high]);
        }
        (*to < high).then_some([to + 1, high])
    })
}

/// Notes in a column what the beds keep and what their halls open. The rooms, passages and
/// ramps of `caverns` come first.
pub fn lay(g: &Generator, beds: &[Bed], at: [i32; 2], column: &mut Column) {
    for bed in beds {
        if let Some(hall) = hall(g, bed, at, column) {
            column.openings.push(hall);
        }
    }
    // A hall asks what was sealed before, so the kept rock is noted after all halls.
    let before = column.sealed.len();
    let kept = beds.iter().filter_map(|bed| bed.kept(g, at));
    column.sealed.extend(kept);
    let kept = &column.sealed[before..];
    let mut left = 0;
    for i in 0..column.openings.len() {
        if let Some(opening) = ends_on(column.openings[i], kept) {
            column.openings[left] = opening;
            left += 1;
        }
    }
    column.openings.truncate(left);
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::worldgen::Settings;

    fn hall() -> Hall {
        Hall {
            open: 1.0,
            partly: 0.0,
            margin: [8, 8],
            headroom: [4, 4],
        }
    }

    /// Remains in the shape of a plus that reach 60 blocks along both axes, turned by an
    /// eighth of a circle: the corners of their outline then point along X and Z.
    fn plus(lying: Lying) -> Bed {
        let turn = [std::f64::consts::FRAC_1_SQRT_2; 2];
        Bed::new(
            &hall(),
            Laid {
                anchor: [0, -100, 0],
                turn,
                low: [-60.0; 2],
                high: [60.0; 2],
                bottom: -100,
                top: -95,
                lying,
                hash: 7,
            },
        )
    }

    #[test]
    fn no_bed_keeps_or_opens_anything_further_from_its_anchor_than_reach_says() {
        let g = Generator::new(2026, Settings::default()).unwrap();
        let far = reach(60.0, &hall());
        for lying in [Lying::Buried, Lying::Open, Lying::Partly] {
            let bed = plus(lying);
            for beyond in far + 1..far + 64 {
                for at in [[beyond, 0], [-beyond, 0], [0, beyond], [0, -beyond]] {
                    assert!(!bed.is_near(at), "{lying:?} is near {at:?}, beyond {far}");
                    assert_eq!(bed.kept(&g, at), None, "{lying:?} keeps rock at {at:?}");
                }
            }
        }
    }

    #[test]
    fn what_a_bed_closes_far_below_it_is_found_from_there() {
        let g = Generator::new(2026, Settings::default()).unwrap();
        let bed = plus(Lying::Buried);
        let mut column = g.column(0, 0);
        // An opening that began far below the bed and reached into its rock.
        column.openings = vec![[-500, -98]];
        column.sealed = vec![];
        lay(&g, std::slice::from_ref(&bed), [0, 0], &mut column);
        assert!(column.openings.is_empty(), "open below remains");
        assert!(
            bed.touches([0, -500, 0], [15, -485, 15]),
            "a chunk far below does not find the bed that closes it"
        );
    }

    #[test]
    fn nothing_opens_the_rock_that_a_bed_keeps() {
        let g = Generator::new(2026, Settings::default()).unwrap();
        let bed = plus(Lying::Open);
        let mut column = g.column(0, 0);
        column.openings = vec![[-130, -90], [-103, -101]];
        column.sealed = vec![];
        lay(&g, std::slice::from_ref(&bed), [0, 0], &mut column);
        let kept = bed.kept(&g, [0, 0]).unwrap();
        assert_eq!(kept, [-104, -101]);
        for y in kept[0]..=kept[1] {
            assert_eq!(column.opening(y), None, "open at {y}");
            assert!(column.is_kept(y), "a carver may open {y}");
        }
        assert_eq!(column.opening(-100), Some([-100, -90]));
    }

    #[test]
    fn a_hall_stays_out_of_a_sealed_cavern_and_the_rock_around_it() {
        let g = Generator::new(2026, Settings::default()).unwrap();
        let bed = plus(Lying::Open);
        let mut column = g.column(0, 0);
        column.underworld = Some((-40, 0));
        column.openings = vec![];
        column.sealed = vec![];
        let mut alone = column.clone();
        lay(&g, std::slice::from_ref(&bed), [0, 0], &mut alone);
        let [floor, ceiling] = alone.opening(-100).expect("a hall around the middle");
        assert_eq!(floor, -100);
        // The rock around a sealed cavern begins where the hall would end.
        column.sealed = vec![[ceiling, ceiling + 20]];
        lay(&g, std::slice::from_ref(&bed), [0, 0], &mut column);
        assert!(column.openings.is_empty(), "a hall opens a sealed cavern");
    }

    #[test]
    fn no_hall_is_higher_than_the_box_of_its_bed() {
        let g = Generator::new(2026, Settings::default()).unwrap();
        let mut column = g.column(0, 0);
        column.underworld = Some((-40, 0));
        let hall = Hall {
            headroom: [4, 9],
            ..hall()
        };
        let mut highest = i32::MIN;
        for hash in 0..64 {
            let bed = Bed::new(
                &hall,
                Laid {
                    anchor: [0, -100, 0],
                    turn: [1.0, 0.0],
                    low: [-20.0; 2],
                    high: [20.0; 2],
                    bottom: -100,
                    top: -95,
                    lying: Lying::Open,
                    hash,
                },
            );
            for x in -30..=30 {
                if let Some([_, high]) = bed.opening(&g, [x, 0], &column) {
                    assert!(high <= bed.max[1], "a hall of {hash} ends above its box");
                    highest = highest.max(high - bed.max[1]);
                    assert!(high - bed.base <= super::highest(5, &hall));
                }
            }
        }
        assert_eq!(highest, 0, "no hall reaches the top of its box");
    }
}
