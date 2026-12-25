//! Rooms, passages, ramps and what they open. Part of `caverns` for Kani only.
//!
//! `Groups.lean` concludes from the reach of each part that rock lies between two groups.
use super::*;
use crate::worldgen::{Biome, Carver, Field, Settings};
use std::cell::Cell;

fn between(low: i32, high: i32) -> i32 {
    let value = kani::any();
    kani::assume(low <= value && value <= high);
    value
}

fn real(low: f64, high: f64) -> f64 {
    let value: f64 = kani::any();
    kani::assume(low <= value && value <= high);
    value
}

/// Heights far beyond those that a column can have.
fn any_height() -> i32 {
    between(-1_000_000, 1_000_000)
}

fn world() -> Generator {
    let mut settings = Settings::default();
    // Nothing here reads them, and dropping them would keep the solver busy.
    std::mem::forget(std::mem::replace(&mut settings.biomes, Vec::<Biome>::new()));
    settings.min_y = between(-4096, 4095);
    settings.sea_level = between(-4096, 4095);
    Generator {
        seed: 0,
        settings,
        populations: vec![],
        realms: std::array::from_fn(|_| 0..0),
    }
}

/// `Generator::ground` keeps the ground at least four blocks above the lowest one.
fn any_column(g: &Generator) -> Column {
    let height = any_height();
    kani::assume(height >= g.settings.min_y + 4);
    Column {
        height,
        exposed: false,
        climate: [0.0; 6],
        land: 0,
        sea: None,
        underworld: kani::any::<bool>().then(|| (any_height(), 0)),
        island: None,
        skies: None,
        openings: vec![],
        sealed: vec![],
        trail: vec![],
    }
}

fn some_part() -> Part {
    Part {
        kind: Kind::Room {
            middle: [0.0; 2],
            base: 0.0,
            radius: 0.0,
            height: 0.0,
            sealed: false,
        },
        low: [0; 3],
        high: [0; 3],
    }
}

/// Carvers may open anything that `Generator::carver` lets them.
fn any_carver_opens(_: &Generator, _: &Carver, _: [i32; 3], _: i32) -> bool {
    kani::any()
}

/// `openings_hold_only_what_is_kept` shows that a column gets nothing but such openings.
/// So whatever a part asks for, no opening touches the lowest layer or reaches above the
/// ground, and ground less than three blocks above the sea keeps eight blocks as a lid.
#[kani::proof]
#[kani::unwind(8)]
#[kani::stub(Generator::opens, any_carver_opens)]
fn what_is_kept_spares_the_lowest_layer_and_the_lid_near_the_sea() {
    let g = world();
    let mut column = any_column(&g);
    let (height, low_ground) = (column.height, column.height < g.settings.sea_level + 3);
    if let Some([low, high]) = kept(&g, kani::any(), &column) {
        kani::cover!(low_ground, "low ground");
        kani::cover!(!low_ground && high == height, "open to the sky");
        assert!(low > g.settings.min_y, "the lowest layer is open");
        assert!(low <= high, "an empty opening");
        assert!(high <= height, "an opening above the ground");
        assert!(!low_ground || high <= height - 8, "low ground lost its lid");
        column.openings = vec![[low, high]];
        let lowest = [kani::any(), g.settings.min_y, kani::any()];
        assert!(!g.opened(lowest, height, &column), "a hole in the world");
    }
    std::mem::forget((g, column));
}

/// What three parts answer, found by the number that `marked_part` gave them.
struct Answers {
    /// Whether a part asks for an opening, and what is kept of it.
    asks: Cell<[bool; 3]>,
    kept: Cell<[Option<[i32; 2]>; 3]>,
    sealed: Cell<[Option<[i32; 2]>; 3]>,
}
unsafe impl Sync for Answers {}
static ANSWERS: Answers = Answers {
    asks: Cell::new([false; 3]),
    kept: Cell::new([None; 3]),
    sealed: Cell::new([None; 3]),
};

