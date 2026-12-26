//! Local species use the planting box, material slots, age and root checks of the
//! wood they replace. The ordinary pear in a fork is much smaller than that box.
use super::{Age, Feature, Part, Plan, Point, Tree, Wood, age, draw};

pub const CYPRESS: (u8, u8) = (3, 13);

pub fn plan(f: &Feature, seed: u64, near: bool, profile: u8) -> Option<Tree> {
    let (low, high, shape): (i32, i32, fn(&mut Plan)) = match (profile, f.kind) {
        (1 | 10 | 11 | 13 | 16, 12) => (8, 13, Plan::umbrella),
        (2 | 14 | 15, 13) => (14, 24, Plan::spruce),
        (2 | 14, 12) => (15, 19, Plan::larch),
        (2 | 14 | 19, 10) => (12, 15, Plan::pine),
        CYPRESS => (16, 24, Plan::cypress),
        (5 | 11, 11) => (8, 14, Plan::well_fig),
        (6 | 9, 13) => (14, 22, Plan::ladder_fig),
        (6, 12) => (3, 6, Plan::pear),
        (9, 7) => (26, 36, Plan::ceiba),
        (9 | 19, 8) => (10, 16, Plan::palm),
        (9, 11) => (10, 14, Plan::tupelo),
        (10, 9) => (7, 12, Plan::bottle),
        (11, 8) => (10, 16, Plan::poplar),
        (11, 9) => (4, 6, Plan::juniper),
        (11, 10) => (5, 9, Plan::tamarisk),
        (12, 9) => (3, 6, Plan::tamarisk),
        (13, 7) => (16, 22, Plan::ceiba),
        (13, 8) => (6, 12, Plan::kilnwood),
        (14, 7) => (12, 19, Plan::maple),
        (15, 8) => (4, 8, Plan::laurel),
        (15, 9) => (3, 6, Plan::myrtle),
        (15, 10) => (8, 14, Plan::yew),
        (18, 7) => (4, 7, Plan::plum),
        (18 | 19, 9) => (2, 4, Plan::dwarf_willow),
        (19, 7) => (9, 15, Plan::alder),
        (19, 13) => (10, 18, Plan::mangrove),
        _ => return None,
    };
    let age = age(Wood::of(f.kind)?, seed);
    let top = high.min(f.height);
    // A short custom slot may end below this species' mature range. In that
    // case there is one possible mature height, the top of the slot.
    let bottom = low.min(top);
    let radius = f.radius - 1; // reserve a block for the fringe
    let (height, radius) = match age {
        Age::Whole | Age::Broken => (top - draw(seed, -4, top - bottom + 1), radius),
        Age::Young if top <= 6 => ((3 + draw(seed, -5, 2)).min(top - 1), 3),
        Age::Young => (
            (top * (9 + draw(seed, -5, 4)) / 24).max(5),
            (radius * 2 / 3).max(3),
        ),
        Age::Fallen => (5, 3),
    };
    Some(Plan::at_size(age, seed, near, height, radius).finish(shape))
}

impl Plan {
    fn shaft(&mut self, y: i32) -> Point {
        self.tree.trunk = y;
        self.grow(Part::Shaft, [0; 3], [0, y, 0])
    }

    /// A short fork. Two or three crooked arms each carry a flat plate.
    fn umbrella(&mut self) {
        let (h, r) = (self.height, self.radius);
        let fork = self.shaft((h / 3).max(2));
        // Cells too wide to show the fork still need wood up to the plates.
        self.tree.trunk = h - 2;
        let count = 2 + self.pick(1, 2);
        for i in 0..count {
            let side = [0, 2, 1][i as usize];
            let elbow = self.beside(side, 1, 0, fork[1] + 1);
            self.grow(Part::Arm, fork, elbow);
            if self.age == Age::Broken && i == 1 {
                continue;
            }
            let bend = self.pick(10 + i, 3) - 1;
            let drop = if i == 0 { 0 } else { 1 + self.pick(20 + i, 2) };
            let tip @ [x, y, z] = self.beside(side, r / 2, bend, (h - 2 - drop).max(fork[1] + 1));
            let end = self.grow(Part::Arm, elbow, [x, y - 1, z]);
            self.grow(Part::Branch, end, tip);
            self.leaves(side, [x, y + 1, z], [r / 2, 0, r - 1]);
            self.leaves(side, tip, [(r / 2 - 1).max(1), 0, r - 2]);
        }
    }

