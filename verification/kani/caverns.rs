//! Rooms, passages, ramps and what they open. Part of `caverns` for Kani only.
//!
//! `Groups.lean` concludes from the reach of each part that rock lies between two groups.
use super::*;
use crate::worldgen::{Biome, Carver, Field, Settings, realms::Realms};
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
        drainage: Default::default(),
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
        stand: None,
        profile: None,
        water: Default::default(),
        strata: None,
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

/// `a_part_opens_only_what_is_kept_and_no_other_shell` and
/// `openings_hold_only_what_parts_open` show that a column gets nothing but such openings.
/// So whatever a part asks for, no opening touches the lowest layer or reaches above the
/// ground, and ground less than three blocks above the sea keeps eight blocks as a lid.
#[kani::proof]
#[kani::unwind(8)]
#[kani::stub(Generator::opens, any_carver_opens)]
fn what_is_kept_spares_the_lowest_layer_and_the_lid_near_the_sea() {
    let g = world();
    let mut column = any_column(&g);
    let (height, low_ground) = (column.height, column.height < g.settings.sea_level + 3);
    let asked: [i32; 2] = kani::any();
    if let Some([low, high]) = kept(&g, asked, &column) {
        assert!(asked[0] <= low && high <= asked[1], "more than asked for");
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

/// Comparing whole arrays would add a loop over their bytes.
fn is_same(a: [i32; 2], b: [i32; 2]) -> bool {
    a[0] == b[0] && a[1] == b[1]
}

/// What a part opens is what `kept` has left of what it asks for, and it meets no sealed
/// heights except its own. All of these are arbitrary.
#[kani::proof]
#[kani::unwind(9)]
#[kani::stub(Part::opening, numbered_opening)]
#[kani::stub(Part::sealed, known_sealed)]
#[kani::stub(kept, known_kept)]
fn a_part_opens_only_what_is_kept_and_no_other_shell() {
    let g = world();
    let mut column = any_column(&g);
    let shells: [[i32; 2]; 3] = kani::any();
    column.sealed = shells.to_vec();
    ANSWERS.asks.set(kani::any());
    ANSWERS.kept.set(kani::any());
    ANSWERS.sealed.set(kani::any());
    let found = opened_by(&marked_part(0), &g, [0; 2], &column);
    if let Some([low, high]) = found {
        let kept = ANSWERS.kept.get()[0].filter(|_| ANSWERS.asks.get()[0]);
        assert!(
            kept.is_some_and(|v| is_same(v, [low, high])),
            "an opening that is not kept"
        );
        let own = ANSWERS.sealed.get()[0];
        for shell in shells {
            if shell[0] <= high && low <= shell[1] {
                kani::cover!(true, "a sealed cavern");
                assert!(
                    own.is_some_and(|v| is_same(v, shell)),
                    "something else opens a sealed cavern"
                );
            }
        }
    }
    std::mem::forget((g, column));
}

fn known_part(part: &Part, _: &Generator, _: [i32; 2], _: &Column) -> Option<[i32; 2]> {
    ANSWERS.kept.get()[part.low[0] as usize]
}

/// The openings of a column are those of its parts, and nothing else.
#[kani::proof]
#[kani::unwind(8)]
#[kani::stub(opened_by, known_part)]
fn openings_hold_only_what_parts_open() {
    let g = world();
    let column = any_column(&g);
    ANSWERS.kept.set(kani::any());
    let parts = [marked_part(0), marked_part(1), marked_part(2)];
    let found = openings(&g, &parts, [0; 2], &column);
    kani::cover!(found.len() == 3, "all parts open something");
    let known = ANSWERS.kept.get();
    // Fixed positions, as unknown ones in a growing list keep the solver busy for minutes.
    for i in 0..3 {
        if let Some(opening) = found.get(i) {
            let is_it = |part: usize| known[part].is_some_and(|v| is_same(v, *opening));
            assert!(is_it(0) || is_it(1) || is_it(2), "an opening of no part");
        }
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
    if let Some([low, high]) = part.opening(&g, at, &column) {
        let sky = high == column.height;
        kani::cover!(sky && beyond > 40.0, "a wide chasm");
        kani::cover!(!sky, "a closed way");
        assert!(part.is_near(at), "outside its box");
        kani::cover!(high - low > 90, "the deepest chasm");
        assert!(high - low <= DEEPEST, "a chasm deeper than a box expects");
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

/// The search from above skips only places that are open, also where rooms, their floors,
/// sealed heights and carvers meet. `layers_change_only_at_their_borders` takes the floor
/// that it finds.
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
    column.sealed = vec![opening(), opening()];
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
        kani::cover!(
            lowest.is_some_and(|lowest| lowest < found)
                && column.sealed.iter().any(|[_, high]| found == high + 1),
            "a sealed cavern stops a rift"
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

/// Answers for the proof about the shell of a sealed cavern.
struct SealedGhost {
    /// The column of an open place, the distance of its middle and of the one beside it.
    at: Cell<[i32; 2]>,
    away: Cell<[f64; 2]>,
    /// How high the ground lies in the four columns around.
    ground: Cell<[i32; 4]>,
    /// What a room opens, counted from its lowest place.
    room: Cell<Option<[f64; 2]>>,
}
unsafe impl Sync for SealedGhost {}
static SEALED: SealedGhost = SealedGhost {
    at: Cell::new([0; 2]),
    away: Cell::new([0.0; 2]),
    ground: Cell::new([0; 4]),
    room: Cell::new(None),
};

fn any_carved(_: &Generator, _: [i32; 3], _: i32) -> bool {
    kani::any()
}

fn no_openings(_: &Generator, _: &[Part], _: [i32; 2], column: &Column) -> Vec<[i32; 2]> {
    let parts = ANSWERS.sealed.get();
    let known = parts.iter().flatten().count();
    assert!(column.sealed.len() == known, "openings know other shells");
    vec![]
}

/// A column knows the shell of every sealed cavern before it asks what is open, and before
/// a hall is laid there. A hall opens nothing in a column where it would meet a shell that
/// it is told of, as `a_hall_opens_nothing_that_must_stay_closed` in the proofs of `halls`
/// shows.
#[kani::proof]
#[kani::unwind(8)]
#[kani::stub(Part::sealed, known_sealed)]
#[kani::stub(openings, no_openings)]
#[kani::stub(crate::worldgen::halls::lay, counted_lay)]
fn a_column_knows_every_shell() {
    let g = world();
    ANSWERS.sealed.set(kani::any());
    let parts = vec![marked_part(0), marked_part(1), marked_part(2)];
    let nearby = Nearby {
        g: &g,
        min: [0; 3],
        max: [0; 3],
        shells: 0,
        found: OnceCell::from((parts, vec![], vec![])),
    };
    let mut column = any_column(&g);
    BEDS.shells.set(usize::MAX);
    nearby.open([0; 2], &mut column);
    assert!(
        BEDS.shells.get() == column.sealed.len(),
        "a hall is laid before the shells are known"
    );
    let i: usize = kani::any();
    kani::assume(i < 3);
    if let Some(shell) = ANSWERS.sealed.get()[i] {
        kani::cover!(column.sealed.len() == 3, "three shells");
        let mut sealed = column.sealed.iter();
        assert!(sealed.any(|v| is_same(*v, shell)), "a shell is forgotten");
    }
    std::mem::forget((nearby, column));
}

/// No passage opens more blocks above each other than a box expects. The height of an
/// opening does not depend on where a passage leads, so it leads along X.
#[kani::proof]
#[kani::unwind(8)]
#[kani::stub(flat_noise, any_flat_noise)]
#[kani::stub(arch, any_arch)]
#[kani::stub(is_buried, any_buried)]
fn no_passage_opens_more_than_a_box_expects() {
    let base = f64::from(between(-100_000, 100_000));
    let high = check_height(Kind::Passage {
        from: [0.0; 2],
        toward: [1.0, 0.0],
        length: 192.0,
        levels: [base, base + real(-128.0, 128.0)],
        level_ends: 64.0,
        bend: 0.0,
        half: real(3.5, 5.0),
    });
    kani::cover!(high > 8, "a high passage");
}

/// The same for rooms. `a_wide_way_down_is_open_to_the_sky` shows it for ways down, the
/// third kind.
#[kani::proof]
#[kani::unwind(8)]
#[kani::stub(flat_noise, any_flat_noise)]
#[kani::stub(room, any_opening_of_a_room)]
#[kani::stub(is_buried, any_buried)]
#[kani::stub(apart, known_distance)]
fn no_room_opens_more_than_a_box_expects() {
    GHOST.away.set(real(0.0, 1e6));
    let high = check_height(Kind::Room {
        middle: [0.0; 2],
        base: f64::from(between(-100_000, 100_000)),
        radius: 48.0,
        height: real(6.0, f64::from(highest_room(128))),
        sealed: kani::any(),
    });
    kani::cover!(high > 80, "a high room");
}

/// How many blocks above its lowest one a part opens in any column near it.
fn check_height(kind: Kind) -> i32 {
    let g = world();
    let column = any_column(&g);
    let part = Part {
        kind,
        low: [i32::MIN; 3],
        high: [i32::MAX; 3],
    };
    let at = [between(-64, 256), between(-8, 8)];
    let opening = part.opening(&g, at, &column);
    std::mem::forget((g, column));
    let Some([low, high]) = opening else {
        return 0;
    };
    assert!(high - low <= DEEPEST, "a cave is higher than a box expects");
    high - low
}

/// `a_room_stays_within_its_height` shows that it is one of these.
fn any_opening_of_a_room(_: &Generator, _: [i32; 2], away: f64, height: f64) -> Option<[f64; 2]> {
    let opening = [real(0.0, 100.0), real(0.0, 100.0)];
    kani::assume(opening[1] <= height + 0.001);
    (away < 1.0 && kani::any()).then_some(opening)
}

fn known_hall(_: &Generator) -> i32 {
    GHOST_HALL.0.get()
}
struct HallGhost(Cell<i32>);
unsafe impl Sync for HallGhost {}
static GHOST_HALL: HallGhost = HallGhost(Cell::new(0));

/// A box knows every sealed cavern that can close a place in it. An opening is lost as a
/// whole where it meets the rock around one. So take any opening that is no higher than the
/// highest hall or the deepest cave of the world, and holds any height of the box. If it
/// meets a sealed cavern anywhere, the box wants that cavern. So two boxes that hold the
/// same place give the same answer, however far one of them lies from the cavern.
/// `a_bed_keeps_and_opens_only_what_its_box_holds` in the proofs of `halls` shows that no
/// hall is higher, and the proofs about rooms, passages and ways down that no cave is.
#[kani::proof]
#[kani::unwind(8)]
#[kani::stub(structures::highest_hall, known_hall)]
fn a_box_knows_every_shell_that_closes_a_place_in_it() {
    let g = world();
    let hall = between(0, 4096);
    GHOST_HALL.0.set(hall);
    let min = [any_height(), any_height(), any_height()];
    let max = [any_height(), any_height(), any_height()];
    kani::assume((0..3).all(|i| min[i] <= max[i]));
    let nearby = Nearby::new(&g, min, max);

    let mut cavern = marked_part(0);
    if let Kind::Room { sealed, .. } = &mut cavern.kind {
        *sealed = true;
    }
    cavern.low = [any_height(), any_height(), any_height()];
    cavern.high = [any_height(), any_height(), any_height()];
    // A column that the box looks at, inside or beside the cavern.
    let at = [any_height(), any_height()];
    kani::assume(min[0] - 17 <= at[0] && at[0] <= max[0] + 17);
    kani::assume(min[2] - 17 <= at[1] && at[1] <= max[2] + 17);
    kani::assume(cavern.is_near(at));

    // Anything that reads the column for the box asks for a height like this one. Plants
    // look the furthest: 192 blocks up for a ceiling, 65 down for a floor.
    let y = any_height();
    kani::assume(min[1] - 256 <= y && y <= max[1] + 256);
    let [low, high] = [any_height(), any_height()];
    kani::assume(low <= y && y <= high && high - low <= hall.max(96));
    if cavern.low[1] <= high && cavern.high[1] >= low {
        kani::cover!(
            cavern.low[1] > max[1] + 256 + 300,
            "a cavern far above, at the other end of a high hall"
        );
        kani::cover!(cavern.high[1] < min[1] - 256 - 300, "a cavern far below");
        assert!(
            nearby.wants(&cavern),
            "a box does not know a sealed cavern that closes a place in it"
        );
    }
    std::mem::forget((nearby, cavern));
    std::mem::forget(g);
}

/// How many beds `halls::lay` was handed, and how many sealed heights the column had then.
struct Beds {
    beds: Cell<usize>,
    shells: Cell<usize>,
}
unsafe impl Sync for Beds {}
static BEDS: Beds = Beds {
    beds: Cell::new(0),
    shells: Cell::new(0),
};

fn counted_lay(_: &Generator, beds: &[halls::Bed], _: [i32; 2], column: &mut Column) {
    BEDS.beds.set(beds.len());
    BEDS.shells.set(column.sealed.len());
}

fn no_parts(_: &Generator, _: &[Part], _: [i32; 2], _: &mut Column) {}

/// A column knows every bed of remains near it, also where no room, passage or ramp is
/// near. Without it a chunk beside a hall would be made of plain rock.
#[kani::proof]
#[kani::unwind(8)]
#[kani::stub(open, no_parts)]
#[kani::stub(crate::worldgen::halls::lay, counted_lay)]
fn a_column_knows_every_bed() {
    let g = world();
    let parts = if kani::any() {
        vec![some_part()]
    } else {
        vec![]
    };
    let beds = vec![halls::proofs::any_bed(), halls::proofs::any_bed()];
    let nearby = Nearby {
        g: &g,
        min: [0; 3],
        max: [0; 3],
        shells: 0,
        found: OnceCell::from((parts, vec![], beds)),
    };
    let mut columns = vec![([0; 2], any_column(&g))];
    BEDS.beds.set(0);
    nearby.open_all(&mut columns);
    kani::cover!(nearby.parts().is_empty(), "no cave near the bed");
    assert!(
        BEDS.beds.get() == 2,
        "a column does not know the beds near it"
    );
    std::mem::forget((nearby, columns));
}

/// Where a sealed cavern or the rock around it lies, a place is open only if an opening of
/// the column holds it, whatever carvers open. This opening belongs to that very cavern, as
/// `a_part_opens_only_what_is_kept_and_no_other_shell` shows, and `a_column_knows_every_shell`
/// that no shell is missing.
#[kani::proof]
#[kani::unwind(8)]
#[kani::stub(Generator::carved, any_carved)]
fn nothing_but_an_opening_opens_a_shell() {
    let g = world();
    let mut column = any_column(&g);
    let any = || [any_height(), any_height()];
    column.openings = vec![any(), any(), any()];
    column.sealed = vec![any(), any(), any()];
    let p: [i32; 3] = kani::any();
    let i: usize = kani::any();
    kani::assume(i < 3);
    let holds = |[low, high]: [i32; 2]| low <= p[1] && p[1] <= high;
    if holds(column.sealed[i]) {
        let is_open = g.opened(p, column.height, &column);
        kani::cover!(is_open, "an open place in a sealed cavern");
        kani::cover!(!is_open, "rock around it");
        let opens = |i: usize| holds(column.openings[i]);
        assert!(
            !is_open || opens(0) || opens(1) || opens(2),
            "a carver opens a sealed cavern"
        );
    }
    std::mem::forget((g, column));
}

/// `beside` lies one block from the asked column, so its distance differs by one at most.
/// No distance is shorter than along one axis.
fn known_away(place: [f64; 2], _: [f64; 2]) -> f64 {
    let own = SEALED.at.get().map(|v| f64::from(v) + 0.5);
    SEALED.away.get()[usize::from(place != own)]
}

/// `a_room_stays_within_its_height` shows that it is one of these.
fn known_room(_: &Generator, _: [i32; 2], away: f64, _: f64) -> Option<[f64; 2]> {
    SEALED.room.get().filter(|_| away < 1.0)
}

fn known_ground(_: &Generator, x: i32, z: i32) -> i32 {
    let at = SEALED.at.get();
    let side = SIDES
        .iter()
        .position(|s| at[0] + s[0] == x && at[1] + s[1] == z);
    SEALED.ground.get()[side.expect("the ground elsewhere")]
}

const SIDES: [[i32; 2]; 4] = [[1, 0], [-1, 0], [0, 1], [0, -1]];

/// The same shell surrounds every open place of a sealed cavern: above, below and in all four
/// columns beside it. None of those places lies above the ground. So with the proof above, a
/// place beside it is open only if the cavern itself opens it.
#[kani::proof]
#[kani::unwind(6)]
#[kani::stub(room, known_room)]
#[kani::stub(apart, known_away)]
#[kani::stub(Generator::ground_height, known_ground)]
fn a_shell_surrounds_every_open_place_of_a_sealed_cavern() {
    let mut g = world();
    g.settings.realms.deepest_sea = between(-4096, -1);
    let deepest = g.settings.sea_level + g.settings.realms.deepest_sea;
    let mut column = any_column(&g);
    // `Generator::roof` keeps it far below the ground.
    column.underworld = Some((between(-1_000_000, column.height - 1), 0));
    // `the_sea_is_nowhere_deeper` shows the least height, `Top` cuts it to the world.
    let ground = [any_height(), any_height(), any_height(), any_height()];
    kani::assume(ground.iter().all(|y| *y >= deepest - 1));
    SEALED.ground.set(ground);

    let middle = [real(-1e6, 1e6), real(-1e6, 1e6)];
    let (radius, height) = (real(8.0, 60.0), real(6.0, 88.0));
    let base = f64::from(between(-4096, 4096));
    let part = Part::new(Kind::Room {
        middle,
        base,
        radius,
        height,
        sealed: true,
    });
    let at = [
        between(-1_000_000, 1_000_000),
        between(-1_000_000, 1_000_000),
    ];
    let side: usize = kani::any();
    kani::assume(side < 4);
    let beside = [at[0] + SIDES[side][0], at[1] + SIDES[side][1]];
    let away = [real(0.0, 1e7), real(0.0, 1e7)];
    kani::assume((away[0] - away[1]).abs() <= 1.0 + 1e-6);
    kani::assume((0..2).all(|i| {
        let along = |v: i32| (f64::from(v) + 0.5 - middle[i]).abs();
        along(at[i]) <= away[0] && along(beside[i]) <= away[1]
    }));
    SEALED.at.set(at);
    SEALED.away.set(away);
    let room = [real(0.0, 88.0), real(0.0, 88.1)];
    kani::assume(room[1] <= height + 0.001);
    SEALED.room.set(kani::any::<bool>().then_some(room));

    if let Some([low, high]) = part.opening(&g, at, &column) {
        kani::cover!(low < high, "an open place");
        let y = between(low, high);
        let shell = |range: Option<[i32; 2]>| {
            range.is_some_and(|[from, to]| from + SHELL <= y && y + SHELL <= to)
        };
        assert!(shell(part.sealed(at)), "too near the end of the shell");
        assert!(y < column.height, "open to the air above");
        assert!(part.is_near(beside), "the cavern is not known beside it");
        assert!(shell(part.sealed(beside)), "no shell beside it");
        kani::cover!(ground[side] == y + SHELL, "the ground lies close");
        assert!(ground[side] >= y, "open to a valley beside it");
    }
    std::mem::forget((g, column));
}

fn any_arch(_: f64) -> f64 {
    real(0.0, 1.0)
}

/// What `known_room` takes for granted, here and in the proofs of `halls`. A room is at most
/// 88 blocks high. A hall is as high as its structure with the headroom above it.
#[kani::proof]
#[kani::unwind(8)]
#[kani::stub(flat_noise, any_flat_noise)]
#[kani::stub(arch, any_arch)]
fn a_room_stays_within_its_height() {
    let g = world();
    let height = real(6.0, 4096.0);
    if let Some([low, high]) = room(&g, [0; 2], real(0.0, 1e6), height) {
        kani::cover!(low > 0.0, "a bank");
        assert!(low >= 0.0, "below its floor");
        assert!(high <= height + 0.001, "above its height");
    }
    std::mem::forget(g);
}

/// `Generator::ground` adds the sea level. Mesas only raise the ground.
#[kani::proof]
fn the_sea_is_nowhere_deeper() {
    let realms = Realms {
        deepest_sea: between(-4096, -1),
        highest_land: between(1, 4096),
        ..Realms::default()
    };
    let ground = realms.ground(real(-1e6, 1e6), real(-1e6, 1e6));
    kani::cover!(ground == realms.deepest_sea, "the deepest sea");
    assert!(ground >= realms.deepest_sea, "a deeper sea");
}

fn column_with_any_heights(g: &Generator, x: i32, z: i32) -> Column {
    assert!([x, z] == SEALED.at.get(), "another column");
    any_column(g)
}

/// A trail that is kept meets in a place that its own cavern opens.
#[kani::proof]
#[kani::unwind(9)]
#[kani::stub(Generator::column, column_with_any_heights)]
#[kani::stub(Part::opening, numbered_opening)]
#[kani::stub(Part::sealed, known_sealed)]
#[kani::stub(kept, known_kept)]
fn a_trail_leads_into_its_cavern() {
    let g = world();
    ANSWERS.asks.set(kani::any());
    ANSWERS.kept.set(kani::any());
    ANSWERS.sealed.set(kani::any());
    let hub = [real(-1e6, 1e6), real(-1e4, 1e4), real(-1e6, 1e6)];
    let end = hub.map(|v| v.floor() as i32);
    SEALED.at.set([end[0], end[2]]);
    let trail = Trail {
        hub,
        radius: 48.0,
        heights: [20.0; 2],
        reach: 60.0,
        block: 1,
        hash: 0,
    };
    if leads_inside(&g, &trail, &marked_part(0)) {
        kani::cover!(true, "a trail");
        let [low, high] = ANSWERS.kept.get()[0].unwrap();
        assert!(low <= end[1] && end[1] <= high, "it ends in rock");
    }
    std::mem::forget(g);
}