fn marked_part(number: i32) -> Part {
    Part {
        low: [number, 0, 0],
        ..some_part()
    }
}

/// The number of the part in place of heights, so that `known_kept` knows whose they are.
fn numbered_opening(part: &Part, _: &Generator, _: [i32; 2], _: &Column) -> Option<[i32; 2]> {
    let number = part.low[0];
    ANSWERS.asks.get()[number as usize].then_some([number; 2])
}

/// Anything at all, which is more than the real one keeps.
fn known_kept(_: &Generator, [number, _]: [i32; 2], _: &Column) -> Option<[i32; 2]> {
    ANSWERS.kept.get()[number as usize]
}

fn known_sealed(part: &Part, _: [i32; 2]) -> Option<[i32; 2]> {
    ANSWERS.sealed.get()[part.low[0] as usize]
}

/// Each opening of a column is what `kept` has left of what one of the parts asks for, also
/// where sealed caverns lie. The parts, what is kept and what is sealed are arbitrary.
#[kani::proof]
#[kani::unwind(9)]
#[kani::stub(Part::opening, numbered_opening)]
#[kani::stub(Part::sealed, known_sealed)]
#[kani::stub(kept, known_kept)]
fn openings_hold_only_what_is_kept() {
    let g = world();
    let mut column = any_column(&g);
    column.sealed = vec![kani::any(), kani::any()];
    ANSWERS.asks.set(kani::any());
    ANSWERS.kept.set(kani::any());
    ANSWERS.sealed.set(kani::any());
    let parts = [marked_part(0), marked_part(1), marked_part(2)];
    let found = openings(&g, &parts, [0; 2], &column);
    kani::cover!(found.len() == 3, "all parts open something");
    let i: usize = kani::any();
    if i < found.len() {
        let (asks, kept) = (ANSWERS.asks.get(), ANSWERS.kept.get());
        let left = |part: usize| asks[part] && kept[part] == Some(found[i]);
        assert!(left(0) || left(1) || left(2), "an opening that is not kept");
    }
    std::mem::forget((g, column, found));
}

struct Ghost {
    /// The middle of the site and of the next ones, and which of them share its group.
    middle: Cell<[f64; 2]>,
    next: Cell<[[f64; 2]; 2]>,
    same_group: Cell<[bool; 2]>,
    /// The next site that a distance was asked for last.
    toward: Cell<Option<usize>>,
    ring: Cell<f64>,
    /// How far a place lies from the middle of its cell.
    away: Cell<f64>,
    /// What carvers open: whether a place, and everything down to which height.
    carved: Cell<(i32, Option<i32>)>,
}
unsafe impl Sync for Ghost {}
static GHOST: Ghost = Ghost {
    middle: Cell::new([0.0; 2]),
    next: Cell::new([[0.0; 2]; 2]),
    same_group: Cell::new([false; 2]),
    toward: Cell::new(None),
    ring: Cell::new(0.0),
    away: Cell::new(0.0),
    carved: Cell::new((0, None)),
};

fn any_spacing() -> i32 {
    between(160, 256)
}

/// Any place that a middle can have, as worlds end at a million blocks. Along one axis it is
/// arbitrary, along the other 0. `Part::new` never mixes the two, and a solver that has to
/// find that out takes many minutes.
fn any_middle(axis: usize) -> [f64; 2] {
    let mut middle = [0.0; 2];
    middle[axis] = real(-2e6, 2e6);
    middle
}

/// The part lies less than the ring and ten blocks beyond the box around two places.
fn is_close(part: &Part, ends: [[f64; 2]; 2], ring: f64) -> bool {
    [0, 1].into_iter().all(|i| {
        let (least, most) = (ends[0][i].min(ends[1][i]), ends[0][i].max(ends[1][i]));
        f64::from(part.low[2 * i]) >= least - ring - 10.0
            && f64::from(part.high[2 * i]) <= most + ring + 10.0
    })
}

