//! The islands of the skies. Part of `worldgen::islands` for Kani only.
//!
//! Hashes, noise, the outline, the underside and the way of a brook are arbitrary here.
//! What is proven holds whatever they give: an island keeps to its layer, and outside
//! the water of its brooks its ground rises above that water.
use super::*;
use std::cell::Cell;

/// `Noise.slack` in Lean, 2^-35.
const SLACK: f64 = 1.0 / 34_359_738_368.0;

/// What the brooks said about one column.
struct Ghost {
    /// Whether the column lies in the water of a brook.
    wet: Cell<bool>,
    /// The highest water of the brooks that were asked.
    level: Cell<Option<i32>>,
}
unsafe impl Sync for Ghost {}
static GHOST: Ghost = Ghost {
    wet: Cell::new(false),
    level: Cell::new(None),
};

/// Any hash at all.
fn any_hash(_: u64, _: i32, _: i32, _: i32) -> u64 {
    kani::any()
}

/// Any noise that `Noise.limits_hold` allows.
fn any_noise(_: &Isle, _: f64, _: u32, _: u64, _: [f64; 2]) -> f64 {
    let value: f64 = kani::any();
    kani::assume(value >= -SLACK && value <= 1.0 + SLACK);
    value
}

/// Any outline: nothing, or any number, also none at all.
fn any_rim(_: &Isle, _: [i32; 2]) -> Option<f64> {
    kani::any::<bool>().then(|| kani::any::<f64>())
}

/// Any underside within a billion blocks, also one above the meadow. The real one lies
/// 1 to 160 blocks below it: the thickness is at most 96 and its factor at most 1.65.
fn any_depth(_: &Isle, _: f64, _: [f64; 2]) -> i32 {
    let depth = kani::any();
    kani::assume(depth >= -1_000_000_000 && depth <= 1_000_000_000);
    depth
}

/// Any distance to the water, also none that is a number. A column is dry only if every
/// brook says that it lies at the water's edge or beyond.
fn any_bank(brook: &Brook, _: [i32; 2]) -> f64 {
    let bank: f64 = kani::any();
    if !(bank >= 0.0) {
        GHOST.wet.set(true);
    }
    let highest = GHOST
        .level
        .get()
        .map_or(brook.level, |level| level.max(brook.level));
    GHOST.level.set(Some(highest));
    bank
}

/// Heights far beyond those of any world.
fn any_height() -> i32 {
    let y = kani::any();
    kani::assume(y >= -1_000_000 && y <= 1_000_000);
    y
}

/// Any island that `Islands::settle` can make. It has a place and a size, its hills are a
/// whole number of blocks high, and its meadow leaves them room below the top of its layer:
/// `a_settled_island_keeps_its_hills_below_the_top_of_its_layer` shows all of it.
pub fn any_isle() -> Isle {
    let relief: u8 = kani::any();
    kani::assume(relief <= 64);
    let isle = Isle {
        hash: kani::any(),
        center: kani::any(),
        radius: kani::any(),
        layer: [any_height(), any_height()],
        meadow: any_height(),
        thickness: kani::any(),
        relief: f64::from(relief),
    };
    kani::assume(has_a_place(&isle));
    kani::assume(isle.meadow <= isle.layer[1] - i32::from(relief));
    isle
}

/// The middle of an island is a number, and so is its radius, which is not negative.
/// The limits are far beyond those of any world.
fn has_a_place(isle: &Isle) -> bool {
    isle.center.iter().all(|v| v.abs() <= 1e15) && isle.radius >= 0.0 && isle.radius <= 8192.0
}

/// Any settings that the generator accepts, for any world.
fn any_islands() -> (Islands, [i32; 2]) {
    let mut layers: Vec<[i32; 2]> = (0..8).map(|_| [any_height(), any_height()]).collect();
    layers.truncate(kani::any());
    let islands = Islands {
        field: Field {
            scale: kani::any(),
            octaves: kani::any(),
            salt: kani::any(),
        },
        layers,
        thickness: kani::any(),
        relief: kani::any(),
        threshold: kani::any(),
    };
    let world = [any_height(), any_height()];
    kani::assume(islands.valid(world[0], world[1]));
    (islands, world)
}

/// Wherever `settle` puts an island, it lies in a layer of the settings, its hills are a
/// whole number of blocks from 0 to the relief of the settings, and the highest of them
/// still fits below the top of the layer.
#[kani::proof]
#[kani::unwind(10)]
#[kani::stub(noise::hash, any_hash)]
fn a_settled_island_keeps_its_hills_below_the_top_of_its_layer() {
    let (islands, world) = any_islands();
    // A cell is as wide as the scale, a half or a quarter of it. The scale is 64 or more.
    let side: i32 = kani::any();
    kani::assume(side >= 16 && side <= 8192);
    let narrowest = [0.22, 0.14, 0.1][usize::from(kani::any::<u8>() % 3)];
    let isle = islands.settle(kani::any(), kani::any(), side, narrowest);
    let relief = isle.relief;
    assert!(has_a_place(&isle), "no place or size");
    assert!(
        islands.layers.iter().any(|layer| *layer == isle.layer),
        "a layer of its own"
    );
    assert!(
        world[0] <= isle.layer[0] && isle.layer[1] <= world[1],
        "outside the world"
    );
    assert!(relief == relief.floor(), "hills of half a block");
    assert!(
        relief >= 0.0 && relief <= f64::from(islands.relief),
        "hills beyond the settings"
    );
    assert!(
        isle.meadow <= isle.layer[1] - relief as i32,
        "hills above the layer"
    );
    kani::cover!(relief == 64.0, "the highest hills");
    kani::cover!(relief == 0.0, "a flat island");
    kani::cover!(islands.layers.len() == 8, "eight layers");
}

/// Every block of an island lies in its layer. In a column outside the water of its brooks,
/// the ground is higher than that water, and in every bed it is lower. So the height of the
/// ground alone tells whether a column is a bed, which roots rely on.
#[kani::proof]
#[kani::unwind(4)]
#[kani::stub(noise::hash, any_hash)]
#[kani::stub(Isle::noise, any_noise)]
#[kani::stub(Isle::rim, any_rim)]
#[kani::stub(Isle::depth, any_depth)]
#[kani::stub(Brook::bank, any_bank)]
fn an_island_keeps_to_its_layer_and_rises_above_its_water() {
    let isle = any_isle();
    GHOST.wet.set(false);
    GHOST.level.set(None);
    let Some((bottom, top)) = isle.column(kani::any()) else {
        return;
    };
    let (wet, level) = (GHOST.wet.get(), GHOST.level.get());
    assert!(isle.layer[0] <= bottom, "below its layer");
    assert!(bottom <= top, "upside down");
    assert!(top <= isle.layer[1], "above its layer");
    if !wet {
        assert!(
            level.is_none_or(|level| top > level),
            "water above its bank"
        );
    }
    assert!(
        level.is_none_or(|level| level == isle.level()),
        "a brook with a level of its own"
    );
    assert!(!wet || top < isle.level(), "a bed as high as its water");
    kani::cover!(!wet && level.is_some(), "a bank");
    kani::cover!(wet, "a bed");
    kani::cover!(level.is_none(), "an island without a brook");
    kani::cover!(bottom == isle.layer[0], "the bottom of the layer");
    kani::cover!(top == isle.layer[1], "the top of the layer");
}
