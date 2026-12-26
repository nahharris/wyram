//! Below the woven walk. Each opening in the shared grid gives a view up
//! through the ordinary trees, particularly across the Split Wood.
use super::{Biome, Grove, Habitat, PAIRED, SLENDER, SPREADING, VASE};

const UPPER_PASTURE: u8 = 0;
const CROWN_PONDS: u8 = 1;
const SPLIT_WOOD: u8 = 2;
const ROOT_RAIN: u8 = 3;
const LOW_RAMP: u8 = 4;
const ORCHARD: u8 = 5;
// A bare strip within Root Rain. The tree grid only sees the site code.
const MUD_EDGE: u8 = 6;

// Follow the same beds across the foot of the ramp into Woodland.
fn bed(h: &Habitat) -> f64 {
    h.bed + 0.13 * (h.tectonics - 0.5)
}

pub(super) fn site(h: &Habitat) -> u8 {
    let damp = h.rolling + 0.35 * (h.wet - 0.5) + 0.16 * (h.erosion - 0.5);
    if h.height <= 2 || h.water > 0.90 {
        MUD_EDGE
    } else if h.height <= 8 || h.water > 0.63 || damp > 0.83 {
        ROOT_RAIN
    } else if bed(h) < 0.23 || (h.tectonics > 0.64 && h.erosion < 0.42) {
        SPLIT_WOOD
    } else if h.warm < 0.56 || h.rolling < 0.32 || h.height > 120 {
        LOW_RAMP
    } else if h.water > 0.31 || damp > 0.63 {
        CROWN_PONDS
    } else if h.magic > 0.70 {
        ORCHARD
    } else {
        UPPER_PASTURE
    }
}

pub(super) fn ground(h: &Habitat, site: u8, b: &Biome, grove: &Grove) -> (u16, u16, u16) {
    let [
        sand,
        sandstone,
        gravel,
        clay,
        slate,
        lime,
        _,
        sandy_grass,
        mud,
        clay_grass,
        gravel_grass,
    ] = grove.beds;
    let rock = match bed(h) {
        v if v < 0.23 => lime,
        v if v < 0.43 => sandstone,
        v if v > 0.76 => slate,
        _ => b.rock,
    };
    // Only the wet edge loses a fraction of a block. The humus in the
    // canopy belongs on a supported bough and never substitutes for loam here.
    let (surface, soil) = match site {
        MUD_EDGE => (mud, clay),
        ROOT_RAIN => (clay_grass, clay),
        SPLIT_WOOD if rock == lime && h.rolling < 0.38 => (lime, lime),
        SPLIT_WOOD if rock == b.rock => (gravel_grass, gravel),
        _ if rock == sandstone => (sandy_grass, sand),
        _ => (b.surface, b.soil),
    };
    (surface, soil, rock)
}

pub(super) fn tree(site: u8, roll: u64) -> Option<u8> {
    // Cumulative cutoffs for ladder fig, drop pear, mantle oak and white
    // birch. Keep the same clearings in the orchard as on the ordinary bench.
    let [fig, pear, oak, birch] = match site {
        UPPER_PASTURE => [18, 34, 58, 70],
        CROWN_PONDS => [45, 63, 77, 85],
        SPLIT_WOOD => [22, 22, 28, 45],
        ROOT_RAIN => [38, 38, 42, 52],
        LOW_RAMP => [5, 12, 56, 86],
        ORCHARD => [12, 55, 64, 70],
        _ => return None,
    };
    match roll {
        r if r < fig => Some(VASE),
        r if r < pear => Some(PAIRED),
        r if r < oak => Some(SPREADING),
        r if r < birch => Some(SLENDER),
        _ => None,
    }
}

pub(super) fn herb(site: u8, grove: &Grove, patch: f64, stripe: f64, scatter: f64) -> u16 {
    let [_, _, basket, orchid, fruit, fern] = grove.local;
    let [bell, bracken, reed, _, comb, _, grass, litter, moss, _, _] = grove.floor;
    if patch < 0.25 || stripe < 0.30 || scatter > 0.10 + 0.31 * patch {
        return 0;
    }
    match site {
        ROOT_RAIN if patch > 0.55 => reed,
        ROOT_RAIN if stripe > 0.58 => comb,
        ROOT_RAIN => moss,
        SPLIT_WOOD if patch > 0.61 => fern,
        SPLIT_WOOD if stripe > 0.55 => bracken,
        SPLIT_WOOD => 0,
        LOW_RAMP if patch > 0.57 => bell,
        LOW_RAMP if patch < 0.40 => litter,
        LOW_RAMP => grass,
        CROWN_PONDS if patch > 0.62 => fern,
        CROWN_PONDS if stripe > 0.64 => orchid,
        CROWN_PONDS => basket,
        ORCHARD if patch > 0.48 && scatter < 0.10 => fruit,
        ORCHARD if stripe > 0.55 => basket,
        ORCHARD => litter,
        UPPER_PASTURE if patch > 0.60 && stripe > 0.50 => orchid,
        UPPER_PASTURE if stripe < 0.45 => basket,
        UPPER_PASTURE => grass,
        _ => 0,
    }
}

