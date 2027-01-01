//! Broad Surface regions. A complete set of profiles enables the atlas.
//! The seven temperate profiles also work as a standalone regional map.
use super::{Field, Generator, Realm, noise, terrain::smooth};

const WOODS: usize = 0;
const GRASS: usize = 1;
const NEEDLES: usize = 2;
const FEN: usize = 3;
const RIVER: usize = 4;
const KARST: usize = 5;
const BOUGHS: usize = 6;
const TUNDRA: usize = 7;
const ICEFIELDS: usize = 8;
const RAINFORESTS: usize = 9;
const THORNLANDS: usize = 10;
const RED_DESERT: usize = 11;
const SALT_BASINS: usize = 12;
const FIRELANDS: usize = 13;
const HIGH_RANGES: usize = 14;
const CLOUD_FORESTS: usize = 15;
const CHALICE_FIELDS: usize = 16;
const GLASS_REEFS: usize = 17;
const WINTER_GARDENS: usize = 18;
const COASTS: usize = 19;
const COUNT: usize = 20;

pub(super) struct Region {
    pub land: usize,
    pub height: i32,
    pub exposed: bool,
    pub beds: Option<super::rifts::Beds>,
    pub water: f64,
    pub rim: bool,
    pub border: Border,
}

/// The two strongest candidates for this column. Keep the climate winner for
/// the terrain, air and structures. Its neighbor can lend soil and vegetation.
pub(super) struct Border {
    pub neighbor: usize,
    gap: f64,
    direction: f64,
}

impl Border {
    fn new(map: &Map, first: usize, second: usize) -> Self {
        Self {
            neighbor: map.ids[second],
            gap: if adjacent(first, second) {
                map.scores[first] - map.scores[second]
            } else {
                f64::INFINITY
            },
            // A rise in the same patch favors the same profile on either side.
            direction: if first < second { 1. } else { -1. },
        }
    }

    /// Small fingers of soil follow the larger groves, but the two boundaries
    /// need not coincide. All samples are in world space, including on tiles.
    pub fn borrow(&self, seed: u64, p: [f64; 3], detail: f64) -> (bool, bool) {
        if self.gap >= 0.036 {
            return (false, false);
        }
        let broad = field(seed, p, 37., 0x4752_4f57) - 0.5;
        let soil = 0.024 * broad + 0.036 * detail;
        let plants = 0.056 * broad + 0.016 * (field(seed, p, 15., 0x4c49_4d42) - 0.5);
        (
            self.direction * soil > self.gap,
            self.direction * plants > self.gap,
        )
    }
}

struct Map {
    ids: [usize; COUNT],
    scores: [f64; COUNT],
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
    matches!(
        (a.min(b), a.max(b)),
        (WOODS, GRASS..=BOUGHS)
            | (
                GRASS,
                NEEDLES | RIVER | THORNLANDS | HIGH_RANGES | CHALICE_FIELDS
            )
            | (NEEDLES, FEN | TUNDRA | HIGH_RANGES | CLOUD_FORESTS)
            | (
                FEN,
                RIVER | BOUGHS | TUNDRA | RAINFORESTS | CHALICE_FIELDS | COASTS
            )
            | (RIVER, KARST | RAINFORESTS | THORNLANDS | COASTS)
            | (KARST, BOUGHS | RAINFORESTS | RED_DESERT | FIRELANDS)
            | (BOUGHS, RAINFORESTS | CLOUD_FORESTS)
            | (TUNDRA, ICEFIELDS | HIGH_RANGES | WINTER_GARDENS | COASTS)
            | (ICEFIELDS, HIGH_RANGES | WINTER_GARDENS | COASTS)
            | (
                RAINFORESTS,
                FIRELANDS | CLOUD_FORESTS | CHALICE_FIELDS | COASTS
            )
            | (THORNLANDS, RED_DESERT | SALT_BASINS | CHALICE_FIELDS)
            | (RED_DESERT, SALT_BASINS | FIRELANDS | GLASS_REEFS)
            | (SALT_BASINS, GLASS_REEFS)
            | (FIRELANDS, CLOUD_FORESTS | GLASS_REEFS | COASTS)
            | (HIGH_RANGES, CLOUD_FORESTS)
    )
}

fn order(scores: &[f64]) -> (usize, usize) {
    let (mut first, mut second) = (0, 1);
    if scores[1] > scores[0] {
        (first, second) = (1, 0);
    }
    for i in 2..scores.len() {
        if scores[i] > scores[first] {
            (first, second) = (i, first);
        } else if scores[i] > scores[second] {
            second = i;
        }
    }
    (first, second)
}

