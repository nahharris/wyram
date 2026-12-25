//! Induction over the writes to a plant. Each copy of a Tip denotes an
//! existing stem. No operation clears a bit, so a fork keeps both tips.
use super::*;
use crate::worldgen::{Generator, kelp, proofs::usual_generator};

fn between(low: i32, high: i32) -> i32 {
    let n = kani::any();
    kani::assume(low <= n && n <= high);
    n
}

fn feature() -> Feature {
    let f = Feature {
        kind: kelp::KIND,
        radius: between(1, 3),
        height: between(1, 64),
        spacing: between(4, 128),
        support_depth: 0,
        hangs: false,
        block: 1,
        accent: 2,
        branch: 0,
        root: 0,
        density: 1.0,
        salt: 1,
    };
    kani::assume(f.spacing > 2 * f.radius);
    f
}

/// Even unrelated bits and masks that no plant could have are allowed.
pub(crate) fn masks() -> Box<Plant> {
    Box::new(Plant {
        stems: kani::any(),
        blades: kani::any(),
    })
}

#[kani::proof]
fn a_plant_starts_on_the_floor_or_has_no_water() {
    let f = feature();
    let floor = between(-4096, 4095);
    let sea = between(-4096, 4095);
    let (plant, foot) = Plant::start(&f, floor + 1, sea);
    let i = between(0, 48) as usize;
    assert!(plant.blades[i] == 0);
    assert!(
        plant.stems[i] == u64::from(i == 24 && sea > floor),
        "missing or stray root"
    );
    assert!(foot.is_some() == (sea > floor));
    if let Some(tip) = foot {
        assert!(tip.at[0] == 0 && tip.at[1] == 0 && tip.y == 0);
        assert!(tip.room == (sea - floor).min(f.height) && tip.room >= 1);
        assert!(plant.block(&f, [0, 0, 0]) == f.block);
        kani::cover!(tip.room == 64, "full stalk");
        kani::cover!(tip.room == 1 && f.height <= 6, "shallow fan");
    }
    kani::cover!(sea <= floor, "dry ground");
}

fn point(radius: i32) -> Place {
    [between(-radius, radius), between(-radius, radius)]
}

// Observe one arbitrary mask word before and after a step. Decode the
// observed slot independently of index. This checks every other bit too.
fn expected(old: u64, i: usize, at: Place, y: i32, add: bool) -> u64 {
    let here = i as i32 % 7 - 3 == at[0] && i as i32 / 7 - 3 == at[1];
    if add && here { old | (1 << y) } else { old }
}

fn existing(f: &Feature, p: &Plant) -> Tip {
    let room = between(1, f.height);
    let tip = Tip {
        at: point(f.radius),
        y: between(0, room - 1),
        room,
    };
    kani::assume(p.block(f, [tip.at[0], tip.y, tip.at[1]]) == f.block);
    tip
}

#[kani::proof]
fn a_rise_keeps_the_old_stem_and_stops_at_the_surface() {
    let f = feature();
    let mut p = masks();
    let old = existing(&f, &p);
    let mut tip = old;
    let i = between(0, 48) as usize;
    let (s, b) = (p.stems[i], p.blades[i]);
    p.rise(&mut tip);
    let up = old.y + 1 < old.room;
    assert!(
        tip.y == old.y + i32::from(up) && tip.y < old.room,
        "stem left the water"
    );
    assert!(tip.at[0] == old.at[0] && tip.at[1] == old.at[1] && tip.room == old.room);
    assert!(
        p.stems[i] == expected(s, i, old.at, tip.y, up) && p.blades[i] == b,
        "rise skipped a stem or changed another block"
    );
    assert!(p.block(&f, [tip.at[0], tip.y, tip.at[1]]) == f.block);
    kani::cover!(old.y == 62 && up, "last bit");
    kani::cover!(!up && tip.y == 0, "only the root fits");
}

// One ground query at most. Use the same arbitrary answer for a fresh
// sample and a cached sample. No assumptions on surrounding slopes.
fn ground(g: &Generator, _: i32, _: i32) -> i32 {
    g.settings.sea_level
}

