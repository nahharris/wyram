//! Layers around one axis, the cut that breaks them off and the rule for layers
//! in a distant column. Runs.lean has the rules for arbitrary numbers and lists.
//! Here we check the Rust decisions and what their callers hand over.
use super::*;

fn ball(block: u16, radius: f64) -> Placed {
    Placed {
        from: [0.5; 3],
        along: [0.0; 3],
        length_squared: 0.0,
        radius: [radius; 2],
        block,
        bounds: Bounds {
            low: [0.5 - radius; 3],
            high: [0.5 + radius; 3],
        },
    }
}

fn unexpected_loss(_: Wear, _: [i32; 3], _: f64) -> f64 {
    panic!("eroded an opening or an unworn solid")
}

fn cell_size() -> i32 {
    let cell = i32::from(kani::any::<u8>());
    kani::assume(matches!(cell, 2 | 4 | 8 | 16 | 32));
    cell
}

/// A cut or an unworn part. An inset moves the boundary in by exactly that much,
/// from the radius that is drawn. Past that radius nothing is left, not even the
/// middle. Without an inset this is `reaches`.
#[kani::proof]
#[kani::stub(Wear::depth, unexpected_loss)]
fn an_inset_moves_the_boundary_inward() {
    let block = kani::any::<u16>();
    let amount = if block == 0 { kani::any() } else { 0.0 };
    kani::assume((0.0..=1.0).contains(&amount));
    let wear = Wear {
        amount,
        seed: kani::any(),
    };
    let radius = kani::any::<u8>();
    let x = kani::any::<u8>();
    kani::assume(radius <= 40 && x <= 60);
    let cell = cell_size();
    let grow = if block > 0 && kani::any() {
        minimum_radius(cell)
    } else {
        0.0
    };
    let inset = if kani::any() { f64::from(cell) } else { 0.0 };
    let part = ball(block, f64::from(radius));
    let p = [i32::from(x), 0, 0];
    let hit = part.reaches_inside(p, grow, inset, wear);
    let drawn = f64::from(radius).max(grow) - inset;
    kani::cover!(inset > f64::from(radius).max(grow) && x == 0 && !hit);
    kani::cover!(inset > 0.0 && f64::from(x) == drawn && hit && x > 0);
    kani::cover!(inset == 0.0 && grow > f64::from(radius) && x == 11 && hit);
    kani::cover!(block == 0 && amount == 1.0 && inset > 0.0 && hit);
    assert!(hit == (f64::from(x) <= drawn), "wrong boundary");
    if inset == 0.0 {
        assert!(hit == part.reaches(p, grow, wear), "reaches changed");
    }
}

// A field for each seed, the same for every layer at one place. Pits of a
// quarter, a half and all the way: 0, 0.625, 2.5 and 10 blocks before the cap.
fn pit(seed: u64, _: super::super::super::Field, _: [f64; 3]) -> f64 {
    match seed % 4 {
        0 => 0.0,
        1 => 0.25,
        2 => 0.5,
        _ => 1.0,
    }
}

fn chip(_: u64, _: i32, _: i32, _: i32) -> u64 {
    0
}

fn worn() -> Wear {
    let step = kani::any::<u8>();
    kani::assume(step <= 8);
    Wear {
        seed: kani::any(),
        amount: f64::from(step) / 8.0,
    }
}

/// The loss comes off behind the inset. At radius four the cap is two.
#[kani::proof]
#[kani::stub(noise::sample, pit)]
#[kani::stub(noise::hash, chip)]
fn a_worn_part_loses_the_same_depth_behind_an_inset() {
    let wear = worn();
    kani::assume(wear.seed % 4 == 2);
    let x = kani::any::<u8>();
    kani::assume(x <= 20);
    let part = ball(7, 4.0);
    let hit = part.reaches_inside([i32::from(x), 0, 0], 0.0, 2.0, wear);
    let eighths = wear.amount * 8.0;
    kani::cover!(eighths == 4.0 && x == 1 && hit);
    kani::cover!(eighths == 8.0 && x == 0 && !hit);
    assert!(
        hit == (f64::from(x) * 4.0 + eighths <= 8.0 && eighths < 8.0),
        "wrong worn boundary behind the inset"
    );
}