/// `Groups.Closed` in Lean for rooms.
#[kani::proof]
#[kani::unwind(4)]
fn a_room_stays_close_to_its_middle() {
    check_room(0);
    check_room(1);
}
fn check_room(axis: usize) {
    let (spacing, middle) = (any_spacing(), any_middle(axis));
    let part = Part::new(Kind::Room {
        middle,
        base: 0.0,
        // `Rooms::valid` allows no wider ones.
        radius: real(0.0, f64::from(widest_room(spacing))),
        height: 6.0,
        sealed: kani::any(),
    });
    let ring = f64::from(spacing) * RING;
    assert!(is_close(&part, [middle; 2], ring), "a room reaches too far");
}

/// `Groups.Closed` in Lean for ramps below the ground.
#[kani::proof]
#[kani::solver(kissat)]
#[kani::unwind(4)]
fn a_ramp_stays_close_to_its_middle() {
    check_ramp(0);
    check_ramp(1);
}
fn check_ramp(axis: usize) {
    let middle = any_middle(axis);
    let ring = f64::from(any_spacing()) * RING;
    let part = Part::new(Kind::Ramp {
        middle,
        ring,
        winding: any_winding(),
        base: 0.0,
        rise: 1.0,
        angles: [0.0, 1.0],
        end: 1.0,
        chasm: None,
    });
    assert!(is_close(&part, [middle; 2], ring), "a ramp reaches too far");
}

fn any_winding() -> Winding {
    Winding {
        quarter: between(0, 7),
        hand: if kani::any() { 1 } else { -1 },
    }
}

/// `Groups.Closed` in Lean for the ways between a room and its ramps.
#[kani::proof]
#[kani::unwind(4)]
fn a_way_to_a_ramp_stays_close_to_its_middle() {
    check_way(0);
    check_way(1);
}
fn check_way(axis: usize) {
    let middle = any_middle(axis);
    let ring = f64::from(any_spacing()) * RING;
    let toward = if kani::any() {
        any_winding().start()
    } else {
        quarter_turns([DIAGONAL, DIAGONAL], between(0, 3))
    };
    let part = Part::new(Kind::Passage {
        from: middle,
        toward,
        length: ring,
        levels: [0.0; 2],
        level_ends: 0.0,
        bend: 0.0,
        half: 4.0,
    });
    assert!(is_close(&part, [middle; 2], ring), "a way reaches too far");
}

/// `Groups.Closed` in Lean for passages between two rooms.
#[kani::proof]
#[kani::solver(kissat)]
#[kani::unwind(4)]
fn a_passage_stays_close_to_its_ends() {
    check_passage(0);
    check_passage(1);
}
fn check_passage(axis: usize) {
    let from = any_middle(axis);
    // Any length along the axis, as `Part::new` multiplies both.
    let toward = any_middle(axis);
    let part = Part::new(Kind::Passage {
        from,
        toward,
        length: 1.0,
        levels: [0.0; 2],
        level_ends: 60.0,
        bend: real(-7.0, 7.0),
        half: real(3.5, 5.0),
    });
    let to = [from[0] + toward[0], from[1] + toward[1]];
    // The narrowest ring.
    let ring = 160.0 * RING;
    assert!(
        is_close(&part, [from, to], ring),
        "a passage reaches too far"
    );
}

fn any_unit<'a>(_: &Plan<'a>, _: u64, _: i32, _: i32) -> f64
where
    'a: 'a,
{
    let value = real(0.0, 1.0);
    kani::assume(value < 1.0);
    value
}

fn some_levels<'a>(_: &Plan<'a>) -> i32
where
    'a: 'a,
{
    2
}

fn any_room<'a>(_: &Plan<'a>, _: &Site<'_>, _: i32) -> Option<Placed>
where
    'a: 'a,
{
    kani::any::<bool>().then(|| Placed {
        base: between(-4096, 4096),
        radius: real(8.0, 60.0),
        height: real(6.0, 88.0),
        sealed: kani::any(),
    })
}

fn some_winding<'a>(_: &Plan<'a>, _: &Site<'_>, _: i32) -> Winding
where
    'a: 'a,
{
    any_winding()
}

