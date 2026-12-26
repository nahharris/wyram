//! Broad Surface regions. Only a complete set of seven cooperating groves
//! opts in. Older worlds and custom biome mixes keep the climate picker.
use super::{Field, Generator, Realm, noise, terrain::smooth};

const WOODS: usize = 0;
const GRASS: usize = 1;
const NEEDLES: usize = 2;
const FEN: usize = 3;
const RIVER: usize = 4;
const KARST: usize = 5;
const BOUGHS: usize = 6;

pub(super) struct Region {
    pub land: usize,
    pub height: i32,
    pub water: f64,
    pub rim: bool,
}

struct Map {
    ids: [usize; 7],
    scores: [f64; 7],
    channel: f64,
}

fn field(seed: u64, p: [f64; 3], scale: f64, salt: u64) -> f64 {
    noise::sample(
        seed,
        Field {
            scale,
            salt,
            octaves: 2,
        },
        p,
    )
}

// A cold stand and a warm fig grove can each approach Woodland. When
// their scores almost tie, keep a strip of Woodland between them.
fn adjacent(a: usize, b: usize) -> bool {
    a == WOODS
        || b == WOODS
        || matches!(
            (a.min(b), a.max(b)),
            (GRASS, NEEDLES | RIVER)
                | (NEEDLES, FEN)
                | (FEN, RIVER | BOUGHS)
                | (RIVER, KARST)
                | (KARST, BOUGHS)
        )
}

fn order(scores: &[f64; 7]) -> (usize, usize) {
    let (mut first, mut second) = (0, 1);
    if scores[1] > scores[0] {
        (first, second) = (1, 0);
    }
    for i in 2..7 {
        if scores[i] > scores[first] {
            (first, second) = (i, first);
        } else if scores[i] > scores[second] {
            second = i;
        }
    }
    (first, second)
}

impl Generator {
    pub(super) fn region_ids(&self) -> Option<[usize; 7]> {
        let range = self.realms[Realm::Surface as usize].clone();
        if range.len() != 7 {
            return None;
        }
        let mut ids = [usize::MAX; 7];
        for i in range {
            let profile = self.settings.biomes[i].grove.as_ref()?.profile as usize;
            if ids[profile] != usize::MAX {
                return None;
            }
            ids[profile] = i;
        }
        Some(ids)
    }

    fn region_map(&self, climate: [f64; 6], p: [f64; 3], height: f64) -> Option<Map> {
        let ids = self.region_ids()?;
        // Climate settings control family scale without enlarging individual
        // stands. Keep the small field as a weak local influence on the edge.
        let scale = self.settings.fields[3].scale * 6.;
        let regional =
            |axis: usize, size| field(self.seed, p, size, self.settings.fields[axis].salt);
        let warm = 0.92 * regional(3, scale) + 0.08 * climate[0] - height.max(0.) * 0.00028;
        let wet = 0.92 * regional(4, self.settings.fields[4].scale * 8.) + 0.08 * climate[1];
        let carbonate = field(self.seed, p, scale * 0.74, 0x4c49_4d45);
        let channel = field(self.seed, p, scale * 0.45, 0x5249_5645) - 0.5;
        let low = smooth((climate[2] - 0.54) / 0.23);
        let mut scores = [
            0.,
            0.394 - wet,
            0.362 - warm,
            wet - 0.612 - 0.26 * low - (warm - 0.6).max(0.) * 0.42,
            0.107 - channel.abs() - 0.25 * low - (0.37 - warm).max(0.) - (0.31 - wet).max(0.),
            (warm - 0.528).min(0.456 - carbonate) + 0.16 * (0.57 - wet),
            (warm - 0.52).min(wet - 0.516) + 0.035 * low,
        ];
        let (first, _) = order(&scores);
        if first != WOODS {
            let rival = (1..7)
                .filter(|&i| i != first && !adjacent(i, first))
                .map(|i| scores[i])
                .fold(f64::NEG_INFINITY, f64::max);
            scores[WOODS] = scores[WOODS].max(rival + 0.036);
        }
        Some(Map {
            ids,
            scores,
            channel,
        })
    }

