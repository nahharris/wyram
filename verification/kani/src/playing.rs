//! Who holds the controls in a development session. These run the client's own `play.rs`. The states
//! are those that a few arbitrary requests and touches lead to, in any order.
use crate::play::{Control, LONGEST, QUIET, Refusal};
use std::collections::VecDeque;

/// Milliseconds, far from the end of the clock.
fn later(than: u64) -> u64 {
    let now = kani::any();
    kani::assume(now >= than && now <= 1 << 40);
    now
}

fn actions() -> VecDeque<(u64, u8)> {
    let mut actions = VecDeque::with_capacity(2);
    if kani::any() {
        actions.push_back((kani::any(), 1));
        if kani::any() {
            actions.push_back((kani::any(), 2));
        }
    }
    actions
}

/// One arbitrary request or touch.
fn step(control: &mut Control<u8>, now: u64) {
    match kani::any::<u8>() % 6 {
        0 => drop(control.take(now)),
        1 => drop(control.start(kani::any(), kani::any(), now, actions(), kani::any())),
        2 => drop(control.next(now)),
        3 => drop(control.finish(now)),
        4 => drop(control.leave(kani::any())),
        _ => drop(control.touch(now)),
    }
}

/// After a touch nothing of the agent goes on, nothing it sent before still works, and it can't take
/// the controls back until the person has left them alone for a while.
#[kani::proof]
#[kani::unwind(4)]
fn a_person_takes_the_controls_at_once() {
    let mut control = Control::default();
    let mut now = 0;
    for _ in 0..3 {
        now = later(now);
        step(&mut control, now);
    }
    let held = control.held();
    kani::cover!(held && control.script().is_some());
    now = later(now);
    let script = control.script();
    assert_eq!(control.touch(now), held.then_some(script));
    assert!(!control.held() && control.script().is_none());

    let after = later(now);
    assert!(control.next(after).is_none());
    let turn = kani::any();
    let sent = control.start(turn, kani::any(), after, VecDeque::new(), 0);
    assert_eq!(sent, Err(Refusal::OldTurn));
    assert!(!control.leave(turn));
    let taken = control.take(after);
    assert_eq!(taken.is_ok(), after - now >= QUIET);
    kani::cover!(taken.is_ok());
}

/// The number of an earlier turn never works in a later one.
#[kani::proof]
#[kani::unwind(3)]
fn an_old_turn_stays_over() {
    let mut control = Control::<u8>::default();
    let first = control.take(0).unwrap();
    let now = later(0);
    if kani::any() {
        control.touch(now);
    } else {
        assert!(control.leave(first));
    }
    let after = later(now);
    if let Ok(second) = control.take(after) {
        kani::cover!();
        let old = control.start(first, 1, after, VecDeque::new(), 0);
        assert_eq!(old, Err(Refusal::OldTurn));
        assert!(!control.leave(first));
        assert!(control.start(second, 1, after, VecDeque::new(), 0).is_ok());
    }
}

/// A script does each action in order and never early, and is over by the longest time allowed.
#[kani::proof]
#[kani::unwind(4)]
fn a_script_ends_in_time() {
    let mut control = Control::default();
    let turn = control.take(0).unwrap();
    let start = later(0);
    let actions = actions();
    let times = [0, 1].map(|at| actions.get(at).map(|(time, _)| *time));
    let end = kani::any();
    if control.start(turn, 7, start, actions, end).is_err() {
        return;
    }
    kani::cover!(times[1].is_some());
    assert!(end <= LONGEST);
    let now = later(start);
    for (at, time) in times.into_iter().enumerate() {
        let due = time.is_some_and(|time| now - start >= time);
        assert_eq!(control.next(now), due.then_some(at as u8 + 1));
        if !due {
            break;
        }
    }
    if now - start >= LONGEST {
        assert_eq!(control.finish(now), Some(7));
        assert!(control.held() && control.script().is_none());
    }
}
