//! The rules of the client for keys, prediction and camera effects.
use crate::double_tap::DoubleTap;
use crate::effects::{Effects, Feel};
use crate::hotbar::{Hotbar, Item, SLOTS, Stack, last_row};
use crate::replica::{Action, Replica, Snapshot};
use crate::world::VoxelWorld;
use glam::Vec3;
use std::time::{Duration, Instant};

/// In horizontal coordinates a target on the look ray adds only forward distance.
/// The shoulder must not grow relative to the horizontal part of the look as it
/// shrinks. Check the actual float terms before camera zoom and collision.
#[kani::proof]
fn the_shoulder_follows_the_horizontal_look() {
    let horizontal: f32 = kani::any();
    kani::assume((0.02..=1.000001).contains(&horizontal));
    let rise = within(1.);
    let distance: f32 = kani::any();
    kani::assume((1.0..=6.0).contains(&distance));
    let [side, back, _] = crate::camera::shoulder(horizontal, rise, distance);
    assert!(side <= 0.75 * horizontal, "steep look turns sideways");
    assert!(side >= 0.5 * horizontal, "lost the shoulder");
    assert!(back >= 0., "moved the view towards the target");
    assert!(
        rise.abs() < 0.9 || back > 0.5,
        "camera directly under the head"
    );
    kani::cover!(horizontal < 0.03 && rise > 0.99, "looking up");
}

/// Any moment that a clock can show, counted from its start.
fn clock(since: Duration) -> Instant {
    // On Linux an `Instant` is plain seconds and nanoseconds, and zero is one of them.
    let start: Instant = unsafe { std::mem::zeroed() };
    start + since
}

fn some_time() -> Duration {
    let (seconds, nanos): (u32, u32) = kani::any();
    kani::assume(nanos < 1_000_000_000);
    Duration::new(seconds.into(), nanos)
}

/// Four events reach every state of the key and then try every event on it, because all it knows is
/// the last press that counted and whether the key runs.
#[kani::proof]
#[kani::unwind(6)]
fn only_two_quick_presses_run() {
    let mut key = DoubleTap::default();
    let mut last = None;
    let mut now = Duration::ZERO;
    for _ in 0..4 {
        let later = some_time();
        kani::assume(later >= now);
        now = later;
        let before = key.held();
        match kani::any::<u8>() {
            0 => {
                key.press(clock(now), false);
                let quick = last.is_some_and(|last| now - last <= Duration::from_millis(300));
                assert!(key.held() == quick, "wrong run");
                last = Some(now);
            }
            1 => {
                key.press(clock(now), true);
                assert!(key.held() == before, "a press with Shift counted");
            }
            2 => {
                key.release();
                assert!(!key.held(), "ran on after the release");
            }
            _ => {
                key = DoubleTap::default();
                assert!(!key.held(), "ran on in a menu");
                last = None;
            }
        }
    }
    kani::cover!(key.held(), "a run");
}

fn any_item() -> Item {
    Item {
        number: kani::any(),
        places: kani::any(),
        strikes: kani::any(),
        worn: kani::any(),
    }
}

/// Whatever traits an item has, some slot takes it, and none takes it for nothing.
#[kani::proof]
fn every_item_has_a_slot_where_it_belongs() {
    let item = any_item();
    let [places, strikes, worn] =
        [item.places, item.strikes, item.worn].map(|named| named.is_some());
    assert!(
        item.fits_the_hand() || item.fits_a_gadget_slot(),
        "an item that nobody can carry"
    );
    assert!(item.fits_a_gadget_slot() == worn, "wrong gadget slot");
    assert!(
        !(places || strikes) || item.fits_the_hand(),
        "nobody can use it"
    );
    assert!(
        places || strikes || !worn || !item.fits_the_hand(),
        "something that is only worn blocks the hand"
    );
    kani::cover!(!places && !strikes && !worn, "an item without a trait");
    kani::cover!(places && worn, "a block that can be worn");
    kani::cover!(!item.fits_the_hand(), "an item that is only worn");
}

