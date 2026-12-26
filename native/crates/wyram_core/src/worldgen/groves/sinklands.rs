//! Keep the dry walk above the fern line legible even in a wet stand.
use super::{Biome, Grove, Habitat, PAIRED, SLENDER, SPREADING, STOOL, TIERED, VASE, WEEPING};

const WELL: u8 = 0;
const CROWN: u8 = 1;
const BROOK: u8 = 2;
const SHAFT: u8 = 3;
const HALL: u8 = 4;
const MIST: u8 = 5;
// The terrain can also mark the lip of an actual drop, even on a damp floor.
pub(super) const RIM: u8 = 6;
const FIG: u8 = 7;

pub(super) fn bare(site: u8) -> bool {
    matches!(site, RIM | HALL | SHAFT)
}

pub(super) fn site(h: &Habitat) -> u8 {
    if h.height <= 2 || (h.height <= 8 && h.water > 0.76) {
        return SHAFT;
    }
    // Where a brook sinks, a bare line of calcite separates the two fern banks.
    if h.water > 0.93 {
        return RIM;
    }
    let seep = h.water + 0.34 * (h.wet - 0.5) + 0.18 * (h.rolling - 0.5);
    if seep > 0.48 || (h.height <= 14 && h.wet > 0.52) {
        return if h.magic > 0.71 { MIST } else { BROOK };
    }
    // Fracturing exposes runs of pale rock on the higher, better drained shelves.
    let exposure = h.rolling + 0.22 * (h.tectonics - h.erosion) + 0.25 * (0.5 - h.wet);
    if h.height > 96 || exposure > 0.72 {
        HALL
    } else if h.wet < 0.38 || exposure > 0.57 {
        WELL
    } else if h.warm > 0.56 && h.wet + 0.25 * h.water > 0.46 {
        FIG
    } else {
        CROWN
    }
}

pub(super) fn ground(h: &Habitat, site: u8, b: &Biome, grove: &Grove) -> (u16, u16, u16) {
    let [chalk, gravel, flowstone, _, _, _] = grove.local;
    let [
        _,
        sandstone,
        _,
        clay,
        _,
        limestone,
        _,
        _,
        mud,
        clay_grass,
        _,
    ] = grove.beds;
    // Carry Woodland's low-bed limestone into the hollow. High beds turn to
    // chalk, with an occasional sandstone cap over the soluble rock.
    let rock = if h.bed > 0.64 { chalk } else { limestone };
    match site {
        RIM if h.water > 0.66 => (flowstone, rock, rock),
        RIM => (rock, rock, rock),
        // A strip of soft clay can collect above a pool. Leave the landing firm.
        SHAFT if h.height > 3 && h.wet > 0.6 => (mud, clay, rock),
        SHAFT if h.water > 0.5 => (flowstone, gravel, rock),
        SHAFT => (gravel, gravel, rock),
        HALL if h.bed > 0.78 => (sandstone, sandstone, rock),
        HALL => (rock, rock, rock),
        WELL => (clay_grass, clay, rock),
        BROOK | MIST if h.water > 0.72 => (gravel, gravel, rock),
        BROOK | MIST => (b.soil, b.soil, rock),
        _ => (b.surface, b.soil, rock),
    }
}

pub(super) fn tree(site: u8, roll: u64) -> Option<u8> {
    match (site, roll) {
        (WELL, 0..=49) => Some(VASE),
        (WELL, 50..=64) => Some(STOOL),
        (WELL, 65..=73) => Some(SLENDER),
        (CROWN, 0..=45) => Some(SPREADING),
        (CROWN, 46..=71) => Some(PAIRED),
        (CROWN, 72..=87) => Some(VASE),
        // This grove's weeping form is the well fig.
        (FIG, 0..=53) => Some(WEEPING),
        (FIG, 54..=75) => Some(SPREADING),
        (FIG, 76..=88) => Some(VASE),
        (BROOK | MIST, 0..=37) => Some(TIERED),
        (BROOK | MIST, 38..=54) => Some(PAIRED),
        (BROOK | MIST, 55..=67) => Some(VASE),
        _ => None,
    }
}

pub(super) fn herb(site: u8, grove: &Grove, patch: f64, stripe: f64, scatter: f64) -> u16 {
    let [_, _, _, spring_moss, nest, tree_fern] = grove.local;
    let [_, bracken, reed, _, _, _, grass, litter, moss, _, _] = grove.floor;
    if patch < 0.26 || stripe < 0.31 || scatter > 0.12 + 0.43 * (patch - 0.26) {
        return 0;
    }
    match site {
        MIST if stripe > 0.57 => tree_fern,
        MIST if patch > 0.52 => nest,
        BROOK if stripe > 0.68 => reed,
        BROOK if patch > 0.55 => nest,
        BROOK | MIST => spring_moss,
        FIG if stripe > 0.62 => tree_fern,
        FIG if patch > 0.58 => nest,
        CROWN | FIG if patch < 0.44 => litter,
        CROWN | FIG if stripe > 0.55 => bracken,
        CROWN | FIG => moss,
        WELL if patch > 0.53 => grass,
        WELL if scatter < 0.07 => litter,
        _ => 0,
    }
}

