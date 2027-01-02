//! The water of the islands. Part of `worldgen::waterfalls` for Kani only.
//!
//! The way of a brook and the place of its fall are arbitrary here. What is proven holds
//! wherever they lie: no water or mist stands higher than the level of its brook, and a
//! fall ends in mist before the height of its feature ends.
use super::*;
use crate::worldgen::islands::proofs::any_isle;

/// Any hash at all.
fn any_hash(_: u64, _: i32, _: i32, _: i32) -> u64 {
    kani::any()
}

/// Any distance to the water, also none that is a number.
fn any_bank(_: &Brook, _: [i32; 2]) -> f64 {
    kani::any()
}

/// Any columns for the fall.
fn any_fall(_: &Isle, _: &Brook) -> [i32; 2] {
    [any_place(), any_place()]
}

/// Places far beyond those of any world.
fn any_place() -> i32 {
    let v = kani::any();
    kani::assume(v >= -2_000_000 && v <= 2_000_000);
    v
}

fn any_brook() -> Brook {
    Brook {
        from: kani::any(),
        toward: kani::any(),
        pond: kani::any(),
        width: kani::any(),
        level: any_place(),
        sway: kani::any(),
        hash: kani::any(),
    }
}

/// Include even arbitrary limb IDs. Water placement must be independent of them.
fn any_waterfall() -> Feature {
    let f = Feature {
        kind: KIND,
        block: kani::any(),
        accent: kani::any(),
        spacing: 24,
        density: 1.0,
        radius: kani::any(),
        height: kani::any(),
        salt: kani::any(),
        support_depth: 0,
        root: kani::any(),
        branch: kani::any(),
        hangs: false,
    };
    kani::assume(f.block > 0 && f.accent > 0);
    kani::assume(f.radius >= LEAST_RADIUS && f.radius <= 16);
    kani::assume(f.height >= 1 && f.height <= 64);
    f
}

#[kani::proof]
fn waterfalls_cannot_request_roots_or_branches() {
    let mut f = any_waterfall();
    f.support_depth = kani::any();
    assert!(f.valid_limbs() == (f.root == 0 && f.branch == 0));
    kani::cover!(f.valid_limbs(), "ordinary waterfall");
    kani::cover!(f.root > 0 && f.branch > 0, "both IDs given");
}

/// Any water along any brook. Its fall and its mist are each 0 to 64 blocks long, which
/// is more than `a_fall_ends_in_mist_within_its_height` leaves to them.
pub fn any_water() -> Water {
    let (length, mist): (i32, i32) = kani::any();
    kani::assume(length >= 0 && length <= 64 && mist >= 0 && mist <= 64);
    Water {
        brook: any_brook(),
        fall: [any_place(), any_place()],
        length,
        mist,
        hash: kani::any(),
    }
}

/// The water falls for one block at least, then comes mist, and both end before the
/// height of the feature does. So the box of the feature cuts nothing off, and a fall
/// of two blocks or more always ends in mist.
#[kani::proof]
#[kani::stub(noise::hash, any_hash)]
#[kani::stub(Isle::fall, any_fall)]
fn a_fall_ends_in_mist_within_its_height() {
    let f = any_waterfall();
    let water = Water::new(&any_isle(), any_brook(), &f, kani::any());
    assert!(water.length >= 1, "no falling water");
    assert!(water.mist >= 0, "less than no mist");
    assert!(water.length + water.mist <= f.height, "longer than its box");
    assert!(f.height < 2 || water.mist >= 1, "a fall without mist");
    kani::cover!(water.mist == 12, "the longest mist");
    kani::cover!(
        f.height > 1 && water.length + water.mist == f.height,
        "a fall as long as its box"
    );
    kani::cover!(f.height == 1, "the shortest fall");
}

/// Whatever a cell of a chunk or of a distant tile is given, it is one of the two blocks
/// of the feature, and it lies at the level of the brook or below.
#[kani::proof]
#[kani::stub(noise::hash, any_hash)]
#[kani::stub(Brook::bank, any_bank)]
fn water_never_stands_above_the_level_of_its_brook() {
    let (f, water) = (any_waterfall(), any_water());
    let p = [any_place(), any_place(), any_place()];
    let column = Column {
        height: any_place(),
        exposed: kani::any(),
        climate: [0.0; 6],
        land: kani::any(),
        sea: kani::any(),
        underworld: kani::any(),
        island: kani::any::<bool>().then(|| (any_place(), any_place())),
        skies: kani::any(),
        openings: vec![],
        sealed: vec![],
        trail: vec![],
        stand: None,
        profile: None,
        water: Default::default(),
        strata: None,
    };
    let cell: i32 = kani::any();
    kani::assume(cell >= 1 && cell <= 32);
    let block = water.block(&f, p, &column, cell);
    assert!(
        block == 0 || block == f.block || block == f.accent,
        "another block"
    );
    assert!(block == 0 || p[1] <= water.brook.level, "above its level");
    let island = column.island.is_some();
    kani::cover!(block == f.block && island, "water in a bed");
    kani::cover!(block == f.block && !island && cell == 16, "a fall far away");
    kani::cover!(block == f.accent && cell == 1, "mist");
}