fn any_turns<'a>(_: &Plan<'a>, _: &Site<'_>, _: i32, _: f64) -> Option<(f64, f64)>
where
    'a: 'a,
{
    let quarters = between(1, 3);
    let end = match quarters {
        1 => 115.0,
        2 => 205.0,
        _ => 295.0,
    };
    kani::any::<bool>().then(|| (end / 180.0 * std::f64::consts::PI, 50.0))
}

/// `Plan::climb` takes less than 200 steps of a tenth.
fn any_entrance<'a>(_: &Plan<'a>, _: &Site<'_>, _: &Placed) -> Option<Entrance>
where
    'a: 'a,
{
    kani::any::<bool>().then(|| Entrance {
        winding: any_winding(),
        end: real(0.1, 20.0),
        ground: kani::any(),
    })
}

const LENGTH: f64 = 200.0;

/// The next sites lie 200 blocks away in this check.
fn known_length(a: [f64; 2], b: [f64; 2]) -> f64 {
    let next = GHOST.next.get();
    assert!(a == GHOST.middle.get(), "measured from another cell");
    assert!(b == next[0] || b == next[1], "measured to another cell");
    GHOST.toward.set(Some(usize::from(b == next[1])));
    LENGTH
}

fn close([a, b]: [f64; 2], [c, d]: [f64; 2]) -> bool {
    (a - c).abs() < 0.001 && (b - d).abs() < 0.001
}

/// What a site may bring: the kinds of parts whose reach the proofs above bound, all from
/// its own middle, and passages only to a cell of the same group.
fn checked_part(kind: Kind) -> Part {
    let (own, ring) = (GHOST.middle.get(), GHOST.ring.get());
    match &kind {
        Kind::Room { middle, .. } => assert!(*middle == own, "a room elsewhere"),
        Kind::Ramp {
            middle,
            ring: around,
            chasm,
            ..
        } => {
            assert!(*middle == own && *around == ring, "a ramp elsewhere");
            if let Some(Chasm { depth, wall }) = chasm {
                kani::cover!(true, "a way from the ground");
                assert!(*depth >= 32.0 && *depth <= 72.0, "another depth");
                assert!(*wall >= 2.2 && *wall <= 5.0, "other walls");
            }
        }
        Kind::Passage {
            from,
            toward,
            length,
            level_ends,
            bend,
            half,
            ..
        } => {
            assert!(*from == own, "a passage from elsewhere");
            let to = [from[0] + toward[0] * length, from[1] + toward[1] * length];
            if *level_ends == 0.0 {
                kani::cover!(true, "a way to a ramp");
                assert!(*length == ring && *bend == 0.0 && *half == 4.0);
                let known = |v: f64| [START[0], START[1], DIAGONAL].contains(&v.abs());
                assert!(known(toward[0]) && known(toward[1]), "another direction");
            } else {
                let next = GHOST.toward.get().unwrap();
                kani::cover!(next == 0, "a passage along X");
                kani::cover!(next == 1, "a passage along Z");
                assert!(GHOST.same_group.get()[next], "two groups are joined");
                assert!(close(to, GHOST.next.get()[next]), "it ends elsewhere");
                assert!(bend.abs() <= 7.0 && *half >= 3.5 && *half <= 5.0);
            }
        }
    }
    Part {
        kind,
        low: [0; 3],
        high: [0; 3],
    }
}