    pub(super) fn region(&self, climate: [f64; 6], p: [f64; 3], shaped: f64) -> Option<Region> {
        let Map {
            ids,
            scores,
            channel,
        } = self.region_map(climate, p, shaped)?;
        let (first, second) = order(&scores);
        let land = ids[first];
        let strength = smooth((scores[first] - scores[second]) / 0.045);
        let elevation = self.settings.realms.ground(shaped, 0.);
        let mut rim = false;
        // Do not move the ocean boundary or cut through the guaranteed
        // underworld cover. Only low inland basins reach the water table.
        let pocket = |scale, salt| field(self.seed, p, scale, salt);
        let mut water = (1. - channel.abs() / 0.056).max(0.);
        let target = match first {
            RIVER => {
                // A long valley should not read as a straight canal. Bend the
                // watercourse locally within its banks and break up the bars.
                let bend = 0.029 * (pocket(109., 0x4245_4e44) - 0.5);
                let bar = pocket(29., 0x4241_5253);
                let cut = (channel + bend + 0.008 * (bar - 0.5)).abs();
                water = (1. - cut / (0.044 + 0.024 * bar)).max(0.);
                let depth = 2. + 3. * pocket(95., 0x4445_5054);
                let bank = (2.5 + 3. * bar) * smooth((0.84 - water) / 0.47)
                    - depth * smooth((water - 0.78) / 0.19)
                    + 1.5 * (bar - 0.5);
                let terrace = smooth((0.5 - water) / 0.50);
                bank + (shaped - bank).max(0.) * terrace
            }
            FEN => {
                let pools = pocket(46., 0x4645_4e53);
                water = (0.8 * pools + 0.2 * water).clamp(0., 1.);
                3.5 - 5.6 * smooth((water - 0.30) / 0.47) + (pocket(12., 0x5245_4544) - 0.5) * 2.
            }
            KARST => {
                let sink = pocket(93., 0x5349_4e4b);
                rim = (0.644..0.72).contains(&sink) && strength > 0.5 && elevation > 8;
                // A low saddle cuts through the lip, and the floor stays
                // damp even in hollows far from a river.
                let saddle = smooth((pocket(125., 0x5241_4d50) - 0.35) / 0.34);
                let depth = 6. * smooth((sink - 0.48) / 0.19)
                    + 23. * smooth((sink - 0.665) / 0.084) * saddle;
                water = water.max(0.62 * smooth((sink - 0.72) / 0.08) * strength);
                (shaped - depth).max(0.)
            }
            _ => shaped,
        };
        let height = (shaped + (target - shaped).clamp(-60., 8.) * strength * smooth(shaped / 5.))
            .floor() as i32;
        let height = height.clamp(-4, self.settings.realms.highest_land);
        Some(Region {
            land,
            height,
            water,
            rim,
        })
    }

    pub(super) fn region_air(
        &self,
        climate: [f64; 6],
        p: [f64; 3],
        shaped: f64,
    ) -> Option<[f64; 7]> {
        let Map { ids, scores, .. } = self.region_map(climate, p, shaped)?;
        let best = scores[order(&scores).0];
        let mut weights = [0.; 7];
        let mut total = 0.;
        for (i, id) in ids.into_iter().enumerate() {
            let w = smooth(1. - (best - scores[i]) / 0.095);
            weights[id - self.realms[Realm::Surface as usize].start] = w;
            total += w;
        }
        Some(weights.map(|v| v / total))
    }

    // Look up each population separately. A grove can have its own landmarks
    // and still share the same winning Woodland remains across a border.
    pub(super) fn structure_owner(&self, land: usize, salt: u64) -> usize {
        let biome = &self.settings.biomes[land];
        if biome.structures.iter().any(|s| s.salt == salt)
            || biome.grove.as_ref().is_none_or(|g| g.profile == 0)
        {
            return land;
        }
        self.realms[Realm::Surface as usize]
            .clone()
            .find(|&i| {
                self.settings.biomes[i]
                    .grove
                    .as_ref()
                    .is_some_and(|g| g.profile == 0)
            })
            .unwrap_or(land)
    }
}
