//! Weathered boulders. Each kind is a few angular stones, and each stone is what a handful of
//! planes leave of the space above the ground. A plane has one height at every place, so a
//! stone never overhangs: whatever stands in a column stands on its foot.
use super::Feature;

/// The room that the kinds are drawn for, in blocks to each side and up.
const RADIUS: i32 = 7;
const HEIGHT: i32 = 8;
/// Parts of a block that places are counted in.
const FINE: i32 = 64;

/// One convex stone.
struct Stone {
    /// Bits that the pose must have for this stone to be there. Without any it always is.
    loose: u32,
    /// Planes `[a, b, c]` that it stays below, at `c - a * x - b * z` eighths of a block. Steep
    /// ones are its sides, gentle ones its top.
    faces: &'static [[i32; 3]],
}

const KINDS: [&[Stone]; 6] = [CLOVEN, SLUMPED, LEDGES, MONOLITH, FALLEN, CLUSTER];

/// One rock that a frost cleft parted. The lower half has settled away from the other.
const CLOVEN: &[Stone] = &[
    Stone {
        loose: 0,
        faces: &[
            [95, 13, -89],
            [39, 88, 339],
            [-24, 59, 411],
            [-48, 0, 322],
            [-16, -18, 158],
            [8, -80, 373],
            [-2, -1, 65],
            [-1, 6, 67],
        ],
    },
    Stone {
        loose: 0,
        faces: &[
            [-95, -13, -71],
            [-8, 80, 262],
            [24, 21, 191],
            [64, -4, 420],
            [46, -66, 558],
            [-9, -63, 310],
            [3, 1, 48],
        ],
    },
    Stone {
        loose: 1,
        faces: &[
            [79, 14, 324],
            [-14, 79, 518],
            [-79, -14, -60],
            [14, -79, -310],
            [-3, 0, 11],
        ],
    },
    Stone {
        loose: 2,
        faces: &[
            [45, 45, 122],
            [-45, 45, -354],
            [-45, -45, 38],
            [45, -45, 514],
            [0, -2, 17],
        ],
    },
];
/// Thick slabs that slid off each other, each with a cliff where the next one broke away.
const SLUMPED: &[Stone] = &[
    Stone {
        loose: 0,
        faces: &[
            [112, 8, -229],
            [7, 96, 377],
            [-45, 45, 426],
            [-64, -2, 430],
            [-7, -96, 526],
            [-5, 0, 66],
        ],
    },
    Stone {
        loose: 0,
        faces: &[
            [111, 16, 260],
            [-3, 96, 566],
            [-111, -16, 244],
            [3, -80, 328],
            [63, -49, 314],
            [-5, 0, 32],
        ],
    },
    Stone {
        loose: 0,
        faces: &[
            [96, 7, 609],
            [32, 55, 332],
            [-111, -12, -192],
            [-3, -80, 372],
            [-4, 0, 2],
        ],
    },
    Stone {
        loose: 1,
        faces: &[
            [75, 27, 595],
            [-27, 75, 283],
            [-75, -27, -379],
            [27, -75, -75],
            [-2, -2, -8],
        ],
    },
];
/// Beds of rock that wore back by different amounts and left ragged ledges.
const LEDGES: &[Stone] = &[
    Stone {
        loose: 0,
        faces: &[
            [95, 13, 643],
            [42, 86, 579],
            [-13, 95, 553],
            [-80, 54, 552],
            [-96, -7, 634],
            [-54, -80, 560],
            [13, -95, 599],
            [76, -59, 599],
            [0, 0, 16],
        ],
    },
    Stone {
        loose: 0,
        faces: &[
            [112, -8, 431],
            [81, 78, 364],
            [-8, 112, 390],
            [-110, 19, 679],
            [0, -112, 638],
            [75, -83, 495],
            [0, 0, 32],
        ],
    },
    Stone {
        loose: 0,
        faces: &[
            [110, 23, 135],
            [16, 111, 154],
            [-111, -12, 707],
            [-4, -112, 614],
            [83, -75, 327],
            [0, 0, 47],
        ],
    },
    Stone {
        loose: 0,
        faces: &[
            [110, -19, -49],
            [-16, 111, 9],
            [-112, 0, 661],
            [-16, -111, 575],
            [0, 0, 61],
        ],
    },
    Stone {
        loose: 1,
        faces: &[
            [111, 12, 631],
            [-19, 110, 389],
            [-111, -12, -194],
            [19, -110, 14],
            [0, 0, 26],
        ],
    },
    Stone {
        loose: 2,
        faces: &[
            [111, -16, 641],
            [19, 110, -203],
            [-111, 16, -260],
            [-16, -111, 533],
            [-2, 0, 17],
        ],
    },
];
/// A leaning stone that split along its length, with its rubble around it.
const MONOLITH: &[Stone] = &[
    Stone {
        loose: 0,
        faces: &[
            [111, 12, 26],
            [12, 111, 266],
            [-51, 61, 352],
            [-72, -5, 356],
            [-4, -112, 457],
            [-3, -1, 64],
        ],
    },
    Stone {
        loose: 0,
        faces: &[
            [64, 4, 320],
            [17, 95, 362],
            [-111, -12, -122],
            [-10, -95, 319],
            [48, -43, 346],
            [6, -1, 52],
        ],
    },
    Stone {
        loose: 0,
        faces: &[
            [73, 33, 170],
            [-30, 74, 523],
            [-73, -34, 127],
            [30, -74, -243],
            [0, 4, 36],
        ],
    },
    Stone {
        loose: 1,
        faces: &[
            [78, 19, 380],
            [-19, 78, -373],
            [-78, -19, -132],
            [19, -78, 581],
            [2, 0, 24],
        ],
    },
    Stone {
        loose: 2,
        faces: &[
            [61, 51, 586],
            [-51, 61, 223],
            [-61, -51, -394],
            [51, -61, -7],
            [0, -2, 2],
        ],
    },
];
/// A long stone that broke in three where it came down.
const FALLEN: &[Stone] = &[
    Stone {
        loose: 0,
        faces: &[
            [110, 23, -287],
            [-6, 80, 186],
            [-55, 32, 415],
            [-48, -5, 348],
            [0, -80, 304],
            [-1, 4, 35],
            [0, -4, 41],
        ],
    },
    Stone {
        loose: 0,
        faces: &[
            [111, -16, 207],
            [0, 80, 272],
            [-110, -23, 192],
            [-3, -80, 208],
            [1, 4, 44],
            [0, -4, 43],
        ],
    },
    Stone {
        loose: 0,
        faces: &[
            [62, 15, 430],
            [-11, 79, 109],
            [-111, 16, -307],
            [8, -80, 302],
            [4, -1, 45],
        ],
    },
    Stone {
        loose: 1,
        faces: &[
            [77, 22, 389],
            [-22, 77, 464],
            [-77, -22, -125],
            [22, -77, -264],
            [2, 0, 20],
        ],
    },
    Stone {
        loose: 2,
        faces: &[
            [14, 79, -347],
            [-79, 14, 269],
            [-14, -79, 539],
            [79, -14, 11],
            [-3, 0, 20],
        ],
    },
];
/// A blunt block with companions of several sizes.
const CLUSTER: &[Stone] = &[
    Stone {
        loose: 0,
        faces: &[
            [95, 17, 60],
            [13, 95, 94],
            [-46, 44, 261],
            [-63, -9, 405],
            [10, -95, 493],
            [53, -36, 174],
            [-1, 3, 44],
            [5, 0, 40],
        ],
    },
    Stone {
        loose: 0,
        faces: &[
            [79, -11, 506],
            [41, 49, 386],
            [-7, 96, 299],
            [-95, -13, -182],
            [3, -96, 138],
            [1, -4, 29],
        ],
    },
    Stone {
        loose: 0,
        faces: &[
            [93, 23, 127],
            [-19, 78, 524],
            [-77, -22, 233],
            [26, -92, -286],
            [3, 0, 14],
        ],
    },
    Stone {
        loose: 1,
        faces: &[
            [76, 25, 308],
            [-25, 76, -309],
            [-76, -25, -60],
            [25, -76, 541],
            [-2, -2, 20],
        ],
    },
    Stone {
        loose: 2,
        faces: &[
            [40, 69, 572],
            [-69, 40, 154],
            [-40, -69, -396],
            [69, -40, 46],
            [0, -2, 1],
        ],
    },
];