#[cfg(test)]
mod tests {
    use super::{
        BROOK, CROWN, FIG, HALL, Habitat, MIST, RIM, SHAFT, VASE, WEEPING, WELL, ground, herb,
        site, tree,
    };
    use crate::worldgen::{Field, Grove, Settings};

    fn grove() -> Grove {
        Grove {
            profile: 5,
            local: [31, 32, 33, 34, 35, 36],
            beds: [11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21],
            floor: [41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51],
            stands: Field::new(380., 717),
            magic: Field::new(640., 719),
            fringe: [52; 7],
            lantern: 53,
        }
    }

    #[test]
    fn a_marked_lip_interrupts_even_the_thickest_fern_bank() {
        let settings = Settings::default();
        let b = &settings.biomes[0];
        let g = grove();
        let mut h = hollow();
        h.water = 0.8;
        h.magic = 0.95;
        assert_eq!(herb(site(&h), &g, 0.9, 0.9, 0.), 36);
        assert_eq!(herb(site(&h), &g, 0.9, 0.2, 0.), 0);
        for bare in [RIM, SHAFT, HALL] {
            assert_eq!(herb(bare, &g, 0.9, 0.9, 0.), 0);
        }
        assert_eq!(ground(&h, RIM, b, &g), (33, 16, 16));
        assert_eq!(ground(&h, site(&h), b, &g), (32, 32, 16));
        h.magic = 0.;
        assert_eq!(ground(&h, site(&h), b, &g), (32, 32, 16));
        assert_eq!(herb(site(&h), &g, 0.65, 0.5, 0.), 35);
        assert_eq!(herb(site(&h), &g, 0.40, 0.5, 0.), 34);
    }

    #[test]
    fn chalk_continues_below_the_clay_and_the_firm_landing() {
        let settings = Settings::default();
        let b = &settings.biomes[0];
        let g = grove();
        let mut h = hollow();
        h.bed = 0.84;
        h.wet = 0.25;
        h.height = 120;
        assert_eq!(ground(&h, site(&h), b, &g), (12, 12, 31));
        h.height = 42;
        assert_eq!(ground(&h, site(&h), b, &g), (20, 14, 31));
        assert_eq!(ground(&h, RIM, b, &g), (31, 31, 31));
        h.water = 0.8;
        h.wet = 0.72;
        h.height = 5;
        assert_eq!(ground(&h, site(&h), b, &g), (19, 14, 31));
        h.height = 1;
        assert_eq!(ground(&h, site(&h), b, &g), (33, 32, 31));
    }

    fn hollow() -> Habitat {
        Habitat {
            warm: 0.44,
            wet: 0.52,
            height: 42,
            erosion: 0.5,
            tectonics: 0.5,
            rolling: 0.5,
            bed: 0.5,
            water: 0.0,
            magic: 0.0,
        }
    }

    #[test]
    fn a_floor_can_support_a_fig_but_its_lip_must_stay_clear() {
        let mut h = hollow();
        assert_eq!(site(&h), CROWN);
        h.warm = 0.72;
        assert_eq!(site(&h), FIG);
        assert_eq!(tree(site(&h), 0), Some(WEEPING));
        assert!((0..100).any(|r| tree(FIG, r) == Some(VASE)));
        for roll in 0..100 {
            assert_eq!(tree(RIM, roll), None);
            assert_eq!(tree(SHAFT, roll), None);
            assert_ne!(tree(CROWN, roll), Some(WEEPING));
        }
        h.height = 1;
        assert_eq!(site(&h), SHAFT);
    }

    #[test]
    fn returning_mist_needs_a_seep_and_preserves_its_trees() {
        let mut h = hollow();
        h.magic = 0.92;
        assert_eq!(site(&h), CROWN);
        h.water = 0.8;
        assert_eq!(site(&h), MIST);
        h.magic = 0.0;
        assert_eq!(site(&h), BROOK);
        for roll in 0..100 {
            assert_eq!(tree(BROOK, roll), tree(MIST, roll));
        }
        h.water = 0.0;
        h.height = 120;
        h.wet = 0.25;
        assert_eq!(site(&h), HALL);
        h.height = 42;
        assert_eq!(site(&h), WELL);
        assert_eq!(tree(site(&h), 0), Some(VASE));
    }
}
