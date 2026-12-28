//! Which shadow maps the client draws in a frame. No map may show a shadow after its land, its
//! light or the thing that threw it has changed. This checks the real file.
#[path = "../../../native/crates/wyram_client/src/light/plan.rs"]
mod rules;
use rules::*;

/// A map of 3 by 3 texels stands for one of 2,048 by 2,048: the plan only hands patches on.
const SIDE: u32 = 3;
/// Squares along each side of a map stand for 32: the plan only collects squares and hands them on.
const ROWS: usize = 2;
type Land = Squares<ROWS>;
type Maps = Plan<u8, ROWS>;
/// Places where a map can lie. A light that turns moves every map, like an eye that walks.
const PLACES: u8 = 3;

/// The texels of a patch, one bit for each.
fn texels(patch: Option<Patch>) -> u16 {
    let Some(Patch { low, high }) = patch else {
        return 0;
    };
    let mut bits = 0;
    for x in 0..SIDE {
        for y in 0..SIDE {
            if low[0] <= x && x < high[0] && low[1] <= y && y < high[1] {
                bits |= 1 << (x + y * SIDE);
            }
        }
    }
    bits
}

/// Any part of a map with at least one texel, or none.
fn any_patch() -> Option<Patch> {
    let (low, high): ([u32; 2], [u32; 2]) = kani::any();
    kani::assume(low[0] < high[0] && high[0] <= SIDE);
    kani::assume(low[1] < high[1] && high[1] <= SIDE);
    kani::any::<bool>().then_some(Patch { low, high })
}

fn any_squares() -> Land {
    let rows: [u32; ROWS] = kani::any();
    Squares(std::array::from_fn(|row| rows[row] & Land::ALL.0[row]))
}

/// What is left of some squares without others.
fn without(squares: Land, others: Land) -> Land {
    Squares(std::array::from_fn(|row| squares.0[row] & !others.0[row]))
}

fn any_places() -> [u8; MAPS] {
    let places: [u8; MAPS] = kani::any();
    kani::assume(places.iter().all(|place| *place < PLACES));
    places
}

/// What the maps on the graphics card really hold, which the plan can only believe.
#[derive(Clone, Copy)]
struct Card {
    /// The squares in which a map shows the land as it is now, at the place where pixels look it up.
    land: [Land; MAPS],
    /// The texels of the nearest maps that show a thing that moves instead of the kept land.
    things: [u16; STEADY],
}

/// Any plan with any maps that it does not know less of than it must: a square with outdated land
/// is marked, and a thing that moves lies nowhere but on its trail, unless the map is marked.
/// Before the first frame, nothing is known and nothing has to be.
fn any_state() -> (Maps, Card) {
    let plan = Plan {
        places: any_places(),
        stale: std::array::from_fn(|_| any_squares()),
        last: kani::any(),
        begun: kani::any(),
        trails: [any_patch(), any_patch()],
    };
    kani::assume(plan.last < MAPS);
    let card = Card {
        land: std::array::from_fn(|_| any_squares()),
        things: kani::any(),
    };
    kani::assume(agree(&plan, &card));
    (plan, card)
}

fn agree(plan: &Maps, card: &Card) -> bool {
    let land = (0..MAPS)
        .all(|map| without(without(Land::ALL, card.land[map]), plan.stale[map]).is_empty());
    // Any mark makes a nearest map take its land back, and nothing that moves is left on that.
    let things = (0..STEADY).all(|map| {
        !plan.stale[map].is_empty() || card.things[map] & !texels(plan.trails[map]) == 0
    });
    !plan.begun || (land && things)
}

/// What the card holds after it has drawn a frame as `Light::cast` does. `things` are the
/// texels that the things that move cover now. With kept maps a scissor holds them in their patch.
fn draw(card: &mut Card, frame: &Frame<ROWS>, things: [u16; STEADY], kept: bool) {
    for map in 0..MAPS {
        card.land[map] = card.land[map].with(frame.land[map]);
    }
    for map in 0..STEADY {
        if !frame.land[map].is_empty() {
            card.things[map] = 0;
        }
        card.things[map] &= !texels(frame.restore[map]);
        card.things[map] |= if kept {
            things[map] & texels(frame.moving[map])
        } else {
            things[map]
        };
    }
}

