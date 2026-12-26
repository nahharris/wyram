//! Dry benches carry the broadest roofs. Low ground opens into groves
//! of pale palms and dark tupelos with a clear channel through them.
use super::{Biome, Grove, Habitat, SLENDER, SPREADING, VASE, WEEPING};

const BUTTRESS: u8 = 0;
const PALMS: u8 = 1;
const CURTAINS: u8 = 2;
const RAVINE: u8 = 3;
const DROWNED: u8 = 4;
const SKY: u8 = 5;
const CHANNEL: u8 = 6;

pub(super) fn site(h: &Habitat) -> u8 {
    if h.height <= 1 || (h.height <= 4 && h.water > 0.77) {
        return CHANNEL;
    }
    if h.height <= 4 || (h.height < 12 && h.water > 0.55) {
        return DROWNED;
    }
    let drainage = h.rolling + 0.26 * (h.wet - 0.5);
    if h.height <= 10 || (h.height <= 30 && drainage > 0.67) {
        PALMS
    } else if h.water > 0.48 || drainage < 0.33 {
        RAVINE
    } else if h.magic > 0.72 && (0.48..0.61).contains(&drainage) {
        SKY
    } else if h.erosion > 0.63 || drainage > 0.74 {
        CURTAINS
    } else {
        BUTTRESS
    }
}

pub(super) fn bare(site: u8) -> bool {
    site == CHANNEL
}

pub(super) fn ground(h: &Habitat, site: u8, b: &Biome, g: &Grove) -> (u16, u16, u16) {
    let [silt, sod, ..] = g.local;
    let [_, _, gravel, clay, _, _, cobbles, _, mud, clay_grass, ..] = g.beds;
    let (cap, soil) = match site {
        CHANNEL if h.bed > 0.59 => (cobbles, gravel),
        CHANNEL => (mud, silt),
        DROWNED => (silt, clay),
        PALMS => (sod, silt),
        RAVINE if h.water > 0.69 => (gravel, silt),
        RAVINE | CURTAINS => (b.surface, b.soil),
        _ if h.bed < 0.34 => (b.soil, clay),
        _ => (clay_grass, clay),
    };
    (cap, soil, b.rock)
}

pub(super) fn tree(site: u8, roll: u64) -> Option<u8> {
    match (site, roll) {
        (DROWNED, 0..=53) => Some(WEEPING),
        (PALMS, 0..=61) | (DROWNED, 54..=64) => Some(SLENDER),
        (PALMS, 62..=80) | (RAVINE, 0..=42) | (CURTAINS, 0..=61) => Some(VASE),
        (RAVINE, 43..=57) | (CURTAINS, 62..=86) => Some(SPREADING),
        (BUTTRESS | SKY, 0..=72) => Some(SPREADING),
        (BUTTRESS | SKY, 73..=96) => Some(VASE),
        _ => None,
    }
}

pub(super) fn herb(site: u8, g: &Grove, patch: f64, stripe: f64, scatter: f64) -> u16 {
    let [_, _, fern, vine, fruit, leaf] = g.local;
    let [_, bracken, reed, _, comb, _, _, litter, moss, ..] = g.floor;
    if patch < 0.22 || stripe < 0.18 || scatter > 0.19 + 0.36 * patch {
        return 0;
    }
    match site {
        CHANNEL => 0,
        PALMS if patch > 0.58 && scatter < 0.085 => fruit,
        DROWNED if stripe > 0.44 => reed,
        DROWNED => moss,
        RAVINE if stripe > 0.35 => fern,
        CURTAINS if patch > 0.38 => vine,
        SKY if stripe > 0.6 && scatter < 0.11 => leaf,
        _ if patch > 0.71 => bracken,
        _ if stripe > 0.72 => comb,
        _ if scatter < 0.16 => litter,
        _ => 0,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn high_magic_behind_the_buttresses_respects_the_waterline() {
        let mut h = Habitat {
            warm: 0.83,
            wet: 0.78,
            height: 50,
            erosion: 0.5,
            tectonics: 0.6,
            rolling: 0.46,
            bed: 0.7,
            water: 0.,
            magic: 0.5,
        };
        assert_eq!(site(&h), BUTTRESS);
        h.magic = 0.85;
        assert_eq!(site(&h), SKY);
        for roll in 0..100 {
            assert_eq!(tree(SKY, roll), tree(BUTTRESS, roll));
            assert!(tree(CHANNEL, roll).is_none());
        }
        h.erosion = 0.79;
        h.rolling = 0.65;
        assert_eq!(site(&h), CURTAINS);
        h.water = 0.52;
        assert_eq!(site(&h), RAVINE);
        h.height = 8;
        assert_eq!(site(&h), PALMS);
        assert_eq!(tree(site(&h), 12), Some(SLENDER));
        h.height = 4;
        assert_eq!(site(&h), DROWNED);
        assert_eq!(tree(site(&h), 12), Some(WEEPING));
        h.height = 1;
        assert!(bare(site(&h)));
    }
}
