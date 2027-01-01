//! Reconstruct neighbouring plates before sampling smaller landforms.
//! Each continental envelope fits inside a 9,850 block radius.
use super::{noise::hash, terrain::smooth};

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

pub(super) fn relief(seed: u64, p: [f64; 3], original: f64, f: [f64; 6]) -> f64 {
    let (i, j) = (district(p[0] as i32), district(p[2] as i32));
    if ocean_passage(p[0] as i32, p[2] as i32) {
        return -143.;
    }
    let x = f64::from(offset(p[0] as i32));
    let z = f64::from(offset(p[2] as i32));
    let radius = (x * x + z * z).sqrt();
    let shelf = |height: f64| {
        let fade = smooth((radius - 9150.) / 700.);
        height * (1. - fade) - 143. * fade
    };
    // The starting archipelago keeps its existing shorelines and dry starts.
    if (i, j) == (0, 0) {
        return shelf(original);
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
    shelf(if edge <= 0. {
        (edge * 0.062 - convergence * trench * 50.).max(-143.)
    } else {
        emerged.max(0.)
    })
}

use super::{Column, Generator};

/// Ordered starts are shared by the point, chunk and distant readers. Keep the
/// original host at the far side of every finite lens, including intersecting ones.
#[derive(Debug, Clone)]
pub(super) struct Profile {
    pub bands: Vec<(i32, u16)>,
    pub soil: Option<u16>,
    pub lifted: u16,
    pub hollow: Option<Hollow>,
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

// Look up a point in the coordinate system of the plate at deposition.
// An old intrusion experiences two more events than a late sediment bed.
fn source_key(seed: u64, x: i32, z: i32, age: usize) -> u64 {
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
    hash(seed, x.div_euclid(1792), 0x424544, z.div_euclid(1792))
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
pub(super) fn profile(g: &Generator, c: &Column, x: i32, z: i32) -> Option<Profile> {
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
    let sediment = source_key(g.seed, x, z, 3);
    let site = hash(g.seed, x.div_euclid(153), 0x534f49, z.div_euclid(153));
    let fold = ((x + z / 3 + (key % 600) as i32).rem_euclid(840) - 420).abs() / 13;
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
    start(datum - 31, host(mud, sediment >> 36));
    start(
        datum + 19,
        host(12 + ((key >> 26) % 10) as usize, key >> 40),
    );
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
    let cold = matches!(family, Some(7 | 8 | 18));
    let fen = family == Some(3);
    let river = family == Some(4);
    let carbonate = matches!(mud, 13 | 16 | 21);
    // Old lowlands can now lie under ocean or upland. Modern conditions
    // select younger material independently of the buried deposit.
    let deposit = if salt {
        88 + (site % 2) as usize
    } else if hot {
        90
    } else if carbonate {
        91
    } else if fen {
        93
    } else {
        92
    };
    if site.is_multiple_of(5) || salt || fen {
        let y = (datum - 18).min(top - 7);
        lens(&mut bands, y, y + 2 + (site % 4) as i32, at(deposit));
    }

    // Rock carried by water, ice or wind remains sorted by source and reach.
    // Trace the last influx back through two saved stages of the old
    // valley. The bar can outlive the ridge upstream of it.
    let [sx, sz] = upstream(g.seed, x, z, wet < 0.32 && !river && !cold);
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
    let patch = hash(site, x.div_euclid(12), 0, z.div_euclid(12));
    let surface = if c.sea.is_some() || c.exposed || !patch.is_multiple_of(3) {
        None
    } else {
        Some(soil)
    };
    if let Some(stand) = c.stand {
        // Weathered caps on exposed patches retain a family's local rock.
        if patch % 4 == 1 {
            lens(&mut bands, top - 16, top + 1, stand.ground.rock);
        }
    }
    if c.strata.is_none() && patch % 4 != 1 {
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
        if !c.exposed && c.sea.is_none() {
            lens(&mut bands, top - depth, top - 3, soil);
        }
    }
    let gravel = if river && c.strata.is_none() && patch % 4 != 1 {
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
    let hollow = hollow(g, c, x, z).or(pocket);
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
        bands,
        soil: surface,
        lifted,
        hollow,
    })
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
        5 if r < 65 && y + 12 < top && y > g.bounds().0 + 1 => {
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
        Growth => unreachable!("crystal cavities originate at mineral lenses"),
    };
    if line >= width || height <= 0 || (origin == Collapse && chip == 3 && line > 3) {
        return None;
    }
    let low = floor.max(g.bounds().0 + 1);
    let high = (floor + height).min(c.height);
    if low > high || (origin != Surf && c.height < base + 6) {
        return None;
    }
    Some(Hollow {
        interval: [low, high],
        origin,
    })
}