#[cfg(test)]
mod tests {
    use super::{
        CROWN_PONDS, Grove, Habitat, LOW_RAMP, MUD_EDGE, ORCHARD, PAIRED, ROOT_RAIN, SLENDER,
        SPLIT_WOOD, SPREADING, UPPER_PASTURE, VASE, ground, herb, site, tree,
    };

    use crate::worldgen::{Field, Settings};

    fn palette() -> Grove {
        Grove {
            profile: 6,
            local: [41, 42, 43, 44, 45, 46],
            floor: [10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20],
            beds: [21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31],
            fringe: [32; 7],
            lantern: 33,
            stands: Field::new(380., 717),
            magic: Field::new(640., 719),
        }
    }

    fn bench() -> Habitat {
        Habitat {
            warm: 0.60,
            wet: 0.70,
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
    fn magic_favors_pears_but_respects_banks_and_clefts() {
        let mut h = bench();
        assert_eq!(site(&h), UPPER_PASTURE);
        h.magic = 0.85;
        assert_eq!(site(&h), ORCHARD);
        for roll in 0..100 {
            assert_eq!(
                tree(ORCHARD, roll).is_none(),
                tree(UPPER_PASTURE, roll).is_none()
            );
        }
        assert!(
            (0..100)
                .filter(|&r| tree(ORCHARD, r) == Some(PAIRED))
                .count()
                > 40
        );
        h.water = 0.50;
        assert_eq!(site(&h), CROWN_PONDS);
        h.water = 0.75;
        assert_eq!(site(&h), ROOT_RAIN);
        h.water = 0.0;
        h.height = 2;
        assert_eq!(site(&h), MUD_EDGE);
        h.height = 40;
        h.bed = 0.18;
        assert_eq!(site(&h), SPLIT_WOOD);
    }

    #[test]
    fn woodland_at_the_ramp_and_light_through_the_split() {
        let mut h = bench();
        h.warm = 0.54;
        assert_eq!(site(&h), LOW_RAMP);
        for kind in [SPREADING, SLENDER, VASE, PAIRED] {
            assert!((0..100).any(|roll| tree(LOW_RAMP, roll) == Some(kind)));
        }
        for place in [ROOT_RAIN, SPLIT_WOOD] {
            assert!((0..100).all(|roll| tree(place, roll) != Some(PAIRED)));
        }
        assert!(
            (0..100)
                .filter(|&roll| tree(SPLIT_WOOD, roll).is_none())
                .count()
                > 50
        );
    }

    #[test]
    fn at_the_same_bank_only_the_sheltered_bench_gains_fruit() {
        let g = palette();
        let b = &Settings::default().biomes[0];
        let [
            sand,
            sandstone,
            _,
            clay,
            _,
            _,
            _,
            sand_grass,
            mud,
            clay_grass,
            _,
        ] = g.beds;
        let [_, _, _, orchid, fruit, _] = g.local;
        let mut h = bench();
        h.bed = 0.35;
        for (magic, bench_plant) in [(0.0, orchid), (0.85, fruit)] {
            h.magic = magic;
            for (height, surface, soil, plant) in [
                (2, mud, clay, 0),
                (5, clay_grass, clay, g.floor[2]),
                (40, sand_grass, sand, bench_plant),
            ] {
                h.height = height;
                let s = site(&h);
                assert_eq!(ground(&h, s, b, &g), (surface, soil, sandstone));
                assert_eq!(herb(s, &g, 0.72, 0.58, 0.04), plant);
                if height == 2 {
                    assert!((0..100).all(|r| tree(s, r).is_none()));
                }
            }
        }
    }

    #[test]
    fn patches_share_plants_with_their_neighbors_and_leave_gaps() {
        let g = palette();
        for (place, plant) in [
            (LOW_RAMP, g.floor[0]),
            (SPLIT_WOOD, g.local[5]),
            (CROWN_PONDS, g.local[5]),
            (ROOT_RAIN, g.floor[2]),
        ] {
            assert_eq!(herb(place, &g, 0.74, 0.5, 0.05), plant);
            assert_eq!(herb(place, &g, 0.74, 0.2, 0.05), 0);
            assert_eq!(herb(place, &g, 0.74, 0.5, 0.8), 0);
        }
        assert_eq!(herb(CROWN_PONDS, &g, 0.5, 0.5, 0.05), g.local[2]);
    }
}
