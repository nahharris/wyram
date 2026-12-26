//! A dark moraine, a shoulder of snow and a ribbon of blue ice.
use super::{Biome, Grove, Habitat};

const FRONT: u8 = 0;
const MORAINE: u8 = 1;
const SNOW: u8 = 2;
const LANE: u8 = 3;
const STRIPE: u8 = 4;
const BUBBLES: u8 = 5;
const STEAM: u8 = 6;
const NOON: u8 = 7;

pub(super) fn site(h: &Habitat) -> u8 {
    if h.height <= 4 || h.water > 0.82 {
        return FRONT;
    }
    if h.tectonics > 0.74 && h.water > 0.50 && h.height <= 18 {
        return STEAM;
    }
    let drift = h.rolling + 0.19 * (h.erosion - 0.5);
    if h.height <= 9 || h.water > 0.65 || drift < 0.29 {
        MORAINE
    } else if (0.29..0.35).contains(&drift) && h.bed > 0.43 {
        STRIPE
    } else if (0.45..0.56).contains(&drift) {
        LANE
    } else if drift > 0.72 {
        if h.magic > 0.73 { NOON } else { BUBBLES }
    } else {
        SNOW
    }
}

// A neighboring grove cannot put a tree through the ice. The warm lip
// can still place its own small patches of moss on exposed gravel.
pub(super) fn bare(_: u8) -> bool {
    true
}

pub(super) fn ground(h: &Habitat, site: u8, b: &Biome, g: &Grove) -> (u16, u16, u16) {
    let [snow, ice, bubble, ash, gravel, noon] = g.local;
    let rock = if h.bed > 0.66 { g.beds[4] } else { b.rock };
    let (cap, soil) = match site {
        FRONT if h.water > 0.8 => (g.beds[6], gravel),
        FRONT | STEAM => (gravel, gravel),
        MORAINE => (gravel, ash),
        LANE => (ice, ice),
        STRIPE => (ash, ice),
        BUBBLES => (bubble, ice),
        NOON => (noon, bubble),
        _ if h.rolling > 0.60 => (snow, snow),
        _ => (snow, ice),
    };
    (cap, soil, rock)
}

pub(super) fn tree(_: u8, _: u64) -> Option<u8> {
    None
}

pub(super) fn herb(site: u8, g: &Grove, patch: f64, _: f64, scatter: f64) -> u16 {
    if site == STEAM && patch > 0.42 && scatter < 0.27 {
        g.floor[8]
    } else {
        0
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_blue_lane_has_snow_shoulders_and_stops_before_the_gravel_front() {
        let mut h = Habitat {
            warm: 0.07,
            wet: 0.54,
            height: 64,
            erosion: 0.5,
            tectonics: 0.5,
            rolling: 0.50,
            bed: 0.50,
            water: 0.,
            magic: 0.4,
        };
        for (v, expected) in [
            (0.32, STRIPE),
            (0.4, SNOW),
            (0.5, LANE),
            (0.6, SNOW),
            (0.8, BUBBLES),
        ] {
            h.rolling = v;
            assert_eq!(site(&h), expected);
        }
        h.magic = 0.9;
        assert_eq!(site(&h), NOON);
        h.rolling = 0.50;
        h.height = 9;
        assert_eq!(site(&h), MORAINE);
        h.tectonics = 0.9;
        h.water = 0.55;
        assert_eq!(site(&h), STEAM);
        h.height = 3;
        assert_eq!(site(&h), FRONT);
        for s in FRONT..=NOON {
            assert!(bare(s));
            assert!((0..100).all(|r| tree(s, r).is_none()));
        }
    }
}