/// The step of the induction: from any state that agrees, any one event leaves a state that
/// agrees. So no number of changes, frames and lost frames in any order leaves a map with
/// outdated land or with an old shadow of a thing that the plan does not know of. And after
/// each frame that is drawn, the nearest maps show the land and the things as they are now.
#[kani::proof]
#[kani::unwind(9)]
fn no_shadow_stays_after_its_land_its_light_or_its_thing_has_changed() {
    let (mut plan, mut card) = any_state();
    let event: u8 = kani::any();
    if event == 0 {
        // Land changes in some places. A map there no longer shows the land as it is.
        let there: [Land; PLACES as usize] = std::array::from_fn(|_| any_squares());
        let (before, last) = (plan.stale, plan.last);
        plan.changed(|place| there[*place as usize]);
        assert!(plan.last == last, "a change takes a turn");
        for map in 0..MAPS {
            let held = there[plan.places[map] as usize];
            card.land[map] = without(card.land[map], held);
            assert!(plan.stale[map] == before[map].with(held), "another map");
        }
        kani::cover!(plan.begun && card.land[0] == Land::ALL && card.land[1].is_empty());
    } else {
        // A frame, with the eye, the light and all things anywhere.
        let wanted = any_places();
        let moving = [any_patch(), any_patch()];
        let kept: bool = kani::any();
        let (was, marked) = (plan.places, plan.stale);
        let begun = plan.begun;
        let frame = plan.step(wanted, moving, kept);
        for map in 0..MAPS {
            let drawn = !frame.land[map].is_empty();
            assert!(plan.places[map] == if drawn { wanted[map] } else { was[map] });
            // A map that is looked up somewhere else now shows nothing of that place yet.
            if plan.places[map] != was[map] {
                card.land[map] = Land::NONE;
            } else if begun && (kept || map >= STEADY) {
                assert!(
                    without(frame.land[map], marked[map]).is_empty(),
                    "more than changed"
                );
            }
        }
        if event == 1 {
            let things: [u16; STEADY] = kani::any();
            draw(&mut card, &frame, things, kept);
            for map in 0..STEADY {
                assert!(plan.places[map] == wanted[map], "a near map lags");
                assert!(card.land[map] == Land::ALL, "outdated land in a near map");
                let now = if kept {
                    things[map] & texels(moving[map])
                } else {
                    things[map]
                };
                assert!(card.things[map] == now, "an old shadow of a thing");
            }
            // A map that takes turns shows all of the present land as well once it had its turn.
            for map in STEADY..MAPS {
                assert!(frame.land[map].is_empty() || card.land[map] == Land::ALL);
            }
            kani::cover!(kept && frame.land[0].is_empty() && frame.restore[0].is_some());
            kani::cover!(kept && !frame.land[1].is_empty() && card.things[1] != 0);
            kani::cover!(!frame.land[2].is_empty() && frame.land[2] != Land::ALL);
        } else {
            // The window gave no picture to draw into.
            plan.missed();
        }
    }
    assert!(
        agree(&plan, &card),
        "the plan believes more than the card holds"
    );
}

/// How many maps that take turns can come before a map.
fn turns_before(last: usize, map: usize) -> usize {
    (1..=MAPS)
        .map(|turn| (last + turn) % MAPS)
        .take_while(|other| *other != map)
        .filter(|other| *other >= STEADY)
        .count()
}

/// A marked map that takes turns is drawn within three frames, whatever else happens. In each
/// frame, either it is drawn or it stays marked and fewer maps come before it. At first, at most
/// two do. Changes between frames add marks and leave the turn alone, as the proof above shows.
#[kani::proof]
#[kani::unwind(7)]
fn a_map_that_waits_gets_its_turn_within_three_frames() {
    let (mut plan, _) = any_state();
    kani::assume(plan.begun);
    let (last, marked) = (plan.last, plan.stale);
    let frame = plan.step(any_places(), [any_patch(), any_patch()], kani::any());
    let turns = (STEADY..MAPS)
        .filter(|map| !frame.land[*map].is_empty())
        .count();
    assert!(turns <= 1, "two large maps in one frame");
    // Kani 0.69 misreads `plan.stale[map]` while `map` can be any number. This loop names each map.
    for map in STEADY..MAPS {
        let before = turns_before(last, map);
        assert!(before < MAPS - STEADY, "more than three frames");
        if !marked[map].is_empty() && frame.land[map].is_empty() {
            assert!(!plan.stale[map].is_empty(), "a marked map is forgotten");
            assert!(turns_before(plan.last, map) < before, "a map waits forever");
        }
    }
    kani::cover!(!marked[2].is_empty() && frame.land[2].is_empty());
    kani::cover!(!marked[4].is_empty() && !frame.land[4].is_empty());
}

