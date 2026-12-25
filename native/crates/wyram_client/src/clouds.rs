//! Clouds in three layers: heavy rain clouds, scattered ones above them, and thin veils. The
//! engine tells their heights and how much of the sky each covers. Here are the rules that
//! follow from that, and the picture that says which squares of a layer hold clouds.
//! `clouds.wgsl` draws them.
mod heights;
pub use heights::{Heights, LAYERS, Slab, order, overhead, ramp};

use glam::Vec3;

pub const RAIN: usize = 0;
/// Squares along each side of the picture of a layer. It repeats after that.
pub const SIDE: usize = 512;
/// Width of a square of each layer, in blocks.
pub const SQUARES: [f32; LAYERS] = [20.0, 25.0, 24.0];
/// How far each layer drifts in a second, along X and Z, in blocks. The upper ones are faster.
const WINDS: [[f32; 2]; LAYERS] = [[4.5, 1.5], [9.0, 2.6], [14.0, 0.5]];

/// How far a layer has drifted, in squares. It stays small, so that no digits get lost.
pub fn drift(layer: usize, seconds: f32) -> [f32; 2] {
    WINDS[layer].map(|wind| (wind / SQUARES[layer] * seconds).rem_euclid(SIDE as f32))
}

/// A strike that rises from the top of a storm.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Rising {
    /// Where it stands, seen from the eye.
    pub away: Vec3,
    pub light: f32,
}

/// Seconds from one flicker of a storm to the next.
const EVERY: f32 = 2.6;

/// Light that flickers inside a storm: where, seen from the eye, and how bright. Now and then
/// a strike rises out of the clouds there.
pub fn flicker(seconds: f32) -> Rising {
    let turn = (seconds / EVERY).floor();
    let luck = |salt: f32| ((turn * 78.233 + salt).sin() * 43758.547).rem_euclid(1.0);
    let since = seconds - turn * EVERY - luck(1.0) * 1.2;
    let flare = |since: f32| {
        if since < 0.0 {
            0.0
        } else {
            (-since * 6.0).exp()
        }
    };
    let light = flare(since).max(flare(since - 0.4) * 0.7);
    let (z, x) = (luck(2.0) * std::f32::consts::TAU).sin_cos();
    let far = 260.0 + 900.0 * luck(3.0);
    Rising {
        away: Vec3::new(x * far, 0.0, z * far),
        light: light * (0.45 + 0.55 * luck(4.0)),
    }
}

/// Whether the flicker of this moment comes with a strike that rises from the clouds.
pub fn rises(seconds: f32) -> bool {
    let turn = (seconds / EVERY).floor();
    ((turn * 12.9898 + 5.0).sin() * 43758.547).rem_euclid(1.0) < 0.14
}

/// One byte for each square and layer. Every value is equally common, so a layer that should
/// cover a third of the sky takes the squares of the highest third.
pub fn picture() -> Vec<[u8; 4]> {
    // Bumps along X and Z in one repetition, then how much they count. A minus makes round
    // heaps with creases between them.
    let layers: [&[(usize, usize, f32)]; LAYERS] = [
        &[
            (9, 9, 0.26),
            (26, 26, -0.38),
            (70, 70, -0.24),
            (190, 190, 0.12),
        ],
        &[(22, 22, 0.50), (60, 60, 0.32), (150, 150, 0.18)],
        &[(7, 26, 0.45), (20, 90, 0.35), (60, 256, 0.20)],
    ];
    let mut picture = vec![[0; 4]; SIDE * SIDE];
    for (layer, bumps) in layers.into_iter().enumerate() {
        let mut found: Vec<(f32, u32)> = (0..SIDE * SIDE)
            .map(|i| {
                let place = [i % SIDE, i / SIDE];
                let sum = bumps.iter().enumerate().map(|(salt, &(x, z, share))| {
                    let salt = (layer * 8 + salt) as u32;
                    let found = noise(place, [x, z], salt);
                    if share < 0.0 {
                        -share * (found * 2.0 - 1.0).abs()
                    } else {
                        share * found
                    }
                });
                (sum.sum(), i as u32)
            })
            .collect();
        found.sort_unstable_by(|a, b| a.0.total_cmp(&b.0).then(a.1.cmp(&b.1)));
        for (rank, (_, i)) in found.into_iter().enumerate() {
            picture[i as usize][layer] = (rank * 256 / (SIDE * SIDE)) as u8;
        }
    }
    picture
}

/// Smooth noise that repeats with the picture.
fn noise(place: [usize; 2], bumps: [usize; 2], salt: u32) -> f32 {
    let at = [0, 1].map(|i| (place[i] as f32 + 0.5) * bumps[i] as f32 / SIDE as f32);
    let low = at.map(|v| v as usize);
    let [x, z] = [0, 1].map(|i| {
        let part = at[i] - low[i] as f32;
        part * part * (3.0 - 2.0 * part)
    });
    let corner = |dx: usize, dz: usize| {
        let key = [(low[0] + dx) % bumps[0], (low[1] + dz) % bumps[1]];
        dice(key[0] as u32, key[1] as u32, salt)
    };
    let row = |dz| corner(0, dz) + (corner(1, dz) - corner(0, dz)) * x;
    row(0) + (row(1) - row(0)) * z
}

fn dice(x: u32, z: u32, salt: u32) -> f32 {
    let mut h =
        x.wrapping_mul(0x8da6_b343) ^ z.wrapping_mul(0xd816_3841) ^ salt.wrapping_mul(0xcb1a_b31f);
    h = (h ^ (h >> 15)).wrapping_mul(0x2c1b_3c6d);
    h = (h ^ (h >> 12)).wrapping_mul(0x297a_2d39);
    ((h ^ (h >> 15)) >> 8) as f32 / 16_777_216.0
}

#[cfg(test)]
#[path = "clouds_tests.rs"]
mod tests;
