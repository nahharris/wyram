//! Local species use the planting box, material slots, age and root checks of the
//! wood they replace. The ordinary pear in a fork is much smaller than that box.
use super::{Age, Feature, Part, Plan, Point, Tree, Wood, age, draw};

pub const CYPRESS: (u8, u8) = (3, 13);

pub fn plan(f: &Feature, seed: u64, near: bool, profile: u8) -> Option<Tree> {
    let (low, high, shape): (i32, i32, fn(&mut Plan)) = match (profile, f.kind) {
        (1, 12) => (8, 13, Plan::umbrella),
        (2, 13) => (14, 24, Plan::spruce),
        (2, 12) => (15, 19, Plan::larch),
        (2, 10) => (12, 15, Plan::pine),
        CYPRESS => (16, 24, Plan::cypress),
        (5, 11) => (8, 14, Plan::well_fig),
        (6, 13) => (14, 22, Plan::ladder_fig),
        (6, 12) => (3, 6, Plan::pear),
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
        Age::Young if top == 6 => (3 + draw(seed, -5, 2), 3),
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
