//! What fills one column of the world before plants and structures: the underworld, the
//! ground, an island, water and air. It depends only on a few heights, so it can be
//! proven to be right.

/// How far the surface block and soil reach down from the top of the ground.
pub(super) const SOIL_DEPTH: i32 = 4;

/// Solid ground up to its top block, in the layers of one biome.
#[derive(Clone, Copy, Debug)]
pub struct Ground {
    pub top: i32,
    pub surface: u16,
    pub soil: u16,
    pub rock: u16,
}
impl Ground {
    fn block(&self, y: i32) -> u16 {
        if y == self.top {
            self.surface
        } else if y > self.top - SOIL_DEPTH {
            self.soil
        } else {
            self.rock
        }
    }
}

#[derive(Clone, Copy, Debug)]
pub struct Layers<'a> {
    /// The lowest and highest height of the world.
    pub bounds: (i32, i32),
    pub sea_level: i32,
    /// The highest block of the underworld, below the top of the ground. It lies below the
    /// world if there is no underworld.
    pub roof: i32,
    /// The rock of the underworld.
    pub deep: u16,
    /// The ground of the surface or of the ocean.
    pub ground: Ground,
    /// First height and block of each bed above the base rock, in ascending order.
    pub bands: &'a [(i32, u16)],
    pub exposed: bool,
    /// A floating island and its lowest block. The ground hides what lies below its top.
    pub island: Option<(i32, Ground)>,
    pub water: u16,
}

impl Layers<'_> {
    pub(super) fn rock_top(&self) -> i32 {
        if self.exposed {
            self.ground.top
        } else {
            self.ground.top - SOIL_DEPTH
        }
    }

    /// Material at this world height and the last height before it can change.
    pub(super) fn bed(&self, y: i32) -> (u16, i32) {
        let i = self.bands.partition_point(|&(start, _)| start <= y);
        let rock = if i == 0 {
            self.ground.rock
        } else {
            self.bands[i - 1].1
        };
        let top = self
            .bands
            .get(i)
            .map_or(self.bounds.1, |(start, _)| start - 1);
        (rock, top)
    }

    /// The block before carving, and the top of the ground or island it belongs to.
    pub fn block(&self, y: i32) -> Option<(u16, Option<i32>)> {
        if y < self.bounds.0 || y > self.bounds.1 {
            return None;
        }
        if y <= self.roof {
            return Some((self.deep, Some(self.ground.top)));
        }
        if y <= self.rock_top() {
            return Some((self.bed(y).0, Some(self.ground.top)));
        }
        let ground = if y <= self.ground.top {
            Some(self.ground)
        } else {
            self.island
                .filter(|(bottom, ground)| y >= *bottom && y <= ground.top)
                .map(|(_, ground)| ground)
        };
        match ground {
            Some(ground) => Some((ground.block(y), Some(ground.top))),
            None if y <= self.sea_level => Some((self.water, None)),
            None => None,
        }
    }

    /// The fixed borders. Within the rock, `next_top` also stops at each band.
    /// Roots replace ground only in near chunks. Distant runs keep the original
    /// ground through the buried tips, so they need no extra border here.
    fn tops(&self) -> [i32; 10] {
        let ground = self.ground.top;
        let (bottom, top) = self
            .island
            .map_or((ground, ground), |(bottom, ground)| (bottom, ground.top));
        [
            self.roof,
            self.rock_top(),
            ground - 1,
            ground,
            bottom - 1,
            top - SOIL_DEPTH,
            top - 1,
            top,
            self.sea_level,
            self.bounds.1,
        ]
    }

    /// Hands the runs of the whole column to `push`, from the bottom up. Carvers have
    /// opened the ground above the first of the `floors`, and the island above the second.
    pub fn runs(&self, floors: [i32; 2], mut push: impl FnMut(i32, u16)) {
        let mut y = self.bounds.0 - 1;
        while y < self.bounds.1 {
            y = self.next_top(floors, y);
            push(y, self.carved_block(floors, y));
        }
    }

    /// The highest place above `y` up to which all blocks are equal.
    pub fn next_top(&self, floors: [i32; 2], y: i32) -> i32 {
        let above = |next: i32, top: &i32| if *top > y { next.min(*top) } else { next };
        let top = self.tops().iter().chain(&floors).fold(self.bounds.1, above);
        if !self.bands.is_empty() && y >= self.roof && y < self.rock_top() {
            top.min(self.bed(y + 1).1)
        } else {
            top
        }
    }

    /// The block at `y` after carving, or 0 for air.
    pub fn carved_block(&self, floors: [i32; 2], y: i32) -> u16 {
        match self.block(y) {
            Some((_, Some(_))) if y > floors[usize::from(y > self.ground.top)] => 0,
            Some((id, _)) => id,
            None => 0,
        }
    }
}

/// The highest block that carvers leave between `top` and `bottom`, or the place below
/// `bottom` if they open everything. For an open height, `opened` gives the lowest one
/// that is certainly open as well, with everything between.
pub fn solid_below(top: i32, bottom: i32, opened: impl Fn(i32) -> Option<i32>) -> i32 {
    let mut y = top;
    while y >= bottom {
        match opened(y) {
            Some(lowest) => y = lowest - 1,
            None => return y,
        }
    }
    bottom - 1
}
