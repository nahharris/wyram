use super::*;

fn script(times: &[u64]) -> VecDeque<(u64, u64)> {
    times.iter().map(|&at| (at, at)).collect()
}

#[test]
fn a_script_does_everything_once_in_order_and_not_early() {
    let mut control = Control::default();
    let turn = control.take(10).unwrap();
    control
        .start(turn, 7, 100, script(&[0, 0, 50]), 80)
        .unwrap();
    assert_eq!(control.next(100), Some(0));
    assert_eq!(control.next(100), Some(0));
    assert_eq!(control.next(149), None);
    assert_eq!(control.finish(149), None);
    // A frame that comes late still does what was due.
    assert_eq!(control.next(170), Some(50));
    assert_eq!(control.finish(179), None);
    assert_eq!(control.finish(180), Some(7));
    assert!(control.held());
    assert_eq!(control.next(900), None);
}

#[test]
fn a_person_ends_the_turn_and_every_request_that_names_it() {
    let mut control = Control::default();
    let turn = control.take(0).unwrap();
    control.start(turn, 1, 0, script(&[0, 50]), 60).unwrap();
    assert_eq!(control.next(0), Some(0));
    assert_eq!(control.touch(20), Some(Some(1)));
    assert_eq!(control.next(60), None);
    assert_eq!(control.finish(60), None);
    // This one was on its way when the person took over.
    assert_eq!(
        control.start(turn, 2, 21, script(&[0]), 0),
        Err(Refusal::OldTurn)
    );
    assert_eq!(control.take(20 + QUIET - 1), Err(Refusal::PersonPlays));
    let next = control.take(20 + QUIET).unwrap();
    assert_ne!(next, turn);
    assert_eq!(
        control.start(turn, 3, 9_000, script(&[0]), 0),
        Err(Refusal::OldTurn)
    );
    assert_eq!(control.start(next, 4, 9_000, script(&[0]), 0), Ok(()));
}

#[test]
fn scripts_are_short_and_in_order_and_run_one_at_a_time() {
    let mut control = Control::default();
    let turn = control.take(0).unwrap();
    for (times, end) in [(vec![5, 4], 9), (vec![5], 4), (vec![], LONGEST + 1)] {
        let refused = control.start(turn, 1, 0, script(&times), end);
        assert_eq!(refused, Err(Refusal::BadScript));
    }
    let many = script(&vec![0; MOST + 1]);
    assert_eq!(control.start(turn, 1, 0, many, 0), Err(Refusal::BadScript));
    assert_eq!(control.start(turn, 1, 0, script(&[9]), 9), Ok(()));
    let second = control.start(turn, 2, 0, script(&[0]), 0);
    assert_eq!(second, Err(Refusal::Busy));
    assert_eq!(control.take(5_000), Err(Refusal::Busy));
}

#[test]
fn an_agent_that_leaves_stops_its_script() {
    let mut control = Control::default();
    let turn = control.take(0).unwrap();
    control.start(turn, 1, 0, script(&[0]), 0).unwrap();
    assert!(!control.leave(turn + 1));
    assert!(control.held());
    assert!(control.leave(turn));
    assert_eq!(control.next(0), None);
    assert_eq!(control.touch(1), None);
}
