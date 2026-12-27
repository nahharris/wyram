//! Which chunks are loaded, and how many rings of distant terrain surround them. The engine
//! decides the same in Elixir, and `verification/lean/Near.lean` proves it against the same
//! two rules.
#[path = "../../../native/crates/wyram_client/src/distant/place.rs"]
#[allow(dead_code)]
mod place;
#[path = "../../../native/crates/wyram_client/src/rings.rs"]
mod rings;

/// Chunk positions of all blocks with 32-bit coordinates.
const FARTHEST: i32 = 1 << 27;

/// `InBall` in Lean: x*x + y*y + z*z <= radius*radius, and the layer lies in the world.
#[kani::proof]
fn the_client_expects_the_ball() {
    let radius: i32 = kani::any();
    kani::assume((1..=16).contains(&radius));
    let [center, low, layer]: [i32; 3] = kani::any();
    for at in [center, low, layer] {
        kani::assume((-FARTHEST..FARTHEST).contains(&at));
    }
    let layers: i32 = kani::any();
    kani::assume((1..=128).contains(&layers));
    let high = low + layers - 1;
    // Stands for x*x + z*z of any column. Numbers that are no such sum are checked too.
    let across: i32 = kani::any();
    kani::assume(across >= 0);

    let y = i64::from(layer) - i64::from(center);
    let in_ball = i64::from(across) + y * y <= i64::from(radius * radius);
    let inside = in_ball && low <= layer && layer <= high;
    let loaded = place::loaded(true, across, radius, center, [low, high]);
    kani::cover!(inside && y == 16);
    kani::cover!(in_ball && !inside);
    assert!(loaded.contains(&layer) == inside, "another ball");
}

/// `Fewest` in Lean: the smallest number from 1 to 4 that reaches 22 chunks.
#[kani::proof]
#[kani::unwind(5)]
fn the_client_shows_the_fewest_rings_that_reach_far_enough() {
    let near: i32 = kani::any();
    kani::assume((2..=44).contains(&near));
    let count = rings::least_rings(near);
    assert!((1..=4).contains(&count), "impossible number");
    assert!(near * 2i32.pow(count.into()) >= 22, "too near");
    kani::cover!(near == 16 && count == 1);
    let fewer: u8 = kani::any();
    kani::assume((1..count).contains(&fewer));
    kani::cover!(count == 4);
    assert!(near * 2i32.pow(fewer.into()) < 22, "too many");
}

#[kani::proof]
#[kani::unwind(7)]
fn the_highest_ring_fits_the_view() {
    let near: i32 = kani::any();
    kani::assume((2..=44).contains(&near));
    let count = rings::most_rings(near);
    assert!((1..=5).contains(&count));
    assert!(near * 2i32.pow(count.into()) <= 352);
    kani::cover!(near == 11 && count == 5);
    let more: u8 = kani::any();
    kani::assume(more <= 5);
    assert!(more <= count || near * 2i32.pow(more.into()) > 352);
}

#[kani::proof]
#[kani::unwind(7)]
fn the_view_honours_every_wish_that_fits() {
    let loaded: i32 = kani::any();
    kani::assume((2..=16).contains(&loaded));
    let wish: Option<i32> = kani::any();
    let count: u8 = kani::any();
    let detail = rings::detail(loaded, wish);
    let wanted = wish.unwrap_or(loaded);
    assert!(detail == wanted.max(loaded).min(44), "wrong detail");
    let shown = rings::shown(detail, count);
    assert!((1..=5).contains(&shown));
    assert!(
        (22..=352).contains(&(detail << shown)),
        "outside view limits"
    );
    if shown < count && shown < 5 {
        assert!(detail << (shown + 1) > 352, "lost a ring");
    }
    if shown > count && shown > 1 {
        assert!(detail << (shown - 1) < 22, "added an unwanted ring");
    }
    kani::cover!(wish == Some(11) && loaded == 16 && shown == 4);
    kani::cover!(detail == 44 && shown == 3);
}

#[kani::proof]
fn only_the_old_default_moves_once() {
    let version: u32 = kani::any();
    let near: i32 = kani::any();
    let wish: Option<i32> = kani::any();
    let count: u8 = kani::any();
    let migrated = rings::upgraded_detail(version, near, wish, count);
    match (version, near, wish, count) {
        (0..=2, 11, None, 3) => assert!(migrated == Some(22), "old default stayed behind"),
        _ => assert!(migrated == wish, "changed a chosen view"),
    }
    assert!(rings::upgraded_detail(3, near, migrated, count) == migrated);
    kani::cover!(version == 2 && migrated != wish);
    kani::cover!(version == 3 && near == 11 && count == 3 && migrated.is_none());
}