impl Generator {
    pub(super) fn region_ids(&self) -> Option<[usize; COUNT]> {
        let range = self.realms[Realm::Surface as usize].clone();
        if !matches!(range.len(), 7 | COUNT) {
            return None;
        }
        let mut ids = [usize::MAX; COUNT];
        let n = range.len();
        for i in range {
            let profile = self.settings.biomes[i].grove.as_ref()?.profile as usize;
            if profile >= n || ids[profile] != usize::MAX {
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
        let mut all = [f64::NEG_INFINITY; COUNT];
        all[..7].copy_from_slice(&scores);
        let mut scores = all;
        if ids[COASTS] != usize::MAX {
            // Every new family grows out of compatible country. When another
            // strong but incompatible candidate approaches, leave a strip of
            // the parent between the two, including at three-way crossings.
            let mut extend = |family, desire: f64| {
                if desire < -0.095 {
                    return;
                }
                let mut parent = f64::NEG_INFINITY;
                let mut rival = f64::NEG_INFINITY;
                for (i, &score) in scores.iter().enumerate() {
                    if score.is_finite() {
                        if adjacent(i, family) {
                            parent = parent.max(score);
                        } else {
                            rival = rival.max(score);
                        }
                    }
                }
                scores[family] = parent + desire.min(1.5 * (parent - rival) - 0.024);
            };
            let uplift = field(self.seed, p, scale * 0.52, 0x5249_5345);
            let heat = field(self.seed, p, scale * 0.41, 0x4845_4154);
            let magic = field(self.seed, p, scale * 0.39, 0x574f_4e44);
            let dry = 0.35 - wet + 0.34 * (warm - 0.50);
            let ridge = uplift - 0.60 + 0.20 * (climate[2] - 0.6);
            extend(TUNDRA, 1.55 * (0.29 - warm));
            extend(ICEFIELDS, 1.80 * (0.19 - warm));
            extend(RAINFORESTS, 1.7 * (wet - 0.595).min(warm - 0.565));
            extend(THORNLANDS, 1.65 * dry.min(warm - 0.47));
            extend(RED_DESERT, 1.8 * (dry - 0.076).min(warm - 0.55));
            extend(SALT_BASINS, (0.425 - carbonate).min(0.63 - climate[2]));
            extend(FIRELANDS, 1.4 * (heat - 0.63).min(warm - 0.59));
            extend(HIGH_RANGES, 1.55 * ridge.min(0.55 - warm));
            extend(
                CLOUD_FORESTS,
                1.45 * (ridge + 0.08).min(wet - 0.525).min(warm - 0.31),
            );
            extend(CHALICE_FIELDS, 1.6 * (magic - 0.65).min(warm - 0.45));
            extend(GLASS_REEFS, 1.6 * (magic - 0.585).min(warm - 0.53));
            extend(WINTER_GARDENS, 1.6 * (magic - 0.595).min(0.28 - warm));
            // A strand can fringe any continent. Only the listed coastal
            // neighbors can exchange groves with it on the landward side.
            if height < 22. {
                let beach = 5. + field(self.seed, p, 120., 0x5449_4445) * 9.;
                scores[COASTS] = scores[order(&scores).0] + (beach - height) * 0.014;
            }
        }
        Some(Map {
            ids,
            scores,
            channel,
        })
    }

    pub(super) fn region(
        &self,
        climate: [f64; 6],
        p: [f64; 3],
        shaped: f64,
        detail: f64,
    ) -> Option<Region> {
        let map = self.region_map(climate, p, shaped)?;
        let (first, second) = order(&map.scores);
        let land = map.ids[first];
        let channel = map.channel;
        let strength = smooth((map.scores[first] - map.scores[second]) / 0.045);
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
            COASTS => {
                water = (1. - shaped / 12.).clamp(0., 1.);
                shaped
            }
            TUNDRA => shaped * 0.72 + 7. * pocket(140., 0x4845_4154),
            ICEFIELDS => shaped + 36. * pocket(180., 0x464c_4f45) + 10. * pocket(33., 0x5249_4654),
            RED_DESERT => {
                let mesa = pocket(245., 0x4d45_5341);
                let rise = 47. * smooth((mesa - 0.46) / 0.18);
                if self.settings.geology.is_empty() {
                    shaped + rise + ((shaped / 7.).floor() * 7. - shaped) * 0.73
                } else {
                    // Terrace the broad drainage surface. A continuous ramp
                    // avoids a sudden five-block jump at each ledge.
                    let base = shaped - detail * smooth(shaped / 22.);
                    let phase = base.rem_euclid(12.) / 12.;
                    base + 3. * (smooth((phase - 0.16) / 0.68) - phase) + rise
                }
            }
            SALT_BASINS => {
                let pan = pocket(270., 0x5341_4c54);
                1. + 13. * smooth((pan - 0.46) / 0.36)
            }
            FIRELANDS => {
                let cone = pocket(300., 0x5645_4e54);
                shaped + 100. * smooth((cone - 0.32) / 0.48) - 35. * smooth((cone - 0.75) / 0.1)
            }
            HIGH_RANGES => {
                let fold = pocket(402., 0x5241_4e47);
                let crest = 1. - (fold - 0.5).abs() * 2.;
                shaped
                    + (90. + 325. * crest.powi(3) + 34. * pocket(80., 0x544f_5253))
                        * smooth((shaped - 6.) / 63.)
            }
            CLOUD_FORESTS => shaped + 60. + 85. * pocket(180., 0x4d49_5354),
            WINTER_GARDENS => shaped + 18. * pocket(90., 0x444f_4d45),
            _ => shaped,
        };
        let rise = if first >= TUNDRA { 480. } else { 8. };
        let height = (shaped + (target - shaped).clamp(-60., rise) * strength * smooth(shaped / 5.))
            .floor() as i32;
        // On the outer continents, let the old regional relief control
        // erosion. Ice cuts wide floors, running water cuts narrow notches,
        // wind piles transverse ridges and waves lower coastal benches.
        let height = if !self.settings.geology.is_empty() && p[0].abs().max(p[2].abs()) > 10_000. {
            let scour = (1. - (channel / 0.13).abs()).max(0.);
            let trough = smooth(scour * 1.7);
            let change = match first {
                ICEFIELDS | TUNDRA => -trough * (shaped * 0.63).min(184.),
                HIGH_RANGES | CLOUD_FORESTS => -trough * shaped.min(280.) * 0.39,
                RIVER => -scour.powi(3) * shaped.min(140.),
                THORNLANDS | RED_DESERT => {
                    let wind =
                        (p[0] + 0.43 * p[2] + pocket(185., 0x44554e45) * 70.).rem_euclid(104.);
                    (wind / 78.).min((104. - wind) / 26.) * 18.
                }
                GRASS | FEN if shaped < 105. => (46. - shaped) * 0.54,
                COASTS => -2.5 * smooth(water),
                _ => 0.,
            };
            height + (change * strength * smooth(shaped / 12.)).round() as i32
        } else {
            height
        };
        let limit = if first >= TUNDRA && self.settings.geology.is_empty() {
            self.settings
                .realms
                .highest_land
                .min(self.settings.realms.skies[0] - 1)
        } else {
            self.settings.realms.highest_land
        };
        let height = height.clamp(-4, limit);
        let rift = if map.ids[COASTS] != usize::MAX {
            super::rifts::section(
                self.seed,
                self.settings.rift_spread,
                p[0] as i32,
                p[2] as i32,
                height,
            )
        } else {
            None
        };
        Some(Region {
            land,
            height: rift.as_ref().map_or(height, |r| r.height),
            beds: rift.as_ref().map(|r| r.beds),
            exposed: rift.is_some_and(|r| {
                if self.settings.geology.is_empty() || !r.exposed {
                    return r.exposed;
                }
                // Cover builds up at the foot and lip. Heavy deposits can
                // bury even the centre of the scarp in some stretches.
                let cover = pocket(47., 0x5343_4152);
                r.scour > smooth((cover - 0.23) / 0.46)
            }),
            water,
            rim,
            border: Border::new(&map, first, second),
        })
    }

    pub(super) fn region_air(
        &self,
        climate: [f64; 6],
        p: [f64; 3],
        shaped: f64,
    ) -> Option<[f64; COUNT]> {
        let Map { ids, scores, .. } = self.region_map(climate, p, shaped)?;
        let best = scores[order(&scores).0];
        let mut weights = [0.; COUNT];
        let mut total = 0.;
        for (i, id) in ids
            .into_iter()
            .enumerate()
            .take(self.realms[Realm::Surface as usize].len())
        {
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

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_same_patch_favors_the_same_grove_from_either_side() {
        // Deliberately scramble the palette order. It must not steer the patch.
        let mut map = Map {
            ids: std::array::from_fn(|i| {
                if i == 0 {
                    6
                } else if i == 6 {
                    0
                } else {
                    i
                }
            }),
            scores: [0.; COUNT],
            channel: 0.,
        };
        let grass = Border::new(&map, WOODS, GRASS);
        let wood = Border::new(&map, GRASS, WOODS);
        assert_eq!((grass.neighbor, wood.neighbor), (1, 6));
        let incompatible = Border::new(&map, NEEDLES, BOUGHS);
        map.scores[WOODS] = 0.04;
        let interior = Border::new(&map, WOODS, GRASS);
        let mut seen = [[false; 2]; 2];
        let mut changes = 0;
        let mut last = None;
        for x in -1024..1024 {
            let p = [f64::from(x), 0., -43.];
            let detail = field(2026, p, 13., 0x4544_4745) - 0.5;
            let (soil, plants) = grass.borrow(2026, p, detail);
            assert_eq!(wood.borrow(2026, p, detail), (!soil, !plants));
            for b in [&incompatible, &interior] {
                assert_eq!(b.borrow(2026, p, detail), (false, false));
            }
            seen[soil as usize][plants as usize] = true;
            if last.replace(plants).is_some_and(|v| v != plants) {
                changes += 1;
            }
        }
        assert_eq!(seen, [[true; 2]; 2]);
        // Many distinct stands, with runs long enough to avoid per-block speckle.
        assert!(
            (10..256).contains(&changes),
            "{changes} changes in 2048 blocks"
        );
    }
}
