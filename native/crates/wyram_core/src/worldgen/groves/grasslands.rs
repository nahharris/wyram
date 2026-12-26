//! Long runs of open turf. Folds carry some of the wood out onto the plain.
use super::{Biome, Grove, Habitat, PAIRED, SLENDER, SPREADING, WEEPING};

const STEPPE: u8 = 0;
const DOWNS: u8 = 1;
const MEADOWS: u8 = 2;
const FEATHER_SEA: u8 = 3;
const LAST_RAIN: u8 = 4;
const RAINKEEPERS: u8 = 5;

pub(super) fn site(h: &Habitat) -> u8 {
    // Continue the sheltered benches of Woodland even away from a channel.
    let drainage =
        h.rolling + 0.40 * (h.wet - 0.5) + 0.13 * (h.erosion - 0.5) - f64::from(h.height) * 0.001;
    let cold = h.warm < 0.35 || h.height > 140;
    if h.height <= 2 || h.water > 0.52 || (!cold && drainage > 0.61) {
        if !cold && h.warm > 0.52 && h.magic > 0.70 {
            RAINKEEPERS
        } else {
            MEADOWS
        }
    } else if cold {
        STEPPE
    } else if h.warm < 0.53 {
        DOWNS
    } else if h.wet + 0.22 * (h.rolling - 0.5) < 0.36 {
        LAST_RAIN
    } else {
        FEATHER_SEA
    }
}

pub(super) fn ground(h: &Habitat, site: u8, b: &Biome, grove: &Grove) -> (u16, u16, u16) {
    let [loam, sod, ..] = grove.local;
    let [
        sand,
        sandstone,
        gravel,
        clay,
        slate,
        lime,
        cobbles,
        sandy_grass,
        mud,
        clay_grass,
        gravel_grass,
    ] = grove.beds;
    // Keep the same bed thresholds on both sides of the last oak.
    let rock = match h.bed + 0.13 * (h.tectonics - 0.5) {
        v if v < 0.23 => lime,
        v if v < 0.43 => sandstone,
        v if v > 0.76 => slate,
        _ => b.rock,
    };
    let (surface, soil) = match site {
        MEADOWS | RAINKEEPERS if h.height <= 2 || h.water > 0.82 => {
            if h.bed > 0.68 {
                (cobbles, gravel)
            } else {
                (mud, clay)
            }
        }
        MEADOWS | RAINKEEPERS if h.water > 0.60 => (clay_grass, clay),
        MEADOWS | RAINKEEPERS => (b.surface, b.soil),
        STEPPE if h.rolling < 0.26 => (gravel, gravel),
        STEPPE if h.rolling < 0.52 => (gravel_grass, gravel),
        DOWNS if (0.47..0.56).contains(&h.rolling) => (clay_grass, clay),
        LAST_RAIN if rock == sandstone || h.rolling < 0.32 => (sandy_grass, sand),
        _ => (sod, loam),
    };
    (surface, soil, rock)
}

pub(super) fn tree(site: u8, roll: u64) -> Option<u8> {
    // The paired slot carries umbrella wood. Keep the same gaps in both folds.
    match (site, roll) {
        (STEPPE, 0) => Some(SLENDER),
        (DOWNS, 0..=4) | (MEADOWS, 0..=8) => Some(SPREADING),
        (FEATHER_SEA, 0..=2) | (LAST_RAIN, 0..=6) | (RAINKEEPERS, 0..=8) => Some(PAIRED),
        (MEADOWS | RAINKEEPERS, 9..=11) => Some(WEEPING),
        _ => None,
    }
}

pub(super) fn herb(site: u8, grove: &Grove, patch: f64, stripe: f64, scatter: f64) -> u16 {
    // A bare lane cuts through even the tallest sweep. Vary density across
    // the wider patch, with a much thinner stand on exposed gravel.
    let density = match site {
        STEPPE => 0.15,
        FEATHER_SEA => 0.50,
        MEADOWS | RAINKEEPERS => 0.40,
        _ => 0.32,
    };
    if patch < 0.28 || stripe < 0.32 || scatter > density * (patch + 0.22) {
        return 0;
    }

    let [_, _, dry, poppy, flax, leaf] = grove.local;
    let [bells, _, reed, _, _, _, grass, litter, moss, ..] = grove.floor;
    match site {
        DOWNS if (0.48..0.63).contains(&patch) => poppy,
        DOWNS if patch >= 0.63 => grass,
        MEADOWS if patch > 0.72 => reed,
        MEADOWS if stripe > 0.75 => moss,
        MEADOWS if patch < 0.39 && stripe < 0.50 => litter,
        MEADOWS if patch < 0.39 => bells,
        MEADOWS if patch > 0.60 => flax,
        MEADOWS => grass,
        // A blue rim around a patch of fallen leaves. These contours follow
        // the herb field and need no nearby tree search.
        RAINKEEPERS if patch > 0.64 => leaf,
        RAINKEEPERS if patch > 0.49 => flax,
        RAINKEEPERS => grass,
        FEATHER_SEA if stripe > 0.70 => grass,
        LAST_RAIN if patch > 0.73 => poppy,
        _ => dry,
    }
}

