//! Low water, walkable mats and the islands between them.
use super::{Biome, Grove, Habitat, SLENDER, TIERED, VASE, WEEPING};

const POOL: u8 = 0;
const ALDER_ISLAND: u8 = 1;
const WILLOW_BANK: u8 = 2;
const BLACK_BOG: u8 = 3;
const CYPRESS_KNEES: u8 = 4;
const FLOATING_FEN: u8 = 5;
const REED_SEA: u8 = 6;
const MIRROR_MARSH: u8 = 7;

fn peat_basin(h: &Habitat) -> bool {
    h.warm < 0.38 || (h.warm < 0.50 && h.wet > 0.66 && h.bed > 0.23 && h.rolling < 0.52)
}

pub(super) fn site(h: &Habitat) -> u8 {
    // Both planting passes only receive the site. Keep even the waterline bare.
    if h.height <= 0 {
        POOL
    } else if h.height >= 4
        || (h.height >= 3 && h.water < 0.33)
        || (h.height >= 2 && h.rolling < 0.36)
    {
        ALDER_ISLAND
    } else if peat_basin(h) {
        BLACK_BOG
    } else if h.water > 0.47 && h.rolling > 0.56 {
        // In a settled basin the ground is usually submerged by water = 0.56.
        WILLOW_BANK
    } else if h.warm > 0.58 && h.rolling < 0.62 {
        CYPRESS_KNEES
    } else if h.bed < 0.23 || h.rolling < 0.46 {
        FLOATING_FEN
    } else if h.magic > 0.71 {
        MIRROR_MARSH
    } else {
        REED_SEA
    }
}

pub(super) fn ground(h: &Habitat, site: u8, b: &Biome, grove: &Grove) -> (u16, u16, u16) {
    let [peat, silt, mat, ..] = grove.local;
    let [
        _,
        sandstone,
        gravel,
        clay,
        slate,
        lime,
        cobbles,
        _,
        _,
        clay_grass,
        ..,
    ] = grove.beds;
    // Continue the Woodland beds under the wet deposits.
    let rock = match h.bed + 0.13 * (h.tectonics - 0.5) {
        v if v < 0.23 => lime,
        v if v < 0.43 => sandstone,
        v if v > 0.76 => slate,
        _ => b.rock,
    };
    let (surface, soil) = match site {
        POOL if peat_basin(h) => (peat, peat),
        POOL if h.water > 0.54 && h.rolling > 0.56 => (gravel, silt),
        ALDER_ISLAND if h.wet > 0.67 => (clay_grass, clay),
        ALDER_ISLAND => (b.surface, b.soil),
        WILLOW_BANK if h.water > 0.53 => (cobbles, gravel),
        WILLOW_BANK => (silt, gravel),
        BLACK_BOG if h.rolling < 0.48 => (peat, peat),
        BLACK_BOG | FLOATING_FEN => (mat, peat),
        CYPRESS_KNEES => (silt, clay),
        _ => (silt, silt),
    };
    (surface, soil, rock)
}

pub(super) fn tree(site: u8, roll: u64) -> Option<u8> {
    match (site, roll) {
        (ALDER_ISLAND, 0..=58)
        | (WILLOW_BANK, 46..=63)
        | (CYPRESS_KNEES, 57..=71)
        | (FLOATING_FEN, 0..=6) => Some(TIERED),
        (ALDER_ISLAND, 59..=78) | (BLACK_BOG, 0..=12) => Some(SLENDER),
        (WILLOW_BANK, 0..=45) => Some(WEEPING),
        (CYPRESS_KNEES, 0..=56) => Some(VASE),
        _ => None,
    }
}

pub(super) fn herb(site: u8, grove: &Grove, patch: f64, stripe: f64, scatter: f64) -> u16 {
    let [_, _, _, cane, marigold, cotton] = grove.local;
    let [_, fern, reed, star, _, _, grass, litter, moss, ..] = grove.floor;
    // Entire lanes stay open even where the surrounding stand grows thick.
    let density = match site {
        REED_SEA => 0.64,
        MIRROR_MARSH => 0.46,
        BLACK_BOG | FLOATING_FEN => 0.32,
        CYPRESS_KNEES | WILLOW_BANK | ALDER_ISLAND => 0.26,
        _ => return 0,
    };
    if stripe < 0.35 || patch < 0.23 || scatter >= density {
        return 0;
    }
    match site {
        ALDER_ISLAND if patch < 0.46 => litter,
        ALDER_ISLAND if patch > 0.65 => fern,
        ALDER_ISLAND => grass,
        WILLOW_BANK if patch > 0.69 => star,
        BLACK_BOG if patch < 0.50 => moss,
        BLACK_BOG => cotton,
        FLOATING_FEN if patch > 0.63 => marigold,
        FLOATING_FEN if patch < 0.40 => cotton,
        FLOATING_FEN => grass,
        CYPRESS_KNEES if stripe < 0.52 => moss,
        CYPRESS_KNEES if patch < 0.52 => marigold,
        CYPRESS_KNEES => cane,
        MIRROR_MARSH if stripe < 0.52 => 0,
        MIRROR_MARSH if patch > 0.58 => marigold,
        REED_SEA if patch > 0.56 => cane,
        _ => reed,
    }
}

