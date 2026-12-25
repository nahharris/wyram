//! One upright stalk with blades that curl around it and spread near its tip.
use super::{Feature, Field, noise};

pub const KIND: u8 = 6;

/// A shared draw over several grid squares leaves clearings between groves.
pub fn grove(seed: u64, x: i32, z: i32, hash: u64) -> f64 {
    let patch = Field {
        scale: 6.0,
        octaves: 2,
        salt: 0x4b45_4c50,
    };
    let together = noise::sample(seed, patch, [f64::from(x), 0.0, f64::from(z)]);
    0.7 * together + 0.3 * noise::unit(hash)
}

pub fn block(f: &Feature, [x, base, z]: [i32; 3], sea: i32, [dx, y, dz]: [i32; 3]) -> u16 {
    if y < 0 || y >= f.height || dx.abs() + dz.abs() > 1 {
        return 0;
    }
    let shape = noise::hash(f.salt, x, base, z);
    // Even in the shallows, spread the crowns over several heights.
    let room = f.height.min(sea - base + 1);
    if room <= 0 {
        return 0;
    }
    let height = room - (shape % (room as u64 * 3 / 4 + 1)) as i32;
    if y >= height {
        return 0;
    }
    if dx == 0 && dz == 0 {
        return f.block;
    }
    // Each blade touches the spine at its own height. A cliff can trim
    // the blade but never separate its end from the plant.
    let side = match (dx, dz) {
        (1, 0) => 0,
        (0, 1) => 1,
        (-1, 0) => 2,
        _ => 3,
    };
    let below = height - 1 - y;
    let curl = (shape >> 8) as i32 & 3;
    let turn = if shape & 1024 == 0 { 1 } else { -1 };
    let step = 4 + ((shape >> 12) as i32 & 3);
    let whorl = below / step;
    let face = (curl + turn * whorl) & 3;
    let crown = (side == curl && below < 3)
        || (side == (curl + 2) % 4 && (1..=2).contains(&below))
        || (side == ((curl + turn) & 3) && below == 0);
    // Vary both ends of the blades so they don't form an even ladder.
    // Height is at most 64 and step at least 4, so this shifts by at most 59.
    let buds = (shape >> (14 + whorl * 3)) as i32;
    let start = buds & 1;
    let length = (buds >> 1) & 3;
    let blade = whorl > 0 && side == face && (start..start + length).contains(&(below % step));
    if y > 0 && (crown || blade) {
        f.accent
    } else {
        0
    }
}