/// How one boulder of a kind lies.
#[derive(Clone, Copy, Debug)]
struct Pose {
    kind: usize,
    mirrored: bool,
    quarters: u32,
    /// Turned a little further, off the grid.
    askew: bool,
    /// Eighths of the room that it takes to each side and up.
    size: i32,
    tall: i32,
    loose: u32,
}

impl Pose {
    fn of(seed: u64) -> Self {
        // Spreads seeds that lie close together. The upper half depends on every bit.
        let draw = (seed.wrapping_mul(0x9e37_79b9_7f4a_7c15) >> 32) as u32;
        let size = [8, 8, 7, 6][(draw >> 4 & 3) as usize];
        Self {
            kind: ((draw >> 24) as usize * KINDS.len()) >> 8,
            mirrored: draw & 1 != 0,
            quarters: draw >> 1 & 3,
            askew: draw & 8 != 0,
            size,
            tall: (size + (draw >> 6 & 1) as i32).min(8),
            loose: draw >> 7 & 3,
        }
    }

    /// Whether rock fills a place in the room of a feature.
    fn fills(self, f: &Feature, [x, y, z]: [i32; 3]) -> bool {
        let x = if self.mirrored { -x } else { x };
        let [x, z] = match self.quarters {
            0 => [x, z],
            1 => [z, -x],
            2 => [-x, -z],
            _ => [-z, x],
        };
        // A right triangle with whole sides turns without rounding.
        let (along, across, long) = if self.askew { (24, 7, 25) } else { (1, 0, 1) };
        let fine = |v: i32| v * FINE * RADIUS * 8 / (long * f.radius * self.size);
        let x_fine = fine(x * along + z * across);
        let z_fine = fine(z * along - x * across);
        // The middle of the block, in the same units as the planes.
        let level = (2 * y + 1) * (FINE * 8 * HEIGHT * 4) / (f.height * self.tall);
        KINDS[self.kind].iter().any(|stone| {
            stone.loose & self.loose == stone.loose
                && stone
                    .faces
                    .iter()
                    .all(|[a, b, c]| c * FINE - a * x_fine - b * z_fine >= level)
        })
    }
}