/// Two layers around one middle, the inner one built later. At every amount of wear
/// and every depth of the field, the inner layer is left only where the outer one is.
/// A pit moves both in, and the outer one by no more than half of what lies between.
#[kani::proof]
#[kani::stub(noise::sample, pit)]
#[kani::stub(noise::hash, chip)]
fn a_worn_inner_layer_stays_inside_the_outer_one() {
    let (outer, inner) = (kani::any::<u8>(), kani::any::<u8>());
    kani::assume(1 <= inner && inner < outer && outer <= 8);
    let wear = worn();
    let x = kani::any::<u8>();
    kani::assume(x <= 10);
    let p = [i32::from(x), 0, 0];
    let within = ball(10, f64::from(inner)).reaches(p, 0.0, wear);
    let around = ball(9, f64::from(outer)).reaches(p, 0.0, wear);
    kani::cover!(within && wear.amount == 1.0 && wear.seed % 4 == 3 && outer == 8 && inner == 7);
    kani::cover!(!within && around && wear.amount == 1.0 && wear.seed % 4 == 3 && inner == 7);
    kani::cover!(!around && x < outer && wear.seed % 4 == 2);
    assert!(!within || around, "an inner layer outside the outer one");
}

/// An upright layer and the cut at its top, at exact coordinates. `cell` zero is a
/// chunk, where nothing is drawn wider. At the height of the break and above it,
/// whatever is drawn of the layer lies within a cut that is as wide as the drawing.
#[kani::proof]
#[kani::stub(Wear::depth, unexpected_loss)]
fn a_break_as_wide_as_the_drawing_takes_the_whole_end() {
    let (radius, wide) = (kani::any::<u8>(), kani::any::<u8>());
    let cell = i32::from(kani::any::<u8>());
    kani::assume(matches!(cell, 0 | 2 | 4 | 8 | 16 | 32));
    let grow = minimum_radius(cell);
    kani::assume(radius <= 20 && wide <= 24);
    kani::assume(f64::from(wide) >= f64::from(radius).max(grow));
    let bounds = Bounds {
        low: [0.0; 3],
        high: [0.0; 3],
    };
    let layer = Placed {
        from: [0.5, -7.5, 0.5],
        along: [0.0, 16.0, 0.0],
        length_squared: 256.0,
        radius: [f64::from(radius); 2],
        block: 7,
        bounds,
    };
    // It tapers to nothing over a short way down, as the builders write it.
    let cut = Placed {
        from: [0.5, 8.5, 0.5],
        along: [0.0, -0.0078125, 0.0],
        length_squared: 0.0078125 * 0.0078125,
        radius: [f64::from(wide), 0.0],
        block: 0,
        bounds,
    };
    let (x, z) = (i32::from(kani::any::<i8>()), i32::from(kani::any::<i8>()));
    let up = i32::from(kani::any::<u8>());
    kani::assume((-24..=24).contains(&x) && (-24..=24).contains(&z) && up <= 24);
    let p = [x, 8 + up, z];
    let wear = Wear {
        seed: kani::any(),
        amount: 0.0,
    };
    let drawn = layer.reaches(p, grow, wear);
    let taken = cut.reaches(p, 0.0, wear);
    kani::cover!(drawn && cell == 16 && radius == 5 && up == 9 && x == 6);
    kani::cover!(drawn && cell == 0 && up == 0 && x == -20);
    kani::cover!(!drawn && taken);
    assert!(!drawn || taken, "a dome above the break");
}

// The answers of both tests come in fields that the step does not read:
// along[2] for the block itself and radius[0] for whether it shows inside.
// The rest holds what the step has to hand over.
fn answers(part: &Placed, p: [i32; 3], thickness: f64, inset: f64, wear: Wear) -> bool {
    assert!(wear.seed == part.along[0].to_bits(), "wrong wear seed");
    assert!(
        wear.amount.to_bits() == part.along[1].to_bits(),
        "wrong wear amount"
    );
    assert!(p.map(f64::from) == part.from, "wrong world position");
    assert!(thickness == part.bounds.low[0], "wrong drawing radius");
    if inset == 0.0 {
        part.along[2] == 1.0
    } else {
        assert!(inset == part.bounds.high[0], "wrong inset");
        part.radius[0] == 1.0
    }
}

