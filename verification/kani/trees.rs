//! One path at a time, before other trees, terrain or later structures obscure it.
//! The terrain queries may give each step a different biome, slope and set of openings.
use super::*;
use crate::worldgen::Column;
use std::cell::Cell;

/// For the plain and reach proofs. Both membership queries are stubbed there.
pub fn empty() -> Box<Tree> {
    Box::new(Tree {
        trunk: 7,
        crowns: vec![],
        branches: vec![],
        roots: vec![],
        walk: None,
    })
}

fn between(low: i32, high: i32) -> i32 {
    let v = kani::any();
    kani::assume(low <= v && v <= high);
    v
}

fn joined(a: &Span, b: &Span) -> bool {
    (a.at[0] - b.at[0]).abs() + (a.at[1] - b.at[1]).abs() == 1
        && a.high >= b.low
        && b.high >= a.low
        && b.low <= b.high
}

/// The same landing check as in Tree::roots, against an independent truth table.
/// Any one hole is enough to reject a landing, including just below the deepest tip.
#[kani::proof]
#[kani::unwind(8)]
fn a_landing_has_solid_footing() {
    let bed = Bed {
        ground: between(-2_000_000, 2_000_000),
        sea: between(-2_000_000, 2_000_000),
        same_land: kani::any(),
        exposed: kani::any(),
    };
    let previous = between(-63, 2);
    let support = between(2, 64);
    let holes: [bool; 6] = kani::any();
    let landing = if bed.accepts(previous, support) {
        bed.landing(|h| holes[(bed.ground - h) as usize])
    } else {
        None
    };
    let bad = bed.ground < previous - 2
        || bed.ground > previous + 2
        || bed.ground <= bed.sea
        || bed.exposed
        || !bed.same_land
        || bed.ground <= -support
        || bed.ground >= 3
        || holes != [false; 6];
    assert!(
        landing == if bad { None } else { Some(bed.ground) },
        "unsafe landing"
    );
    kani::cover!(landing.is_some(), "dry ground");
    kani::cover!(
        bed.accepts(previous, support) && holes == [false, false, false, false, false, true],
        "only the footing is missing"
    );
}

/// Each successful sample stands for a column checked down to five below ground
/// by a_landing_has_solid_footing. A missing one can occur at any step.
/// The path takes at most five steps. Comparing the two i32 coordinates
/// can also run an eight-byte memcmp, plus its loop exit.
#[kani::proof]
#[kani::unwind(10)]
fn a_root_stops_at_the_first_bad_landing_and_digs_in() {
    let support = between(2, 64);
    let reach = between(4, 16).min(REACH);
    let hash: u64 = kani::any();
    let mut refused = false;
    let mut top = -1;
    let (mut rise, mut drop) = (false, false);
    let (mut n, mut emitted) = (0, 0);
    let mut last = Span {
        at: [0, 0],
        low: 0,
        high: 7,
    };
    // Compare the emitted span to its accepted landing at an arbitrary index.
    // This needs only one pair even when all five landings are good.
    let index = between(1, 5);
    let (mut accepted, mut recorded) = (None, None);
    Tree::root(
        between(0, 3),
        hash,
        reach,
        support,
        |at, previous| {
            assert!(!refused, "continued past a bad landing");
            assert!(previous == top, "wrong slope");
            let bed = Bed {
                ground: between(-2_000_000, 2_000_000),
                sea: between(-2_000_000, 2_000_000),
                same_land: kani::any(),
                exposed: kani::any(),
            };
            if !bed.accepts(previous, support) || kani::any::<bool>() {
                refused = true;
                return None;
            }
            rise |= n > 0 && bed.ground == previous + 2;
            drop |= bed.ground == previous - 2;
            n += 1;
            top = bed.ground;
            if n == index {
                accepted = Some((at, top));
            }
            Some(top)
        },
        |span| {
            emitted += 1;
            assert!(joined(&last, &span), "root lost a face");
            assert!(span.high <= 3 && span.low >= -support);
            assert!(span.at[0].abs() + span.at[1].abs() == emitted);
            if emitted == index {
                recorded = Some((span.at, span.low, span.high));
            }
            last = span;
        },
    );
    assert!(emitted == n && n <= 5, "one span for each accepted landing");
    assert!(
        refused || n == 3 + (hash % (reach - 2) as u64) as i32,
        "stopped early"
    );
    if let Some((at, ground)) = accepted {
        let (place, low, high) = recorded.unwrap();
        assert!(at == place && high > ground, "missed a landing");
        if index < n {
            assert!(low == ground + 1);
        }
    }
    kani::cover!(refused && n == 0, "no path");
    kani::cover!(refused && n > 0, "refused after a good landing");
    kani::cover!(n == 5, "full reach");
    kani::cover!(rise && drop, "upward elbow and downhill step");
    if n > 0 {
        assert!(
            last.low < top && last.low - 1 >= top - 5,
            "tip above ground or without footing"
        );
        let depth = 1 + ((hash >> 10) % 4) as i32;
        kani::cover!(top - depth < -support, "clipped tip");
        assert!(
            last.low == (top - depth).max(-support),
            "wrong burial depth"
        );
    }
}

