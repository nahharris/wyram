//! Short walks grow from real ladder figs. Two figs on the same contour
//! can meet at the edge of their planting squares. The half on either side
//! is complete on its own, including at a gap or a change of family.
use super::{Feature, Tree, noise};

pub(super) struct Walk {
    level: i32,
    along: usize,
    // Square center relative to the first log.
    center: [i32; 2],
    spacing: i32,
    seed: u64,
    palette: [u16; 6],
}

impl Tree {
    pub fn set_walk(&mut self, f: &Feature, anchor: [i32; 3], seed: u64, palette: [u16; 6]) {
        let [x, y, z] = anchor;
        let level = 10 - (y + 10).rem_euclid(4);
        if !self.has_shaft(10) || level + 1 >= f.height {
            return;
        }
        // Consecutive figs favor the same axis, with different bends.
        let axis = noise::hash(f.salt, x.div_euclid(128), 0, z.div_euclid(128)) & 1;
        self.walk = Some(Walk {
            level,
            along: axis as usize,
            spacing: f.spacing,
            center: [x, z].map(|v| f.spacing / 2 - v.rem_euclid(f.spacing)),
            seed,
            palette,
        });
    }
}

impl Walk {
    pub(super) fn block(&self, [x, y, z]: [i32; 3]) -> Option<u16> {
        let dy = y - self.level;
        if !(-1..=1).contains(&dy) {
            return None;
        }
        let along = [x, z][self.along];
        let across = [z, x][self.along];
        let start = self.center[self.along] - self.spacing / 2;
        if !(start..start + self.spacing).contains(&along) {
            return None;
        }
        let len = if along < 0 {
            -start
        } else {
            start + self.spacing - 1
        };
        let distance = along.abs();
        // Approach the middle of the shared edge. Limit the bend to one
        // block per step, even on a custom grid wider than a crown.
        let offset = self.center[1 - self.along].clamp(-len, len) * distance / len.max(1);
        let width = if distance <= 2 {
            3
        } else if distance * 3 <= 2 * len {
            2
        } else {
            1
        };
        let side = (across - offset).abs();
        if side > width {
            return None;
        }
        let [wood, humus, moss, orchid, _, fern] = self.palette;
        let bed = side >= 2 && distance <= 3;
        match dy {
            -1 if bed || side == 0 && distance * 2 <= len => Some(wood),
            0 if x != 0 || z != 0 => Some(if bed { humus } else { wood }),
            1 if bed => match noise::hash(self.seed, x, 0, z) % 12 {
                0 => Some(orchid),
                1 => Some(fern),
                2..=4 => Some(moss),
                _ => None,
            },
            _ => None,
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn every_tip_has_a_path_to_the_shaft_and_every_bed_has_wood() {
        for axis in 0..=1 {
            for dx in -3..=3 {
                for dz in -3..=3 {
                    let walk = Walk {
                        level: 8,
                        along: axis,
                        center: [dx, dz],
                        spacing: 17,
                        seed: 143,
                        palette: [301, 302, 303, 304, 305, 306],
                    };
                    let mut open = vec![[0, 8, 0]];
                    let mut seen = std::collections::HashSet::new();
                    while let Some(p) = open.pop() {
                        if seen.insert(p) {
                            for [x, z] in [[1, 0], [-1, 0], [0, 1], [0, -1]] {
                                let q = [p[0] + x, 8, p[2] + z];
                                if walk.block(q).is_some() {
                                    open.push(q);
                                }
                            }
                        }
                    }
                    for x in -11..=11 {
                        for z in -11..=11 {
                            if walk.block([x, 8, z]).is_some() {
                                assert!(seen.contains(&[x, 8, z]));
                            }
                            if walk.block([x, 8, z]) == Some(302) {
                                assert_eq!(walk.block([x, 7, z]), Some(301));
                            }
                            if walk.block([x, 9, z]).is_some() {
                                assert_eq!(walk.block([x, 8, z]), Some(302));
                            }
                        }
                    }
                    for end in [-8, 8] {
                        assert!(seen.contains(&[
                            dx + end * (1 - axis as i32),
                            8,
                            dz + end * axis as i32
                        ]));
                    }
                }
            }
        }
    }
}