/// One arbitrary step of the writer of distant columns, over any earlier block.
/// The rule for layers never changes whether the cell is solid. It only keeps the
/// earlier block, and only where a later solid part of another block does not show.
/// A cut, a first layer and more of the same block go on as before.
#[kani::proof]
#[kani::stub(Placed::reaches_inside, answers)]
fn the_layer_step_changes_no_solid_cell() {
    let wear = Wear {
        seed: kani::any(),
        amount: kani::any(),
    };
    kani::assume((0.0..=1.0).contains(&wear.amount));
    let p @ [x, y, z] = [coordinate(), coordinate(), coordinate()];
    let cell = cell_size();
    let (hit, shows): (bool, bool) = (kani::any(), kani::any());
    let mut part = ball(kani::any(), 0.0);
    let grow = if part.block == 0 {
        0.0
    } else {
        minimum_radius(cell)
    };
    part.from = p.map(f64::from);
    part.along = [
        f64::from_bits(wear.seed),
        wear.amount,
        if hit { 1.0 } else { 0.0 },
    ];
    part.radius = [if shows { 1.0 } else { 0.0 }, 0.0];
    part.bounds.low[0] = grow;
    part.bounds.high[0] = f64::from(cell);
    let instance = Instance {
        parts: vec![part],
        realm: Realm::Surface,
        wear,
        bed: None,
        buried: kani::any(),
        planting: kani::any(),
    };
    let part = &instance.parts[0];
    let old = kani::any::<u16>();
    let plain = instance.column_block(part, [x, z], grow, y, old);
    let step = instance.column_step(part, [x, z], grow, cell, y, old);
    let layer = hit && old > 0 && part.block > 0 && part.block != old;
    kani::cover!(layer && shows && cell == 16);
    kani::cover!(layer && !shows && cell == 2);
    kani::cover!(hit && part.block == 0 && old > 0 && !shows);
    kani::cover!(hit && old == 0 && part.block > 0 && !shows);
    kani::cover!(hit && part.block == old && old > 0 && !shows);
    assert!(plain == if hit { part.block } else { old });
    assert!(
        (step > 0) == (plain > 0),
        "the rule for layers changed a solid cell"
    );
    assert!(step == if layer && !shows { old } else { plain });
}

/// Two unworn layers around one middle, seen in the plane through it. Where the inner
/// one shows in a distant cell, the samples of the four cells beside it are inside
/// the outer layer. So a cell with an open side keeps the block of the outer layer.
#[kani::proof]
#[kani::stub(Wear::depth, unexpected_loss)]
fn a_cell_that_shows_an_inner_layer_has_no_open_side() {
    let (outer, inner) = (kani::any::<u8>(), kani::any::<u8>());
    kani::assume(inner <= outer && outer <= 20);
    let cell = cell_size();
    let grow = minimum_radius(cell);
    let (x, z) = (i32::from(kani::any::<i8>()), i32::from(kani::any::<i8>()));
    kani::assume((-20..=20).contains(&x) && (-20..=20).contains(&z));
    let wear = Wear {
        seed: kani::any(),
        amount: 0.0,
    };
    let instance = Instance {
        parts: vec![ball(9, f64::from(outer)), ball(10, f64::from(inner))],
        realm: Realm::Surface,
        wear,
        bed: None,
        buried: kani::any(),
        planting: kani::any(),
    };
    let shows = instance.shows_inside(&instance.parts[1], [x, 0, z], grow, cell);
    let (dx, dz) = match kani::any::<u8>() % 4 {
        0 => (cell, 0),
        1 => (-cell, 0),
        2 => (0, cell),
        _ => (0, -cell),
    };
    let beside = instance.parts[0].reaches([x + dx, 0, z + dz], grow, wear);
    kani::cover!(shows && cell == 16 && x == 3 && z == -2 && dx == 16);
    kani::cover!(shows && cell == 2 && inner == outer && dz == -2 && !(x == 0 && z == 0));
    kani::cover!(!shows && !beside && x == 0 && z == 0 && inner > 0);
    assert!(!shows || beside, "an inner layer shows at the surface");
}
