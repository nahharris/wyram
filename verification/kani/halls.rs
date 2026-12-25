//! The beds of remains and the halls around them. Part of `halls` for Kani only.
//!
//! `Halls.lean` shows how far the corners of a bed lie from its anchor, whichever way the
//! structure is turned. Here is the rest: the rounding to whole blocks, the heights, and what
//! `lay` does to a column that already has openings and sealed heights of any kind.
use super::*;
use crate::worldgen::{Biome, Settings};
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

/// Heights in any order, or none.
fn any_range() -> Option<[i32; 2]> {
    kani::any::<bool>().then(|| [any_height(), any_height()])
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

/// What the beds of a proof answer, found by the number that `marked_bed` gave them.
struct Answers {
    kept: Cell<[Option<[i32; 2]>; 3]>,
    hall: Cell<[Option<[i32; 2]>; 3]>,
    /// How far a corner of a bed may lie from the middle of the anchor's block.
    far: Cell<f64>,
}
unsafe impl Sync for Answers {}
static ANSWERS: Answers = Answers {
    kept: Cell::new([None; 3]),
    hall: Cell::new([None; 3]),
    far: Cell::new(0.0),
};

/// A bed that is known by its number only. `known_kept` and `known_hall` answer for it.
fn marked_bed(number: i32) -> Bed {
    Bed {
        origin: [0.0; 2],
        turn: [1.0, 0.0],
        low: [0.0; 2],
        high: [0.0; 2],
        base: number,
        ground: 0,
        top: 0,
        lying: Lying::Open,
        vault: None,
        min: [0; 3],
        max: [0; 3],
    }
}

fn known_kept(bed: &Bed, _: &Generator, _: [i32; 2]) -> Option<[i32; 2]> {
    ANSWERS.kept.get()[bed.base as usize]
}

fn known_hall(bed: &Bed, _: &Generator, _: [i32; 2], _: &Column) -> Option<[i32; 2]> {
    ANSWERS.hall.get()[bed.base as usize]
}

/// Any bed at all, for proofs elsewhere that must not depend on it.
pub fn any_bed() -> Bed {
    Bed {
        origin: kani::any(),
        turn: kani::any(),
        low: kani::any(),
        high: kani::any(),
        base: kani::any(),
        ground: kani::any(),
        top: kani::any(),
        lying: any_lying(),
        vault: None,
        min: kani::any(),
        max: kani::any(),
    }
}

fn any_lying() -> Lying {
    match between(0, 2) {
        0 => Lying::Open,
        1 => Lying::Partly,
        _ => Lying::Buried,
    }
}

/// Any hall that the settings accept, see `Hall::valid`. The chances are drawn elsewhere.
fn any_hall() -> Hall {
    let hall = Hall {
        open: 0.0,
        partly: 0.0,
        margin: [between(4, Hall::MOST), between(4, Hall::MOST)],
        headroom: [between(4, Hall::MOST), between(4, Hall::MOST)],
    };
    kani::assume(hall.margin[0] <= hall.margin[1] && hall.headroom[0] <= hall.headroom[1]);
    hall
}

fn any_hash(_: u64, _: i32, _: i32, _: i32) -> u64 {
    kani::any()
}

fn any_unit(_: u64) -> f64 {
    real(0.0, 1.0)
}

/// The heights that a structure was laid out with.
struct Heights {
    base: i32,
    bottom: i32,
    top: i32,
}

/// The bed of a structure that is sixteen blocks wide, lies around the column 0, 0 and is
/// not turned. Its heights are arbitrary: it may reach 2048 blocks above and below its
/// anchor. Neither the place nor the heading changes a height.
fn level_bed(lying: Lying) -> (Bed, Heights) {
    let base = between(-100_000, 100_000);
    let bottom = between(base - 2048, base + 2048);
    let top = between(bottom, base + 2048);
    let bed = Bed::new(
        &any_hall(),
        Laid {
            anchor: [0, base, 0],
            turn: [1.0, 0.0],
            low: [-8.0; 2],
            high: [8.0; 2],
            bottom,
            top,
            lying,
            hash: kani::any(),
        },
    );
    (bed, Heights { base, bottom, top })
}

/// Any distance from the middle of the hall, if there is a hall.
fn any_away(bed: &Bed, _: &Generator, _: [i32; 2]) -> Option<f64> {
    bed.vault.map(|_| real(0.0, 1e6))
}

/// `a_room_stays_within_its_height` in the proofs of `caverns` shows that a room is one of
/// these, for rooms and halls up to 4096 blocks high.
fn known_room(_: &Generator, _: [i32; 2], away: f64, height: f64) -> Option<[f64; 2]> {
    assert!(
        height >= 6.0 && height <= 4096.0,
        "a hall beyond the proofs"
    );
    let room = [real(0.0, 4097.0), real(0.0, 4097.0)];
    kani::assume(room[1] <= height + 0.001);
    (away < 1.0 && kani::any()).then_some(room)
}

/// A bed keeps and opens nothing outside its box: not beside it, and not above it. Below
/// every part of the structure it keeps rock that is at least a shell thick, from below the
/// lowest part up to the floor. Around a buried structure it keeps all rock from there to a
/// shell above the highest part, and opens nothing. A hall begins on the floor and ends
/// below the roof of the underworld.
#[kani::proof]
#[kani::unwind(10)]
#[kani::stub(noise::hash, any_hash)]
#[kani::stub(noise::unit, any_unit)]
#[kani::stub(Bed::away, any_away)]
#[kani::stub(caverns::room, known_room)]
fn a_bed_keeps_and_opens_only_what_its_box_holds() {
    let g = world();
    let column = any_column(&g);
    let lying = any_lying();
    let (bed, heights) = level_bed(lying);
    let at = [between(-80, 80), between(-80, 80)];
    // The parts reach eight blocks, and a shell lies around them.
    let under = -12 <= at[0] && at[0] <= 12 && -12 <= at[1] && at[1] <= 12;

    let kept = bed.kept(&g, at);
    assert!(!under || kept.is_some(), "no ground below a part");
    if let Some([from, to]) = kept {
        assert!(bed.is_near(at), "rock is kept beside the box");
        assert!(
            from <= heights.base - SHELL && from <= heights.bottom - SHELL,
            "the ground is thinner than a shell"
        );
        if lying == Lying::Buried {
            assert!(under, "a buried structure keeps rock beside its shell");
            assert!(to == heights.top + SHELL, "no shell above a buried part");
        } else {
            assert!(to == heights.base - 1, "the ground ends below the floor");
        }
        assert!(to <= bed.max[1], "rock is kept above the box");
    }
    kani::cover!(
        lying == Lying::Buried && kept.is_some(),
        "rock around a buried structure"
    );
    kani::cover!(!under && kept.is_some(), "the floor of a hall");

    let hall = bed.opening(&g, at, &column);
    if let Some([low, high]) = hall {
        assert!(bed.is_near(at), "a hall opens beside the box");
        assert!(lying != Lying::Buried, "a buried structure has a hall");
        assert!(low >= heights.base, "a hall opens below its floor");
        assert!(high <= bed.max[1], "a hall opens above the box");
        assert!(
            column.underworld.is_some_and(|(roof, _)| high <= roof),
            "a hall opens above the roof"
        );
    }
    kani::cover!(
        hall.is_some_and(|[_, high]| high == bed.max[1]),
        "a hall as high as the box"
    );
    kani::cover!(
        lying == Lying::Partly && hall.is_some(),
        "a hall around one end"
    );
    std::mem::forget((g, column));
}

fn any_carved(_: &Generator, _: [i32; 3], _: i32) -> bool {
    kani::any()
}

/// Remains rest on ground that nothing opens. Whatever three beds keep in one column,
/// whatever rooms, passages and ramps opened there before, whatever the halls of the beds
/// ask for and whatever carvers open: no place in the kept rock is open.
#[kani::proof]
#[kani::unwind(9)]
#[kani::stub(Bed::kept, known_kept)]
#[kani::stub(Bed::opening, known_hall)]
#[kani::stub(Generator::carved, any_carved)]
fn remains_rest_on_ground_that_nothing_opens() {
    let g = world();
    let mut column = any_column(&g);
    let any = || [any_height(), any_height()];
    column.openings = vec![any(), any(), any()];
    column.sealed = vec![any(), any()];
    ANSWERS.kept.set([any_range(), any_range(), any_range()]);
    ANSWERS.hall.set([any_range(), any_range(), any_range()]);
    let beds = vec![marked_bed(0), marked_bed(1), marked_bed(2)];
    lay(&g, &beds, [0; 2], &mut column);

    let i: usize = kani::any();
    kani::assume(i < 3);
    if let Some([from, to]) = ANSWERS.kept.get()[i] {
        let p: [i32; 3] = kani::any();
        kani::assume(from <= p[1] && p[1] <= to);
        kani::cover!(column.openings.len() > 3, "a hall beside the rooms");
        let mut openings = column.openings.iter();
        kani::cover!(
            openings.any(|[low, _]| *low == to + 1),
            "a room that ends on the ground"
        );
        assert!(
            column.opening(p[1]).is_none(),
            "an opening in the rock below remains"
        );
        assert!(column.is_sealed(p[1]), "the rock below remains is not kept");
        assert!(
            !g.opened(p, column.height, &column),
            "a carver opens the rock below remains"
        );
    }
    std::mem::forget((g, column, beds));
}

/// A hall opens nothing that must stay closed. Where a place is open after `lay` that was
/// closed before, a hall asked for it, and it lies above the lowest layer, below the lid of
/// low ground, not above the ground, below the roof and outside every sealed cavern and the
/// rock around it. `a_bed_keeps_and_opens_only_what_its_box_holds` shows that a hall asks
/// for nothing above the roof.
#[kani::proof]
#[kani::unwind(8)]
#[kani::stub(Bed::kept, known_kept)]
#[kani::stub(Bed::opening, known_hall)]
fn a_hall_opens_nothing_that_must_stay_closed() {
    let g = world();
    let mut column = any_column(&g);
    let any = || [any_height(), any_height()];
    let (rooms, shells) = ([any(), any()], [any(), any()]);
    column.openings = rooms.to_vec();
    column.sealed = shells.to_vec();
    let halls = [any_range(), any_range()];
    let roof = column.underworld.map(|(roof, _)| roof);
    kani::assume(
        halls
            .iter()
            .flatten()
            .all(|[_, high]| roof.is_some_and(|roof| *high <= roof)),
    );
    ANSWERS.hall.set([halls[0], halls[1], None]);
    ANSWERS.kept.set([any_range(), any_range(), None]);
    let beds = vec![marked_bed(0), marked_bed(1)];
    lay(&g, &beds, [0; 2], &mut column);

    let y = any_height();
    let holds = |[low, high]: [i32; 2]| low <= y && y <= high;
    let asked = |i: usize| halls[i].is_some_and(holds);
    let is_open = column.opening(y).is_some();
    kani::cover!(
        asked(0) && holds(shells[0]) && !is_open,
        "a sealed cavern stops a hall"
    );
    if is_open && !holds(rooms[0]) && !holds(rooms[1]) {
        kani::cover!(true, "a place that a hall opens");
        assert!(asked(0) || asked(1), "open where no hall asked for it");
        assert!(
            !holds(shells[0]) && !holds(shells[1]),
            "a hall opens a sealed cavern"
        );
        assert!(y > g.settings.min_y, "a hall opens the lowest layer");
        assert!(y <= column.height, "a hall opens the air above the ground");
        assert!(
            column.height >= g.settings.sea_level + 3 || y <= column.height - 8,
            "a hall opens the lid of low ground"
        );
        assert!(
            roof.is_some_and(|roof| y <= roof),
            "a hall opens above the roof"
        );
    }
    std::mem::forget((g, column, beds));
}

/// A chunk asks only for the beds whose box touches its own, see `structures::beds`. It
/// misses nothing by that: at every height of its box, a column in it has the same open
/// places, the same floors and the same kept rock as with a bed that was left out. The bed
/// that is left out is real. The other one may keep and open anything.
/// `a_bed_keeps_and_opens_only_what_its_box_holds` shows what is taken for granted here.
#[kani::proof]
#[kani::unwind(10)]
#[kani::stub(noise::hash, any_hash)]
#[kani::stub(noise::unit, any_unit)]
#[kani::stub(Bed::kept, known_kept)]
#[kani::stub(Bed::opening, known_hall)]
fn a_chunk_misses_nothing_that_a_bed_changes() {
    let g = world();
    let mut column = any_column(&g);
    let any = || [any_height(), any_height()];
    column.openings = vec![any(), any()];
    column.sealed = vec![any()];
    let (mut missed, _) = level_bed(any_lying());
    missed.base = 1;
    let at = [between(-100, 100), between(-100, 100)];
    // The box that the chunk looks in. The column lies in it.
    let (min, max): ([i32; 3], [i32; 3]) = kani::any();
    kani::assume((0..3).all(|i| -1_000_000 <= min[i] && min[i] <= max[i] && max[i] <= 1_000_000));
    kani::assume(min[0] <= at[0] && at[0] <= max[0] && min[2] <= at[1] && at[1] <= max[2]);
    kani::assume(!missed.touches(min, max));
    let in_box = |range: Option<[i32; 2]>| {
        range.is_none_or(|[_, high]| missed.is_near(at) && high <= missed.max[1])
    };
    let (kept, hall) = (any_range(), any_range());
    kani::assume(in_box(kept) && in_box(hall));
    ANSWERS.kept.set([any_range(), kept, None]);
    ANSWERS.hall.set([any_range(), hall, None]);

    let found = marked_bed(0);
    let all = if kani::any() {
        vec![found.clone(), missed]
    } else {
        vec![missed, found.clone()]
    };
    let mut whole = column.clone();
    lay(&g, &all, at, &mut whole);
    lay(&g, std::slice::from_ref(&found), at, &mut column);

    let y = between(min[1], max[1]);
    kani::cover!(kept.is_some(), "rock that is kept below the box");
    kani::cover!(hall.is_some(), "a hall below the box");
    kani::cover!(
        whole.openings.len() < column.openings.len(),
        "an opening that ends in the rock below the box"
    );
    assert!(
        whole.opening(y).is_some() == column.opening(y).is_some(),
        "a chunk misses what a bed opens or closes"
    );
    assert!(
        whole.is_floor(y) == column.is_floor(y),
        "a chunk misses the floor of an opening"
    );
    assert!(
        whole.is_sealed(y) == column.is_sealed(y),
        "a chunk misses rock that a bed keeps"
    );
    std::mem::forget((g, column, whole, all, found));
}

/// Any corner that `Halls.turned` allows.
fn known_corner(bed: &Bed, _: [f64; 2]) -> [f64; 2] {
    let far = ANSWERS.far.get();
    [
        bed.origin[0] + real(-far, far),
        bed.origin[1] + real(-far, far),
    ]
}

/// The box of a bed ends within `blocks` of its anchor, wherever the anchor lies and however
/// the corners are rounded to whole blocks. So `structures::beds`, which looks that far,
/// finds the anchor of every bed that touches a box. `Halls.lean` shows that no corner lies
/// further out than 1.415 times the reach of the parts with the shell and the widest margin.
/// `DIAGONAL` is a little more than that, which leaves room for the rounding of the floats.
#[kani::proof]
#[kani::unwind(10)]
#[kani::stub(noise::hash, any_hash)]
#[kani::stub(noise::unit, any_unit)]
#[kani::stub(Bed::world, known_corner)]
fn the_box_of_a_bed_ends_within_its_reach() {
    assert!(
        DIAGONAL >= 1.416,
        "the corners of a bed lie further out than its reach"
    );
    let far = real(0.0, 1024.0);
    ANSWERS.far.set(far);
    let anchor = [
        between(-30_000_000, 30_000_000),
        any_height(),
        between(-30_000_000, 30_000_000),
    ];
    let bed = Bed::new(
        &any_hall(),
        Laid {
            anchor,
            turn: [1.0, 0.0],
            low: [0.0; 2],
            high: [0.0; 2],
            bottom: anchor[1],
            top: anchor[1],
            lying: any_lying(),
            hash: kani::any(),
        },
    );
    let reach = blocks(far);
    assert!(
        anchor[0] - bed.min[0] <= reach && bed.max[0] - anchor[0] <= reach,
        "the box of a bed ends beyond its reach along X"
    );
    assert!(
        anchor[2] - bed.min[2] <= reach && bed.max[2] - anchor[2] <= reach,
        "the box of a bed ends beyond its reach along Z"
    );
    kani::cover!(bed.max[0] - anchor[0] == reach, "a corner at the very end");
    // What `structures::near` asks of an anchor.
    let (min, max): ([i32; 3], [i32; 3]) = kani::any();
    kani::assume((0..3).all(|i| -40_000_000 <= min[i] && max[i] <= 40_000_000));
    if bed.touches(min, max) {
        assert!(
            anchor[0] + reach >= min[0]
                && anchor[0] - reach <= max[0]
                && anchor[2] + reach >= min[2]
                && anchor[2] - reach <= max[2],
            "a chunk does not look far enough for a bed"
        );
    }
}