/// Every place in the item picker can be scrolled to, and not past the end.
#[kani::proof]
fn every_item_can_be_scrolled_to() {
    const COLUMNS: usize = 9;
    let items = usize::from(kani::any::<u16>());
    let item: usize = kani::any();
    let rows = usize::from(kani::any::<u8>());
    kani::assume(item < items && rows > 0);
    let last = last_row(items, COLUMNS, rows);
    let end = (last + rows) * COLUMNS;
    assert!(item < end, "an item that no row shows");
    assert!(last == 0 || end < items + COLUMNS, "an empty row at the end");
    kani::cover!(last > 0 && item >= last * COLUMNS, "seen only at the end");
}

/// One input between HUD frames, including a second input before the first is drawn.
#[kani::proof]
#[kani::unwind(11)]
fn carousel_selection_preserves_assignments_and_wraps() {
    assert!(SLOTS == 9);
    let selected: usize = kani::any();
    kani::assume(selected < SLOTS);
    // Any mix of empty slots and items with any traits.
    let mut slots: [Option<Stack>; SLOTS] = [None; SLOTS];
    for i in 0..SLOTS {
        slots[i] = kani::any::<bool>().then(|| Stack {
            item: any_item(),
            amount: kani::any(),
        });
    }
    let triggered: bool = kani::any();
    let mut bar = Hotbar {
        slots,
        selected,
        triggered,
    };

    let (expected, accepted) = if kani::any() {
        let slot: usize = kani::any();
        bar.select(slot);
        if slot < SLOTS {
            (slot, true)
        } else {
            (selected, false)
        }
    } else {
        let steps: i32 = kani::any();
        bar.scroll(steps);
        // Add before reducing, widening so both extremes of i32 fit.
        let target = (selected as i64 + i64::from(steps)).rem_euclid(9);
        kani::cover!(selected == 0 && steps == -1, "wrap backwards");
        kani::cover!(selected == 8 && steps == 1, "wrap forwards");
        kani::cover!(!triggered && steps == 9, "full turn before drawing");
        (target as usize, steps != 0)
    };

    assert!(bar.selected == expected, "wrong shortcut");
    let held = match slots[expected] {
        Some(Stack { item, .. }) => [item.places, item.strikes],
        None => [None, None],
    };
    assert!(
        [bar.block(), bar.weapon()] == held,
        "the hand lagged behind selection, or does what its item can't"
    );
    assert!(
        bar.triggered == (triggered || accepted),
        "lost or invented input"
    );
    for i in 0..SLOTS {
        assert!(bar.slots[i] == slots[i], "reassigned a shortcut");
    }
}

pub fn within(limit: f32) -> f32 {
    let value: f32 = kani::any();
    kani::assume(value.abs() <= limit);
    value
}

fn three(limit: f32) -> [f32; 3] {
    [within(limit), within(limit), within(limit)]
}

fn snapshot(velocity: [f32; 3], action: Option<Action>) -> Snapshot {
    Snapshot {
        id: String::new(),
        model: String::new(),
        weapon: None,
        worn: vec![],
        mode: String::new(),
        // Prediction and camera effects do not read the survival HUD fields.
        play_mode: String::new(),
        health: None,
        thirst: None,
        hunger: None,
        breath: None,
        harm_sequence: 0,
        posture: String::new(),
        grounded: kani::any(),
        transition: if kani::any() { "bounce" } else { "" }.into(),
        x: 0.,
        y: 0.,
        z: 0.,
        feet: [0.; 3],
        velocity,
        radius: 0.375,
        height: 1.375,
        standing_height: None,
        eye_height: 1.125,
        yaw: 0.,
        pitch: 0.,
        sequence: 1,
        #[cfg(diagnostics)]
        trace_jump: None,
        epoch: 1,
        unavailable: false,
        action,
        pose: None,
        facing: None,
        shown: Vec::new(),
    }
}

/// Set by the harness: what the clock shows from now on.
static mut NOW: Duration = Duration::ZERO;
fn now() -> Instant {
    clock(unsafe { NOW })
}

/// The way of a body with this velocity, any time after its snapshot arrived.
fn predicted(velocity: [f32; 3], action: Option<Action>) -> [f32; 3] {
    let mut replica = Replica::default();
    assert!(replica.accept(snapshot(velocity, action)));
    unsafe { NOW = some_time() };
    replica.sample(&VoxelWorld).to_array()
}

