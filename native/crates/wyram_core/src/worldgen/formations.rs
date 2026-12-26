//! Large features use the existing bounded outcrop grid. One anchor owns
//! every part, including when only a rim or a glass tip reaches this chunk.
use super::{Feature, boulders};

#[derive(Clone, Copy)]
pub(super) enum Form {
    Rock(u16),
    Cactus,
    Cup { stalk: u16, bowl: u16, rim: u16 },
    Sail { glass: u16, foot: u16 },
    Arch { ice: u16, edge: u16 },
}

impl Form {
    // The caller already clipped the sample to the feature's declared box.
    pub(super) fn block(self, f: &Feature, seed: u64, offset: [i32; 3], cell: i32) -> u16 {
        let [x, y, z] = offset;
        let (u, v) = if seed & 1 == 0 { (x, z) } else { (z, x) };
        let height = (f.height - 1 - (seed % 5) as i32).max(1);
        let wide = (f.radius - (seed >> 8 & 1) as i32).max(2);
        match self {
            Self::Rock(id) => boulders::block(f, seed, id, offset),
            Self::Cactus => 0, // Uses the original cactus silhouette.
            Self::Cup { stalk, bowl, rim } => {
                // Fluted, open bowls. Each wider ring overlaps the previous
                // one by a block so a petal never hangs by a corner alone.
                let foot = (height - wide + 1).max(2);
                let rise = y - foot;
                let distance = x.abs().max(z.abs()) + x.abs().min(z.abs()) / 2;
                if rise < 0 {
                    if distance <= 1 + i32::from(y < 2) || (cell > 2 && distance <= cell / 2) {
                        stalk
                    } else {
                        0
                    }
                } else {
                    let radius = (rise + 2).min(wide);
                    let tip = height - i32::from((u + 2 * v).rem_euclid(5) == 0);
                    if y > tip || distance > radius || distance < radius - 2 {
                        0
                    } else if y == tip {
                        rim
                    } else {
                        bowl
                    }
                }
            }
            Self::Sail { glass, foot } => {
                // Parallel fins, tapering with a broken high edge. The foot
                // continues down to the slope through normal support fill.
                let cross = (x - z.div_euclid(3)).abs();
                let top =
                    height - z.abs() * 2 - (seed.rotate_right(z.rem_euclid(32) as u32) & 1) as i32;
                if y > top || cross > if y < 4 { 2 } else { 1 } {
                    0
                } else if y < 2 {
                    foot
                } else {
                    glass
                }
            }
            Self::Arch { ice, edge } => {
                let half = (wide - 1).max(2);
                let crest = height - (u * u * 4) / (half * half);
                let wall = u.abs() >= half - 1;
                if u.abs() > half || v.abs() > 3 || y > crest || (!wall && y < crest - 2) {
                    0
                } else if y == crest || v.abs() == 3 {
                    edge
                } else {
                    ice
                }
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn cups_have_a_stem_and_open_rim_and_archways_are_passable() {
        let f = Feature {
            kind: 1,
            block: 1,
            accent: 1,
            root: 0,
            branch: 0,
            radius: 7,
            height: 16,
            spacing: 23,
            density: 1.,
            salt: 107,
            support_depth: 24,
            hangs: false,
        };
        let cup = Form::Cup {
            stalk: 1,
            bowl: 2,
            rim: 3,
        };
        let arch = Form::Arch { ice: 4, edge: 5 };
        let fin = Form::Sail { glass: 6, foot: 7 };
        for seed in 0..32 {
            let top = 15 - (seed % 5) as i32;
            assert_eq!(cup.block(&f, seed, [0, 0, 0], 1), 1);
            assert_eq!(cup.block(&f, seed, [0, top, 0], 1), 0);
            assert!((-7..=7).any(|x| cup.block(&f, seed, [x, top, 0], 1) == 3));
            for v in -7..=7 {
                let p = if seed & 1 == 0 { [0, 3, v] } else { [v, 3, 0] };
                assert_eq!(arch.block(&f, seed, p, 1), 0);
            }
            assert_eq!(arch.block(&f, seed, [0, top, 0], 1), 5);
            assert_eq!(fin.block(&f, seed, [0, 0, 0], 1), 7);
            assert_eq!(fin.block(&f, seed, [0, top - 1, 0], 1), 6);
        }
    }
}
