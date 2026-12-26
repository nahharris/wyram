//! A reach determines the sediment. The waterline decides where it can take root.
use super::{Biome, Grove, Habitat, SLENDER, SPREADING, STOOL, TIERED, WEEPING};

const GRAVEL: u8 = 0;
const SAND: u8 = 1;
const SILT: u8 = 2;
const MUD: u8 = 3;
const WILLOWS: u8 = 4;
const ALDERS: u8 = 5;
const LEVEE: u8 = 6;
const HAZEL: u8 = 7;
const OAKS: u8 = 8;
const BIRCHES: u8 = 9;

// Channel proximity alone can paint an entire high hillside as a sandbar
// or a belt of mud in the neighboring grassland.
// Let the outer bank dry in patches, without moving any river or pool.
pub(super) fn flood(water: f64, height: i32, detail: f64) -> f64 {
    if height <= 0 {
        return water;
    }
    let rise = f64::from((height - 3).max(0));
    (water + 0.46 * detail - 0.024 * rise).clamp(0., 1.)
}

pub(super) fn bare(site: u8) -> bool {
    matches!(site, SAND | GRAVEL | MUD | SILT)
}

pub(super) fn site(h: &Habitat) -> u8 {
    let reach = h.rolling + 0.20 * (h.erosion - 0.5);
    let cold = h.warm < 0.33;
    // A narrow run of gravel interrupts both banks. A landing remains visible
    // after the willows and the shoots on either side have been taken.
    let landing = (0.38..0.44).contains(&reach);
    let deposit = if cold || landing {
        GRAVEL
    } else if h.wet > 0.55 && reach > 0.53 {
        SILT
    } else if h.wet < 0.38 || reach > 0.65 {
        SAND
    } else {
        GRAVEL
    };

    if h.height <= 0 || h.water >= 0.80 {
        return deposit;
    }
    if h.water >= 0.45 {
        return match deposit {
            SILT if h.height <= 2 && h.water > 0.63 => MUD,
            SILT if h.water >= 0.54 => ALDERS,
            SAND if h.water >= 0.56 => SAND,
            SILT | SAND => LEVEE,
            GRAVEL if landing || h.water > 0.64 => GRAVEL,
            GRAVEL if cold && h.water < 0.57 => BIRCHES,
            GRAVEL if cold => GRAVEL,
            _ => WILLOWS,
        };
    }

    if cold {
        BIRCHES
    } else if h.water > 0.30 || h.height <= 3 {
        LEVEE
    } else if reach > 0.54 || h.wet > 0.62 {
        HAZEL
    } else {
        OAKS
    }
}

pub(super) fn ground(h: &Habitat, site: u8, b: &Biome, grove: &Grove) -> (u16, u16, u16) {
    let [silt, sod, gravel, sand, ..] = grove.local;
    let [
        _,
        sandstone,
        chips,
        clay,
        slate,
        lime,
        cobbles,
        _,
        mud,
        clay_grass,
        chip_grass,
    ] = grove.beds;
    // Match Woodland and Grasslands under the whole cut, including the riverbed.
    let rock = match h.bed + 0.13 * (h.tectonics - 0.5) {
        v if v < 0.23 => lime,
        v if v < 0.43 => sandstone,
        v if v > 0.76 => slate,
        _ => b.rock,
    };
    let (surface, soil) = match site {
        GRAVEL if h.water > 0.91 => (cobbles, gravel),
        GRAVEL => (gravel, cobbles),
        SAND => (sand, gravel),
        SILT | ALDERS => (silt, clay),
        MUD => (mud, silt),
        WILLOWS => (gravel, silt),
        LEVEE => (sod, silt),
        HAZEL => (clay_grass, clay),
        BIRCHES => (chip_grass, chips),
        _ => (b.surface, b.soil),
    };
    (surface, soil, rock)
}

pub(super) fn tree(site: u8, roll: u64) -> Option<u8> {
    match (site, roll) {
        (WILLOWS, 0..=54) | (ALDERS, 48..=60) => Some(WEEPING),
        (ALDERS, 0..=47) | (WILLOWS, 55..=64) | (LEVEE, 0..=6) => Some(TIERED),
        (BIRCHES, 0..=27) => Some(SLENDER),
        (HAZEL, 0..=43) | (OAKS, 31..=44) | (LEVEE, 7..=12) => Some(STOOL),
        (OAKS, 0..=30) | (HAZEL, 44..=52) => Some(SPREADING),
        _ => None,
    }
}

pub(super) fn herb(site: u8, grove: &Grove, patch: f64, stripe: f64, scatter: f64) -> u16 {
    let density = match site {
        ALDERS => 0.39,
        WILLOWS | LEVEE => 0.30,
        HAZEL | OAKS => 0.24,
        BIRCHES => 0.14,
        _ => return 0,
    };
    if patch < 0.29 || stripe < 0.33 || scatter > density * (patch + 0.22) {
        return 0;
    }

    let [_, _, _, _, osier, mint] = grove.local;
    let [bells, _, reed, star, _, _, grass, litter, moss, turf, _] = grove.floor;
    match site {
        WILLOWS if patch > 0.54 => osier,
        WILLOWS if stripe > 0.60 => reed,
        WILLOWS | ALDERS if patch > 0.44 && stripe < 0.58 => mint,
        ALDERS if patch > 0.40 => reed,
        ALDERS | WILLOWS => moss,
        LEVEE if patch > 0.64 => mint,
        LEVEE if stripe > 0.66 => turf,
        HAZEL if patch > 0.56 => star,
        OAKS if patch > 0.59 => bells,
        OAKS | HAZEL if patch < 0.41 => litter,
        BIRCHES if stripe > 0.46 => moss,
        _ => grass,
    }
}

