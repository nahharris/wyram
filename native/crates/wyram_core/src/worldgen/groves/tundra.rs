//! A thin heath between the last pines and the ice. Even in a sheltered
//! willow patch the highest plant fits in one block.
use super::{Biome, Grove, Habitat};

const HEATH: u8 = 0;
const RIM: u8 = 1;
const COPPER: u8 = 2;
const FEN: u8 = 3;
const WILLOWS: u8 = 4;
const FAN: u8 = 5;
const SUN: u8 = 6;

pub(super) fn site(h: &Habitat) -> u8 {
    if h.height <= 1 || h.water > 0.78 {
        return FAN;
    }
    let damp = h.wet + 0.34 * h.water - 0.15 * (h.erosion - 0.5);
    if h.height <= 3 || damp > 0.66 {
        return FEN;
    }
    // Each narrow gravel contour runs around a hollow. Wind scours
    // the exposed side, leaving the other side for low sprays of willow.
    let shelter = h.rolling + 0.23 * (0.5 - h.tectonics);
    if (0.37..0.43).contains(&shelter) {
        RIM
    } else if shelter < 0.37 {
        COPPER
    } else if h.magic > 0.74 && damp > 0.45 && (0.56..0.64).contains(&shelter) {
        SUN
    } else if shelter > 0.62 {
        WILLOWS
    } else {
        HEATH
    }
}

pub(super) fn bare(site: u8) -> bool {
    matches!(site, RIM | FAN)
}

pub(super) fn ground(h: &Habitat, site: u8, b: &Biome, g: &Grove) -> (u16, u16, u16) {
    let [peat, ..] = g.local;
    let [_, _, gravel, _, slate, _, cobbles, _, mud, ..] = g.beds;
    let rock = if h.bed > 0.61 || site == COPPER {
        slate
    } else {
        b.rock
    };
    let (cap, soil) = match site {
        FAN if h.water > 0.89 => (cobbles, gravel),
        FAN | RIM => (gravel, b.soil),
        FEN if h.water > 0.56 => (mud, peat),
        FEN => (peat, b.soil),
        COPPER if h.rolling < 0.26 => (slate, gravel),
        COPPER => (b.soil, b.soil),
        _ => (b.surface, b.soil),
    };
    (cap, soil, rock)
}

pub(super) fn tree(_: u8, _: u64) -> Option<u8> {
    None
}

pub(super) fn herb(site: u8, g: &Grove, patch: f64, stripe: f64, scatter: f64) -> u16 {
    let [_, snow, cotton, lichen, willow, flower] = g.local;
    if bare(site) || patch < 0.24 || scatter > 0.16 + 0.48 * patch {
        return 0;
    }
    match site {
        SUN if stripe > 0.41 => flower,
        FEN if stripe > 0.37 => cotton,
        FEN => g.floor[8],
        WILLOWS if stripe > 0.34 => willow,
        COPPER if stripe > 0.28 => lichen,
        _ if patch > 0.54 => snow,
        HEATH if stripe > 0.58 => lichen,
        _ => 0,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn flower_pockets_keep_to_the_sheltered_side_of_a_firm_rim() {
        let mut h = Habitat {
            warm: 0.14,
            wet: 0.5,
            height: 44,
            erosion: 0.5,
            tectonics: 0.5,
            rolling: 0.60,
            bed: 0.43,
            water: 0.,
            magic: 0.5,
        };
        assert_eq!(site(&h), HEATH);
        h.magic = 0.82;
        assert_eq!(site(&h), SUN);
        for (v, expected) in [(0.23, COPPER), (0.40, RIM), (0.78, WILLOWS)] {
            h.rolling = v;
            assert_eq!(site(&h), expected);
        }
        h.water = 0.6;
        assert_eq!(site(&h), FEN);
        h.water = 0.9;
        assert_eq!(site(&h), FAN);
        assert!((HEATH..=SUN).all(|s| (0..100).all(|r| tree(s, r).is_none())));
    }
}