/// The block of a boulder at an offset from the first air above the middle of its ground:
/// `stone`, or 0 where it leaves the place alone. `seed` decides everything about its shape.
pub(super) fn block(f: &Feature, seed: u64, stone: u16, offset: [i32; 3]) -> u16 {
    let [x, y, z] = offset;
    let across = -f.radius..=f.radius;
    // A radius of 0 leaves no room for a shape.
    let near = f.radius > 0 && across.contains(&x) && across.contains(&z);
    if near && (0..f.height).contains(&y) && Pose::of(seed).fills(f, offset) {
        stone
    } else {
        0
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::collections::HashSet;

    const STONE: u16 = 9;
    const PLAIN: Pose = Pose {
        kind: 0,
        mirrored: false,
        quarters: 0,
        askew: false,
        size: 8,
        tall: 8,
        loose: 0,
    };

    fn feature(radius: i32, height: i32) -> Feature {
        Feature {
            kind: 0,
            block: STONE,
            accent: 0,
            root: 0,
            branch: 0,
            spacing: 32,
            density: 1.0,
            radius,
            height,
            salt: 1,
            support_depth: 8,
            hangs: false,
        }
    }

    fn square(radius: i32) -> impl Iterator<Item = [i32; 2]> {
        (-radius..=radius).flat_map(move |z| (-radius..=radius).map(move |x| [x, z]))
    }

    /// How many blocks stand in each column of the usual room.
    fn heights(pose: Pose) -> Vec<i32> {
        let f = feature(RADIUS, HEIGHT);
        let column = |[x, z]: [i32; 2]| (0..HEIGHT).filter(|y| pose.fills(&f, [x, *y, z])).count();
        square(RADIUS).map(|at| column(at) as i32).collect()
    }

    /// The sizes of the separate pieces of a layer, the largest first.
    fn pieces(pose: Pose, y: i32) -> Vec<usize> {
        let f = feature(RADIUS, HEIGHT);
        let mut left: HashSet<[i32; 2]> = square(RADIUS)
            .filter(|[x, z]| pose.fills(&f, [*x, y, *z]))
            .collect();
        let mut sizes = vec![];
        while let Some(first) = left.iter().next().copied() {
            left.remove(&first);
            let mut open = vec![first];
            let mut size = 0;
            while let Some([x, z]) = open.pop() {
                size += 1;
                for next in [[x + 1, z], [x - 1, z], [x, z + 1], [x, z - 1]] {
                    if left.remove(&next) {
                        open.push(next);
                    }
                }
            }
            sizes.push(size);
        }
        sizes.sort_unstable_by(|a, b| b.cmp(a));
        sizes
    }

    #[test]
    fn boulders_stay_in_their_room_and_stand_on_their_feet() {
        for (radius, height) in [(0, 4), (1, 1), (2, 3), (4, 5), (7, 8), (16, 24)] {
            let f = feature(radius, height);
            for seed in 0..96 {
                for [x, z] in square(radius + 2) {
                    let outside = x.abs() > radius || z.abs() > radius;
                    let mut below = STONE;
                    for y in -2..height + 2 {
                        let found = block(&f, seed, STONE, [x, y, z]);
                        assert!(found == 0 || found == STONE);
                        if outside || y < 0 || y >= height {
                            assert_eq!(found, 0, "{radius} {height} {seed} {x} {y} {z}");
                        } else {
                            assert!(found == 0 || below == STONE, "{seed} {x} {y} {z}");
                            below = found;
                        }
                    }
                }
            }
        }
    }

    #[test]
    fn every_pose_leaves_a_boulder_of_a_fair_size() {
        for seed in 0..2048 {
            let pose = Pose::of(seed);
            let heights = heights(pose);
            let blocks: i32 = heights.iter().sum();
            assert!((100..=640).contains(&blocks), "{blocks} {pose:?}");
            assert!(heights.iter().any(|h| *h >= 4), "{pose:?}");
        }
    }

    #[test]
    fn seeds_bring_every_kind_in_many_shapes() {
        let mut kinds = [0; KINDS.len()];
        let mut shapes = HashSet::new();
        for seed in 0..1200 {
            let pose = Pose::of(seed);
            kinds[pose.kind] += 1;
            shapes.insert(heights(pose));
        }
        assert!(kinds.iter().all(|n| *n > 120), "{kinds:?}");
        assert!(shapes.len() > 600, "{}", shapes.len());
    }

    #[test]
    fn a_cleft_parts_the_halves_of_split_stones() {
        for kind in [0, 3] {
            for quarters in 0..4 {
                for mirrored in [false, true] {
                    let pose = Pose {
                        kind,
                        quarters,
                        mirrored,
                        ..PLAIN
                    };
                    let found = pieces(pose, 3);
                    assert!(found.len() == 2 && found[1] >= 12, "{kind} {found:?}");
                }
            }
        }
    }

    #[test]
    fn ledges_climb_in_broad_steps() {
        let heights = heights(Pose { kind: 2, ..PLAIN });
        for step in [2, 4, 6, 8] {
            let wide = heights.iter().filter(|h| **h == step).count();
            assert!(wide >= 8, "{step} {wide}");
        }
    }
}
