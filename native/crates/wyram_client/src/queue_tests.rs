use super::*;
use crate::packet::{Intent, Presses};

/// The key of the hook goes down and up in turn.
fn held(sequence: u64) -> bool {
    !sequence.is_multiple_of(2)
}

fn input(sequence: u64, presses: &Presses) -> ClientPacket {
    ClientPacket::Input {
        #[cfg(diagnostics)]
        jump_frame: None,
        sequence,
        epoch: 0,
        intent: Intent {
            forward: 0.,
            right: 0.,
            yaw: 0.,
            pitch: 0.,
            running: false,
            jump: false,
            jump_request: presses.jump,
            roll_request: presses.roll,
            flight_request: presses.flight,
            hook_request: presses.hook,
            hook_yaw: presses.hook_look[0],
            hook_pitch: presses.hook_look[1],
            hook: held(sequence),
            reeling: held(sequence),
            sneaking: false,
            crawling: false,
            rolling: false,
            punch_request: presses.punch,
            punching: false,
            kick_request: presses.kick,
            kicking: false,
            left_handed: false,
            weapon: None,
            cancel_actions: false,
        },
    }
}

/// The queue looks only at the kinds of packets, so these are all things that can happen to it in
/// eight steps: an input, an edit, a new view distance, other wishes, or a packet that is sent.
#[test]
fn every_order_of_packets_keeps_the_presses_and_the_edits() {
    const KINDS: u32 = 5;
    for order in 0..KINDS.pow(8) {
        let mut queue = Queue::default();
        let mut presses = Presses::default();
        let (mut inputs, mut edits, mut views, mut wishes) = (0, 0, 0, 0);
        let mut sent: Vec<ClientPacket> = Vec::new();
        for step in 0..8 {
            let packet = match order / KINDS.pow(step) % KINDS {
                0 => {
                    inputs += 1;
                    // Each step presses another key, so that no count can stand in for another.
                    presses.jump += 1;
                    presses.roll += u64::from(step) * 10;
                    presses.flight += u64::from(step) * 100;
                    presses.hook += u64::from(step) * 10_000;
                    presses.punch += u64::from(step) * 1_000_000;
                    presses.kick += u64::from(step) * 100_000_000;
                    presses.hook_look = [step as f32, 1.];
                    input(inputs, &presses)
                }
                1 => {
                    edits += 1;
                    let (x, y, z, id) = (edits, 0, 0, 1);
                    ClientPacket::Edit { x, y, z, id }
                }
                2 => {
                    views += 1;
                    let (near, rings) = (views, 1);
                    ClientPacket::View {
                        near,
                        rings,
                        detail: None,
                    }
                }
                3 => {
                    wishes += 1;
                    let hours = wishes as f32;
                    ClientPacket::PassTime { hours }
                }
                _ => {
                    sent.extend(queue.pop().map(|next| next.packet));
                    continue;
                }
            };
            assert_eq!(queue.push(packet), Ok(()));
            let waiting = queue.pending.iter();
            let inputs = waiting.filter(|p| matches!(p.packet, ClientPacket::Input { .. }));
            assert!(inputs.count() <= 1);
        }
        sent.extend(std::iter::from_fn(|| queue.pop()).map(|next| next.packet));
        assert_eq!((queue.len(), queue.edits), (0, 0));

        let mut last = (0, [0; 4], [0.; 2]);
        let (mut placed, mut seen, mut passed) = (0, 0, 0);
        for packet in sent {
            match packet {
                ClientPacket::Input {
                    sequence, intent, ..
                } => {
                    assert!(sequence > last.0);
                    // A key that was let go is not held in the packet that arrives.
                    assert_eq!(intent.hook, held(sequence));
                    assert_eq!(intent.reeling, held(sequence));
                    let (jump, roll) = (intent.jump_request, intent.roll_request);
                    let (flight, hook) = (intent.flight_request, intent.hook_request);
                    let look = [intent.hook_yaw, intent.hook_pitch];
                    last = (sequence, [jump, roll, flight, hook], look);
                }
                ClientPacket::Edit { x, .. } => {
                    placed += 1;
                    assert_eq!(x, placed);
                }
                ClientPacket::View { near, .. } => {
                    assert!(near > seen);
                    seen = near;
                }
                _ => passed += 1,
            }
        }
        let counts = [presses.jump, presses.roll, presses.flight, presses.hook];
        assert_eq!(last, (inputs, counts, presses.hook_look));
        assert_eq!((placed, seen, passed), (edits, views, wishes));
    }
}

#[test]
fn a_full_queue_refuses_edits_but_never_an_input() {
    let mut queue = Queue::default();
    let (x, y, z, id) = (0, 0, 0, 1);
    let edit = || ClientPacket::Edit { x, y, z, id };
    for _ in 0..EDIT_CAPACITY {
        assert_eq!(queue.push(edit()), Ok(()));
    }
    assert_eq!(queue.push(edit()), Err(Full));
    let presses = Presses::default();
    assert_eq!(queue.push(input(1, &presses)), Ok(()));
    queue.pop();
    assert_eq!(queue.push(edit()), Ok(()));
}
