//! A warm seam in a cold country. The sheltered orchard and its mosses
//! can persist without magic. The frozen lip carries no vegetation.
use super::{Biome, Grove, Habitat, SPREADING, STOOL};

const SKYLIGHTS: u8 = 0;
const STEAM: u8 = 1;
const ORCHARD: u8 = 2;
const COURTS: u8 = 3;
const OPEN_END: u8 = 4;
const FLOWERS: u8 = 5;
const FROZEN: u8 = 6;
const FLOWER_ICE: u8 = 7;

pub(super) fn site(h: &Habitat) -> u8 {
    let shelter = h.rolling + 0.22 * (h.tectonics - h.erosion) + 0.18 * (h.wet - 0.5);
    if h.height <= 2 || shelter < 0.26 {
        FROZEN
    } else if h.water > 0.63 || (h.bed > 0.67 && h.tectonics > 0.55) {
        STEAM
    } else if shelter < 0.36 {
        OPEN_END
    } else if h.magic > 0.71 && shelter < 0.58 {
        if h.rolling < 0.40 {
            FLOWER_ICE
        } else {
            FLOWERS
        }
    } else if shelter > 0.60 {
        ORCHARD
    } else if h.bed < 0.43 || h.water > 0.40 {
        COURTS
    } else {
        SKYLIGHTS
    }
}

pub(super) fn bare(site: u8) -> bool {
    matches!(site, FROZEN | STEAM | FLOWER_ICE)
}

pub(super) fn accent(site: u8) -> usize {
    if matches!(site, FLOWERS | FLOWER_ICE) {
        3
    } else {
        0
    }
}

pub(super) fn ground(h: &Habitat, site: u8, b: &Biome, grove: &Grove) -> (u16, u16, u16) {
    let [ice, steamstone, _, blossom, ..] = grove.local;
    let [_, _, gravel, _, slate, _, _, _, _, _, gravel_grass] = grove.beds;
    let rock = if h.bed < 0.23 { slate } else { b.rock };
    let (cap, soil) = match site {
        FROZEN => (ice, gravel),
        STEAM => (steamstone, gravel),
        OPEN_END if h.rolling < 0.29 => (gravel, gravel),
        OPEN_END | COURTS => (gravel_grass, gravel),
        FLOWER_ICE => (blossom, gravel),
        _ => (b.surface, b.soil),
    };
    (cap, soil, rock)
}

pub(super) fn tree(site: u8, roll: u64) -> Option<u8> {
    match (site, roll) {
        (ORCHARD, 0..=66) | (COURTS, 0..=15) | (SKYLIGHTS, 0..=10) => Some(SPREADING),
        (OPEN_END, 0..=14) | (COURTS, 16..=39) | (SKYLIGHTS, 11..=24) => Some(STOOL),
        _ => None,
    }
}

pub(super) fn herb(site: u8, grove: &Grove, patch: f64, stripe: f64, scatter: f64) -> u16 {
    if bare(site) || patch < 0.27 || stripe < 0.3 || scatter > 0.43 {
        return 0;
    }
    let [_, _, bloom, _, moss, fern] = grove.local;
    let [_, _, _, _, _, _, grass, litter, ..] = grove.floor;
    match site {
        OPEN_END if scatter > 0.14 => 0,
        FLOWERS | OPEN_END => bloom,
        ORCHARD if patch < 0.42 => litter,
        COURTS if patch > 0.69 => fern,
        COURTS if stripe > 0.57 => grass,
        _ if stripe > 0.65 => bloom,
        _ => moss,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_garden_survives_loss_of_magic_and_its_ice_lip_stays_clear() {
        let mut h = Habitat {
            warm: 0.22,
            wet: 0.5,
            height: 40,
            water: 0.,
            rolling: 0.19,
            erosion: 0.5,
            bed: 0.53,
            tectonics: 0.5,
            magic: 0.,
        };
        assert_eq!(site(&h), FROZEN);
        h.rolling = 0.30;
        assert_eq!(site(&h), OPEN_END);
        assert_eq!(tree(site(&h), 0), Some(STOOL));
        h.rolling = 0.47;
        assert_eq!(site(&h), SKYLIGHTS);
        h.magic = 0.91;
        assert_eq!(site(&h), FLOWERS);
        assert_eq!(accent(site(&h)), 3);
        h.rolling = 0.37;
        assert_eq!(site(&h), FLOWER_ICE);
        assert!(bare(site(&h)));
        h.magic = 0.;
        h.rolling = 0.71;
        assert_eq!(site(&h), ORCHARD);
        assert_eq!(tree(site(&h), 0), Some(SPREADING));
        h.rolling = 0.47;
        h.water = 0.49;
        assert_eq!(site(&h), COURTS);
        h.water = 0.77;
        assert_eq!(site(&h), STEAM);
        for s in [FROZEN, STEAM, FLOWER_ICE] {
            assert!(bare(s));
            assert!((0..100).all(|r| tree(s, r).is_none()));
        }
    }
}
