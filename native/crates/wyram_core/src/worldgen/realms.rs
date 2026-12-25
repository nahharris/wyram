//! Where the realms lie in a column. Nothing here depends on the biomes of a realm, apart
//! from how far they lift the ground, so changing them leaves the other realms alone.

/// The deepest sea floor of the usual land, before the ocean is stretched to its depth.
const USUAL_DEPTH: f64 = 107.0;
/// Biomes lift or lower the ground by nearly their whole offset this far from the sea.
const SHORE: f64 = 64.0;
/// The most blocks by which biomes lift or lower the ground.
const MOST_LIFT: f64 = 64.0;
/// The furthest that carvers may stay away from the top of the ground.
pub(super) const MOST_BUFFER: i32 = 32;
/// Blocks between the ground and the underworld: 64 by which a biome may lower the ground,
/// and those that carvers may stay away from its top. So which caves open in the
/// underworld never depends on the biomes above it.
const COVER: i32 = 64 + MOST_BUFFER;
/// The air of the underworld takes over within this many blocks below its roof.
const DEEP_AIR: f64 = 32.0;
/// The air of the skies takes over within this many blocks below them.
const HIGH_AIR: f64 = 64.0;
/// The air of the ocean takes over between this height of the shore and the same depth.
const SHORE_AIR: f64 = 4.0;

/// The heights of the realms, counted from the sea level. They may lie beyond the world.
#[derive(Clone, Copy, Debug)]
pub struct Realms {
    pub highest_land: i32,
    pub deepest_sea: i32,
    /// The lowest and the highest place of the underworld.
    pub underworld: [i32; 2],
    /// The lowest and the highest place of the skies.
    pub skies: [i32; 2],
}
impl Default for Realms {
    fn default() -> Self {
        Self {
            highest_land: 500,
            deepest_sea: -300,
            underworld: [-1000, -100],
            skies: [500, 1000],
        }
    }
}
impl Realms {
    pub(super) fn valid(&self) -> bool {
        const FAR: i32 = 4096;
        let [low, roof] = self.underworld;
        let [bottom, top] = self.skies;
        (1..=FAR).contains(&self.highest_land)
            && (-FAR..=-1).contains(&self.deepest_sea)
            && -FAR <= low
            && low < roof
            && roof < 0
            && 0 < bottom
            && bottom < top
            && top <= FAR
    }

    /// The ground above or below the sea without the influence of biomes. The sea gets
    /// deeper the further one is from the shore.
    pub fn shaped(&self, land: f64) -> f64 {
        if land >= 0.0 {
            return land;
        }
        let stretch = (f64::from(-self.deepest_sea) - USUAL_DEPTH).max(0.0);
        let depth = -land + stretch * (land / USUAL_DEPTH).powi(2);
        -depth.min(f64::from(-self.deepest_sea))
    }

    /// The top block of the ground, once its biomes have moved it by `offset`. The shore
    /// stays where it is: land never sinks below the sea, and no sea floor rises above it.
    pub fn ground(&self, shaped: f64, offset: f64) -> i32 {
        let height = (shaped + lift(shaped, offset)).floor() as i32;
        if shaped < 0.0 {
            height.clamp(self.deepest_sea, -1)
        } else {
            height.clamp(0, self.highest_land)
        }
    }

    /// The highest block of the underworld. `uneven` from 0 to 1 keeps it from being flat.
    pub fn roof(&self, shaped: f64, uneven: f64) -> i32 {
        self.underworld[1].min(shaped.floor() as i32 - COVER) - (uneven * 16.0) as i32
    }

    /// How much the air of the surface, the ocean, the underworld and the skies counts at
    /// a height. The shares add up to 1.
    pub fn air(&self, y: i32, shaped: f64, roof: Option<i32>) -> [f64; 4] {
        let deep = roof.map_or(0.0, |roof| ramp(f64::from(roof - y) / DEEP_AIR));
        let high = 1.0 - ramp(f64::from(self.skies[0] - y) / HIGH_AIR);
        let high = high.min(1.0 - deep);
        let sea = ramp((SHORE_AIR - shaped) / (2.0 * SHORE_AIR));
        let between = 1.0 - deep - high;
        let wet = (between * sea).min(between);
        [between - wet, wet, deep, high]
    }
}

/// How far biomes move the ground: by their whole offset inland, and not at all at the
/// shore.
pub(super) fn lift(shaped: f64, offset: f64) -> f64 {
    let away = shaped.abs();
    (offset * away / (away + SHORE)).clamp(-MOST_LIFT, MOST_LIFT)
}

/// Rises smoothly from 0 to 1, and never beyond.
pub(super) fn ramp(x: f64) -> f64 {
    let x = x.clamp(0.0, 1.0);
    (x * x * (3.0 - 2.0 * x)).min(1.0)
}