fn any_hash(_: u64, _: i32, _: i32, _: i32) -> u64 {
    kani::any()
}

/// Every branch index of every form. Hashes can disagree even for equal inputs.
/// At most 14 forward steps and 7 sideways. The actual maximum is smaller.
#[kani::proof]
#[kani::unwind(23)]
#[kani::stub(noise::hash, any_hash)]
fn a_branch_joins_its_trunk_to_its_own_tuft() {
    let f = Feature {
        kind: 0,
        block: 1,
        accent: 2,
        root: 3,
        branch: 4,
        radius: between(4, 16),
        height: between(10, 64),
        support_depth: between(2, 64),
        salt: 1,
        spacing: 24,
        density: 1.0,
        hangs: false,
    };
    let (form, _) = Form::new(&f, kani::any());
    assert!((3..=5).contains(&form.count) && form.trunk >= 7);
    let mut last = Span {
        at: [0, 0],
        low: 0,
        high: form.trunk,
    };
    let mut count = 0;
    let tuft = form.branch(between(0, form.count - 1), kani::any(), true, |span| {
        assert!(joined(&last, &span), "branch lost a face");
        count += 1;
        assert!(span.at[0].abs() + span.at[1].abs() == count);
        assert!(span.low >= 4 && span.high <= form.trunk);
        last = span;
    });
    let [x, z] = last.at;
    assert!(
        count > 0 && tuft.center == [x, last.high + 1, z],
        "missed own tuft"
    );
    assert!(tuft.width >= 1 && tuft.depth >= 1 && tuft.rise >= 1);
    assert!(x.abs() + tuft.width <= f.radius && z.abs() + tuft.depth <= f.radius);
    assert!(tuft.center[1] + tuft.rise < f.height);
    assert!(
        tuft.contains([x, last.high, z]) && tuft.contains(tuft.center),
        "bare tip"
    );
    kani::cover!(f.radius == 4 && f.height == 10, "smallest tree");
    kani::cover!(
        f.radius == 16 && f.height == 64 && count == 18,
        "longest branch"
    );
    kani::cover!(x < 0 && z > 0, "quarter turn");
    kani::cover!(x > 0 && z < 0, "reverse bend");
}

/// What the generator says about the one column that a landing asks for. Heights count
/// from the first log.
struct Ghost {
    /// The column, once it was asked for.
    at: Cell<Option<[i32; 2]>>,
    land: Cell<i32>,
    exposed: Cell<bool>,
    island: Cell<Option<(i32, i32)>>,
    same_land: Cell<bool>,
    level: Cell<Option<i32>>,
    /// A place that something opens. Others may be open too.
    open: Cell<i32>,
    /// Whether any place between two heights was found open.
    opened: Cell<bool>,
    /// Whether caves and halls were laid into the column before it was asked what is open.
    laid: Cell<bool>,
}
unsafe impl Sync for Ghost {}
static GHOST: Ghost = Ghost {
    at: Cell::new(None),
    land: Cell::new(0),
    exposed: Cell::new(false),
    island: Cell::new(None),
    same_land: Cell::new(false),
    level: Cell::new(None),
    open: Cell::new(0),
    opened: Cell::new(false),
    laid: Cell::new(false),
};

const BIOME: usize = 1;

/// Any ground, any island and any biomes. Each realm answers `Column::has` for itself, and
/// one answer is enough for it.
fn any_column(_: &Generator, x: i32, z: i32) -> Column {
    assert!(GHOST.at.get().is_none(), "asked twice");
    GHOST.at.set(Some([x, z]));
    let own = if GHOST.same_land.get() { BIOME } else { 0 };
    let island = GHOST.island.get();
    Column {
        height: GHOST.land.get(),
        exposed: GHOST.exposed.get(),
        climate: [0.0; 6],
        land: own,
        sea: None,
        underworld: None,
        island,
        skies: island.map(|_| own),
        openings: vec![],
        sealed: vec![],
        trail: vec![],
        stand: None,
        profile: None,
        water: Default::default(),
        strata: None,
    }
}

