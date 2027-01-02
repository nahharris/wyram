//! The beds of remains and the halls around them. Part of `halls` for Kani only.
//!
//! `Halls.lean` shows how far the corners of a bed lie from its anchor, whichever way the
//! structure is turned. Here is the rest: the rounding to whole blocks, the heights, and what
//! `lay` does to a column that already has openings and sealed heights of any kind.
//!
//! The solver cannot hold `lay` with many beds, rooms and sealed caverns at once. So each
//! step of it is shown alone for more of them, and `lay` as a whole for a column with one
//! room, one sealed cavern and two beds.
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

/// What the beds of a proof answer, found by the number that `marked_bed` gave them.
struct Answers {
    kept: Cell<[Option<[i32; 2]>; 3]>,
    hall: Cell<[Option<[i32; 2]>; 3]>,
}
unsafe impl Sync for Answers {}
static ANSWERS: Answers = Answers {
    kept: Cell::new([None; 3]),
    hall: Cell::new([None; 3]),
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
    /// How high a hall can be, for `Structure::rise` as it follows from the top.
    highest: i32,
}

/// The bed of a structure that is sixteen blocks wide, lies around the column 0, 0 and is
/// not turned. Its heights are arbitrary: it may reach 2048 blocks above and below its
/// anchor. Neither the place nor the heading changes a height.
fn level_bed(lying: Lying) -> (Bed, Heights) {
    let base = between(-100_000, 100_000);
    let bottom = between(base - 2048, base + 2048);
    let top = between(bottom, base + 2048);
    let hall = any_hall();
    // The form that stands there need not be the highest one, nor of the largest size.
    let rise = between(top - base, 2048);
    let highest = highest(rise, &hall);
    let bed = Bed::new(
        &hall,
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
    let heights = Heights {
        base,
        bottom,
        top,
        highest,
    };
    (bed, heights)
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
/// below the roof of the underworld. It is never higher than `highest` says, which boxes
/// rely on to know sealed caverns at its other end.
///
/// The box has no lower end, because an opening that begins far below ends on the kept
/// rock. So a chunk finds every bed that keeps or opens anything in one of its columns,
/// unless the whole box of the chunk lies above the box of the bed.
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
        assert!(from <= to, "the ground of a bed is upside down");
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
        assert!(low <= high, "a hall is upside down");
        assert!(lying != Lying::Buried, "a buried structure has a hall");
        assert!(low >= heights.base, "a hall opens below its floor");
        assert!(high <= bed.max[1], "a hall opens above the box");
        assert!(
            high - low <= heights.highest,
            "a hall is higher than the world expects"
        );
        kani::cover!(high - low > 1000, "a high hall");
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

    // The box that a chunk looks in. It holds the column.
    let (min, max): ([i32; 3], [i32; 3]) = kani::any();
    kani::assume(min[0] <= at[0] && at[0] <= max[0] && min[2] <= at[1] && at[1] <= max[2]);
    kani::assume(min[1] <= max[1]);
    if (kept.is_some() || hall.is_some()) && min[1] <= bed.max[1] {
        kani::cover!(max[1] < bed.ground, "a chunk below the ground of a bed");
        assert!(
            bed.touches(min, max),
            "a chunk does not find a bed that changes its heights"
        );
    }
    std::mem::forget((g, column));
}

fn any_carved(_: &Generator, _: [i32; 3], _: i32) -> bool {
    kani::any()
}

/// Heights in their order.
fn any_span() -> [i32; 2] {
    let span = [any_height(), any_height()];
    kani::assume(span[0] <= span[1]);
    span
}

/// Whether two openings are the same, without the loop that `==` runs over their bytes.
fn same(a: Option<[i32; 2]>, b: Option<[i32; 2]>) -> bool {
    match (a, b) {
        (Some(a), Some(b)) => a[0] == b[0] && a[1] == b[1],
        (None, None) => true,
        _ => false,
    }
}

/// A list with room for all that `lay` adds, so that the solver need not move it.
fn roomy(first: [i32; 2]) -> Vec<[i32; 2]> {
    let mut all = Vec::with_capacity(4);
    all.push(first);
    all
}

/// An opening ends on the rock that beds keep. Whatever three beds keep in one column, what
/// is left of an opening meets none of that rock. It keeps its top and only loses places at
/// its lower end. An opening that meets no kept rock stays as it is, and only one that meets
/// kept rock is lost.
#[kani::proof]
#[kani::unwind(5)]
fn an_opening_ends_on_the_rock_that_beds_keep() {
    let opening = any_span();
    let kept = [any_span(), any_span(), any_span()];
    let meets = |[low, high]: [i32; 2], [from, to]: [i32; 2]| low <= to && high >= from;
    let met = [
        meets(opening, kept[0]),
        meets(opening, kept[1]),
        meets(opening, kept[2]),
    ];
    let left = ends_on(opening, &kept);
    match left {
        Some(left) => {
            assert!(left[1] == opening[1], "an opening changes at its top");
            assert!(
                opening[0] <= left[0] && left[0] <= left[1],
                "an opening grows downward or turns over"
            );
            assert!(
                !meets(left, kept[0]) && !meets(left, kept[1]) && !meets(left, kept[2]),
                "an opening reaches into the rock below remains"
            );
        }
        None => assert!(
            met[0] || met[1] || met[2],
            "an opening is lost that meets no kept rock"
        ),
    }
    if !(met[0] || met[1] || met[2]) {
        assert!(
            same(left, Some(opening)),
            "an opening changes that meets no kept rock"
        );
    }
    kani::cover!(left.is_none(), "an opening that ends in the ground");
    kani::cover!(
        met[0] && met[1] && kept[0][1] < kept[1][1] && left.is_some(),
        "an opening above the ground of two beds"
    );
    kani::cover!(
        met[0] && met[1] && kept[0][1] > kept[1][1] && left.is_some(),
        "an opening above the ground of two beds, the higher one first"
    );
}

/// Remains rest on ground that nothing opens. This runs the real `lay`, `hall`, `ends_on`
/// and `caverns::kept` for a column with a room and a sealed cavern of any kind, and two
/// beds that keep and ask for anything. No place in the rock that a bed keeps is open
/// afterwards, whatever carvers open: it is noted as kept, and no opening holds it. The
/// sealed cavern is still noted. Whatever is open lies in the room or in a hall that a bed
/// asked for.
#[kani::proof]
#[kani::unwind(8)]
#[kani::stub(Bed::kept, known_kept)]
#[kani::stub(Bed::opening, known_hall)]
#[kani::stub(Generator::carved, any_carved)]
fn remains_rest_on_ground_that_nothing_opens() {
    let g = world();
    let mut column = any_column(&g);
    let any = || [any_height(), any_height()];
    let (room, shell) = (any(), any());
    column.openings = roomy(room);
    column.sealed = roomy(shell);
    let (kept, halls) = ([any_range(), any_range()], [any_range(), any_range()]);
    ANSWERS.kept.set([kept[0], kept[1], None]);
    ANSWERS.hall.set([halls[0], halls[1], None]);
    let beds = [marked_bed(0), marked_bed(1)];
    lay(&g, &beds, [0; 2], &mut column);

    let p = [kani::any(), any_height(), kani::any()];
    let holds = |[low, high]: [i32; 2]| low <= p[1] && p[1] <= high;
    if kept[0].is_some_and(holds) || kept[1].is_some_and(holds) {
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
    assert!(
        !holds(shell) || column.is_sealed(p[1]),
        "a sealed cavern is forgotten"
    );
    if column.opening(p[1]).is_some() {
        assert!(
            holds(room) || halls[0].is_some_and(holds) || halls[1].is_some_and(holds),
            "open where neither a room nor a hall was"
        );
    }
    kani::cover!(column.openings.len() == 3, "two halls beside a room");
    kani::cover!(
        kept[0].is_some_and(|[_, to]| room[0] <= to
            && same(column.openings.first().copied(), Some([to + 1, room[1]]))),
        "a room that ends on the ground"
    );
    kani::cover!(
        column.openings.is_empty(),
        "nothing is left open above the ground"
    );
    std::mem::forget((g, column, beds));
}

/// A hall opens nothing that must stay closed. This runs the real `hall` and
/// `caverns::kept` for a column with three sealed caverns of any kind. What it opens lies
/// within what the bed asked for, above the lowest layer, below the lid of low ground, not
/// above the ground, below the roof, and outside every sealed cavern and the rock around
/// it. `a_bed_keeps_and_opens_only_what_its_box_holds` shows that a bed asks for nothing
/// above the roof, and `remains_rest_on_ground_that_nothing_opens` that `lay` opens
/// nothing else.
#[kani::proof]
#[kani::unwind(8)]
#[kani::stub(Bed::opening, known_hall)]
fn a_hall_opens_nothing_that_must_stay_closed() {
    let g = world();
    let mut column = any_column(&g);
    let any = || [any_height(), any_height()];
    let shells = [any(), any(), any()];
    column.sealed = shells.to_vec();
    let asked = any();
    let roof = column.underworld.map(|(roof, _)| roof);
    kani::assume(roof.is_some_and(|roof| asked[1] <= roof));
    ANSWERS.hall.set([Some(asked), None, None]);
    let bed = marked_bed(0);
    let opened = hall(&g, &bed, [0; 2], &column);

    kani::cover!(
        opened.is_none() && caverns::kept(&g, asked, &column).is_some(),
        "a sealed cavern stops a hall"
    );
    kani::cover!(
        opened.is_some_and(|[low, _]| low > asked[0]),
        "a hall that ends above the lowest layer"
    );
    if let Some([low, high]) = opened {
        assert!(low <= high, "a hall is upside down");
        assert!(
            asked[0] <= low && high <= asked[1],
            "a hall opens what no bed asked for"
        );
        let y = between(low, high);
        let holds = |[from, to]: [i32; 2]| from <= y && y <= to;
        assert!(
            !holds(shells[0]) && !holds(shells[1]) && !holds(shells[2]),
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
    std::mem::forget((g, column, bed));
}

/// A chunk asks only for the beds whose box touches its own, see `structures::beds`. It
/// misses nothing by that. `a_bed_keeps_and_opens_only_what_its_box_holds` shows that a bed
/// that is not found keeps and opens nothing in the columns of the chunk, or only below the
/// lowest height of its box. Here the real `lay` runs with and without such a bed, in both
/// orders, beside a bed that keeps and asks for anything. Above what the missed bed keeps
/// and asks for, the column has the same open places, the same floors and the same kept
/// rock either way.
#[kani::proof]
#[kani::unwind(8)]
#[kani::stub(Bed::kept, known_kept)]
#[kani::stub(Bed::opening, known_hall)]
fn a_chunk_misses_nothing_that_a_bed_changes() {
    let g = world();
    let mut column = any_column(&g);
    let (room, shell) = (any_span(), any_span());
    let mut whole = column.clone();
    for column in [&mut column, &mut whole] {
        column.openings = roomy(room);
        column.sealed = roomy(shell);
    }
    let below = any_height();
    let ends_below =
        |range: Option<[i32; 2]>| range.is_none_or(|[low, high]| low <= high && high <= below);
    let (kept, asked) = (any_range(), any_range());
    kani::assume(ends_below(kept) && ends_below(asked));
    ANSWERS.kept.set([any_range(), kept, None]);
    ANSWERS.hall.set([any_range(), asked, None]);

    let (found, missed) = (marked_bed(0), marked_bed(1));
    let all = if kani::any() {
        [found.clone(), missed]
    } else {
        [missed, found.clone()]
    };
    lay(&g, &all, [0; 2], &mut whole);
    lay(&g, std::slice::from_ref(&found), [0; 2], &mut column);

    let y = any_height();
    kani::assume(y > below);
    kani::cover!(
        whole.openings.len() < column.openings.len(),
        "a room that ends in the rock far below"
    );
    kani::cover!(
        whole.openings.len() > column.openings.len(),
        "a hall far below"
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

/// The same for one opening and more rock: with two beds that are found and one that is
/// not, in any order, what is left of an opening is the same above the rock of the missed
/// bed, and so is the floor below it.
#[kani::proof]
#[kani::unwind(5)]
fn rock_far_below_changes_no_opening_above_it() {
    let opening = any_span();
    let found = [any_span(), any_span()];
    let missed = any_span();
    let all = match between(0, 2) {
        0 => [missed, found[0], found[1]],
        1 => [found[0], missed, found[1]],
        _ => [found[0], found[1], missed],
    };
    let (whole, part) = (ends_on(opening, &all), ends_on(opening, &found));
    let y = any_height();
    kani::assume(y > missed[1]);
    let holds = |left: Option<[i32; 2]>| left.is_some_and(|[low, high]| low <= y && y <= high);
    // As `Column::is_floor` has it.
    let floor = |left: Option<[i32; 2]>| left.is_some_and(|[low, _]| low - 3 <= y && y < low);
    kani::cover!(
        !same(whole, part),
        "an opening that ends on the rock far below"
    );
    assert!(
        holds(whole) == holds(part),
        "rock far below changes what is open above it"
    );
    assert!(
        floor(whole) == floor(part),
        "rock far below changes a floor above it"
    );
}

/// The box of a bed ends within `blocks` of its anchor along an axis, wherever the anchor
/// lies and however the corners are rounded to whole blocks. So `structures::beds`, which
/// looks that far, finds the anchor of every bed that touches a box. `Halls.lean` shows that
/// no corner lies further from the middle of the anchor's block than 1.415 times the reach
/// of the parts with the shell and the widest margin. `DIAGONAL` is a little more than
/// that, which leaves room for the rounding of the floats.
#[kani::proof]
fn the_box_of_a_bed_ends_within_its_reach() {
    assert!(
        DIAGONAL >= 1.416,
        "the corners of a bed lie further out than its reach"
    );
    let far = real(0.0, 1024.0);
    let anchor = between(-30_000_000, 30_000_000);
    let origin = f64::from(anchor) + 0.5;
    let (least, most) = (
        real(origin - far, origin + far),
        real(origin - far, origin + far),
    );
    kani::assume(least <= most);
    let [first, last] = around(least, most);
    let reach = blocks(far);
    assert!(
        anchor - first <= reach && last - anchor <= reach,
        "the box of a bed ends beyond its reach"
    );
    kani::cover!(last - anchor == reach, "a corner at the very end");
    // What `structures::near` asks of an anchor.
    let (min, max) = (
        between(-40_000_000, 40_000_000),
        between(-40_000_000, 40_000_000),
    );
    if first <= max && last >= min {
        assert!(
            anchor + reach >= min && anchor - reach <= max,
            "a chunk does not look far enough for a bed"
        );
    }
}
