//! Follow a deposit all the way to ordinary seawater. Wind can leave trees
//! on the lee side, but never in the wash between a beach and the sea.
use super::{Biome, Grove, Habitat, SLENDER, SPREADING, STOOL, TIERED, VASE};

const STRAND: u8 = 0;
const ICE: u8 = 1;
const SHINGLE: u8 = 2;
const BAR: u8 = 3;
const STAIRS: u8 = 4;
const MOON: u8 = 5;
const DUNE: u8 = 6;
const ORCHARD: u8 = 7;
const MANGROVES: u8 = 8;
const PALMS: u8 = 9;
const SEEP: u8 = 10;

pub(super) fn bare(site: u8) -> bool {
    matches!(site, STRAND | ICE | SHINGLE | BAR | STAIRS | MOON)
}

pub(super) fn site(h: &Habitat) -> u8 {
    let wash = h.height <= 2 || h.water > 0.81;
    let shelter = h.rolling + 0.24 * (h.erosion - 0.5);
    if h.warm < 0.31 {
        return if wash || shelter < 0.48 { ICE } else { ORCHARD };
    }
    if h.tectonics > 0.68 && h.bed > 0.45 {
        return SHINGLE;
    }
    if h.bed < 0.29 || shelter < 0.29 {
        return if !wash && h.magic > 0.70 {
            MOON
        } else {
            STAIRS
        };
    }
    if h.warm > 0.60 && h.wet > 0.52 && shelter > 0.46 {
        return if wash {
            BAR
        } else if h.height <= 6 || h.water > 0.35 {
            MANGROVES
        } else {
            PALMS
        };
    }
    if wash || h.height <= 4 || shelter < 0.43 {
        STRAND
    } else if h.wet > 0.62 && shelter > 0.63 {
        SEEP
    } else {
        DUNE
    }
}

pub(super) fn ground(h: &Habitat, site: u8, b: &Biome, grove: &Grove) -> (u16, u16, u16) {
    let [ice, pumice, _, black_sand, silt, chalk] = grove.local;
    let [_, sandstone, gravel, clay, slate, limestone, cobbles, ..] = grove.beds;
    let rock = match site {
        SHINGLE => b.rock,
        ICE | ORCHARD => slate,
        _ if h.bed < 0.29 => chalk,
        _ if h.bed < 0.43 => limestone,
        _ => sandstone,
    };
    let (shell, quartz) = (b.surface, b.soil);
    let (cap, soil) = match site {
        ICE if h.rolling < 0.43 => (ice, gravel),
        ICE | ORCHARD => (gravel, slate),
        SHINGLE if h.rolling > 0.61 => (pumice, black_sand),
        SHINGLE => (black_sand, b.rock),
        STAIRS | MOON if h.bed < 0.29 => (chalk, limestone),
        STAIRS | MOON => (cobbles, gravel),
        BAR if h.rolling > 0.65 => (shell, silt),
        BAR | MANGROVES | SEEP => (silt, clay),
        PALMS => (quartz, silt),
        _ if h.rolling < 0.52 => (quartz, quartz),
        _ => (shell, quartz),
    };
    (cap, soil, rock)
}

pub(super) fn tree(site: u8, roll: u64) -> Option<u8> {
    match (site, roll) {
        (ORCHARD, 0..=18) => Some(STOOL),
        (DUNE, 0..=12) => Some(TIERED),
        (SEEP, 0..=26) => Some(SPREADING),
        (MANGROVES, 0..=67) => Some(VASE),
        (PALMS, 0..=32) => Some(SLENDER),
        _ => None,
    }
}

pub(super) fn herb(site: u8, grove: &Grove, patch: f64, stripe: f64, scatter: f64) -> u16 {
    let [_, fern, reed, _, _, _, grass, litter, moss, ..] = grove.floor;
    if patch < 0.30 || stripe < 0.31 {
        return 0;
    }
    match site {
        MOON if scatter < 0.19 => grove.local[2],
        SEEP | MANGROVES if scatter < 0.24 => reed,
        PALMS if scatter < 0.10 => fern,
        PALMS if scatter < 0.19 => litter,
        ORCHARD if scatter < 0.10 => moss,
        DUNE if scatter < 0.13 => grass,
        _ => 0,
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::worldgen::{Field, Realm, Settings};

    fn shore() -> Habitat {
        Habitat {
            warm: 0.46,
            wet: 0.54,
            height: 0,
            water: 1.,
            rolling: 0.55,
            erosion: 0.5,
            bed: 0.55,
            tectonics: 0.5,
            magic: 0.34,
        }
    }

    #[test]
    fn the_deposit_meets_the_water_even_where_a_tree_can_grow_uphill() {
        let settings = Settings::default();
        let mut b = settings
            .biomes
            .into_iter()
            .find(|b| b.realm == Realm::Surface)
            .unwrap();
        b.surface = 80; // Shell sand
        b.soil = 81; // Quartz sand
        b.rock = 82; // Basalt
        let grove = Grove {
            profile: 19,
            local: [41, 42, 43, 44, 45, 46],
            stands: Field::new(380., 717),
            magic: Field::new(640., 719),
            floor: [13; 11],
            fringe: [21; 7],
            beds: [31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 49],
            lantern: 50,
        };
        let mut h = shore();
        for (warm, rolling, bed, tectonics, expected) in [
            (0.46, 0.55, 0.55, 0.5, 80),
            (0.53, 0.45, 0.55, 0.5, 81),
            (0.23, 0.62, 0.55, 0.5, 33),
            (0.23, 0.32, 0.55, 0.5, 41),
            (0.79, 0.58, 0.55, 0.5, 45),
            (0.61, 0.63, 0.55, 0.8, 42),
            (0.61, 0.42, 0.55, 0.8, 44),
            (0.51, 0.24, 0.55, 0.5, 37),
            (0.51, 0.52, 0.25, 0.5, 46),
        ] {
            h.warm = warm;
            h.rolling = rolling;
            h.bed = bed;
            h.tectonics = tectonics;
            for level in -1..=2 {
                h.height = level;
                for spray in [0., 0.5, 1.] {
                    h.water = spray;
                    h.magic = 0.97;
                    let s = site(&h);
                    assert_eq!(ground(&h, s, &b, &grove).0, expected);
                    assert!(bare(s));
                    assert!((0..100).all(|roll| tree(s, roll).is_none()));
                    assert_eq!(herb(s, &grove, 0.74, 0.7, 0.), 0);
                }
            }
        }
    }

    #[test]
    fn sheltered_shores_have_distinct_woods_and_exposed_rock_keeps_the_shells() {
        let mut h = shore();
        h.height = 5;
        h.water = 0.35;
        assert_eq!(tree(site(&h), 0), Some(TIERED));
        h.warm = 0.18;
        assert_eq!(tree(site(&h), 0), Some(STOOL));
        h.warm = 0.73;
        assert_eq!(tree(site(&h), 0), Some(VASE));
        h.height = 8;
        assert_eq!(tree(site(&h), 0), Some(SLENDER));
        h.bed = 0.23;
        assert_eq!(site(&h), STAIRS);
        h.magic = 0.96;
        assert_eq!(site(&h), MOON);
        assert!(bare(site(&h)));
    }
}
