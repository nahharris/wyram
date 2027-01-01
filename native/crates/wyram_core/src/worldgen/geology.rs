//! Reconstruct neighbouring plates before sampling smaller landforms.
//! Each continental envelope fits inside a 9,850 block radius.
use super::{
    Field,
    noise::{self, hash},
    terrain::smooth,
};

#[cfg(kani)]
#[path = "../../../../../verification/kani/geology.rs"]
mod proofs;

const SPAN: i32 = 20_000;

// Signed remainder would put a different ocean on the negative side of zero.
fn offset(v: i32) -> i32 {
    v.rem_euclid(SPAN)
        - if v.rem_euclid(SPAN) >= SPAN / 2 {
            SPAN
        } else {
            0
        }
}

fn ocean_passage(x: i32, z: i32) -> bool {
    let a = offset(x);
    let b = offset(z);
    a * a + b * b >= 9850 * 9850
}

fn district(v: i32) -> i32 {
    v.div_euclid(SPAN) + i32::from(v.rem_euclid(SPAN) >= SPAN / 2)
}

struct Margin {
    positions: [[i32; 3]; 5],
    join: f64,
    old: f64,
    shortening: f64,
    slip: f64,
}

// Integrate both plates. Reversal leaves an old suture in the overriding
// plate. Later shear offsets the belt along strike.
fn margin(seed: u64, x: i32, z: i32) -> Margin {
    let mut left = 0.;
    let mut right = 0.;
    let mut old = 0.;
    let mut slip = 0.;
    let mut positions = [[0; 3]; 5];
    for (epoch, position) in positions.iter_mut().enumerate().skip(2) {
        let age = epoch as i32;
        let motion = |i| hash(seed, i, age, z);
        let a = motion(x);
        let b = motion(x + 1);
        left += (a % 801) as f64 - 400.;
        right += (b % 801) as f64 - 400.;
        slip += ((a >> 16) % 401) as f64 - ((b >> 16) % 401) as f64;
        *position = [left as i32, right as i32, slip as i32];
        if age == 2 {
            old = (left + right) * 0.5;
        }
    }
    Margin {
        positions,
        join: (left + right) * 0.5,
        old,
        shortening: left - right,
        slip,
    }
}

pub(super) fn relief(
    seed: u64,
    p: [f64; 3],
    (original, detail): (f64, f64),
    f: [f64; 6],
) -> (f64, f64) {
    let (i, j) = (district(p[0] as i32), district(p[2] as i32));
    if ocean_passage(p[0] as i32, p[2] as i32) {
        return (-143., 0.);
    }
    let x = f64::from(offset(p[0] as i32));
    let z = f64::from(offset(p[2] as i32));
    let radius = (x * x + z * z).sqrt();
    let fade = smooth((radius - 9150.) / 700.);
    let shelf = |height: f64| height * (1. - fade) - 143. * fade;
    // The starting archipelago keeps its existing shorelines and dry starts.
    if (i, j) == (0, 0) {
        return (shelf(original), detail * (1. - fade));
    }
    let k = hash(seed, i, 0x504c4154, j);
    let m = margin(seed, i, j);
    let (u, v) = if k & 1 == 0 { (x, z) } else { (z, x) };
    let u = u - m.join;
    let v = v - m.slip * smooth((u + 500.) / 1000.);
    let width = 7300. + ((k >> 8) % 1600) as f64;
    let distance = (u * u + v * v * 1.26).sqrt();
    let broken = k.is_multiple_of(8);
    let edge = if broken {
        // A drowned continental shelf with an arc of separate volcanic islands.
        1050. - (distance - 5080.).abs() + (f[2] - 0.55) * 4800.
    } else {
        width - distance + (f[0] - 0.5) * 5200. + (f[5] - 0.5) * 320.
    };
    let edge = edge.min(9850. - radius);
    let arc = u - 0.085 * v - 3950. - (f[2] - 0.5) * 1300.;
    let convergence = (m.shortening / 900.).clamp(0., 1.);
    let fold = 1. - smooth(arc.abs() / 1220.);
    let trench = 1. - smooth((arc - 2900.).abs() / 620.);
    let old = 1. - smooth((u + m.join - m.old + 2350. + 0.15 * v).abs() / 720.);
    let inland = smooth(edge / 620.);
    let uplift = convergence * (fold * fold * (480. + f[2] * 245.) - trench * 125.);
    let erosion = (f[1] * 0.65 + 0.2) * old;
    let basin = (-m.shortening / 850.).clamp(0., 1.) * fold * 74.;
    let emerged = (edge * 0.13).min(62.)
        + inland * (original * 0.49 + uplift + 96. * (old - erosion) - basin);
    if edge <= 0. {
        (
            shelf((edge * 0.062 - convergence * trench * 50.).max(-143.)),
            0.,
        )
    } else {
        let base = (emerged - inland * detail * 0.49).max(0.);
        let height = shelf(emerged.max(0.));
        (height, height - shelf(base))
    }
}