    /// A pointed leader above drooping skirts that narrow as they climb.
    fn spruce(&mut self) {
        let h = self.height;
        let top = self.shaft(h - 3);
        self.leaves(0, top, [1, 2, 1]);
        let tiers = (h / 4).max(2);
        let width = (3 + self.pick(1, 2)).min(self.radius);
        for i in 0..tiers {
            let y = (3 + i * (h - 6) / tiers).min(top[1]);
            let torn = i == 0 && self.age == Age::Broken;
            let r = if torn {
                1
            } else {
                width - (width - 1) * i / tiers
            };
            for side in 0..4 {
                let tip = self.beside(side, r, 0, y - 1);
                self.grow(Part::Branch, [0, y, 0], tip);
            }
            if !torn {
                self.leaves(0, [0, y - 1, 0], [r, 1, r]);
                self.leaves(0, [0, y + 1, 0], [r - 1, 0, r - 1]);
            }
        }
    }

    /// Short opposite tufts turn around a straight trunk with open sky between pairs.
    fn larch(&mut self) {
        let top = self.shaft(self.height - 2);
        self.leaves(0, top, [1, 1, 1]);
        for (level, y) in (3..top[1] - 1).step_by(4).enumerate() {
            let i = level as i32;
            for side in [i, i + 2] {
                let torn = self.age == Age::Broken && i == 0;
                let reach = if torn {
                    1
                } else {
                    2 + self.pick(10 * i + side, 2)
                };
                let tip = self.beside(side, reach, self.pick(30 + i, 3) - 1, y);
                self.grow(Part::Branch, [0, y, 0], tip);
                if !torn {
                    self.leaves(side, tip, [1, 1, 1 + self.pick(40 + i, 2)]);
                }
            }
        }
    }

    /// Wind bends the upper stem and combs every surviving fork in one direction.
    fn pine(&mut self) {
        let h = self.height;
        let foot = self.shaft(h / 2);
        let top = self.grow(Part::Shaft, foot, self.at(1, 0, h - 2));
        self.tree.trunk = top[1];
        self.leaves(0, top, [1, 1, 1]);
        for i in 0..3 {
            let from = self.trunk(foot[1] + i);
            let torn = i == 0 && self.age == Age::Broken;
            let reach = if torn {
                1
            } else {
                self.radius - 1 - self.pick(10 + i, 2)
            };
            let tip = self.at(reach, i - 1, from[1] + 1 + self.pick(20 + i, 2));
            self.grow(Part::Branch, from, tip);
            if !torn {
                self.leaves(0, tip, [2, 1, 2]);
            }
        }
    }

    /// Blunt knees grow on the grounded roots in Tree::roots. Above them the
    /// shaft stays straight and the fans turn up at their ends.
    fn cypress(&mut self) {
        let h = self.height;
        let top = self.shaft(h - 3);
        self.leaves(0, top, [2, 2, 2]);
        for i in 0..5 {
            let y = h / 3 + i * (top[1] - h / 3) / 6;
            let reach = self.radius / 2 + self.pick(10 + i, 2);
            let bent = self.beside(i, reach - 1, 0, y);
            self.grow(Part::Branch, [0, y, 0], bent);
            if self.age == Age::Broken && i == 0 {
                continue;
            }
            let tip = self.beside(i, reach, self.pick(20 + i, 3) - 1, y + 2);
            self.grow(Part::Branch, bent, tip);
            self.leaves(i, tip, [2, 1, 3]);
        }
    }

    /// On the rim a low crown sends two pale pillars down over the edge.
    fn well_fig(&mut self) {
        let h = self.height;
        let top = self.shaft(h - 2);
        self.leaves(0, top, [3, 1, 3]);
        for side in 0..4 {
            let from = [0, (h / 2).max(2), 0];
            let reach = self.radius - 2;
            let bend = self.pick(10 + side, 3) - 1;
            let tip = self.beside(side, reach, bend, h - 3 - self.pick(20 + side, 2));
            if self.age == Age::Broken && side == 1 {
                self.grow(Part::Arm, from, self.beside(side, 1, 0, from[1]));
                continue;
            }
            self.grow(Part::Arm, from, tip);
            if side % 2 == 0 {
                self.grow(Part::AerialRoot, tip, [tip[0], 0, tip[2]]);
            }
            let twig = self.grow(Part::Branch, tip, [tip[0], tip[1] + 1, tip[2]]);
            self.leaves(side, twig, [2, 1, 3]);
        }
    }

