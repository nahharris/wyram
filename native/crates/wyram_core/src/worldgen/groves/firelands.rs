//! A fresh flow has a continuous basalt cap. Cooler shoulders gather ash,
//! clay and finally trees, with distinct wet and dry sides.
use super::{Biome, Grove, Habitat, PAIRED, SLENDER, SPREADING};

const CONE: u8 = 0;
const STAIR: u8 = 1;
const LAKE: u8 = 2;
const FOREST: u8 = 3;
const STEPS: u8 = 4;
const ORCHARD: u8 = 5;
const DUNES: u8 = 6;
const BENCH: u8 = 7;

pub(super) fn bare(site: u8) -> bool {
    matches!(site, CONE | STAIR | LAKE | STEPS | DUNES)
}

pub(super) fn site(h: &Habitat) -> u8 {
    let heat = h.rolling + 0.22 * (h.tectonics - h.erosion);
    let damp = h.wet + 0.23 * (h.erosion - 0.5);
    // The new flow and its mineral apron are always open, even where
    // the fog belt or the magic field runs right across a vent.
    if heat > 0.68 {
        if h.water > 0.57 || damp > 0.64 {
            return STAIR;
        }
        return LAKE;
    }
    if heat > 0.60 {
        return STEPS;
    }
    if h.height <= 3 || (h.height < 45 && damp < 0.37 && h.bed < 0.48) {
        return DUNES;
    }
    if heat > 0.51 {
        return if h.magic > 0.68 { ORCHARD } else { CONE };
    }
    if damp > 0.52 || h.water > 0.52 {
        FOREST
    } else if heat < 0.38 || damp > 0.38 {
        BENCH
    } else {
        CONE
    }
}

pub(super) fn ground(h: &Habitat, site: u8, _b: &Biome, grove: &Grove) -> (u16, u16, u16) {
    let [basalt, cinder, sand, steam, ember, _] = grove.local;
    let [_, _, _, clay, _, _, _, _, _, clay_grass, _] = grove.beds;
    let (cap, soil) = match site {
        DUNES => (sand, sand),
        CONE => (cinder, sand),
        STAIR => (steam, basalt),
        // Keep the black cap intact except along narrow cracks. The hot
        // face is a harvestable solid, so no liquid spills out on a slope.
        LAKE if (0.72..0.75).contains(&h.rolling) || h.rolling > 0.85 => (ember, basalt),
        LAKE | STEPS => (basalt, basalt),
        FOREST if h.rolling < 0.36 => (clay_grass, clay),
        FOREST => (clay, clay),
        ORCHARD if h.rolling > 0.56 => (cinder, basalt),
        _ => (sand, cinder),
    };
    (cap, soil, basalt)
}

pub(super) fn tree(site: u8, roll: u64) -> Option<u8> {
    match (site, roll) {
        (ORCHARD, 0..=80) | (FOREST, 0..=38) | (BENCH, 0..=17) => Some(SLENDER),
        (FOREST, 39..=76) => Some(SPREADING),
        (BENCH, 18..=27) => Some(PAIRED),
        _ => None,
    }
}

pub(super) fn herb(site: u8, grove: &Grove, patch: f64, stripe: f64, scatter: f64) -> u16 {
    if bare(site) || patch < 0.26 || stripe < 0.29 || scatter > 0.10 + 0.43 * patch {
        return 0;
    }
    let fern = grove.local[5];
    let [_, bracken, _, _, _, thorn, grass, litter, moss, ..] = grove.floor;
    match site {
        FOREST if patch > 0.54 => fern,
        FOREST if stripe > 0.55 => moss,
        FOREST => bracken,
        ORCHARD if stripe < 0.48 => thorn,
        ORCHARD => litter,
        BENCH if scatter < 0.10 => grass,
        _ => 0,
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::worldgen::{Field, Settings};

    #[test]
    fn the_vent_stays_bare_even_in_a_wet_enchanted_forest() {
        let mut h = Habitat {
            warm: 0.75,
            wet: 0.76,
            height: 120,
            erosion: 0.5,
            tectonics: 0.5,
            rolling: 0.4,
            bed: 0.5,
            magic: 0.9,
            water: 0.,
        };
        assert_eq!(site(&h), FOREST);
        assert_eq!(tree(FOREST, 50), Some(SPREADING));
        h.rolling = 0.55;
        assert_eq!(site(&h), ORCHARD);
        assert_eq!(tree(ORCHARD, 50), Some(SLENDER));
        h.magic = 0.5;
        assert_eq!(site(&h), CONE);
        h.rolling = 0.64;
        assert_eq!(site(&h), STEPS);
        h.rolling = 0.73;
        assert_eq!(site(&h), STAIR);
        h.wet = 0.25;
        assert_eq!(site(&h), LAKE);

        let b = &Settings::default().biomes[0];
        let grove = Grove {
            profile: 13,
            local: [101, 102, 103, 104, 105, 106],
            stands: Field::new(380., 717),
            magic: Field::new(640., 719),
            fringe: [70; 7],
            floor: [71; 11],
            beds: [72; 11],
            lantern: 73,
        };
        assert_eq!(ground(&h, site(&h), b, &grove), (105, 101, 101));
        h.rolling = 0.77;
        assert_eq!(ground(&h, site(&h), b, &grove), (101, 101, 101));
        for s in [CONE, STAIR, LAKE, STEPS, DUNES] {
            assert!(bare(s));
            assert!((0..100).all(|r| tree(s, r).is_none()));
            assert_eq!(herb(s, &grove, 0.8, 0.8, 0.), 0);
        }
        assert_eq!(herb(FOREST, &grove, 0.8, 0.8, 0.), 106);
    }
}