use super::{Column, Generator};

/// Ordered starts are shared by the point, chunk and distant readers. Keep the
/// original host at the far side of every finite lens, including intersecting ones.
#[derive(Debug, Clone)]
pub(super) struct Profile {
    pub water: super::Water,
    pub bands: Vec<(i32, u16)>,
    pub soil: Option<u16>,
    pub lifted: u16,
    pub hollow: Option<Hollow>,
    flank: std::sync::OnceLock<i32>,
}

fn lens(bands: &mut Vec<(i32, u16)>, start: i32, end: i32, id: u16) {
    if start >= end || start <= bands[0].0 {
        return;
    }
    let a = bands.partition_point(|&(y, _)| y < start);
    let b = bands.partition_point(|&(y, _)| y <= end);
    let after = bands[b - 1].1;
    bands.splice(a..b, [(start, id), (end, after)]);
}

// First palette slot for each host, in the order of the three Atlas tables.
const START: [usize; 31] = [
    0, 5, 8, 10, 13, 17, 19, 21, 24, 27, 29, 31, 33, 38, 42, 45, 48, 50, 53, 56, 59, 61, 64, 67,
    72, 76, 79, 82, 84, 86, 88,
];

fn variety(host: usize, key: u64) -> usize {
    START[host] + (key % (START[host + 1] - START[host]) as u64) as usize
}

// The survey grid identifies sediment sources. Reconstruct a point in
// each bed's own plate frame, then follow the irregular depositional basin.
struct Basin {
    seed: u64,
    x: i32,
    z: i32,
}

impl Basin {
    const SIZE: i32 = 1792;
    fn key(&self) -> u64 {
        hash(
            self.seed,
            self.x.div_euclid(Self::SIZE),
            0x424544,
            self.z.div_euclid(Self::SIZE),
        )
    }

    // Across each contact the neighbouring bed wedges in from above.
    // Stack by source coordinates, so even where four lobes meet the
    // order stays fixed. Round cumulative heights, never individual beds.
    fn deposit(&self, bottom: i32, top: i32, mut start: impl FnMut(i32, u64)) {
        const REACH: i32 = 112;
        let bracket = |v: i32| {
            let q = (v - REACH).div_euclid(Self::SIZE);
            let w = smooth(f64::from(v - (q + 1) * Self::SIZE + REACH) / f64::from(2 * REACH));
            [(q, 1. - w), (q + 1, w)]
        };
        let mut share = 0.;
        let mut y = bottom;
        for (i, a) in bracket(self.x) {
            for (j, b) in bracket(self.z) {
                share += a * b;
                let end = bottom + (f64::from(top - bottom) * share).round() as i32;
                if end > y {
                    start(y, hash(self.seed, i, 0x424544, j));
                    y = end;
                }
            }
        }
    }
}

fn field(seed: u64, x: i32, z: i32, scale: f64, salt: u64) -> f64 {
    noise::sample(
        seed,
        Field {
            scale,
            octaves: 2,
            salt,
        },
        [f64::from(x), 0., f64::from(z)],
    )
}

