//! A bounded reconstruction of one spreading plate boundary per district.
//! Geometry is in world coordinates. A chunk on either bank can reconstruct
//! both plate edges, including motion that started outside the chunk.
use super::{noise, terrain::smooth};

#[cfg(kani)]
#[path = "../../../../../verification/kani/rifts.rs"]
pub(super) mod proofs;

const DISTRICT: i32 = 2048;

#[derive(Clone, Copy, Debug)]
struct Edges {
    west: i32,
    east: i32,
    throw: i32,
}

impl Edges {
    fn spread(self) -> i32 {
        self.east - self.west
    }
}

// Formation, First World, Fragmentation, Second World, Third World, Present.
// Each episode divides part of the displacement budget between two plates.
// Throw accumulates on the eastern fault as the banks separate.
fn history(key: u64, budget: i32) -> [Edges; 6] {
    let mut edges = Edges {
        west: 0,
        east: 0,
        throw: 0,
    };
    std::array::from_fn(|age| {
        if (2..=4).contains(&age) {
            let motion = noise::hash(key, 0, age as i32, 0);
            let extension = budget * (12 + (motion % 22) as i32) / 100;
            let west = extension * (30 + ((motion >> 8) % 41) as i32) / 100;
            edges.west -= west;
            edges.east += extension - west;
            edges.throw += extension / 6;
        }
        edges
    })
}

// A layer records only later movement. Each half travels with its
// plate edge. Throw lowers the eastern bank.
fn displaced(at: Edges, now: Edges, distance: i32, base: i32) -> Option<i32> {
    if distance <= now.west - at.west {
        Some(base)
    } else if distance >= now.east - at.east {
        Some(base - (now.throw - at.throw))
    } else {
        None
    }
}

#[derive(Clone, Copy, Debug)]
pub(super) struct Beds {
    limestone: Option<i32>,
    sandstone: Option<i32>,
}

// Reuse the ordered band reader for dense blocks, plain chunks and distant runs.
// Two transitions per bed, including the return to the local host rock.
#[derive(Clone, Debug)]
pub(super) struct Strata {
    entries: [(i32, u16); 4],
    count: usize,
}

impl Strata {
    pub fn bands(&self) -> &[(i32, u16)] {
        &self.entries[..self.count]
    }
}

impl Beds {
    fn deposited(ages: &[Edges; 6], distance: i32, datum: i32, cover_age: usize) -> Self {
        Self {
            limestone: displaced(ages[1], ages[5], distance, datum),
            sandstone: displaced(ages[cover_age], ages[5], distance, datum + 9),
        }
    }

    pub fn strata(self, sea: i32, rock: u16, palette: &[u16; 11]) -> Option<Strata> {
        let mut layers = Strata {
            entries: [(0, 0); 4],
            count: 0,
        };
        for (base, thickness, material) in [
            (self.limestone, 5, palette[5]),
            (self.sandstone, 4, palette[1]),
        ] {
            if let Some(base) = base {
                layers.entries[layers.count] = (sea + base, material);
                layers.entries[layers.count + 1] = (sea + base + thickness, rock);
                layers.count += 2;
            }
        }
        (layers.count > 0).then_some(layers)
    }
}

pub(super) struct Rift {
    pub beds: Beds,
    pub height: i32,
    pub exposed: bool,
    pub scour: f64,
}

