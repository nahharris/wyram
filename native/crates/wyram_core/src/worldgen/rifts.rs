//! A bounded reconstruction of one spreading plate boundary per district.
//! Geometry is in world coordinates. A chunk on either bank can reconstruct
//! both plate edges, including motion that started outside the chunk.
use super::{noise, terrain::smooth};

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
    let mut edges = Edges { west: 0, east: 0, throw: 0 };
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
    pub limestone: Option<i32>,
}

pub(super) struct Rift {
    pub beds: Beds,
    pub height: i32,
    pub exposed: bool,
}

pub(super) fn section(seed: u64, budget: i32, x: i32, z: i32, height: i32) -> Option<Rift> {
    if budget == 0 || height < 5 {
        return None;
    }
    let key = noise::hash(seed, x.div_euclid(DISTRICT), 0x52494654, z.div_euclid(DISTRICT));
    let local = |v: i32| v.rem_euclid(DISTRICT) - DISTRICT / 2;
    let (across, along) = if key & 1 == 0 { (local(x),local(z)) } else { (local(z),local(x)) };
    // The trace stays well inside its district even after all three moves.
    let offset = ((key >> 8) % 513) as i32 - 256;
    let length = 640 + ((key >> 18) % 256) as i32;
    if along.abs() >= length || (across - offset).abs() > 480 {
        return None;
    }
    let bend = |i| (noise::hash(key, i, 0, 0) % 193) as i32 - 96;
    let i = along.div_euclid(320);
    let t = smooth(f64::from(along.rem_euclid(320)) / 320.);
    let axis = offset + bend(i) + (f64::from(bend(i+1) - bend(i))*t).round() as i32;
    let distance = across - axis;
    let ages = history(key, budget);
    let now = ages[5];
    let bank = (now.west - distance).max(distance - now.east);
    if bank >= 128 || now.spread() == 0 {
        return None;
    }
    let strength = smooth(f64::from(length - along.abs()) / 220.) * smooth(f64::from(height-4) / 28.);
    let depth = f64::from(now.spread()) * 0.55;
    let subsidence = if distance > 0 { f64::from(now.throw) } else { 0. };
    let slope = smooth(f64::from(bank) / 72.);
    let drop = (depth * (1. - slope) + slope * subsidence * smooth(f64::from(128-bank)/64.)) * strength;
    let datum = 14 + ((key >> 28) % 30) as i32;
    Some(Rift {
        beds: Beds { limestone: displaced(ages[1], now, distance, datum) },
        height: (height - drop.round() as i32).max(3),
        exposed: (8..64).contains(&bank) && drop > 4.,
    })
}