fn basin(seed: u64, x: i32, z: i32, age: usize) -> Basin {
    let (i, j) = (district(x), district(z));
    let m = margin(seed, i, j);
    let horizontal = hash(seed, i, 0x504c4154, j) & 1 == 0;
    let (u, v) = if horizontal { (x, z) } else { (z, x) };
    let right = f64::from(offset(u)) >= m.join;
    let travel = |t: usize| {
        let [left, east, shear] = m.positions[t];
        if right { (east, shear) } else { (left, 0) }
    };
    let (now, slip) = travel(4);
    let (then, old) = travel(age);
    let (u, v) = (u - now + then, v - slip + old);
    let (x, z) = if horizontal { (u, v) } else { (v, u) };
    let drift = |salt| ((field(seed, x, z, 611., salt) - 0.5) * 456.).round() as i32;
    Basin {
        seed,
        x: x + drift(0x424e_4458),
        z: z + drift(0x424e_445a),
    }
}

fn source_key(seed: u64, x: i32, z: i32, age: usize) -> u64 {
    basin(seed, x, z, age).key()
}

// Moisture in thousandths. Intervening relief can remove water but cannot
// create it. Keep the residual separate from local fog and spring inputs.
fn across_divide(supply: u16, ridge: i16, basin: i16) -> u16 {
    let rise = (i32::from(ridge) - i32::from(basin)).clamp(0, 500) as u32;
    (u32::from(supply) * (1000 - rise) / 1000) as u16
}

fn former_relief(seed: u64, x: i32, z: i32, age: usize) -> i16 {
    let shelf = [0.5, 0.36, 0.56, 0.47, 0.48][age];
    let crust = field(seed, x, z, 4900., 0x434f4153);
    let folds = field(seed, x, z, 1070., 0x52414e47);
    let uplift = [90., 240., 150., 470., 310.][age];
    ((crust - shelf) * 670. + (folds - 0.5) * uplift) as i16
}

fn prevailing(seed: u64, z: i32) -> i32 {
    if ((z as f64 / 13000.) + (seed % 997) as f64 * 0.013).sin() >= 0. {
        1
    } else {
        -1
    }
}

fn former_supply(seed: u64, old: &Basin, age: usize, height: i16) -> u16 {
    let (x, z) = (old.x, old.z);
    let wind = prevailing(seed, z);
    let h = |dx| former_relief(seed, x - dx * wind, z, age);
    let feed = field(seed, x, z, 2800., 0x57455453) * 680.;
    let sea = if h(1600) <= 0 { 310. } else { 70. };
    across_divide((feed + sea) as u16, h(384).max(h(900)), height)
}

/// Basin identity and reconstructed source location, relief above the sea
/// of the time, prevailing flow, temperature (tenths C), moisture and ice.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct ClimateRecord {
    pub basin: u64,
    pub origin: (i32, i32),
    pub elevation: i16,
    pub eastward: bool,
    pub temperature: i16,
    pub moisture: u16,
    pub ice: bool,
    pub island: bool,
}

impl Generator {
    /// Old climates depend only on their own plate reconstruction. Modern
    /// biome edits cannot reach back into an earlier habitat.
    pub fn climate_history(&self, x: i32, z: i32) -> [ClimateRecord; 6] {
        let c = self.column(x, z);
        std::array::from_fn(|age| {
            let old = basin(self.seed, x, z, age.min(4));
            let (u, v) = if age == 5 { (x, z) } else { (old.x, old.z) };
            let wind = prevailing(self.seed, v);
            let height = if age == 5 {
                (c.height - self.settings.sea_level) as i16
            } else {
                former_relief(self.seed, u, v, age)
            };
            let wet = if age == 5 {
                (c.climate[1] * 1000.) as u16
            } else {
                former_supply(self.seed, &old, age, height)
            };
            let warmth = if age == 5 {
                c.climate[0]
            } else {
                field(self.seed, u, v, 5600., 0x48454154)
            };
            let t = ([175, 135, 110, 125, 40, 120][age] as f64 + (warmth - 0.5) * 340.
                - f64::from(height.max(0)) * 0.64) as i16;
            let island = if age == 5 {
                c.island.is_some()
            } else {
                self.settings
                    .islands
                    .as_ref()
                    .is_some_and(|s| s.at(self.seed, [u as f64, 0., v as f64]).is_some())
                    && age >= (old.key() % 5) as usize
            };
            ClimateRecord {
                basin: old.key(),
                origin: (u, v),
                elevation: height,
                eastward: wind > 0,
                temperature: t,
                moisture: wet,
                ice: t < 0 && wet > 300,
                island,
            }
        })
    }
}