    /// Tall root columns hang from high forks. Short horizontal braces join
    /// them to the shaft, with windows between the braces.
    fn ladder_fig(&mut self) {
        let h = self.height;
        let top = self.shaft(h - 3);
        self.leaves(0, top, [3, 2, 3]);
        for side in 0..4 {
            let y = (h * 2 / 3 - self.pick(10 + side, 2)).min(top[1]);
            let reach = (self.radius / 2 + self.pick(20 + side, 2)).max(2);
            let bent = self.beside(side, reach, 0, y);
            self.grow(Part::Arm, [0, y, 0], bent);
            if side % 2 == 0 {
                self.grow(Part::AerialRoot, bent, [bent[0], 0, bent[2]]);
                for level in (3..y - 1).step_by(3) {
                    self.grow(
                        Part::Branch,
                        [0, level, 0],
                        self.beside(side, reach, 0, level),
                    );
                }
            }
            if self.age == Age::Broken && side == 3 {
                continue;
            }
            let tip = self.beside(side, reach + 1, self.pick(30 + side, 3) - 1, h - 4);
            self.grow(Part::Branch, bent, tip);
            self.leaves(side, tip, [3, 2.min(tip[1]), 3]);
        }
    }

    /// A small orchard tree: a narrow cap over a round, low skirt.
    fn pear(&mut self) {
        let h = self.height;
        let top = self.shaft(h - 2);
        self.leaves(0, top, [1, 1, 1]);
        for side in 0..(2 + self.pick(1, 3)) {
            let from = [0, (h - 3).max(1), 0];
            let tip = self.beside(side, 1 + self.pick(10 + side, 2), 0, from[1]);
            self.grow(Part::Branch, from, tip);
            if self.age != Age::Broken || side != 1 {
                self.leaves(side, tip, [1, i32::from(h > 3), 1]);
            }
        }
    }
}

impl Plan {
    // A tapering row of hanging roots forms a wall. Only their lower ends
    // need to find a landing, just like the pillars of a ladder fig.
    fn buttresses(&mut self, reach: i32, shoulder: i32) {
        if !self.near {
            return;
        }
        for side in 0..4 {
            let length = (reach - self.pick(30 + side, 2)).clamp(1, self.radius - 1);
            for step in 1..=length {
                let y = shoulder * (length + 1 - step) / length;
                let [x, _, z] = self.beside(side, step, 0, 0);
                self.grow(Part::AerialRoot, [x, y + 1, z], [x, 0, z]);
            }
        }
    }

    fn ceiba(&mut self) {
        let h = self.height;
        let top = self.shaft(h - 3);
        self.buttresses(4, (h / 3).min(top[1] - 1));
        self.leaves(0, top, [4, 2, 4]);
        for side in 0..4 {
            let from = self.trunk(h * 2 / 3);
            let reach = (self.radius * 2 / 3).max(2);
            if self.age == Age::Broken && side == 2 {
                self.grow(Part::Arm, from, self.beside(side, 1, 0, from[1]));
                continue;
            }
            let tip = self.beside(
                side,
                reach,
                self.pick(10 + side, 3) - 1,
                h - 3 - self.pick(20 + side, 2),
            );
            self.grow(Part::Arm, from, tip);
            self.leaves(side, tip, [4, 1, 4]);
        }
    }

    // A slender clear stem. Each frond first lifts then hangs by a block
    // or two at the tip. The center stays above all four outer fans.
    fn palm(&mut self) {
        let h = self.height;
        let crown = self.shaft(h - 3);
        self.leaves(0, crown, [1, 2, 1]);
        for side in 0..4 {
            if self.age == Age::Broken && side == 2 {
                continue;
            }
            let joint = self.beside(side, 1, 0, h - 2);
            self.grow(Part::Branch, crown, joint);
            let end = self.beside(side, self.radius - 1, 0, h - 4 - self.pick(1 + side, 2));
            self.grow(Part::Branch, joint, end);
            self.leaves(side, joint, [2, 0, 1]);
            self.leaves(side, end, [1, 1.min(end[1]), 1]);
        }
    }

    fn tupelo(&mut self) {
        self.cypress();
        self.buttresses(2, (self.height / 4).max(1));
    }

    // A three-block waist narrows to the trunk before the first fork.
    fn bottle(&mut self) {
        let h = self.height;
        let top = self.shaft(h - 2);
        self.leaves(0, top, [1, 1, 1]);
        for side in 0..4 {
            let foot = self.beside(side, 1, 0, 0);
            let neck = self.beside(side, 1, 0, (h / 2 - 1).max(1));
            self.grow(Part::Arm, [0; 3], foot);
            self.grow(Part::Arm, foot, neck);
            if self.age == Age::Broken && side == 3 {
                continue;
            }
            let end = self.beside(side, 2, 0, h - 2 - self.pick(2 + side, 2));
            self.grow(Part::Branch, self.trunk(h - 4), end);
            self.leaves(side, end, [1, 0, 1]);
        }
    }

