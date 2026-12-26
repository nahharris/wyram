//! The arithmetic and ordered fold for arbitrary lists are in Runs.lean.
//! Here we check the Rust decisions and the callers that supply their inputs.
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

// A cut or an unworn part must keep the authored boundary independently
// of what the field would say there. In particular no cut may sample it.
fn unexpected_loss(_: Wear, _: [i32; 3], _: f64) -> f64 {
    panic!("eroded an opening or an unworn solid")
}

#[kani::proof]
#[kani::stub(Wear::depth, unexpected_loss)]
fn cuts_and_unworn_parts_keep_their_boundary() {
    let block = kani::any::<u16>();
    let amount = if block == 0 { kani::any() } else { 0.0 };
    kani::assume((0.0..=1.0).contains(&amount));
    let wear = Wear {
        amount,
        seed: kani::any(),
    };
    let radius = kani::any::<u8>();
    let x = kani::any::<u8>();
    let part = ball(block, f64::from(radius));
    let hit = part.reaches([i32::from(x), 0, 0], 0.0, wear);
    kani::cover!(block == 0 && amount == 1.0 && x == radius && radius == 5);
    kani::cover!(block != 0 && x > radius);
    assert!(hit == (x <= radius), "boundary changed");
}

// A fixed field with pit 1/2, chip 0. At radius four the cap is two.
// Check the actual comparison at every discrete quarter-block of loss.
fn pit(_: u64, _: super::super::super::Field, _: [f64; 3]) -> f64 {
    0.5
}

fn chip(_: u64, _: i32, _: i32, _: i32) -> u64 {
    0
}

#[kani::proof]
#[kani::stub(noise::sample, pit)]
#[kani::stub(noise::hash, chip)]
fn deeper_pits_take_only_the_outer_shell() {
    let step = kani::any::<u8>();
    let x = kani::any::<u8>();
    kani::assume(step <= 8 && x <= 20);
    let wear = Wear {
        seed: kani::any(),
        amount: f64::from(step) / 8.0,
    };
    let part = ball(7, 4.0);
    let p = [i32::from(x), 0, 0];
    let hit = part.reaches(p, 0.0, wear);
    kani::cover!(step == 8 && x == 2 && hit);
    kani::cover!(step == 1 && x == 4 && !hit);
    assert!(hit == (x * 4 + step <= 16), "wrong worn boundary");
}

// Observe the exact inputs at the hit test. Unused geometry fields carry
// the expected seed, amount, world position and an arbitrary hit or miss.
// This check is about dispatch, independent of taper and noise arithmetic.
fn observe(part: &Placed, p: [i32; 3], _: f64, wear: Wear) -> bool {
    assert!(wear.seed == part.along[0].to_bits(), "wrong wear seed");
    assert!(
        wear.amount.to_bits() == part.along[1].to_bits(),
        "wrong wear amount"
    );
    assert!(p.map(f64::from) == part.from, "wrong world position");
    part.along[2] == 1.0
}

fn corner_bounds(p: [i32; 3]) -> Bounds {
    Bounds {
        low: p.map(f64::from),
        high: p.map(|v| f64::from(v) + 1.0),
    }
}

// The last point on every axis must still be included in the loop.
#[kani::proof]
fn the_last_block_has_one_visit() {
    let p = [coordinate(), coordinate(), coordinate()];
    let origin = p.map(|v| v - 15);
    let bounds = corner_bounds(p);
    assert!(bounds.touches(origin, p));
    assert!(bounds.in_chunk(origin) == ([15; 3], [15; 3]));
}

/// One arbitrary step of each writer, including overwriting with a cut.
/// The cell width may differ. The wear key may not. Runs.lean covers
/// repetition of the writes independently of the chosen query order.
#[kani::proof]
#[kani::unwind(26)]
#[kani::stub(Placed::reaches, observe)]
fn all_three_readers_use_the_same_wear_key() {
    let wear = Wear {
        seed: kani::any(),
        amount: kani::any(),
    };
    kani::assume((0.0..=1.0).contains(&wear.amount));
    let p @ [x, y, z] = [coordinate(), coordinate(), coordinate()];
    let cell = i32::from(kani::any::<u8>());
    kani::assume(matches!(cell, 2 | 4 | 8 | 16 | 32));
    let hit: bool = kani::any();
    let mut part = ball(kani::any(), 0.0);
    part.from = p.map(f64::from);
    part.along = [
        f64::from_bits(wear.seed),
        wear.amount,
        if hit { 1.0 } else { 0.0 },
    ];
    let instance = Instance {
        parts: vec![part],
        realm: Realm::Surface,
        wear,
        bed: None,
        buried: kani::any(),
        planting: kani::any(),
    };
    let part = &instance.parts[0];
    let offset = kani::any::<[u8; 3]>().map(|v| i32::from(v % 16));
    let origin = std::array::from_fn(|i| p[i] - offset[i]);
    let old = kani::any::<u16>();
    let grow = if part.block == 0 {
        0.0
    } else {
        minimum_radius(cell)
    };
    assert!(instance.block(p) == if hit { part.block } else { 0 });
    assert!(instance.chunk_hit(part, origin, offset) == hit);
    let column = instance.column_block(part, [x, z], grow, y, old);
    assert!(column == if hit { part.block } else { old });
    kani::cover!(hit && offset == [15; 3] && x < 0 && z > 0 && cell == 16 && wear.amount == 1.0);
    kani::cover!(hit && part.block == 0 && old != 0);
    kani::cover!(!hit && cell == 2);
}