// Reconstruct two reaches of an older drainage. Moving one grid cell
// upstream must strictly increase the former height, including at a divide.
fn upstream(seed: u64, x: i32, z: i32, wind: bool) -> [i32; 2] {
    if wind {
        return [x - 960, z];
    }
    let height = |[x, z]: [i32; 2]| hash(seed, x, 0x444956, z);
    let mut p = [x.div_euclid(480), z.div_euclid(480)];
    for _ in 0..2 {
        let [a, b] = p;
        let n = [[a + 1, b], [a - 1, b], [a, b + 1], [a, b - 1]]
            .into_iter()
            .max_by_key(|&q| height(q))
            .unwrap();
        if height(n) <= height(p) {
            break;
        }
        p = n;
    }
    p.map(|v| v * 480 + 240)
}

const SOILS: usize = 119;
const ALTERED: usize = 133;
const METALS: usize = 94;
const CRYSTALS: usize = 102;

// A basin keeps its source even when the receiving bank changes family.
// Bed heights follow a tilted datum rather than following the modern surface.
// A reach spills at the lowest elevation clearing both its local bed
// and the already drained neighbour. Equal levels create flat lakes.
pub(super) fn spill(bed: i32, outlet: i32) -> i32 {
    bed.max(outlet)
}

pub(super) fn profile(
    g: &Generator,
    c: &Column,
    x: i32,
    z: i32,
    mut water: super::Water,
) -> Option<Profile> {
    let palette = &g.settings.geology;
    let land = &g.settings.biomes[c.land];
    if palette.is_empty() || !land.bands.is_empty() {
        return None;
    }
    let at = |i: usize| palette[i];
    let sea = g.settings.sea_level;
    let top = c.height;
    let low = g.bounds().0;
    let key = source_key(g.seed, x, z, 1);
    let lower = basin(g.seed, x, z, 3);
    let sediment = lower.key();
    let upper = basin(g.seed, x, z, 4);
    // The dip continues across a change in sediment supply.
    let bend = (field(g.seed, x, z, 1230., 0x4449_5020) * 324.).round() as i32;
    let fold = ((x + z / 3 + bend).rem_euclid(840) - 420).abs() / 13;
    let drift = |salt| ((field(g.seed, x, z, 130., salt) - 0.5) * 146.).round() as i32;
    let (px, pz) = (x + drift(0x5349_5458), z + drift(0x5349_545a));
    let site = hash(g.seed, px.div_euclid(153), 0x534f49, pz.div_euclid(153));
    let datum = sea + fold - 17;
    let host = |index: usize, k: u64| at(variety(index, k));
    let lava = (key % 12) as usize;
    let mud = 12 + ((sediment >> 10) % 10) as usize;
    let root = 22 + ((key >> 18) % 8) as usize;
    let parent = if matches!(lava, 0 | 9 | 10) { 0 } else { 1 };
    let family = land.grove.as_ref().map(|v| v.profile);
    let alteration = if mud == 13 {
        2
    } else if root == 24 {
        3
    } else {
        parent
    };
    let altered = ALTERED + 3 * alteration;
    let distance = ((x + z / 3).rem_euclid(487) - 243).abs();
    let lifted = at(altered + if distance < 70 { 2 } else { 1 });
    let roof = c.underworld.map_or(low, |(roof, _)| roof);
    let mut bands = Vec::with_capacity(16);
    let deep = c
        .underworld
        .map_or(land.rock, |(_, i)| g.settings.biomes[i].rock);
    bands.push((low, deep));
    // Deep country is increasingly intrusive and metamorphic. Drowned
    // mountains keep the same root on both sides of the modern coast.
    let mut bed = low + 1;
    while bed <= roof {
        let k = hash(key, 0, bed, 1);
        let rich = (sea - bed).clamp(0, 950) as u64;
        let id = if k % 1000 < rich {
            host(
                if (k >> 9) & 1 == 0 {
                    root
                } else {
                    [2, 9, 10, 11][((k >> 18) % 4) as usize]
                },
                k >> 32,
            )
        } else {
            deep
        };
        bands.push((bed, id));
        bed += 96 + (k % 46) as i32;
    }
    let mut start = |y: i32, id| {
        if y > bands.last().unwrap().0 {
            bands.push((y, id))
        }
    };
    start(roof + 1, host(root, key >> 28));
    start(datum - 76, host(lava, key >> 32));
    lower.deposit(datum - 31, datum + 19, |y, k| {
        start(y, host(12 + ((k >> 10) % 10) as usize, k >> 36))
    });
    upper.deposit(datum + 19, datum + 98, |y, k| {
        start(y, host(12 + ((k >> 26) % 10) as usize, k >> 40))
    });
    start(datum + 98, host(lava, key >> 44));
    // Intrusions and their thermally changed margins cut the tilted beds.
    let seam = (x + z / 4 + fold).rem_euclid(391);
    if seam < 11 {
        lens(
            &mut bands,
            datum - 190,
            datum + 63,
            host(if seam < 8 { lava } else { 29 }, key >> 24),
        );
    }
    let wet = c.climate[1];
    let salt = family == Some(12);
    let hot = family == Some(13);
    let cold = matches!(family, Some(7 | 8 | 18)) || water.glacial;
    let fen = family == Some(3);
    let river = family == Some(4) || water.supply > 0 || water.abandoned;
    let carbonate = matches!(mud, 13 | 16 | 21);
    // This lens belongs to the age IV basin. Modern cover can change
    // without turning its buried peat into an evaporite.
    if site.is_multiple_of(5) || sediment.is_multiple_of(7) {
        let height = former_relief(g.seed, lower.x, lower.z, 3);
        let supply = former_supply(g.seed, &lower, 3, height);
        let deposit = if supply < 260 {
            88 + (site % 2) as usize
        } else if matches!(lava, 0 | 9 | 10) {
            90
        } else if carbonate {
            91
        } else if supply > 620 {
            93
        } else {
            92
        };
        let y = (datum - 18).min(top - 7);
        lens(&mut bands, y, y + 2 + (site % 4) as i32, at(deposit));
    }

    // Rock carried by water, ice or wind remains sorted by source and reach.
    // Trace the last influx back through two saved stages of the old
    // valley. The bar can outlive the ridge upstream of it.
    let [sx, sz] = upstream(g.seed, px, pz, wet < 0.32 && !river && !cold);
    let source = source_key(g.seed, sx, sz, if cold { 1 } else { 3 });
    let transport = if cold {
        130
    } else if river {
        129
    } else if c.sea.is_some() || top <= sea + 5 {
        if source % 12 == 1 { 132 } else { 128 }
    } else if wet < 0.32 {
        131
    } else if carbonate {
        128
    } else {
        127
    };
    let profile = if hot {
        7
    } else if salt || wet < 0.28 {
        6
    } else if cold {
        5
    } else if fen || wet > 0.72 {
        4
    } else if river {
        3
    } else if top > sea + 200 || c.exposed {
        0
    } else if family == Some(1) {
        2
    } else {
        1
    };
    let salinity = if salt {
        1.
    } else if top <= sea + 5 {
        0.65
    } else {
        0.
    };
    let organic = wet * (1. - salinity) * if cold || hot { 0.3 } else { 1. };
    let fine = matches!(mud, 14 | 17 | 18) || transport == 131;
    let retention = if fine {
        1.
    } else if carbonate {
        0.45
    } else {
        0.15
    };
    let depth =
        [1, 6, 8, 11, 9, 4, 5, 7][profile] + ((organic + retention * wet) * 1.5).round() as i32;
    let soil = at(SOILS + profile);
    // Local rock weathers away gradually. Sample in world space so neither
    // the prospect grid nor a chunk boundary can draw the edge of a cap.
    let wear = field(g.seed, x, z, 76., 0x5745_4152);
    // A folded alpine bed persists beneath the soil and snow of the ridge.
    let crest = if family == Some(14) {
        smooth(f64::from(top - sea - 280) / 120.)
    } else {
        0.
    };
    let thickness = (17. * smooth((wear - 0.56) / 0.22).max(crest)).round() as i32;
    let capped = c.stand.is_some() && thickness > 0;
    let surface = if c.sea.is_some() || c.exposed || family == Some(11) || wear > 0.42 {
        None
    } else {
        Some(soil)
    };
    if let Some(stand) = c.stand
        && capped
    {
        lens(&mut bands, top + 1 - thickness, top + 1, stand.ground.rock);
    }
    // A buried rift does not strip away the modern cover. Its surviving
    // beds replace only the intervals they actually occupy below.
    if !capped {
        let sorted = if river || cold || c.sea.is_some() {
            3
        } else {
            1
        };
        lens(&mut bands, top - depth - sorted, top - depth, at(transport));
        if river || cold || c.sea.is_some() {
            // Coarse erratics and cobbles preserve the upstream host.
            let carried = if cold {
                (source % 12) as usize
            } else {
                12 + ((source >> 10) % 10) as usize
            };
            lens(
                &mut bands,
                top - depth - sorted - 1,
                top - depth - sorted,
                host(carried, source >> if cold { 32 } else { 36 }),
            );
        }
        if !c.exposed && c.sea.is_none() && family != Some(11) {
            lens(&mut bands, top - depth, top - 3, soil);
        }
    }
    let gravel = if river && !capped {
        Some(top - depth - 1)
    } else {
        None
    };
    let pocket = minerals(g, &mut bands, [x, top, z], datum, key, carbonate, gravel);
    // The rift has its own known sequence. Only the actual bed intervals
    // replace the regional stack, never the enclosing host.
    if let Some(rift) = &c.strata {
        for pair in rift.bands().as_chunks::<2>().0 {
            lens(&mut bands, pair[0].0, pair[1].0, pair[0].1);
        }
    }
    if c.island.is_some() || site.is_multiple_of(43) {
        let source = at([0, 5, 38, 72][alteration]);
        let transformed = if distance < 40 {
            at(altered + 1)
        } else if distance < 110 {
            at(altered)
        } else {
            source
        };
        lens(&mut bands, datum - 72, datum - 69, transformed);
    }
    if site.is_multiple_of(19) && roof > low + 32 {
        let y = roof - 24 - fold;
        lens(&mut bands, y - 4, y, at([0, 5, 38, 72][alteration]));
        lens(&mut bands, y, y + 2, at(altered));
    }
    // Water-bearing beds follow the fold, independent of loaded caves.
    // An excavation into one exposes ordinary source blocks.
    let table = datum - 8;
    let recharge = field(g.seed, x, z, 115., 0x41515549) + wet * 0.32;
    if land.water != 0
        && c.sea.is_none()
        && table > roof + 8
        && top >= table + 8
        && recharge
            > if carbonate || river || fen {
                0.65
            } else {
                0.89
            }
    {
        water.aquifer = Some(table);
        lens(&mut bands, table - 4, table - 3, at(SOILS + 6));
        lens(&mut bands, table - 3, table + 1, land.water);
    }
    if water.underground.is_none()
        && (water.abandoned || water.level.is_some() || water.marsh && water.influence > 0.7)
    {
        let bed = if water.marsh {
            at(SOILS + 3)
        } else {
            at(transport)
        };
        water.sediment = Some(bed);
        lens(&mut bands, top - 5, top + 1, bed);
    }
    if let Some([start, end]) = water.trunk {
        let end = end.min(top + 1);
        lens(&mut bands, start, end, at(145));
        lens(&mut bands, start + 2, end - 2, at(146));
    }
    if water.glacier {
        lens(&mut bands, top - 8 - water.depth, top + 1, at(147));
        water.sediment = Some(at(147));
    }
    let hollow = if let Some(level) = water.underground {
        let lo = level - water.depth + 1;
        lens(&mut bands, lo - 3, lo, at(129));
        Some(Hollow {
            interval: [lo, level + 6],
            origin: Origin::Channel,
        })
    } else {
        hollow(g, c, x, z).or(pocket)
    };
    if let Some(Hollow {
        origin: Origin::Spring,
        interval: [floor, _],
    }) = hollow
    {
        lens(&mut bands, floor - 4, floor - 1, at(90));
        lens(
            &mut bands,
            floor - 1,
            floor,
            at(CRYSTALS + ((site >> 26) % 17) as usize),
        );
    }
    Some(Profile {
        water,
        bands,
        soil: surface,
        lifted,
        hollow,
        flank: std::sync::OnceLock::new(),
    })
}