#[cfg(test)]
mod tests {
    use super::{
        DOWNS, FEATHER_SEA, Grove, Habitat, LAST_RAIN, MEADOWS, PAIRED, RAINKEEPERS, SPREADING,
        STEPPE, ground, herb, site, tree,
    };
    use crate::worldgen::{Field, Realm, Settings};

    fn prairie() -> Grove {
        Grove {
            profile: 1,
            local: [41, 42, 43, 44, 45, 46],
            stands: Field::new(380., 717),
            magic: Field::new(640., 719),
            fringe: [7; 7],
            floor: [11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21],
            beds: [31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 49],
            lantern: 50,
        }
    }

    fn plain() -> Habitat {
        Habitat {
            warm: 0.6,
            wet: 0.42,
            erosion: 0.5,
            tectonics: 0.5,
            height: 42,
            rolling: 0.46,
            bed: 0.34,
            magic: 0.0,
            water: 0.0,
        }
    }

    #[test]
    fn magic_needs_a_warm_fold_and_preserves_the_openings() {
        let mut h = plain();
        assert_eq!(site(&h), FEATHER_SEA);
        h.magic = 0.91;
        assert_eq!(site(&h), FEATHER_SEA);
        h.water = 0.65;
        assert_eq!(site(&h), RAINKEEPERS);
        h.warm = 0.45;
        assert_eq!(site(&h), MEADOWS);
        h.warm = 0.6;
        h.magic = 0.;
        assert_eq!(site(&h), MEADOWS);
        for roll in 0..100 {
            assert_eq!(
                tree(MEADOWS, roll).is_some(),
                tree(RAINKEEPERS, roll).is_some()
            );
        }
        assert_eq!(tree(MEADOWS, 0), Some(SPREADING));
        assert_eq!(tree(RAINKEEPERS, 0), Some(PAIRED));
    }

    #[test]
    fn the_open_plain_keeps_scattered_trees() {
        let mut h = plain();
        h.wet = 0.28;
        assert_eq!(site(&h), LAST_RAIN);
        assert_eq!(tree(site(&h), 0), Some(PAIRED));
        h.warm = 0.47;
        assert_eq!(site(&h), DOWNS);
        assert_eq!(tree(site(&h), 0), Some(SPREADING));
        h.height = 155;
        assert_eq!(site(&h), STEPPE);
        for place in [STEPPE, DOWNS, MEADOWS, FEATHER_SEA, LAST_RAIN, RAINKEEPERS] {
            let trees = (0..100).filter_map(|roll| tree(place, roll)).count();
            assert!((1..=12).contains(&trees));
        }
    }

    #[test]
    fn the_same_sandstone_underlies_the_dry_rise_and_wet_bank() {
        let settings = Settings::default();
        let b = settings
            .biomes
            .iter()
            .find(|b| b.realm == Realm::Surface)
            .unwrap();
        let g = prairie();
        let mut h = plain();
        for magic in [0.0, 0.91] {
            h.magic = magic;
            for (water, expected) in [
                (0.0, (42, 41, 32)),
                (0.56, (b.surface, b.soil, 32)),
                (0.65, (40, 34, 32)),
                (0.9, (39, 34, 32)),
            ] {
                h.water = water;
                assert_eq!(ground(&h, site(&h), b, &g), expected);
            }
        }
    }

    #[test]
    fn flax_grows_in_both_folds_but_fallen_leaves_mark_only_the_magic_one() {
        let g = prairie();
        let plant = |place, patch| herb(place, &g, patch, 0.5, 0.08);
        assert_eq!(plant(FEATHER_SEA, 0.55), 43);
        assert_eq!(plant(DOWNS, 0.55), 44);
        assert_eq!(plant(MEADOWS, 0.62), 45);
        assert_eq!(plant(RAINKEEPERS, 0.62), 45);
        assert_eq!(plant(RAINKEEPERS, 0.8), 46);
        assert_eq!(plant(MEADOWS, 0.8), 13);
        for place in [STEPPE, DOWNS, MEADOWS, FEATHER_SEA, LAST_RAIN, RAINKEEPERS] {
            assert_eq!(herb(place, &g, 0.8, 0.2, 0.0), 0);
            assert_eq!(herb(place, &g, 0.2, 0.8, 0.0), 0);
        }
    }
}
