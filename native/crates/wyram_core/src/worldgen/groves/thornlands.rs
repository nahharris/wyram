//! Short thorn hedges on a clay bench. Narrow bands of sandstone gravel
//! and sandy washes cut lanes across them, each with its own tree line.
use super::{Biome, Grove, Habitat, PAIRED, STOOL};

const HOOKS: u8 = 0;
const BOTTLES: u8 = 1;
const CANDLES: u8 = 2;
const GAP: u8 = 3;
const WASH: u8 = 4;
const COMPASS: u8 = 5;
const LANE: u8 = 6;

pub(super) fn site(h: &Habitat) -> u8 {
    if h.height <= 2 || h.water > 0.71 {
        return WASH;
    }
    // Only the bank immediately above a seep has the comb of fresh hooks.
    if h.magic > 0.72 && h.height <= 6 && h.water > 0.38 {
        return COMPASS;
    }
    let hold = h.rolling + 0.34 * (h.wet - 0.4) - 0.12 * (h.erosion - 0.5);
    if h.water > 0.46 || (0.39..0.45).contains(&hold) {
        WASH
    } else if (0.52..0.57).contains(&hold) || hold < 0.16 {
        LANE
    } else if hold < 0.26 {
        CANDLES
    } else if hold > 0.67 {
        BOTTLES
    } else if h.bed > 0.59 {
        GAP
    } else {
        HOOKS
    }
}

pub(super) fn bare(site: u8) -> bool {
    site == LANE
}

pub(super) fn cactus(site: u8) -> bool {
    site == CANDLES
}

pub(super) fn ground(h: &Habitat, site: u8, b: &Biome, g: &Grove) -> (u16, u16, u16) {
    let [sand, gravel, ..] = g.local;
    let (cap, soil) = match site {
        LANE => (gravel, gravel),
        WASH if h.water > 0.82 => (b.soil, b.soil),
        WASH | COMPASS => (sand, b.soil),
        CANDLES => (sand, gravel),
        GAP | BOTTLES => (b.surface, b.soil),
        _ => (b.soil, gravel),
    };
    (cap, soil, b.rock)
}

pub(super) fn tree(site: u8, roll: u64) -> Option<u8> {
    match (site, roll) {
        (BOTTLES, 0..=62) | (HOOKS, 0..=9) => Some(STOOL),
        (WASH, 0..=25) | (GAP, 0..=4) => Some(PAIRED),
        _ => None,
    }
}

pub(super) fn herb(site: u8, g: &Grove, patch: f64, stripe: f64, scatter: f64) -> u16 {
    let [_, _, hooks, candle, grass, briar] = g.local;
    // Two fine paths through even the thickest stand. Keep this independent
    // of the tint that distinguishes pale new hooks from old ones.
    if patch < 0.22 || (0.44..0.54).contains(&stripe) {
        return 0;
    }
    match site {
        COMPASS if scatter < 0.55 => briar,
        CANDLES if patch > 0.39 && scatter < 0.26 => candle,
        HOOKS if scatter < 0.42 + 0.52 * patch => hooks,
        GAP if patch > 0.68 && scatter < 0.42 => hooks,
        GAP | BOTTLES if scatter < 0.28 => grass,
        BOTTLES if patch > 0.58 && scatter < 0.52 => hooks,
        WASH if scatter < 0.12 => grass,
        _ => 0,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn briars_need_a_low_seep_and_gravel_lanes_stay_clear() {
        let mut h = Habitat {
            warm: 0.77,
            wet: 0.4,
            height: 42,
            erosion: 0.5,
            tectonics: 0.5,
            rolling: 0.5,
            bed: 0.47,
            magic: 0.91,
            water: 0.49,
        };
        assert_eq!(site(&h), WASH);
        assert_eq!(tree(site(&h), 0), Some(PAIRED));
        h.height = 6;
        assert_eq!(site(&h), COMPASS);
        h.water = 0.;
        assert_eq!(site(&h), HOOKS);
        h.rolling = 0.55;
        assert!(bare(site(&h)));
        assert!((0..100).all(|r| tree(site(&h), r).is_none()));
        h.rolling = 0.78;
        assert_eq!(tree(site(&h), 0), Some(STOOL));
        h.rolling = 0.22;
        assert!(cactus(site(&h)));
        h.rolling = 0.48;
        h.bed = 0.68;
        assert_eq!(site(&h), GAP);
        assert!(!cactus(site(&h)));
    }
}
