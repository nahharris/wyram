//! Which shadow maps the client draws in a frame. No map may show a shadow after its land, its
//! light or the thing that threw it has changed. This checks the real file.
#[path = "../../../native/crates/wyram_client/src/light/plan.rs"]
mod rules;
use rules::*;

/// A map of 3 by 3 texels stands for one of 2,048 by 2,048: the plan only hands patches on.
const SIDE: u32 = 3;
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

fn any_places() -> [u8; MAPS] {
    let places: [u8; MAPS] = kani::any();
    kani::assume(places.iter().all(|place| *place < PLACES));
    places
}

/// What the maps on the graphics card really hold, which the plan can only believe.
#[derive(Clone, Copy)]
struct Card {
    /// Whether a map shows the land as it is now, at the place where pixels look it up.
    land: [bool; MAPS],
    /// The texels of the nearest maps that show a thing that moves instead of the kept land.
    things: [u16; STEADY],
}

/// Any plan with any maps that it does not know less of than it must: a map with outdated land
/// is marked, and a thing that moves lies nowhere but on its trail, unless the map is marked.
/// Before the first frame, nothing is known and nothing has to be.
fn any_state() -> (Plan<u8>, Card) {
    let plan = Plan {
        places: any_places(),
        stale: kani::any(),
        last: kani::any(),
        begun: kani::any(),
        trails: [any_patch(), any_patch()],
    };
    kani::assume(plan.last < MAPS);
    let card = Card {
        land: kani::any(),
        things: kani::any(),
    };
    kani::assume(agree(&plan, &card));
    (plan, card)
}

fn agree(plan: &Plan<u8>, card: &Card) -> bool {
    let land = (0..MAPS).all(|map| card.land[map] || plan.stale[map]);
    let things =
        (0..STEADY).all(|map| plan.stale[map] || card.things[map] & !texels(plan.trails[map]) == 0);
    !plan.begun || (land && things)
}

/// What the card holds after it has drawn a frame as `Light::cast` does. `things` are the
/// texels that the things that move cover now. With kept maps a scissor holds them in their patch.
fn draw(card: &mut Card, frame: &Frame, things: [u16; STEADY], kept: bool) {
    for map in 0..MAPS {
        card.land[map] |= frame.land[map];
    }
    for map in 0..STEADY {
        if frame.land[map] {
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
#[kani::unwind(7)]
fn no_shadow_stays_after_its_land_its_light_or_its_thing_has_changed() {
    let (mut plan, mut card) = any_state();
    let event: u8 = kani::any();
    if event == 0 {
        // Land changes in some places. A map there no longer shows the land as it is.
        let there: [bool; PLACES as usize] = kani::any();
        let before = plan.stale;
        plan.changed(|place| there[*place as usize]);
        for map in 0..MAPS {
            let held = there[plan.places[map] as usize];
            card.land[map] &= !held;
            assert!(plan.stale[map] == (before[map] || held), "another map");
        }
        kani::cover!(plan.begun && card.land[0] && !card.land[1]);
    } else {
        // A frame, with the eye, the light and all things anywhere.
        let wanted = any_places();
        let moving = [any_patch(), any_patch()];
        let kept: bool = kani::any();
        let was = plan.places;
        let frame = plan.step(wanted, moving, kept);
        for map in 0..MAPS {
            let drawn = frame.land[map];
            assert!(plan.places[map] == if drawn { wanted[map] } else { was[map] });
            // A map that is looked up somewhere else now shows nothing of that place yet.
            card.land[map] &= plan.places[map] == was[map];
        }
        if event == 1 {
            let things: [u16; STEADY] = kani::any();
            draw(&mut card, &frame, things, kept);
            for map in 0..STEADY {
                assert!(plan.places[map] == wanted[map], "a near map lags");
                assert!(card.land[map], "outdated land in a near map");
                let now = if kept {
                    things[map] & texels(moving[map])
                } else {
                    things[map]
                };
                assert!(card.things[map] == now, "an old shadow of a thing");
            }
            kani::cover!(kept && !frame.land[0] && frame.restore[0].is_some());
            kani::cover!(kept && frame.land[1] && card.things[1] != 0);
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

/// A marked map that takes turns is drawn within three frames, whatever else happens.
#[kani::proof]
#[kani::unwind(7)]
fn a_map_that_waits_gets_its_turn_within_three_frames() {
    let (mut plan, _) = any_state();
    let map: usize = kani::any();
    kani::assume(plan.begun && (STEADY..MAPS).contains(&map) && plan.stale[map]);
    let mut drawn = false;
    for _ in 0..MAPS - STEADY {
        let frame = plan.step(any_places(), [any_patch(), any_patch()], kani::any());
        let turns = (STEADY..MAPS).filter(|map| frame.land[*map]).count();
        assert!(turns <= 1, "two large maps in one frame");
        drawn |= frame.land[map];
        if kani::any() {
            let there: [bool; PLACES as usize] = kani::any();
            plan.changed(|place| there[*place as usize]);
        }
    }
    assert!(drawn, "a map waits forever");
}

/// While nothing changes, no land is drawn at all, and things that move are drawn only into
/// their patches, after the patches of the frame before got their land back.
#[kani::proof]
// Two patches are compared as eight bytes each, which takes nine turns of the loop.
#[kani::unwind(9)]
fn nothing_but_what_moves_is_drawn_while_the_land_rests() {
    let (mut plan, _) = any_state();
    kani::assume(plan.begun && !plan.stale.contains(&true));
    let trails = plan.trails;
    let moving = [any_patch(), any_patch()];
    let frame = plan.step(plan.places, moving, true);
    assert!(!frame.land.contains(&true), "land is drawn again");
    assert!(frame.restore == trails && frame.moving == moving);
    assert!(plan.trails == moving);
    kani::cover!(frame.restore[0].is_none() && frame.moving[0].is_none());
    kani::cover!(frame.restore[1].is_some() && frame.moving[1].is_none());
}
