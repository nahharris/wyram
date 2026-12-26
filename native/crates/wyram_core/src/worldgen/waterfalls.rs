//! Water that leaves an island: a pond, a brook to the edge, the fall and the mist it ends
//! in. Like every feature it fills only empty places, and each part stays within the reach
//! of one of its instances. The island shapes the bed, see `islands`.
use super::{
    Column, Feature, Generator, Realm,
    features::Instance,
    islands::{Brook, Isle},
    noise,
};

/// Proofs about the water, see `verification/README.md`.
#[cfg(kani)]
#[path = "../../../../../verification/kani/waterfalls.rs"]
pub(super) mod proofs;

/// The kind of feature that this is.
pub const KIND: u8 = 5;
/// Its reach has to hold a pond, and the middle of the coarsest cell that shows the fall.
pub const LEAST_RADIUS: i32 = 8;

/// Whether a feature of a realm is no waterfall, or one that can be made.
pub fn valid(f: &Feature, realm: Realm) -> bool {
    f.kind != KIND || (realm == Realm::Skies && f.radius >= LEAST_RADIUS && f.support_depth == 0)
}

/// What every instance along one brook knows.
#[derive(Clone, Copy, Debug)]
pub struct Water {
    brook: Brook,
    /// The lowest corner of the two by two columns in which the water falls.
    fall: [i32; 2],
    /// Blocks of falling water, and of mist below them.
    length: i32,
    mist: i32,
    hash: u64,
}

/// The waterfalls of one biome that can reach between two corners.
pub fn instances<'a>(
    g: &'a Generator,
    biome: usize,
    f: &'a Feature,
    min: [i32; 3],
    max: [i32; 3],
    out: &mut Vec<Instance<'a>>,
) {
    let Some(islands) = &g.settings.islands else {
        return;
    };
    let reach = f.radius + 4;
    let near = |i: usize, at: i32| at + reach >= min[i] && at - reach <= max[i];
    let corners = (
        [min[0] - reach, min[2] - reach],
        [max[0] + reach, max[2] + reach],
    );
    for isle in islands.isles(g.seed, corners.0, corners.1) {
        // All brooks of an island carry water, or none does: they share their beds.
        let hash = noise::hash(isle.hash ^ f.salt, 0, 2, 0);
        if noise::unit(hash) >= f.density {
            continue;
        }
        for (index, brook) in isle.brooks().enumerate() {
            let y = brook.level - f.height + 1;
            if y > max[1] || brook.level < min[1] {
                continue;
            }
            let pond = brook.column(0.0);
            if g.column(pond[0], pond[1]).skies != Some(biome) {
                continue;
            }
            let water = Water::new(&isle, brook, f, noise::hash(hash, index as i32, 1, 0));
            // Along the whole bed, so each of its columns lies within reach of one.
            let steps = (isle.reach() / f64::from(f.radius)).ceil() as i32;
            let along = (0..steps).map(|step| brook.column(f64::from(step * f.radius)));
            for [x, z] in along.chain([water.fall]) {
                if near(0, x) && near(2, z) {
                    out.push(Instance {
                        anchor: [x, y, z],
                        feature: f,
                        realm: g.settings.biomes[biome].realm,
                        sea_level: g.settings.sea_level,
                        tree: None,
                        kelp: None,
                        lantern: 0,
                        outcrop: None,
                        water: Some(water),
                    });
                }
            }
        }
    }
}

impl Water {
    fn new(isle: &Isle, brook: Brook, f: &Feature, hash: u64) -> Self {
        let fall = isle.fall(&brook);
        let share = 0.55 + 0.45 * noise::unit(noise::hash(hash, 1, 0, 0));
        let whole = ((f64::from(f.height) * share) as i32).clamp(2.min(f.height), f.height);
        let mist = (whole / 4).clamp(1, 12).min(whole - 1);
        Self {
            brook,
            fall,
            length: whole - mist,
            mist,
            hash,
        }
    }

    /// The block of a cell with `p` in its middle, or 0. Distant cells show the fall if
    /// they hold its corner, so it is as wide as the cell and never lost between two.
    pub fn block(&self, f: &Feature, p: [i32; 3], column: &Column, cell: i32) -> u16 {
        let [x, y, z] = p;
        let below = self.brook.level - y;
        if below < 0 {
            return 0;
        }
        // Every column of the bed holds water, so none of it has air beside it.
        let bed = column
            .island
            .is_some_and(|(_, top)| top < self.brook.level && y > top);
        if bed && self.brook.bank([x, z]) < 0.0 {
            return f.block;
        }
        let beside = [x - self.fall[0], z - self.fall[1]];
        let inside = |v: i32| {
            if cell <= 2 {
                (0..=1).contains(&v)
            } else {
                v * 2 > -cell && v * 2 <= cell
            }
        };
        if beside.into_iter().all(inside) {
            return self.falling(f, below);
        }
        // Mist drifts a little way around the foot of the fall.
        let luck = noise::unit(noise::hash(self.hash, x, y, z));
        let foot = below - self.length;
        let away = beside.map(|v| (v * 2 - 1).abs() / 2).into_iter().max();
        let drifts = cell <= 2 && (-2..self.mist).contains(&foot) && away <= Some(2);
        if drifts && luck < 0.45 - 0.15 * f64::from(away.unwrap_or(0)) {
            return f.accent;
        }
        0
    }

    /// The water falls in one piece and ends in mist. Each height holds one kind of block,
    /// so the fall looks the same in chunks and in the cells of distant tiles.
    fn falling(&self, f: &Feature, below: i32) -> u16 {
        if below < self.length {
            f.block
        } else if below < self.length + self.mist {
            f.accent
        } else {
            0
        }
    }
}