    fn poplar(&mut self) {
        let h = self.height;
        let rise = (h / 4).min(3);
        let crown = self.shaft(h - 1 - rise);
        self.leaves(0, crown, [2, rise, 2]);
        for side in 0..4 {
            if self.age == Age::Broken && side == 0 {
                continue;
            }
            let tip = self.beside(side, 1, 0, h / 3 + self.pick(side, 2));
            self.grow(Part::Branch, self.trunk(tip[1] - 1), tip);
            self.leaves(side, tip, [1, rise.min(tip[1]), 1]);
        }
    }

    // Crooked short woods share one elbow. How far it bends and how the
    // leaves cluster above it distinguish a bare trunk from a bushy one.
    fn elbow(&mut self, reach: i32) -> Point {
        let low = self.shaft(self.height / 3);
        let top = self.at(reach, 0, self.height - 2);
        self.tree.trunk = top[1];
        self.grow(Part::Shaft, low, top)
    }

    fn juniper(&mut self) {
        let top = self.elbow(1);
        self.leaves(0, top, [1, 1, 2]);
        let tip = self.at(-2, 0, self.height / 2);
        self.grow(Part::Arm, self.trunk(1), tip);
        self.leaves(0, tip, [1, 0, 1]);
    }

    fn tamarisk(&mut self) {
        let crown = self.shaft(self.height - 2);
        self.leaves(0, crown, [1, 1, 1]);
        for i in 0..5 {
            if self.age == Age::Broken && i == 0 {
                continue;
            }
            let tip = self.beside(
                i,
                2 + self.pick(10 + i, 2),
                self.pick(20 + i, 3) - 1,
                self.height - 2,
            );
            self.grow(Part::Branch, [0; 3], tip);
            self.leaves(i, tip, [1, 1, 1]);
        }
    }

    fn kilnwood(&mut self) {
        let top = self.elbow(2);
        self.leaves(0, top, [2, 1, 1]);
        for side in [1, 3] {
            if self.age == Age::Broken && side == 3 {
                continue;
            }
            let tip = self.beside(side, 2, 0, self.height - 3);
            self.grow(Part::Branch, self.trunk(self.height / 2), tip);
            self.leaves(side, tip, [1, 1, 2]);
        }
    }

    fn laurel(&mut self) {
        let top = self.elbow(1);
        self.leaves(0, top, [2, 1, 2]);
        let low = self.at(-1, 0, self.height / 2);
        self.grow(Part::Arm, self.trunk(1), low);
        self.leaves(0, low, [2, 1, 2]);
    }

    fn myrtle(&mut self) {
        let top = self.shaft(self.height - 2);
        self.leaves(0, top, [3, 0, 3]);
        self.leaves(0, [0, self.height - 1, 0], [2, 0, 2]);
    }

    fn yew(&mut self) {
        let top = self.shaft(self.height - 2);
        self.leaves(0, top, [1, 1, 1]);
        for (level, y) in (2..top[1]).step_by(2).enumerate() {
            for side in [0, 2] {
                if self.age == Age::Broken && level == 0 && side == 0 {
                    continue;
                }
                let tip = self.beside(side, (self.radius - 2 - level as i32 / 2).max(1), 0, y);
                self.grow(Part::Branch, [0, y, 0], tip);
                self.leaves(side, tip, [3, 0, 1]);
            }
        }
    }

    fn plum(&mut self) {
        let top = self.shaft(self.height - 2);
        self.leaves(0, top, [2, 1, 2]);
        for side in 0..3 {
            if self.age == Age::Broken && side == 0 {
                continue;
            }
            let tip = self.beside(side, 3, 1, top[1]);
            self.grow(Part::Arm, self.trunk(top[1] - 1), tip);
            self.leaves(side, tip, [2, 0, 2]);
        }
    }

    fn dwarf_willow(&mut self) {
        let top = self.shaft(self.height - 2);
        self.leaves(0, [0, self.height - 1, 0], [1, 0, 1]);
        for side in 0..4 {
            if self.age == Age::Broken && side == 2 {
                continue;
            }
            let end = self.beside(side, 2, 0, top[1]);
            self.grow(Part::Branch, top, end);
            self.leaves(side, end, [1, 0, 1]);
        }
    }

    fn mangrove(&mut self) {
        self.cypress();
        let fork = self.trunk((self.height / 3).max(2));
        for side in 0..4 {
            let high = self.beside(side, 2, 0, fork[1] + 1);
            self.grow(Part::Arm, fork, high);
            let drop = self.beside(side, self.radius / 2 + 1, 0, fork[1] - 1);
            self.grow(Part::AerialRoot, high, drop);
            self.grow(Part::AerialRoot, drop, [drop[0], 0, drop[2]]);
        }
    }
}