#[cfg(test)]
mod tests {
    use super::{
        ALDER_ISLAND, BLACK_BOG, CYPRESS_KNEES, FLOATING_FEN, Grove, Habitat, MIRROR_MARSH, POOL,
        REED_SEA, SLENDER, TIERED, VASE, WEEPING, WILLOW_BANK, ground, herb, site, tree,
    };
    use crate::worldgen::{Field, Settings};

    fn hollow(height: i32) -> Habitat {
        Habitat {
            height,
            warm: 0.64,
            wet: 0.72,
            erosion: 0.5,
            tectonics: 0.5,
            rolling: 0.51,
            bed: 0.53,
            magic: 0.45,
            water: 0.53,
        }
    }

    fn palette() -> Grove {
        Grove {
            profile: 3,
            local: [31, 32, 33, 34, 35, 36],
            stands: Field::new(380., 717),
            magic: Field::new(640., 719),
            fringe: [1; 7],
            floor: [11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21],
            beds: [41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51],
            lantern: 2,
        }
    }

    #[test]
    fn the_first_dry_step_can_hold_a_cypress_or_cane() {
        let g = palette();
        let b = &Settings::default().biomes[0];
        for height in [-1, 0] {
            let h = hollow(height);
            let wet = site(&h);
            assert_eq!(wet, POOL);
            assert_eq!(ground(&h, wet, b, &g), (32, 32, b.rock));
            assert!((0..100).all(|roll| tree(wet, roll).is_none()));
            assert_eq!(herb(wet, &g, 0.60, 0.60, 0.), 0);
        }
        let h = hollow(1);
        let dry = site(&h);
        assert_eq!(dry, CYPRESS_KNEES);
        assert_eq!(ground(&h, dry, b, &g), (32, 44, b.rock));
        assert_eq!(tree(dry, 0), Some(VASE));
        assert_eq!(tree(dry, 99), None);
        assert_eq!(herb(dry, &g, 0.60, 0.60, 0.), 34);
    }

    #[test]
    fn the_high_path_joins_woodland_and_the_low_bank_joins_riverlands() {
        let g = palette();
        let b = &Settings::default().biomes[0];
        let island = Habitat {
            water: 0.26,
            wet: 0.61,
            ..hollow(3)
        };
        assert_eq!(site(&island), ALDER_ISLAND);
        assert_eq!(
            ground(&island, site(&island), b, &g),
            (b.surface, b.soil, b.rock)
        );
        assert_eq!(tree(site(&island), 0), Some(TIERED));
        assert_eq!(herb(site(&island), &g, 0.40, 0.55, 0.), 18);

        let bank = Habitat {
            water: 0.50,
            rolling: 0.61,
            ..hollow(1)
        };
        assert_eq!(site(&bank), WILLOW_BANK);
        assert_eq!(ground(&bank, site(&bank), b, &g), (32, 43, b.rock));
        assert_eq!(tree(site(&bank), 0), Some(WEEPING));
        assert_eq!(herb(site(&bank), &g, 0.40, 0.55, 0.), 13);
    }

    #[test]
    fn cold_peat_and_limestone_fen_carry_different_cover() {
        let g = palette();
        let b = &Settings::default().biomes[0];
        let bog = Habitat {
            warm: 0.32,
            rolling: 0.44,
            ..hollow(1)
        };
        assert_eq!(site(&bog), BLACK_BOG);
        assert_eq!(ground(&bog, site(&bog), b, &g), (31, 31, b.rock));
        assert_eq!(tree(site(&bog), 0), Some(SLENDER));
        assert!((0..100).all(|roll| tree(site(&bog), roll) != Some(VASE)));
        assert_eq!(herb(site(&bog), &g, 0.70, 0.55, 0.), 36);

        let fen = Habitat {
            warm: 0.54,
            bed: 0.18,
            ..hollow(1)
        };
        assert_eq!(site(&fen), FLOATING_FEN);
        assert_eq!(ground(&fen, site(&fen), b, &g), (33, 31, 46));
        assert_eq!(herb(site(&fen), &g, 0.70, 0.55, 0.), 35);
    }

    #[test]
    fn mirror_marsh_widens_the_clear_lanes_of_the_reed_sea() {
        let g = palette();
        let reeds = Habitat {
            warm: 0.54,
            ..hollow(1)
        };
        assert_eq!(site(&reeds), REED_SEA);
        assert!((0..100).all(|roll| tree(REED_SEA, roll).is_none()));
        assert_eq!(herb(REED_SEA, &g, 0.60, 0.30, 0.), 0);
        assert_eq!(herb(REED_SEA, &g, 0.60, 0.45, 0.), 34);
        assert_eq!(
            site(&Habitat {
                magic: 0.8,
                ..reeds
            }),
            MIRROR_MARSH
        );
        assert_eq!(herb(MIRROR_MARSH, &g, 0.60, 0.45, 0.), 0);
        assert_eq!(herb(MIRROR_MARSH, &g, 0.60, 0.60, 0.), 35);
    }
}