#[kani::proof]
#[kani::stub(Generator::ground_height, ground)]
fn bends_and_blades_share_a_face_and_stay_in_the_square() {
    let f = feature();
    let mut p = masks();
    let old = existing(&f, &p);
    let mut tip = old;
    // instances_where supplies the same grid origin for X and Z as in
    // the anchor addition. Allow every origin, even off-grid ones.
    let square = point(2_000_000);
    let local = [between(0, f.spacing - 1), between(0, f.spacing - 1)];
    let root = [square[0] + local[0], square[1] + local[1]];
    let base = between(-4096, 4095);
    let ground_y: i32 = kani::any();
    let mut g = usual_generator();
    g.settings.sea_level = ground_y;
    let mut bed = Bed {
        g: &g,
        f: &f,
        root,
        square,
        base,
        floor: [kani::any::<bool>().then_some(ground_y); SIDE * SIDE],
    };
    let in_grid = |at: Place| {
        (0..2).all(|j| {
            let v = local[j] + at[j];
            v >= 0 && v < f.spacing
        })
    };
    kani::assume(in_grid(old.at));
    let side = kani::any();
    let next = step(old.at, side);
    let distance = (next[0] - old.at[0]).abs() + (next[1] - old.at[1]).abs();
    assert!(distance == 1, "shoot lost a face");
    let inside = next[0].abs().max(next[1].abs()) <= f.radius && in_grid(next);
    assert!(bed.fits(next) == inside, "plant left its square or radius");
    let i = between(0, 48) as usize;
    let (s, b) = (p.stems[i], p.blades[i]);
    if kani::any() {
        let moved = p.bend(&mut bed, &mut tip, side);
        assert!(
            moved == (inside && ground_y < base + old.y),
            "ignored ridge or missed water"
        );
        let at = if moved { next } else { old.at };
        assert!(
            tip.at[0] == at[0] && tip.at[1] == at[1] && tip.y == old.y && tip.room == old.room,
            "bend lost its stem"
        );
        assert!(
            p.stems[i] == expected(s, i, next, old.y, moved) && p.blades[i] == b,
            "bend skipped a stem or changed another block"
        );
        assert!(p.block(&f, [tip.at[0], tip.y, tip.at[1]]) == f.block);
        kani::cover!(inside && !moved, "blocked by a ridge");
        kani::cover!(moved && old.y == 63, "bend at the surface");
    } else {
        p.blade(&bed, tip, side);
        assert!(
            p.blades[i] == expected(b, i, next, old.y, inside) && p.stems[i] == s,
            "blade lost its stem"
        );
        kani::cover!(inside && old.y == 63, "blade on the highest stem");
        kani::cover!(
            !in_grid(next) && root[0] < 0,
            "clipped at a negative square"
        );
    }
    std::mem::forget(g);
}

/// The draw of every entry is independent. A salt identifies its entry
/// uniquely in a validated biome. Use the index as that identity.
#[kani::proof]
#[kani::unwind(10)]
fn one_plant_claims_an_equal_grid() {
    let n = between(1, 8) as usize;
    let i = between(0, n as i32 - 1) as usize;
    let mut list: [Feature; 8] = std::array::from_fn(|j| Feature {
        salt: j as u64,
        kind: kani::any(),
        ..feature()
    });
    list[i].kind = kelp::KIND;
    let chosen: [bool; 8] = kani::any();
    let wins = kelp::wins(&list[..n], &list[i], |f| chosen[f.salt as usize]);
    let mut earlier = false;
    for j in 0..i {
        earlier |= list[j].kind == kelp::KIND && list[j].spacing == list[i].spacing && chosen[j];
    }
    assert!(
        wins == (chosen[i] && !earlier),
        "two plants could claim one square"
    );
    kani::cover!(i == 7 && wins, "last entry wins");
    kani::cover!(chosen[i] && !wins, "earlier plant wins");
}

/// Read any position in the declared box, with any overlap of shoots.
#[kani::proof]
fn the_sampler_keeps_stems_ahead_of_blades() {
    let f = feature();
    let p = masks();
    let [x, z] = point(f.radius);
    let y = between(0, f.height - 1);
    let i = (24 + x + z * 7) as usize;
    let stem = (p.stems[i] >> y) & 1 == 1;
    let blade = (p.blades[i] >> y) & 1 == 1;
    let id = p.block(&f, [x, y, z]);
    assert!((id == f.block) == stem && (id == f.accent) == (!stem && blade));
    assert!((id == 0) == (!stem && !blade));
    kani::cover!(stem && blade && y == 63, "overlap on the last bit");
}
