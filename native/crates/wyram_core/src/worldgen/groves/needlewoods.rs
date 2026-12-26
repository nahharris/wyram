//! The cold side of a birch wood. Spruce, larch and pine use the vase, paired
//! and tiered slots of the common planting grid.
use super::{Biome, Grove, Habitat, PAIRED, SLENDER, TIERED, VASE};

const SPRUCE: u8 = 0;
const LARCHES: u8 = 1;
const ISLANDS: u8 = 2;
const BURN: u8 = 3;
const FLAGS: u8 = 4;
const BELLS: u8 = 5;
const HOLLOW: u8 = 6;

pub(super) fn site(h: &Habitat) -> u8 {
    // A wet bench is a chain of knolls. Give the peat between them its own
    // openings so the pine line breaks before the water.
    let damp = h.wet + 0.34 * h.water + 0.14 * (h.erosion - 0.5);
    if h.height <= 3 || damp > 0.67 {
        return if h.rolling + 0.22 * h.water > 0.59 {
            HOLLOW
        } else {
            ISLANDS
        };
    }
    if h.water > 0.36 || h.height <= 10 || h.rolling > 0.68 {
        return LARCHES;
    }
    if h.warm < 0.16 || h.height > 130 {
        return FLAGS;
    }
    if h.rolling < 0.35 && damp < 0.56 {
        return BURN;
    }
    // Only a spruce stand can shed bell cones. The same magic field can
    // cross a burn or a valley without changing a single tree.
    if h.magic > 0.70 { BELLS } else { SPRUCE }
}

pub(super) fn ground(h: &Habitat, site: u8, b: &Biome, grove: &Grove) -> (u16, u16, u16) {
    let [
        sand,
        _,
        gravel,
        _,
        slate,
        _,
        cobbles,
        sandy_grass,
        _,
        _,
        gravel_grass,
    ] = grove.beds;
    let [_, _, _, _, charred, peat] = grove.local;
    let rock = if h.bed + 0.13 * (h.tectonics - 0.5) > 0.67 {
        slate
    } else {
        b.rock
    };
    let (surface, soil) = match site {
        HOLLOW => (peat, peat),
        ISLANDS if h.height <= 2 => (cobbles, gravel),
        ISLANDS | FLAGS if h.rolling < 0.42 => (gravel, gravel),
        ISLANDS | FLAGS => (gravel_grass, gravel),
        LARCHES if h.water > 0.56 => (gravel_grass, gravel),
        LARCHES => (sandy_grass, sand),
        // Short black seams exposed flush with the old burn, one block deep.
        BURN if (0.26..0.27).contains(&h.rolling) => (charred, gravel),
        BURN => (gravel_grass, gravel),
        _ if h.bed < 0.36 => (sandy_grass, sand),
        _ => (b.surface, b.soil),
    };
    (surface, soil, rock)
}

pub(super) fn tree(site: u8, roll: u64) -> Option<u8> {
    match (site, roll) {
        (SPRUCE | BELLS, 0..=71) => Some(VASE),
        (SPRUCE | BELLS, 72..=84) => Some(PAIRED),
        (SPRUCE | BELLS, 85..=95) => Some(SLENDER),
        (LARCHES, 0..=52) => Some(PAIRED),
        (LARCHES, 53..=73) => Some(SLENDER),
        (LARCHES, 74..=79) => Some(VASE),
        (ISLANDS, 0..=50) => Some(TIERED),
        (ISLANDS, 51..=67) => Some(VASE),
        (ISLANDS, 68..=80) => Some(SLENDER),
        (HOLLOW, 0..=13) => Some(VASE),
        (HOLLOW, 14..=24) => Some(SLENDER),
        (BURN, 0..=25) => Some(TIERED),
        (BURN, 26..=43) => Some(SLENDER),
        (FLAGS, 0..=38) => Some(TIERED),
        _ => None,
    }
}