#[cfg(test)]
mod tests {
    use super::{
        Grove, Habitat, SLENDER, SPREADING, STOOL, TIERED, WEEPING, ground, herb, site, tree,
    };
    use crate::worldgen::{Field, Settings};

    fn bank() -> Habitat {
        Habitat {
            warm: 0.50,
            wet: 0.51,
            erosion: 0.5,
            tectonics: 0.5,
            height: 1,
            rolling: 0.5,
            bed: 0.8,
            magic: 0.,
            water: 0.6,
        }
    }

    #[test]
    fn a_high_terrace_drains_but_the_riverbed_stays_put() {
        let mut h = bank();
        h.rolling = 0.77;
        for detail in [-0.5, 0., 0.5] {
            assert_eq!(super::flood(0.92, -1, detail), 0.92);
            h.height = 38;
            h.water = super::flood(0.92, h.height, detail);
            assert!(!super::bare(site(&h)));
        }
        h.height = 4;
        h.water = super::flood(0.65, h.height, 0.2);
        assert_eq!(site(&h), super::SAND);
        h.water = super::flood(0.65, h.height, -0.2);
        assert!(!super::bare(site(&h)));
    }

    fn palette() -> Grove {
        Grove {
            profile: 4,
            local: [51, 52, 53, 54, 55, 56],
            stands: Field::new(380., 717),
            magic: Field::new(640., 719),
            fringe: [1; 7],
            floor: [20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30],
            beds: [40, 41, 42, 43, 44, 45, 46, 47, 48, 49, 50],
            lantern: 2,
        }
    }

    #[test]
    fn the_same_bank_only_takes_root_above_water() {
        let g = palette();
        let b = &Settings::default().biomes[0];
        let mut h = bank();
        let [silt, _, gravel, sand, osier, _] = g.local;
        assert_eq!(ground(&h, site(&h), b, &g), (gravel, silt, g.beds[4]));
        assert_eq!(tree(site(&h), 0), Some(WEEPING));
        assert_eq!(herb(site(&h), &g, 0.65, 0.5, 0.1), osier);
        for (rolling, wet, bed) in [(0.5, 0.51, gravel), (0.7, 0.51, sand), (0.7, 0.65, silt)] {
            h.rolling = rolling;
            h.wet = wet;
            for (height, water) in [(-4, 0.6), (-1, 0.6), (0, 0.6), (1, 0.8)] {
                h.height = height;
                h.water = water;
                let s = site(&h);
                assert_eq!(ground(&h, s, b, &g).0, bed);
                assert!((0..100).all(|roll| tree(s, roll).is_none()));
                assert_eq!(herb(s, &g, 0.65, 0.5, 0.), 0);
            }
        }
    }

    #[test]
    fn an_open_sandbar_carries_the_limestone_bed_under_the_channel() {
        let g = palette();
        let b = &Settings::default().biomes[0];
        let [_, _, gravel, sand, ..] = g.local;
        let mut h = bank();
        h.wet = 0.30;
        h.bed = 0.20;
        for (height, water) in [(2, 0.58), (0, 0.75), (-3, 0.98)] {
            h.height = height;
            h.water = water;
            let s = site(&h);
            assert_eq!(ground(&h, s, b, &g), (sand, gravel, g.beds[5]));
            assert_eq!(herb(s, &g, 0.65, 0.5, 0.), 0);
            assert_eq!(tree(s, 0), None);
        }
    }

    #[test]
    fn a_woodland_walk_reaches_gravel_or_an_alder_backwater_over_the_same_slate() {
        let g = palette();
        let b = &Settings::default().biomes[0];
        let mut h = bank();
        let [silt, sod, gravel, _, _, mint] = g.local;
        let [_, _, _, clay, slate, _, cobbles, _, mud, clay_grass, _] = g.beds;
        for (height, water, rolling, top, soil, first_tree) in [
            (10, 0.1, 0.5, b.surface, b.soil, Some(SPREADING)),
            (6, 0.2, 0.6, clay_grass, clay, Some(STOOL)),
            (3, 0.4, 0.5, sod, silt, Some(TIERED)),
            (2, 0.45, 0.5, gravel, silt, Some(WEEPING)),
            (1, 0.6, 0.4, gravel, cobbles, None),
            (0, 1., 0.4, cobbles, gravel, None),
        ] {
            h.height = height;
            h.water = water;
            h.rolling = rolling;
            assert_eq!(ground(&h, site(&h), b, &g), (top, soil, slate));
            assert_eq!(tree(site(&h), 0), first_tree);
        }
        h.height = 1;
        h.water = 0.6;
        h.rolling = 0.65;
        h.wet = 0.7;
        assert_eq!(tree(site(&h), 0), Some(TIERED));
        assert_eq!(herb(site(&h), &g, 0.6, 0.5, 0.1), mint);
        assert_eq!(herb(site(&h), &g, 0.6, 0.7, 0.1), g.floor[2]);
        h.water = 0.66;
        assert_eq!(ground(&h, site(&h), b, &g), (mud, silt, slate));
        assert_eq!(tree(site(&h), 0), None);
        assert_eq!(herb(site(&h), &g, 0.6, 0.5, 0.), 0);
        h.water = 0.5;
        h.warm = 0.25;
        assert_eq!(tree(site(&h), 0), Some(SLENDER));
    }
}