#[kani::proof]
#[kani::stub(std::time::Instant::now, now)]
#[kani::unwind(8)]
fn a_prediction_looks_at_most_forty_milliseconds_ahead() {
    let way = predicted([1., -8., 64.], None);
    let seconds = way[0];
    assert!(0. <= seconds && seconds <= 0.04, "too far ahead");
    assert!(
        way[1] == -8. * seconds && way[2] == 64. * seconds,
        "not the approved way"
    );
}

#[kani::proof]
#[kani::stub(std::time::Instant::now, now)]
#[kani::unwind(8)]
fn a_prediction_never_passes_the_target_of_a_move() {
    let target = three(16.);
    let action = Action {
        // The names of a plugin mean nothing here.
        kind: "vault".into(),
        target: Some(target),
        elapsed: 0.,
        duration: 0.,
        local_direction: String::new(),
    };
    let way = predicted(three(400.), Some(action));
    for i in 0..3 {
        let between = target[i].min(0.) <= way[i] && way[i] <= target[i].max(0.);
        assert!(between, "past the target");
    }
}

// What any exponential, sine and cosine are, and nothing more.
fn exp(x: f32) -> f32 {
    let y = kani::any();
    kani::assume(0. <= y && if x == 0. { y == 1. } else { x > 0. || y <= 1. });
    y
}
fn sin(x: f32) -> f32 {
    let y = within(1.);
    kani::assume(x != 0. || y == 0.);
    y
}
fn cos(x: f32) -> f32 {
    let y = within(1.);
    kani::assume(x != 0. || y == 1.);
    y
}

/// One frame of any length up to an hour, with any speed up to 1000 blocks per second on each axis,
/// anywhere in the world, on a rope or not.
fn frame(effects: &mut Effects, on: bool) {
    let mut state = snapshot(three(1000.), None);
    [state.x, state.y, state.z] = three(1e6);
    state.yaw = within(1e6);
    if kani::any() {
        state.mode = "swing".into();
    }
    let stride: Option<f32> = kani::any();
    kani::assume(stride.is_none_or(|part| (0. ..=1.).contains(&part)));
    let seconds = within(3600.);
    kani::assume(seconds >= 0.);
    let left: bool = kani::any();
    effects.advance_with_hand(Some(&state), stride, on, seconds, left);
}

#[kani::proof]
#[kani::stub(f32::exp, exp)]
#[kani::stub(f32::sin, sin)]
#[kani::stub(f32::cos, cos)]
#[kani::unwind(8)]
fn effects_that_are_off_change_nothing() {
    let mut effects = Effects::default();
    frame(&mut effects, true);
    frame(&mut effects, false);
    assert!(effects.feel() == Feel::default(), "the view changed");
}

#[kani::proof]
#[kani::stub(f32::exp, exp)]
#[kani::stub(f32::sin, sin)]
#[kani::stub(f32::cos, cos)]
#[kani::unwind(8)]
fn the_first_frame_of_effects_is_made_of_numbers() {
    let mut effects = Effects::default();
    frame(&mut effects, true);
    let feel = effects.feel();
    assert!(feel.dip.is_finite() && feel.dip <= 0.4 * 1.125, "dip");
    assert!(feel.bob[0].is_finite() && feel.bob[1].is_finite(), "bob");
    assert!(1. <= feel.zoom && feel.zoom <= 1.5, "zoom");
    assert!(1. <= feel.back && feel.back <= 1.2, "back");
    assert!(0. <= feel.lines && feel.lines <= 1., "lines");
    assert!(feel.way.is_finite() && feel.travelled.is_finite(), "way");
    assert!(feel.lean.is_finite() && feel.lean.y == 0., "lean");
}

/// Also when someone looks straight up or down.
#[kani::proof]
#[kani::stub(f32::sin, sin)]
#[kani::stub(f32::cos, cos)]
fn a_view_that_leans_has_a_top() {
    let lean = Vec3::new(within(1.), 0., within(1.));
    let feel = Feel {
        lean,
        ..Feel::default()
    };
    let up = feel.up(Vec3::from_array(three(1.)));
    assert!(up.is_finite(), "no number");
    assert!(lean != Vec3::ZERO || up == Vec3::Y, "leans without a swing");
}