impl Generator {
    // A vertical buffer alone can leave only one block between an air
    // pocket and a steep face. Sample the uncarved ground on all sides.
    // Cache the limit only in a column that a density cave really touches.
    pub(super) fn sheltered(&self, [x, y, z]: [i32; 3], c: &Column) -> bool {
        let Some(profile) = &c.profile else {
            return true;
        };
        if y > c.height || y <= c.height - 64 || y < self.settings.sea_level - 32 {
            return true;
        }
        let limit = profile.flank.get_or_init(|| {
            [[3, 0], [-3, 0], [0, 3], [0, -3]]
                .into_iter()
                .map(|[dx, dz]| self.ground_height(x + dx, z + dz))
                .min()
                .unwrap()
        });
        y <= *limit - 2
    }
}

// Each cell owns one bounded prospect. Neighbours share a rich regional ore
// but poorer occurrences sample every metal. Streams concentrate heavy grains.
fn minerals(
    g: &Generator,
    bands: &mut Vec<(i32, u16)>,
    [x, top, z]: [i32; 3],
    datum: i32,
    key: u64,
    carbonate: bool,
    gravel: Option<i32>,
) -> Option<Hollow> {
    let k = hash(g.seed, x.div_euclid(96), 0x4f5245, z.div_euclid(96));
    let dx = x.rem_euclid(96) - 36 - (k % 24) as i32;
    let dz = z.rem_euclid(96) - 36 - ((k >> 8) % 24) as i32;
    let r = dx * dx + dz * dz;
    let rich = (key >> 12).is_multiple_of(4);
    let reach = if rich { 32 } else { 16 };
    if r > reach * reach {
        return None;
    }
    let grain = hash(k, x, 0, z);
    let ores = &g.settings.geology[METALS..CRYSTALS];
    let ore = ores[((if rich { key } else { k } >> 29) % 8) as usize];
    let y = datum - 35 - ((k >> 23) % 95) as i32;
    let (base, size, block) = match (k >> 17) % 6 {
        0 => (y, 2, ores[2]),
        1 if (dx - dz / 3).abs() < 3 || (dx + dz / 2).abs() < 2 => (y + dz, 9, ore),
        2 if grain.is_multiple_of(6) => (y + (grain % 13) as i32, 1, ore),
        3 if carbonate && r < 120 + (grain % 50) as i32 => {
            (datum - 27, 4, ores[4 + (grain % 2) as usize])
        }
        4 if grain.is_multiple_of(4) => (gravel?, 1, ores[6 + ((grain >> 2) % 2) as usize]),
        5 if r < 65 && y + 15 <= top && y > g.bounds().0 + 1 => {
            let gem = g.settings.geology[CRYSTALS + ((k >> 36) % 17) as usize];
            let bottom = y + (grain % 3) as i32;
            let ceiling = y + 8 - r / 12;
            lens(bands, bottom - 2, bottom, gem);
            lens(bands, ceiling + 1, ceiling + 2, gem);
            return Some(Hollow {
                interval: [bottom, ceiling],
                origin: Origin::Growth,
            });
        }
        _ => return None,
    };
    lens(bands, base, base + size, block);
    None
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(super) enum Origin {
    Solution,
    Lava,
    Fault,
    Collapse,
    Ledge,
    Surf,
    Melt,
    Spring,
    Growth,
    Channel,
}

#[derive(Clone, Copy, Debug)]
pub(super) struct Hollow {
    pub interval: [i32; 2],
    pub origin: Origin,
}

pub(super) fn near_hollow(seed: u64, x: i32, z: i32) -> Option<(u64, i32, i32)> {
    let k = hash(seed, x.div_euclid(192), 0x434156, z.div_euclid(192));
    let a = x.rem_euclid(192) - 96;
    let b = z.rem_euclid(192) - 96;
    let (along, across) = if k & 1 == 0 { (a, b) } else { (b, a) };
    let across = across - ((k >> 8) % 51) as i32 + 25;
    (along.abs() < 86 && across.abs() < 26).then_some((k, along, across))
}

pub(super) fn hollow(g: &Generator, c: &Column, x: i32, z: i32) -> Option<Hollow> {
    use Origin::*;
    let (k, a, b) = near_hollow(g.seed, x, z)?;
    let base = g.settings.sea_level;
    let family = g.settings.biomes[c.land].grove.as_ref().map(|v| v.profile);
    let origin = match family {
        _ if c.sea.is_some() || family == Some(19) => Surf,
        Some(5) => Solution,
        Some(13) => Lava,
        Some(7 | 8 | 18) => Melt,
        Some(14 | 15) => Collapse,
        _ if c.strata.is_some() => Fault,
        _ if k.is_multiple_of(7) => Spring,
        _ => Ledge,
    };
    let line = (b - (a.abs() - 42) / 5).abs();
    let chip = (hash(k, x, 3, z) % 4) as i32;
    let (width, floor, height) = match origin {
        Solution => (
            9 + (a / 13).rem_euclid(3) * 4,
            base - 31 + a / 9,
            13 - line / 2,
        ),
        Lava => (8, base + 26 + a / 4, 10 - line),
        Fault => (3, base - 32 + a / 10, 48 - line * 4),
        Collapse => (14, base + 59 + chip * 2, 20 - line - chip),
        Ledge => (16, base + 17 + ((k >> 12) % 54) as i32, 6 - line / 6),
        Surf => (9, base - 7, 11 - line / 2),
        Melt => (10, base + 35 + a / 3, 15 - line),
        Spring => (7, base + 7, 9 - line),
        Growth | Channel => unreachable!("the bed or channel places this cavity"),
    };
    if line >= width || height <= 0 || (origin == Collapse && chip == 3 && line > 3) {
        return None;
    }
    let low = floor.max(g.bounds().0 + 1);
    // Break through at a shallow lip. Where the span stays covered,
    // taper the chamber into its abutments under a substantial roof.
    let high = chamber_ceiling(c.height, floor + height);
    if low > high || (origin != Surf && c.height < base + 6) {
        return None;
    }
    Some(Hollow {
        interval: [low, high],
        origin,
    })
}

// At most two loose layers above a hollow give way. Otherwise leave at
// least seven blocks between the opening and the surface.
fn chamber_ceiling(ground: i32, requested: i32) -> i32 {
    if requested >= ground - 2 {
        ground
    } else {
        requested.min(ground - 7)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_divide_removes_only_part_of_the_supply() {
        for (ridge, expected) in [(-40, 800), (0, 800), (125, 700), (500, 400), (850, 400)] {
            assert_eq!(across_divide(800, ridge, 0), expected);
        }
    }

    #[test]
    fn neighbouring_beds_overlap_without_a_vertical_step() {
        for boundary in [-1792, 0, 1792] {
            for swap in [false, true] {
                let mut previous = 0;
                for d in -130..=130 {
                    let (x, z) = if swap {
                        (600, boundary + d)
                    } else {
                        (boundary + d, 600)
                    };
                    let b = Basin { seed: 2026, x, z };
                    let mut beds = Vec::new();
                    b.deposit(-31, 19, |y, k| beds.push((y, k)));
                    assert_eq!(beds[0].0, -31);
                    let thickness = match beds.as_slice() {
                        [(_, k)] if d < 0 => {
                            assert_eq!(*k, b.key());
                            0
                        }
                        [(_, k)] => {
                            assert_eq!(*k, b.key());
                            50
                        }
                        [(_, a), (y, b)] => {
                            assert_ne!(a, b);
                            19 - y
                        }
                        _ => panic!("unexpected stack {beds:?}"),
                    };
                    assert!((previous..=previous + 1).contains(&thickness));
                    previous = thickness;
                }
                assert_eq!(previous, 50);
            }
        }
    }

    #[test]
    fn sediment_contacts_do_not_trace_survey_lines() {
        for seed in [2026, 811] {
            // Two axes, in both hemispheres, in the present-day plate frame.
            let mut aligned = 0;
            let mut crossed = 0;
            for edge in [-3584, -1792, 1792, 3584] {
                for p in (-4000..4000).step_by(19) {
                    for swap in [false, true] {
                        let at = |d| {
                            if swap {
                                source_key(seed, p, edge + d, 4)
                            } else {
                                source_key(seed, edge + d, p, 4)
                            }
                        };
                        aligned += usize::from(at(-1) != at(0));
                        crossed += usize::from(at(-250) != at(250));
                    }
                }
            }
            eprintln!("province contacts on survey line {aligned}/{crossed}");
            assert!(crossed > 2000);
            assert!(aligned * 20 < crossed);
        }
    }
}
