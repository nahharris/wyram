//! Red rims pick out the shelter of a sandstone shelf. Reeds on the
//! spillways lead into the marsh, dry fruit husks into the plain.
use super::{Biome, Grove, Habitat, PAIRED};

const CUPS: u8 = 0;
const BUDS: u8 = 1;
const SPILLWAYS: u8 = 2;
const RATTLE: u8 = 3;
const MARSH: u8 = 4;
const NIGHT: u8 = 5;
const SHELF: u8 = 6;
const MUD: u8 = 7;

pub(super) fn site(h: &Habitat) -> u8 {
    let flow = h.wet + 0.39 * h.water + 0.23 * (h.rolling - 0.5);
    if h.height <= 2 {
        return MUD;
    }
    if h.height < 10 || flow > 0.70 {
        return MARSH;
    }
    if h.erosion < 0.27 && h.bed > 0.51 {
        return SHELF;
    }
    if flow < 0.37 {
        RATTLE
    } else if h.magic > 0.70 && h.rolling > 0.37 {
        NIGHT
    } else if flow > 0.58 {
        SPILLWAYS
    } else if h.rolling < 0.37 || h.height > 102 {
        BUDS
    } else {
        CUPS
    }
}

pub(super) fn bare(site: u8) -> bool {
    matches!(site, SHELF | MUD)
}

pub(super) fn accent(site: u8) -> usize {
    match site {
        NIGHT => 3,
        RATTLE | BUDS => 2,
        _ => 1,
    }
}

pub(super) fn ground(h: &Habitat, site: u8, b: &Biome, grove: &Grove) -> (u16, u16, u16) {
    let [
        sand,
        sandstone,
        _,
        clay,
        _,
        _,
        _,
        sandy_grass,
        mud,
        clay_grass,
        _,
    ] = grove.beds;
    let rock = if h.bed + 0.19 * (h.tectonics - 0.5) > 0.65 {
        b.rock
    } else {
        sandstone
    };
    let (cap, soil) = match site {
        MUD => (mud, clay),
        SHELF => (rock, rock),
        BUDS | SPILLWAYS | MARSH => (clay_grass, clay),
        RATTLE if h.rolling < 0.46 => (sandy_grass, sand),
        _ => (b.surface, b.soil),
    };
    (cap, soil, rock)
}

// An umbrella wood can occur on a dry rise. The cups themselves are
// flowers, so their stalks never go through the timber grid.
pub(super) fn tree(site: u8, roll: u64) -> Option<u8> {
    match (site, roll) {
        (RATTLE, 0..=9) | (BUDS, 0..=4) | (CUPS, 0..=2) => Some(PAIRED),
        _ => None,
    }
}

pub(super) fn herb(site: u8, grove: &Grove, patch: f64, stripe: f64, scatter: f64) -> u16 {
    let [_, _, _, _, bud, petals] = grove.local;
    let [_, fern, reed, star, _, _, grass, litter, moss, ..] = grove.floor;
    if bare(site) || patch < 0.26 || stripe < 0.27 || scatter > 0.18 + 0.27 * patch {
        return 0;
    }
    match site {
        RATTLE if patch > 0.61 => litter,
        RATTLE => grass,
        SPILLWAYS | MARSH if patch > 0.49 => reed,
        MARSH => fern,
        SPILLWAYS => moss,
        NIGHT if stripe < 0.48 => star,
        BUDS if stripe > 0.39 => bud,
        _ if patch > 0.69 => bud,
        _ if stripe > 0.53 => petals,
        _ => grass,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn only_sheltered_flowers_can_be_night_wells() {
        let mut h = Habitat {
            warm: 0.65,
            wet: 0.48,
            height: 38,
            water: 0.,
            rolling: 0.55,
            erosion: 0.5,
            bed: 0.57,
            tectonics: 0.5,
            magic: 0.34,
        };
        assert_eq!(site(&h), CUPS);
        h.rolling = 0.29;
        assert_eq!(site(&h), BUDS);
        h.rolling = 0.55;
        h.water = 0.34;
        assert_eq!(site(&h), SPILLWAYS);
        h.magic = 0.96;
        assert_eq!(site(&h), NIGHT);
        h.water = 0.86;
        assert_eq!(site(&h), MARSH);
        h.water = 0.;
        h.wet = 0.24;
        assert_eq!(site(&h), RATTLE);
        assert_eq!(tree(RATTLE, 0), Some(PAIRED));
        h.height = 2;
        assert_eq!(site(&h), MUD);
        for s in [SHELF, MUD, NIGHT, MARSH, SPILLWAYS] {
            assert!((0..100).all(|r| tree(s, r).is_none()));
        }
        assert_eq!([accent(CUPS), accent(RATTLE), accent(NIGHT)], [1, 2, 3]);
    }
}