pub(super) fn section(seed: u64, budget: i32, x: i32, z: i32, height: i32) -> Option<Rift> {
    if budget == 0 || height < 5 {
        return None;
    }
    let key = noise::hash(
        seed,
        x.div_euclid(DISTRICT),
        0x52494654,
        z.div_euclid(DISTRICT),
    );
    let local = |v: i32| v.rem_euclid(DISTRICT) - DISTRICT / 2;
    let (across, along) = if key & 1 == 0 {
        (local(x), local(z))
    } else {
        (local(z), local(x))
    };
    // The trace stays well inside its district even after all three moves.
    let offset = ((key >> 8) % 513) as i32 - 256;
    let length = 640 + ((key >> 18) % 256) as i32;
    if along.abs() >= length || (across - offset).abs() > 480 {
        return None;
    }
    let bend = |i| (noise::hash(key, i, 0, 0) % 193) as i32 - 96;
    let i = along.div_euclid(320);
    let t = smooth(f64::from(along.rem_euclid(320)) / 320.);
    let axis = offset + bend(i) + (f64::from(bend(i + 1) - bend(i)) * t).round() as i32;
    let distance = across - axis;
    let ages = history(key, budget);
    let now = ages[5];
    let bank = (now.west - distance).max(distance - now.east);
    if bank >= 128 || now.spread() == 0 {
        return None;
    }
    let strength =
        smooth(f64::from(length - along.abs()) / 220.) * smooth(f64::from(height - 4) / 28.);
    let depth = f64::from(now.spread()) * 0.55;
    let subsidence = if distance > 0 {
        f64::from(now.throw)
    } else {
        0.
    };
    let slope = smooth(f64::from(bank) / 72.);
    let drop = (depth * (1. - slope) + slope * subsidence * smooth(f64::from(128 - bank) / 64.))
        * strength;
    let datum = 14 + ((key >> 28) % 30) as i32;
    Some(Rift {
        // Some basins filled during extension, others once it stopped.
        beds: Beds::deposited(&ages, distance, datum, if key & 2 == 0 { 3 } else { 4 }),
        height: (height - drop.round() as i32).max(3),
        exposed: (8..64).contains(&bank) && drop > 4.,
        scour: strength * smooth(f64::from((bank - 8).min(64 - bank)) / 32.),
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_bank_crosses_a_region_and_the_bed_moves_with_it() {
        let key = noise::hash(2026, 1, 0x52494654, -1);
        let ages = history(key, 96);
        // At X 3840 the original join is at -1167, across the -1152
        // region boundary from the final positive bank. A local-only
        // search for initial joins would miss this one.
        let axis: i32 = -1167;
        let edge = axis + ages[5].east;
        assert_ne!(axis.div_euclid(64), edge.div_euclid(64));
        let sample = |z| section(2026, 96, 3840, z, 90).unwrap().beds;
        assert_eq!(sample(edge - 1).limestone, None);
        assert_eq!(sample(edge).limestone, Some(23));
        assert_eq!(sample(axis).sandstone, Some(42));
        // A different district received its cover before the final movement.
        let early = section(2026, 96, -3280, -1163, 90).unwrap();
        assert!(early.beds.sandstone.is_none());
        let still = history(key, 0);
        for z in [axis, edge - 1, edge] {
            assert_eq!(Beds::deposited(&still, z - axis, 33, 4).limestone, Some(33));
        }
    }

    #[test]
    fn the_same_sandstone_records_only_later_movement() {
        let ages = history(2026, 96);
        let layers = |age, x| Beds::deposited(&ages, x, 33, age);
        let now = ages[5];
        assert!(now.throw > ages[3].throw && ages[3].throw > 0);
        assert_eq!(layers(4, 0).limestone, None);
        assert_eq!(layers(4, 0).sandstone, Some(42));
        assert_eq!(layers(3, 0).sandstone, None);
        // Read the actual block transitions with the same host and palette.
        let block = |age, x, y| {
            use crate::worldgen::{Ground, Layers};
            let mut palette = [2; 11];
            palette[1] = 3;
            let beds = layers(age, x).strata(0, 1, &palette);
            let column = Layers {
                bounds: (-128, 127),
                sea_level: 0,
                roof: -100,
                deep: 1,
                ground: Ground {
                    top: 90,
                    surface: 4,
                    soil: 5,
                    rock: 1,
                },
                bands: beds.as_ref().map_or(&[][..], Strata::bands),
                exposed: false,
                island: None,
                water: 6,
            };
            column.block(y).unwrap().0
        };
        assert_eq!(block(4, 0, 42), 3);
        assert_eq!(block(3, 0, 42), 1);
        assert_eq!(block(4, 0, 33), 1);
        assert_eq!(block(1, 96, 42 - now.throw), 3);
        assert_eq!(block(1, 96, 33 - now.throw), 2);
        for (age, at) in ages.iter().enumerate().take(5).skip(1) {
            let west = layers(age, -96);
            let east = layers(age, 96);
            assert_eq!(west.limestone, Some(33));
            assert_eq!(west.sandstone, Some(42));
            assert_eq!(east.limestone, Some(33 - now.throw));
            assert_eq!(east.sandstone, Some(42 - (now.throw - at.throw)));
        }
    }
}