/// A site joins only cells of its own group, wherever the cells lie. Two levels stand for
/// all, as only the uppermost one differs from the others.
#[kani::proof]
#[kani::unwind(10)]
#[kani::stub(Plan::levels, some_levels)]
#[kani::stub(Plan::chance, any_unit)]
#[kani::stub(Plan::room, any_room)]
#[kani::stub(Plan::winding, some_winding)]
#[kani::stub(Plan::turns, any_turns)]
#[kani::stub(Plan::entrance, any_entrance)]
#[kani::stub(Part::new, checked_part)]
#[kani::stub(apart, known_length)]
#[kani::stub(noise::hash, any_hash)]
fn a_site_joins_only_cells_of_its_group() {
    let g = world();
    let rooms = Rooms {
        density: 1.0,
        radius: [8, 40],
        height: [6, 60],
        passages: real(0.0, 1.0),
        ramps: real(0.0, 1.0),
        entrances: real(0.0, 1.0),
        sealed: None,
    };
    let plan = Plan {
        g: &g,
        spacing: 192,
        level: 100,
        closed: real(0.0, 1.0),
        seed: 0,
    };
    GHOST.ring.set(plan.ring());
    let keys: [[i32; 2]; 3] = kani::any();
    let middles = [[96.0, 90.0], [296.0, 90.0], [96.0, 290.0]];
    let site = |i: usize| Site {
        key: keys[i],
        hash: 0,
        middle: middles[i],
        roof: 0,
        rooms: &rooms,
    };
    GHOST.middle.set(middles[0]);
    GHOST.next.set([middles[1], middles[2]]);
    // Two by two cells, on both sides of zero.
    let same = |i: usize| (0..2).all(|axis| keys[0][axis] >> 1 == keys[i][axis] >> 1);
    GHOST.same_group.set([same(1), same(2)]);
    let (own, x, z) = (site(0), site(1), site(2));
    let next = [
        kani::any::<bool>().then_some(&x),
        kani::any::<bool>().then_some(&z),
    ];
    // Nothing is kept, as `checked_part` has seen it.
    plan.add(
        &own,
        next,
        kani::any(),
        |_| false,
        (&mut vec![], &mut vec![]),
    );
    std::mem::forget(g);
}

fn any_hash(_: u64, _: i32, _: i32, _: i32) -> u64 {
    kani::any()
}

/// Give or take what `Noise.limits_hold` allows.
fn any_flat_noise(_: &Generator, _: f64, _: u32, _: u64, _: [i32; 2]) -> f64 {
    real(-1e-9, 1.0 + 1e-9)
}

fn known_distance(_: [f64; 2], _: [f64; 2]) -> f64 {
    GHOST.away.get()
}

fn any_angle(_: Winding, _: [f64; 2]) -> f64 {
    real(0.0, 7.0)
}

/// Only sealed rooms ask for it. Nothing here is about them, but the solver would still
/// compute the ground in four columns.
fn any_buried(_: &Generator, _: [i32; 2], _: i32) -> bool {
    kani::any()
}

/// A way from the ground, and a place at any distance from it. Its floor may lie at any
/// height, so nothing is lost if it does not rise.
fn any_way_down() -> (Part, f64) {
    let ring = f64::from(any_spacing()) * RING;
    let away = real(0.0, 1000.0);
    GHOST.away.set(away);
    let kind = Kind::Ramp {
        middle: [0.0; 2],
        ring,
        winding: any_winding(),
        base: real(-1e6, 1e6),
        rise: 0.0,
        angles: [real(0.0, 20.0), real(0.0, 20.0)],
        end: real(0.0, 20.0),
        chasm: Some(Chasm {
            depth: real(32.0, 72.0),
            wall: real(2.2, 5.0),
        }),
    };
    let part = Part {
        kind,
        low: kani::any(),
        high: kani::any(),
    };
    (part, away - ring)
}

/// A way from the ground is open to the sky, or as narrow as any ramp and below a lid.
/// Nothing opens outside the box of its part.
#[kani::proof]
#[kani::unwind(8)]
#[kani::stub(flat_noise, any_flat_noise)]
#[kani::stub(apart, known_distance)]
#[kani::stub(Winding::angle, any_angle)]
#[kani::stub(is_buried, any_buried)]
fn a_wide_way_down_is_open_to_the_sky() {
    let g = world();
    let column = any_column(&g);
    let (part, beyond) = any_way_down();
    let at = [any_height(), any_height()];
    if let Some([_, high]) = part.opening(&g, at, &column) {
        let sky = high == column.height;
        kani::cover!(sky && beyond > 40.0, "a wide chasm");
        kani::cover!(!sky, "a closed way");
        assert!(part.is_near(at), "outside its box");
        assert!(sky || beyond < 9.0, "a wide way below the ground");
        assert!(sky || high <= column.height - 8, "a way without a lid");
    }
    std::mem::forget((g, column));
}

