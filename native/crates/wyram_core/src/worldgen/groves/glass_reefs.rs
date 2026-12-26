//! Siltstone and glass ribs weather at different rates. A lane of sand
//! shelters broom and loose chips, with bare rock on the windward face.
use super::{Biome, Grove, Habitat};

const WEST: u8 = 0;
const MILK: u8 = 1;
const GREEN: u8 = 2;
const FANS: u8 = 3;
const SALT: u8 = 4;
const LATE: u8 = 5;
const AMBER_SEAM: u8 = 6;

pub(super) fn site(h: &Habitat) -> u8 {
    if h.height <= 6 || (h.height < 14 && h.wet < 0.34) {
        return SALT;
    }
    let exposure = h.rolling + 0.32 * (h.erosion - 0.5);
    if exposure > 0.66 {
        FANS
    } else if h.magic > 0.71 && h.bed > 0.39 {
        // Between amber sails a narrow stripe of glass reaches the surface.
        if (0.47..0.51).contains(&h.rolling) {
            AMBER_SEAM
        } else {
            LATE
        }
    } else if h.warm < 0.38 || exposure < 0.31 {
        MILK
    } else if h.bed < 0.48 {
        GREEN
    } else {
        WEST
    }
}

// Leave the entire stand free of encroaching trees. Even the lee strip
// carries only a thin layer of windblown soil.
pub(super) fn bare(_: u8) -> bool {
    true
}

pub(super) fn accent(site: u8) -> usize {
    match site {
        GREEN => 2,
        MILK | SALT | FANS => 3,
        _ => 1,
    }
}

pub(super) fn ground(h: &Habitat, site: u8, b: &Biome, grove: &Grove) -> (u16, u16, u16) {
    let siltstone = grove.local[0];
    let [_, sandstone, gravel, ..] = grove.beds;
    let rock = if h.tectonics > 0.67 {
        b.rock
    } else if h.bed > 0.71 {
        sandstone
    } else {
        siltstone
    };
    let (cap, soil) = match site {
        SALT => (b.surface, siltstone),
        AMBER_SEAM => (grove.local[1], siltstone),
        FANS if h.tectonics > 0.67 => (b.rock, b.rock),
        FANS => (gravel, siltstone),
        MILK if h.rolling < 0.23 => (siltstone, siltstone),
        _ if h.rolling > 0.56 => (siltstone, siltstone),
        _ => (b.soil, siltstone),
    };
    (cap, soil, rock)
}

pub(super) fn tree(_: u8, _: u64) -> Option<u8> {
    None
}

pub(super) fn herb(site: u8, grove: &Grove, patch: f64, stripe: f64, scatter: f64) -> u16 {
    let [_, _, _, _, chips, broom] = grove.local;
    if patch < 0.34 || stripe < 0.36 {
        return 0;
    }
    match site {
        SALT | AMBER_SEAM => 0,
        FANS if scatter < 0.31 => chips,
        FANS => 0,
        GREEN | WEST | LATE if patch > 0.55 && scatter < 0.13 => broom,
        _ if scatter < 0.055 => chips,
        _ => 0,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn follow_the_siltstone_from_the_salt_floor_to_the_late_light() {
        let mut h = Habitat {
            warm: 0.58,
            wet: 0.31,
            height: 2,
            water: 0.,
            rolling: 0.42,
            erosion: 0.5,
            bed: 0.36,
            tectonics: 0.5,
            magic: 0.34,
        };
        assert_eq!(site(&h), SALT);
        h.height = 22;
        assert_eq!(site(&h), GREEN);
        h.bed = 0.63;
        assert_eq!(site(&h), WEST);
        h.rolling = 0.22;
        assert_eq!(site(&h), MILK);
        h.magic = 0.90;
        assert_eq!(site(&h), LATE);
        h.rolling = 0.48;
        assert_eq!(site(&h), AMBER_SEAM);
        h.rolling = 0.71;
        assert_eq!(site(&h), FANS);
        for place in [WEST, MILK, GREEN, FANS, SALT, LATE, AMBER_SEAM] {
            assert!(bare(place));
            assert!((0..100).all(|roll| tree(place, roll).is_none()));
            assert!((1..=3).contains(&accent(place)));
        }
    }
}