pub(super) fn herb(site: u8, grove: &Grove, patch: f64, stripe: f64, scatter: f64) -> u16 {
    let [needles, snow, fireweed, cone, _, _] = grove.local;
    let [_, fern, reed, _, _, _, grass, leaves, moss, _, _] = grove.floor;
    if patch < 0.22 || stripe < 0.23 || scatter > 0.14 + 0.36 * (patch - 0.22) {
        return 0;
    }
    match site {
        HOLLOW if stripe > 0.64 => reed,
        HOLLOW => moss,
        ISLANDS if stripe > 0.52 => moss,
        ISLANDS => needles,
        BURN if patch > 0.53 && stripe > 0.43 => fireweed,
        BURN if stripe < 0.40 => needles,
        BURN if scatter < 0.07 => grass,
        BURN => 0,
        FLAGS if stripe > 0.49 => snow,
        FLAGS if scatter < 0.10 => needles,
        FLAGS => 0,
        LARCHES if patch < 0.43 => leaves,
        LARCHES if stripe > 0.71 => fern,
        LARCHES => grass,
        // A fallen cone takes the place of a handful of needles. Keep snow
        // and moss where they were even at the heart of the magic band.
        _ if stripe > 0.72 => snow,
        _ if patch < 0.38 => moss,
        BELLS if patch > 0.60 && scatter < 0.009 => cone,
        _ => needles,
    }
}

#[cfg(test)]
mod tests {
    use super::{
        BELLS, BURN, FLAGS, Grove, HOLLOW, Habitat, ISLANDS, LARCHES, PAIRED, SLENDER, SPRUCE,
        TIERED, VASE, ground, herb, site, tree,
    };
    use crate::worldgen::{Field, Settings};

    fn slope() -> Habitat {
        Habitat {
            warm: 0.26,
            wet: 0.45,
            height: 40,
            erosion: 0.5,
            tectonics: 0.5,
            rolling: 0.5,
            bed: 0.5,
            water: 0.0,
            magic: 0.0,
        }
    }

    #[test]
    fn magic_follows_spruce_and_leaves_the_planting_grid_alone() {
        let mut h = slope();
        assert_eq!(site(&h), SPRUCE);
        h.magic = 0.9;
        assert_eq!(site(&h), BELLS);
        for roll in 0..100 {
            assert_eq!(tree(BELLS, roll), tree(SPRUCE, roll));
        }
        h.rolling = 0.265;
        assert_eq!(site(&h), BURN);
        h.water = 0.5;
        assert_eq!(site(&h), LARCHES);
        h.water = 0.95;
        assert_eq!(site(&h), ISLANDS);
        h.rolling = 0.55;
        assert_eq!(site(&h), HOLLOW);
    }

    #[test]
    fn the_last_pines_and_the_burn_leave_room_to_see_across() {
        let mut h = slope();
        h.warm = 0.10;
        assert_eq!(site(&h), FLAGS);
        for (stand, leader) in [
            (SPRUCE, VASE),
            (LARCHES, PAIRED),
            (ISLANDS, TIERED),
            (BURN, TIERED),
            (FLAGS, TIERED),
        ] {
            assert_eq!(tree(stand, 0), Some(leader));
            assert_eq!(tree(stand, 99), None);
            if stand != FLAGS {
                assert!((0..100).any(|roll| tree(stand, roll) == Some(SLENDER)));
            }
        }
        for stand in [FLAGS, BURN, HOLLOW] {
            assert!((0..100).filter(|&roll| tree(stand, roll).is_none()).count() > 50);
        }
    }

    #[test]
    fn only_needles_give_way_to_a_fallen_cone() {
        let grove = Grove {
            profile: 2,
            local: [157, 121, 154, 102, 123, 144],
            stands: Field::new(380.0, 717),
            magic: Field::new(640.0, 719),
            fringe: [74; 7],
            floor: [81, 82, 83, 84, 85, 86, 87, 88, 89, 90, 91],
            beds: [21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31],
            lantern: 73,
        };
        let [needles, snow, fireweed, cone, charred, peat] = grove.local;
        let b = &Settings::default().biomes[0];
        let mut h = slope();
        let ordinary = ground(&h, site(&h), b, &grove);
        let find = |stand| herb(stand, &grove, 0.68, 0.55, 0.003);
        assert_eq!(find(site(&h)), needles);
        h.magic = 0.95;
        assert_eq!(find(site(&h)), cone);
        assert_eq!(ground(&h, site(&h), b, &grove), ordinary);
        assert_eq!(herb(BELLS, &grove, 0.68, 0.55, 0.12), needles);
        assert_eq!(herb(BELLS, &grove, 0.68, 0.80, 0.003), snow);
        assert_eq!(herb(BELLS, &grove, 0.68, 0.18, 0.003), 0);

        h.rolling = 0.265;
        assert_eq!(find(site(&h)), fireweed);
        assert_eq!(
            ground(&h, site(&h), b, &grove),
            (charred, grove.beds[2], b.rock)
        );
        h.rolling = 0.73;
        h.wet = 0.78;
        assert_eq!(find(site(&h)), grove.floor[8]);
        assert_eq!(ground(&h, site(&h), b, &grove), (peat, peat, b.rock));
    }
}