/// `Nearby::open` changes only what `opened` reads.
fn lay<'a>(_: &Nearby<'a>, at: [i32; 2], _: &mut Column)
where
    'a: 'a,
{
    assert!(GHOST.at.get() == Some(at), "caves of another column");
    GHOST.laid.set(true);
}

fn any_opening(_: &Generator, [x, y, z]: [i32; 3], _: i32, _: &Column) -> bool {
    assert!(GHOST.at.get() == Some([x, z]), "another column");
    assert!(GHOST.laid.get(), "asked before the caves were laid");
    let open = y == GHOST.open.get() || kani::any();
    GHOST.opened.set(GHOST.opened.get() || open);
    open
}

/// The water of the island in the same column, not of the one below the trunk.
fn known_level(_: &Generator, at: [i32; 2]) -> Option<i32> {
    assert!(GHOST.at.get() == Some(at), "the water of another column");
    GHOST.level.get()
}

/// The real question that `Tree::roots` asks about each column. On an island a root goes on
/// only where the island reaches five blocks below its top, and only above the water of that
/// island. `an_island_keeps_to_its_layer_and_rises_above_its_water` shows that every bed of a
/// brook lies below that water. `a_root_stops_at_the_first_bad_landing_and_digs_in` shows that
/// no span lies in another column, and that a tip ends at most four blocks below the top.
/// So a block of the island stays below every root.
#[kani::proof]
#[kani::unwind(10)]
#[kani::stub(Generator::column, any_column)]
#[kani::stub(Nearby::open, lay)]
#[kani::stub(Generator::opened, any_opening)]
#[kani::stub(Generator::brook_level, known_level)]
fn a_root_on_an_island_stays_above_its_underside_and_out_of_its_brooks() {
    let mut g = super::super::proofs::any_generator(vec![]);
    let on_island: bool = kani::any();
    g.settings.biomes[BIOME].realm = if on_island {
        Realm::Skies
    } else {
        Realm::Surface
    };
    let height = || between(-1_000_000, 1_000_000);
    let island = kani::any::<bool>().then(|| (height(), height()));
    GHOST.at.set(None);
    GHOST.land.set(height());
    GHOST.exposed.set(kani::any());
    GHOST.island.set(island);
    GHOST.same_land.set(kani::any());
    GHOST.level.set(kani::any::<bool>().then(height));
    GHOST.open.set(kani::any());
    GHOST.opened.set(false);
    GHOST.laid.set(false);
    let anchor = [height(), height(), height()];
    let at = [between(-REACH, REACH), between(-REACH, REACH)];
    let (previous, support) = (between(-63, 2), between(2, 64));
    let nearby = Nearby::new(&g, [0; 3], [0; 3]);
    let plot = Plot {
        g: &g,
        nearby: &nearby,
        anchor,
        support,
        biome: BIOME,
    };
    let landing = plot.landing(at, previous);
    assert!(
        GHOST.at.get() == Some([anchor[0] + at[0], anchor[2] + at[1]]),
        "looked at another column"
    );
    if let Some(ground) = landing {
        let top = anchor[1] + ground;
        assert!(GHOST.same_land.get(), "another biome");
        assert!(!GHOST.opened.get(), "over a cave");
        assert!(
            !(top - 5..=top).contains(&GHOST.open.get()),
            "an open place was not seen"
        );
        assert!((ground - previous).abs() <= 2 && ground > -support);
        if on_island {
            let (bottom, island_top) = island.expect("a root beside the island");
            assert!(top == island_top, "not on the top of the island");
            assert!(bottom <= top - 5, "a root may come out below the island");
            let level = GHOST.level.get();
            assert!(
                level.is_some_and(|level| top > level),
                "a root in the bed of a brook"
            );
            kani::cover!(bottom == top - 5, "the thinnest island that holds a root");
            kani::cover!(level == Some(top - 1), "the lowest bank");
        } else {
            assert!(top == GHOST.land.get(), "not on the ground");
            assert!(top > g.settings.sea_level && !GHOST.exposed.get());
            assert!(top - 5 >= g.bounds().0, "below the world");
            kani::cover!(island.is_some(), "a tree on land, below an island");
        }
    }
    let ground = island.map_or(0, |(_, top)| top) - anchor[1];
    kani::cover!(
        on_island
            && landing.is_none()
            && !GHOST.opened.get()
            && GHOST.laid.get()
            && island.is_some_and(|(bottom, top)| bottom == top - 4),
        "refused only because the island is too thin"
    );
    kani::cover!(
        on_island
            && landing.is_none()
            && GHOST.same_land.get()
            && ground == previous
            && ground < 3
            && ground > -support
            && GHOST.level.get() == island.map(|(_, top)| top),
        "refused because of the water"
    );
    std::mem::forget(nearby);
    std::mem::forget(g);
}
