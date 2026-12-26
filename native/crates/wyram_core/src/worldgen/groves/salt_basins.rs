//! Dry shelves left by an inland lake. Only the sweet side supports a tree.
use super::{Biome, Grove, Habitat, STOOL};

const PAN: u8 = 0;
const ROSE: u8 = 1;
const BEACH: u8 = 2;
const RIDGE: u8 = 3;
const SPRING: u8 = 4;
const SHADE: u8 = 5;
const CLAY: u8 = 6;
const PEBBLES: u8 = 7;

pub(super) fn bare(site: u8) -> bool {
    matches!(site, PAN | RIDGE | ROSE | SHADE | PEBBLES)
}

pub(super) fn site(h: &Habitat) -> u8 {
    // Low plates come before drainage. A nearby channel must never grow a
    // reed or a tamarisk on the pink deposits in the middle of a pan.
    let level = f64::from(h.height) + 3.2 * (h.rolling - 0.5) + 1.5 * (h.erosion - 0.5);
    let salt = h.rolling + 0.24 * (h.bed - 0.5);
    if level <= 3.5 {
        return if salt > 0.66 {
            ROSE
        } else if h.magic > 0.71 {
            SHADE
        } else {
            PAN
        };
    }
    if level < 8.5 {
        if salt < 0.29 {
            return RIDGE;
        }
        if h.water > 0.61 || h.wet + 0.22 * (h.erosion - 0.5) > 0.55 {
            return SPRING;
        }
        return CLAY;
    }
    // Old shore levels repeat up the slope. Break the rings into arcs
    // where a fan of fresh gravel has come down from the rim.
    if level.rem_euclid(5.) < 1.5 || h.rolling > 0.69 {
        PEBBLES
    } else {
        BEACH
    }
}

pub(super) fn ground(h: &Habitat, site: u8, b: &Biome, grove: &Grove) -> (u16, u16, u16) {
    let [salt, rose, sand, silt, ..] = grove.local;
    let [
        _,
        _,
        gravel,
        clay,
        _,
        limestone,
        cobbles,
        _,
        _,
        clay_grass,
        _,
    ] = grove.beds;
    let rock = if h.bed < 0.30 { limestone } else { b.rock };
    let (cap, soil) = match site {
        ROSE => (rose, salt),
        RIDGE => (salt, salt),
        // Dark seams within the pale crust leave the whole deposit barren.
        SHADE if (0.42..0.48).contains(&h.rolling) => (silt, salt),
        SPRING => (clay_grass, clay),
        CLAY if h.rolling > 0.54 => (clay, silt),
        CLAY => (silt, clay),
        PEBBLES => (cobbles, gravel),
        BEACH => (sand, gravel),
        _ => (salt, silt),
    };
    (cap, soil, rock)
}

pub(super) fn tree(site: u8, roll: u64) -> Option<u8> {
    match (site, roll) {
        (SPRING, 0..=27) | (BEACH, 0..=6) => Some(STOOL),
        _ => None,
    }
}

pub(super) fn herb(site: u8, grove: &Grove, patch: f64, stripe: f64, scatter: f64) -> u16 {
    if bare(site) || patch < 0.28 || stripe < 0.27 || scatter > 0.08 + 0.41 * patch {
        return 0;
    }
    let [_, _, _, _, grass, samphire] = grove.local;
    match site {
        SPRING if patch > 0.59 => grove.floor[2],
        SPRING => grass,
        CLAY if stripe > 0.6 => samphire,
        CLAY if patch > 0.46 => grass,
        BEACH if scatter < 0.055 => grass,
        _ => 0,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_sweet_edge_stops_before_the_salt() {
        let mut h = Habitat {
            warm: 0.75,
            wet: 0.41,
            height: 1,
            erosion: 0.5,
            tectonics: 0.5,
            rolling: 0.5,
            bed: 0.5,
            magic: 0.2,
            water: 1.,
        };
        assert_eq!(site(&h), PAN);
        h.magic = 0.9;
        assert_eq!(site(&h), SHADE);
        h.rolling = 0.72;
        assert_eq!(site(&h), ROSE);
        h.height = 6;
        assert_eq!(site(&h), SPRING);
        h.water = 0.;
        h.rolling = 0.5;
        assert_eq!(site(&h), CLAY);
        h.height = 12;
        assert_eq!(site(&h), BEACH);
        h.rolling = 0.9;
        assert_eq!(site(&h), PEBBLES);

        for s in [PAN, RIDGE, ROSE, SHADE, PEBBLES] {
            assert!(bare(s));
            assert!((0..100).all(|r| tree(s, r).is_none()));
        }
        assert_eq!(tree(CLAY, 0), None);
        assert_eq!(tree(BEACH, 0), Some(STOOL));
        assert_eq!(tree(SPRING, 0), Some(STOOL));
    }
}
