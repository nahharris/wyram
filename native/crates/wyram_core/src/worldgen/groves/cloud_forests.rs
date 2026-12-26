//! A wet shoulder holds peat. The exposed ledge below it carries orchids,
//! low laurels and breaks of bare rock.
use super::{Biome, Grove, Habitat, PAIRED, SLENDER, STOOL, TIERED, VASE};

const BEARDWOOD: u8 = 0;
const ORCHIDS: u8 = 1;
const CROOKED: u8 = 2;
const BOG: u8 = 3;
const CANOPY: u8 = 4;
const LOOMS: u8 = 5;
const LEDGE: u8 = 6;

pub(super) fn bare(site: u8) -> bool {
    site == LEDGE
}

pub(super) fn site(h: &Habitat) -> u8 {
    let exposure = h.rolling + 0.24 * (h.tectonics - h.erosion);
    let damp = h.wet + 0.25 * (h.erosion - 0.5) + 0.2 * h.water;
    let cold = f64::from(h.height) + 108. * (0.5 - h.warm);
    if exposure > 0.79 {
        LEDGE
    } else if cold + 46. * (exposure - 0.5) > 285. {
        CANOPY
    } else if exposure > 0.65 && damp > 0.48 {
        ORCHIDS
    } else if exposure > 0.56 || damp < 0.34 {
        CROOKED
    } else if damp > 0.64 && exposure < 0.40 {
        BOG
    } else if h.magic > 0.69 && damp > 0.49 {
        LOOMS
    } else {
        BEARDWOOD
    }
}

pub(super) fn ground(h: &Habitat, site: u8, b: &Biome, grove: &Grove) -> (u16, u16, u16) {
    let [basalt, peat, ..] = grove.local;
    let [sand, _, _, _, slate, _, _, sandy_grass, ..] = grove.beds;
    let rock = if h.bed < 0.28 {
        basalt
    } else if h.bed > 0.59 {
        slate
    } else {
        b.rock
    };
    let (cap, soil) = match site {
        LEDGE => (rock, rock),
        ORCHIDS | CROOKED => (sandy_grass, sand),
        BOG => (peat, peat),
        CANOPY => (grove.beds[10], grove.beds[2]),
        _ => (b.surface, b.soil),
    };
    (cap, soil, rock)
}

pub(super) fn tree(site: u8, roll: u64) -> Option<u8> {
    match (site, roll) {
        (CANOPY, 0..=82) | (CROOKED, 66..=82) => Some(STOOL),
        (CROOKED, 0..=65) | (ORCHIDS, 0..=35) => Some(SLENDER),
        (BEARDWOOD | LOOMS, 0..=53) | (BOG, 0..=44) | (ORCHIDS, 36..=48) => Some(TIERED),
        (BEARDWOOD | LOOMS, 54..=80) | (BOG, 45..=58) => Some(PAIRED),
        (BEARDWOOD | LOOMS, 81..=93) | (BOG, 59..=80) => Some(VASE),
        _ => None,
    }
}

pub(super) fn herb(site: u8, grove: &Grove, patch: f64, stripe: f64, scatter: f64) -> u16 {
    if bare(site) || patch < 0.22 || stripe < 0.26 || scatter > 0.19 + 0.45 * patch {
        return 0;
    }
    let [_, _, lichen, moss, orchid, thread] = grove.local;
    let [_, fern, _, _, comb, _, grass, litter, ..] = grove.floor;
    match site {
        LOOMS if stripe > 0.48 && patch > 0.45 => thread,
        LOOMS | BEARDWOOD if stripe > 0.53 => lichen,
        ORCHIDS if patch > 0.44 => orchid,
        CROOKED if patch > 0.56 => litter,
        CANOPY if stripe < 0.62 => grass,
        BOG if patch > 0.65 => comb,
        BOG => moss,
        _ if stripe < 0.41 => fern,
        _ => moss,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_fog_loom_keeps_the_forest_but_cannot_cross_a_bare_ledge() {
        let mut h = Habitat {
            warm: 0.5,
            wet: 0.68,
            height: 190,
            erosion: 0.5,
            tectonics: 0.5,
            rolling: 0.5,
            bed: 0.5,
            magic: 0.2,
            water: 0.,
        };
        assert_eq!(site(&h), BEARDWOOD);
        h.magic = 0.8;
        assert_eq!(site(&h), LOOMS);
        for roll in 0..100 {
            assert_eq!(tree(LOOMS, roll), tree(BEARDWOOD, roll));
            assert_eq!(tree(LEDGE, roll), None);
        }
        h.rolling = 0.35;
        assert_eq!(site(&h), BOG);
        h.rolling = 0.60;
        assert_eq!(site(&h), CROOKED);
        assert_eq!(tree(site(&h), 0), Some(SLENDER));
        h.rolling = 0.69;
        assert_eq!(site(&h), ORCHIDS);
        h.height = 350;
        assert_eq!(site(&h), CANOPY);
        assert_eq!(tree(site(&h), 0), Some(STOOL));
        h.rolling = 0.87;
        assert!(bare(site(&h)));
    }
}