/// `Groups.Chasm` in Lean: far from its ramp, a chasm is not deeper than a lid.
#[kani::proof]
#[kani::unwind(8)]
#[kani::stub(flat_noise, any_flat_noise)]
#[kani::stub(apart, known_distance)]
#[kani::stub(Winding::angle, any_angle)]
#[kani::stub(is_buried, any_buried)]
fn a_chasm_is_shallow_far_from_its_ramp() {
    let g = world();
    let column = any_column(&g);
    let (part, beyond) = any_way_down();
    kani::assume(beyond >= 44.0);
    if let Some([low, _]) = part.opening(&g, [0; 2], &column) {
        kani::cover!(low < column.height, "the edge of a chasm");
        assert!(low > column.height - 8, "a deep chasm far from its ramp");
    }
    std::mem::forget((g, column));
}

/// Rooms, passages and ramps between them all end with `below_roof`.
#[kani::proof]
#[kani::unwind(8)]
fn nothing_opens_above_the_roof() {
    let g = world();
    let column = any_column(&g);
    if let Some([low, high]) = below_roof(kani::any(), &column) {
        kani::cover!(low < high, "an opening");
        assert!(column.underworld.is_some_and(|(roof, _)| high <= roof));
    }
    std::mem::forget((g, column));
}

fn known_carver(g: &Generator, p: [i32; 3], _: i32) -> Option<&Carver> {
    let (y, lowest) = GHOST.carved.get();
    assert!(p[1] == y, "asked for another place");
    lowest.map(|_| &g.settings.carvers[0])
}

fn known_depth(_: &Carver, _: i32) -> i32 {
    GHOST.carved.get().1.unwrap()
}

/// What `rifts_open_everything_below` promises, and nothing else.
fn known_carved(_: &Generator, p: [i32; 3], _: i32) -> bool {
    let (y, lowest) = GHOST.carved.get();
    match lowest {
        Some(lowest) if lowest <= p[1] && p[1] <= y => true,
        None if p[1] == y => false,
        _ => kani::any(),
    }
}

/// The search from above skips only places that are open, also where rooms, their floors
/// and carvers meet. `layers_change_only_at_their_borders` takes the floor that it finds.
#[kani::proof]
#[kani::unwind(8)]
#[kani::stub(Generator::carver, known_carver)]
#[kani::stub(Carver::open_down_to, known_depth)]
#[kani::stub(Generator::carved, known_carved)]
fn the_search_skips_only_open_places() {
    let mut g = world();
    g.settings.carvers = vec![Carver {
        kind: 0,
        field: Field {
            scale: 48.0,
            octaves: 2,
            salt: 0,
        },
        threshold: 0.7,
        min_y: 0,
        max_y: 0,
        surface_buffer: 0,
    }];
    let mut column = any_column(&g);
    let opening = || [any_height(), any_height()];
    column.openings = vec![opening(), opening(), opening()];
    let p = [0, any_height(), 0];
    let lowest = kani::any::<bool>().then(|| between(-1_000_000, p[1]));
    GHOST.carved.set((p[1], lowest));
    let found = g.open_down_to(p, column.height, &column);
    let is_open = g.opened(p, column.height, &column);
    assert!(
        found.is_some() == is_open,
        "another answer than for a block"
    );
    if let Some(found) = found {
        kani::cover!(
            lowest.is_some_and(|lowest| lowest < found),
            "a floor stops a rift"
        );
        assert!(found <= p[1], "no progress");
        let below = [0, between(found, p[1]), 0];
        assert!(
            g.opened(below, column.height, &column),
            "a closed place is skipped"
        );
    }
    std::mem::forget((g, column));
}
