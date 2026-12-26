//! Bands follow elevation across gaps. Moisture finds the pale trunks
//! and green ledges, leaving the red sand sea open.
use super::{Biome, Grove, Habitat, PAIRED, SLENDER, STOOL, TIERED, WEEPING};

const MESA: u8 = 0;
const DUNES: u8 = 1;
const STEPS: u8 = 2;
const SPRING: u8 = 3;
const CANYON: u8 = 4;
const SUNSET: u8 = 5;
const WASH: u8 = 6;

pub(super) fn site(h: &Habitat) -> u8 {
    if h.height <= 2 {
        return WASH;
    }
    if h.water > 0.68 {
        return SPRING;
    }
    let sand = h.rolling + 0.20 * (0.5 - h.tectonics);
    if h.water > 0.42 || (sand < 0.26 && h.height <= 42) {
        WASH
    } else if h.erosion > 0.66 && sand < 0.52 {
        CANYON
    } else if sand > 0.62 {
        DUNES
    } else if sand < 0.41 {
        STEPS
    } else if h.magic > 0.71 {
        SUNSET
    } else {
        MESA
    }
}

pub(super) fn bare(site: u8) -> bool {
    matches!(site, MESA | DUNES | SUNSET)
}

pub(super) fn cactus(site: u8) -> bool {
    site == STEPS
}

pub(super) fn ground(h: &Habitat, site: u8, b: &Biome, g: &Grove) -> (u16, u16, u16) {
    let [_, _, ochre, iron, ribbon, _] = g.local;
    let [_, _, _, clay, _, _, _, _, _, clay_grass, _] = g.beds;
    let (cap, soil) = match site {
        DUNES => (b.surface, b.surface),
        WASH if h.water > 0.54 => (clay, b.soil),
        WASH | STEPS => (b.surface, b.soil),
        SPRING => (clay_grass, clay),
        CANYON => (b.soil, clay),
        _ => match h.height.rem_euclid(23) {
            6 if site == SUNSET => (ribbon, ochre),
            6..=7 => (ochre, b.rock),
            21..=22 => (iron, b.rock),
            _ => (b.rock, b.rock),
        },
    };
    (cap, soil, b.rock)
}

pub(super) fn tree(site: u8, roll: u64) -> Option<u8> {
    match (site, roll) {
        (SPRING, 0..=30) | (CANYON, 0..=2) => Some(SLENDER),
        (CANYON, 3..=5) => Some(WEEPING),
        (WASH, 0..=5) => Some(PAIRED),
        (WASH, 6..=10) => Some(TIERED),
        (STEPS, 0..=2) => Some(STOOL),
        _ => None,
    }
}

pub(super) fn herb(site: u8, g: &Grove, patch: f64, stripe: f64, scatter: f64) -> u16 {
    let [grass, scrub, ..] = g.local;
    let [_, fern, reed, ..] = g.floor;
    if patch < 0.31 || stripe < 0.32 {
        return 0;
    }
    match site {
        CANYON if patch > 0.49 && scatter < 0.13 => fern,
        SPRING if stripe > 0.61 && scatter < 0.23 => reed,
        SPRING if scatter < 0.30 => grass,
        STEPS | WASH if patch > 0.62 && scatter < 0.09 => scrub,
        STEPS | WASH if scatter < 0.07 => grass,
        _ => 0,
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::worldgen::{Field, Settings};

    #[test]
    fn only_an_exposed_ochre_band_earns_the_second_sunset() {
        let mut h = Habitat {
            warm: 0.89,
            wet: 0.14,
            height: 29,
            erosion: 0.45,
            tectonics: 0.5,
            rolling: 0.52,
            bed: 0.57,
            magic: 0.4,
            water: 0.,
        };
        let palette = Grove {
            profile: 11,
            local: [41, 42, 43, 44, 45, 46],
            floor: [17; 11],
            beds: [22; 11],
            fringe: [71; 7],
            lantern: 80,
            stands: Field::new(380., 717),
            magic: Field::new(640., 719),
        };
        let b = &Settings::default().biomes[0];
        let surface = |h: &Habitat| ground(h, site(h), b, &palette).0;
        assert_eq!(site(&h), MESA);
        assert_eq!(surface(&h), 43);
        h.height += 23;
        h.bed = 0.37;
        assert_eq!(surface(&h), 43);
        h.magic = 0.9;
        assert_eq!(surface(&h), 45);
        h.height += 1;
        assert_eq!(surface(&h), 43);
        h.height = 67;
        assert_eq!(surface(&h), 44);
        h.rolling = 0.73;
        assert_eq!(site(&h), DUNES);
        assert_eq!(surface(&h), b.surface);
        assert!((0..100).all(|r| tree(site(&h), r).is_none()));
        h.rolling = 0.31;
        assert!(cactus(site(&h)));
        h.water = 0.79;
        assert!(!cactus(site(&h)));
        assert_eq!(tree(site(&h), 0), Some(SLENDER));
    }
}