/// While nothing changes, no land is drawn at all, and things that move are drawn only into
/// their patches, after the patches of the frame before got their land back.
#[kani::proof]
// Two patches are compared as eight bytes each, which takes nine turns of the loop.
#[kani::unwind(9)]
fn nothing_but_what_moves_is_drawn_while_the_land_rests() {
    let (mut plan, _) = any_state();
    kani::assume(plan.begun && plan.stale.iter().all(Squares::is_empty));
    let trails = plan.trails;
    let moving = [any_patch(), any_patch()];
    let frame = plan.step(plan.places, moving, true);
    assert!(
        frame.land.iter().all(Squares::is_empty),
        "land is drawn again"
    );
    assert!(frame.restore == trails && frame.moving == moving);
    assert!(plan.trails == moving);
    kani::cover!(frame.restore[0].is_none() && frame.moving[0].is_none());
    kani::cover!(frame.restore[1].is_some() && frame.moving[1].is_none());
}

/// The whole width of a map on the graphics card.
const WIDTH: u32 = SQUARE * SQUARES as u32;

fn any_real_patch() -> Patch {
    let (low, high): ([u32; 2], [u32; 2]) = kani::any();
    kani::assume(low[0] < high[0] && high[0] <= WIDTH);
    kani::assume(low[1] < high[1] && high[1] <= WIDTH);
    Patch { low, high }
}

fn holds(Patch { low, high }: Patch, [x, y]: [u32; 2]) -> bool {
    low[0] <= x && x < high[0] && low[1] <= y && y < high[1]
}

fn square_of(squares: &Squares, [x, y]: [u32; 2]) -> bool {
    squares.0[(y / SQUARE) as usize] >> (x / SQUARE) & 1 == 1
}

/// Real maps: a change marks the square of every texel that it can reach, and no square that it
/// does not reach. Whatever can fall on a marked square is found for drawing.
#[kani::proof]
#[kani::unwind(34)]
fn a_change_marks_the_squares_that_it_reaches_and_no_others() {
    let patch = any_real_patch();
    let texel: [u32; 2] = kani::any();
    kani::assume(texel[0] < WIDTH && texel[1] < WIDTH);
    let under = Squares::<SQUARES>::under(patch);
    if holds(patch, texel) {
        assert!(square_of(&under, texel), "a texel stays behind");
        let marked = Squares(kani::any());
        if square_of(&marked, texel) {
            assert!(marked.hold_part_of(patch), "a shadow is left out");
        }
    }
    if square_of(&under, texel) {
        let near = |axis: usize| {
            let first = texel[axis] / SQUARE * SQUARE;
            patch.low[axis] < first + SQUARE && first < patch.high[axis]
        };
        assert!(near(0) && near(1), "a square that nothing reached");
    }
    kani::cover!(!holds(patch, texel) && square_of(&under, texel));
}

/// The patches that are emptied hold exactly the marked squares, in any row of 32.
#[kani::proof]
#[kani::unwind(34)]
fn exactly_the_marked_squares_are_emptied() {
    let squares = Squares::<1>(kani::any());
    let at: u32 = kani::any();
    kani::assume(at < WIDTH);
    let mut found = false;
    for patch in squares.patches() {
        assert!(patch.low[0] < patch.high[0] && patch.high[0] <= WIDTH);
        assert!(patch.low[1] == 0 && patch.high[1] == SQUARE);
        found |= holds(patch, [at, 0]);
    }
    assert!(found == (squares.0[0] >> (at / SQUARE) & 1 == 1));
}
