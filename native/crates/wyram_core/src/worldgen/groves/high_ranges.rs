//! Let the last trees follow shelter and cold. Above them, a green shelf
//! is still walkable even where bare rock shows on both sides.
use super::{Biome, Grove, Habitat, PAIRED, SPREADING, TIERED, VASE};

const VALLEY: u8 = 0;
const PASS: u8 = 1;
const TABLE: u8 = 2;
const KNIFE: u8 = 3;
const STAIRS: u8 = 4;
const MELT: u8 = 5;
const MEADOW: u8 = 6;
const MORAINE: u8 = 7;

pub(super) fn bare(site: u8) -> bool {
    matches!(site, KNIFE | STAIRS | MORAINE)
}

pub(super) fn site(h: &Habitat) -> u8 {
    let cold = 112. * (0.5 - h.warm);
    let exposure = h.rolling + 0.24 * (h.tectonics - h.erosion);
    let level = f64::from(h.height) + cold + 62. * (exposure - 0.5);
    let wet = h.wet + 0.28 * (h.erosion - 0.5);
    if level >= 465. || h.height >= 490 {
        // Broken slate cuts up through the snow, including above the last turf.
        return if exposure > 0.67 && wet < 0.55 {
            KNIFE
        } else {
            STAIRS
        };
    }
    if exposure > 0.73 {
        return KNIFE;
    }
    if h.height >= 400 || level > 362. {
        return if wet < 0.35 || exposure > 0.63 {
            MORAINE
        } else if h.water > 0.43 && h.magic > 0.69 {
            MELT
        } else {
            MEADOW
        };
    }
    if exposure > 0.58 || wet < 0.37 {
        PASS
    } else if level > 305. || exposure < 0.31 {
        TABLE
    } else {
        VALLEY
    }
}

pub(super) fn ground(h: &Habitat, site: u8, b: &Biome, grove: &Grove) -> (u16, u16, u16) {
    let [slate, marble, turf, snow, gravel, _] = grove.local;
    // Keep the folded bed continuous under the turf and the exposed crest.
    let bed = h.bed + 0.13 * (h.tectonics - 0.5);
    let rock = if (0.57..0.65).contains(&bed) {
        marble
    } else if bed < 0.43 {
        slate
    } else {
        b.rock
    };
    let (cap, soil) = match site {
        KNIFE => (rock, rock),
        STAIRS if h.rolling > 0.62 => (snow, rock),
        STAIRS => (snow, snow),
        MORAINE => (gravel, gravel),
        PASS => (grove.beds[10], grove.beds[2]),
        _ => (turf, b.soil),
    };
    (cap, soil, rock)
}

pub(super) fn tree(site: u8, roll: u64) -> Option<u8> {
    match (site, roll) {
        (VALLEY, 0..=16) => Some(VASE),
        (VALLEY, 17..=33) | (PASS, 8..=12) => Some(PAIRED),
        (VALLEY, 34..=40) => Some(SPREADING),
        (TABLE, 0..=17) | (PASS, 0..=7) => Some(TIERED),
        _ => None,
    }
}

pub(super) fn herb(site: u8, grove: &Grove, patch: f64, stripe: f64, scatter: f64) -> u16 {
    if bare(site) || patch < 0.29 || stripe < 0.28 || scatter > 0.07 + 0.36 * patch {
        return 0;
    }
    let willow = grove.local[5];
    let [bell, _, _, star, _, _, grass, _, moss, ..] = grove.floor;
    match site {
        MELT if stripe > 0.52 => star,
        MELT => moss,
        MEADOW if stripe > 0.64 => willow,
        VALLEY if patch > 0.63 => bell,
        TABLE | PASS if scatter < 0.07 => willow,
        TABLE | PASS => 0,
        _ => grass,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn an_open_crest_even_in_warm_wet_air() {
        let mut h = Habitat {
            warm: 0.5,
            wet: 0.6,
            height: 250,
            erosion: 0.5,
            tectonics: 0.5,
            rolling: 0.5,
            bed: 0.5,
            magic: 0.8,
            water: 0.5,
        };
        assert_eq!(site(&h), VALLEY);
        assert_eq!(tree(site(&h), 0), Some(VASE));
        h.height = 330;
        assert_eq!(site(&h), TABLE);
        h.warm = 0.1;
        assert_eq!(site(&h), MELT);
        h.magic = 0.;
        assert_eq!(site(&h), MEADOW);
        h.warm = 0.99;
        h.height = 400;
        assert_eq!(site(&h), MEADOW);
        h.height = 490;
        assert_eq!(site(&h), STAIRS);
        h.wet = 0.15;
        h.rolling = 0.8;
        assert_eq!(site(&h), KNIFE);
        for s in [MELT, MEADOW, MORAINE, STAIRS, KNIFE] {
            assert!((0..100).all(|r| tree(s, r).is_none()));
        }
        assert!(bare(STAIRS));
        assert!(bare(KNIFE));
    }
}
