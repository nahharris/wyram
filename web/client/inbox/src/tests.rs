use super::*;

#[derive(Clone, Copy, Debug, PartialEq)]
enum Packet {
    Chunk(u32),
    Edit(u32),
    Snapshot(u32),
    Sky(u32),
}

/// As the client: a complete snapshot replaces the one just before it.
fn replaces(last: &Packet, new: &Packet) -> bool {
    matches!(
        (last, new),
        (Packet::Snapshot(_), Packet::Snapshot(_)) | (Packet::Sky(_), Packet::Sky(_))
    )
}

fn push(inbox: &mut Inbox<Packet>, packet: Packet) {
    assert_eq!(inbox.push(packet, 10, replaces), Ok(()));
}

fn drain(inbox: &mut Inbox<Packet>) -> Vec<Packet> {
    std::iter::from_fn(|| inbox.pop()).collect()
}

#[test]
fn a_visible_page_admits_packets_only_in_its_frames() {
    let mut inbox = Inbox::default();
    for i in 0..PACKETS as u32 {
        push(&mut inbox, Packet::Chunk(i));
        assert!(
            !inbox.wants_drain(false),
            "a burst of {i} asked for work between frames"
        );
    }
}

#[test]
fn a_hidden_page_has_one_drain_outstanding_from_the_high_water_mark() {
    let mut inbox = Inbox::default();
    let mut posted = 0;
    for i in 0..300 {
        push(&mut inbox, Packet::Chunk(i));
        if inbox.wants_drain(true) {
            posted += 1;
            assert_eq!(inbox.len(), HIGH_WATER);
        }
    }
    assert_eq!(posted, 1);
}

#[test]
fn a_hidden_backlog_drains_one_bounded_batch_per_event_until_it_is_low() {
    let mut inbox = Inbox::default();
    for i in 0..300 {
        push(&mut inbox, Packet::Chunk(i));
    }
    let mut events = 0;
    let mut admitted = Vec::new();
    while inbox.wants_drain(true) {
        events += 1;
        assert!(inbox.drain_arrived(true));
        // The client admits at most 32 packets for each event.
        admitted.extend((0..32).map_while(|_| inbox.pop()));
    }
    assert_eq!(events, 8);
    assert_eq!(inbox.len(), 300 - 8 * 32);
    assert!(inbox.len() < HIGH_WATER);
    let order: Vec<_> = (0..8 * 32).map(Packet::Chunk).collect();
    assert_eq!(admitted, order);
}

#[test]
fn a_drain_that_arrives_once_the_page_is_visible_leaves_the_packets_to_the_frame() {
    let mut inbox = Inbox::default();
    for i in 0..HIGH_WATER as u32 {
        push(&mut inbox, Packet::Chunk(i));
    }
    assert!(inbox.wants_drain(true));
    assert!(!inbox.drain_arrived(false));
    assert_eq!(inbox.len(), HIGH_WATER);
    // Hiding the page again is not stuck behind the drain that already arrived.
    assert!(inbox.wants_drain(true));
}

#[test]
fn a_drain_before_the_renderer_exists_can_be_asked_for_again() {
    let mut inbox = Inbox::default();
    for i in 0..HIGH_WATER as u32 {
        push(&mut inbox, Packet::Chunk(i));
    }
    assert!(inbox.wants_drain(true));
    // Nothing could be admitted, so the caller popped nothing.
    assert!(inbox.drain_arrived(true));
    push(&mut inbox, Packet::Chunk(0));
    assert!(inbox.wants_drain(true));
}

#[test]
fn packets_keep_their_order_and_only_an_adjacent_snapshot_is_replaced() {
    let mut inbox = Inbox::default();
    for packet in [
        Packet::Snapshot(1),
        Packet::Snapshot(2),
        Packet::Edit(1),
        Packet::Snapshot(3),
        Packet::Sky(1),
        Packet::Sky(2),
        Packet::Snapshot(4),
        Packet::Edit(2),
        Packet::Edit(3),
    ] {
        push(&mut inbox, packet);
    }
    assert_eq!(
        drain(&mut inbox),
        [
            Packet::Snapshot(2),
            Packet::Edit(1),
            Packet::Snapshot(3),
            Packet::Sky(2),
            Packet::Snapshot(4),
            Packet::Edit(2),
            Packet::Edit(3),
        ]
    );
}

#[test]
fn a_page_hidden_for_minutes_holds_one_snapshot() {
    let mut inbox = Inbox::default();
    push(&mut inbox, Packet::Edit(1));
    for i in 0..10 * PACKETS as u32 {
        assert_eq!(inbox.push(Packet::Snapshot(i), PACKET, replaces), Ok(()));
        assert!(!inbox.wants_drain(true));
        assert!(!inbox.holds());
    }
    assert_eq!(drain(&mut inbox).len(), 2);
}

#[test]
fn a_full_inbox_refuses_the_packet_and_keeps_the_rest() {
    let mut inbox = Inbox::default();
    for i in 0..PACKETS as u32 {
        push(&mut inbox, Packet::Edit(i));
    }
    assert_eq!(inbox.push(Packet::Edit(0), 10, replaces), Err(Full));
    assert_eq!(inbox.len(), PACKETS);
    assert_eq!(inbox.pop(), Some(Packet::Edit(0)));
    push(&mut inbox, Packet::Edit(9));

    let mut inbox = Inbox::default();
    assert_eq!(inbox.push(Packet::Chunk(1), BYTES - 10, replaces), Ok(()));
    assert_eq!(inbox.push(Packet::Chunk(2), 11, replaces), Err(Full));
    assert_eq!(inbox.push(Packet::Chunk(3), 10, replaces), Ok(()));
    assert_eq!(inbox.pop(), Some(Packet::Chunk(1)));
    // The bytes of a packet leave with it.
    assert_eq!(inbox.push(Packet::Chunk(4), BYTES - 10, replaces), Ok(()));
}

/// The engine's side of `web/engine/window.js`: it sends on while the page
/// has answered for all but fewer than 16 packets and 8 MiB.
#[derive(Default)]
struct Engine {
    packets: usize,
    bytes: usize,
}

impl Engine {
    const PACKETS: usize = 16;
    const BYTES: usize = 8 * 1024 * 1024;

    fn may_send(&self) -> bool {
        self.packets < Self::PACKETS && self.bytes < Self::BYTES
    }

    /// The page got a packet and answers for it unless the engine has to wait.
    fn send(&mut self, inbox: &mut Inbox<Packet>, packet: Packet, bytes: usize) {
        assert_eq!(inbox.push(packet, bytes, replaces), Ok(()));
        if inbox.holds() {
            self.packets += 1;
            self.bytes += bytes;
        }
    }

    /// The page admitted a packet. Once it has caught up it answers for all.
    fn admit(&mut self, inbox: &mut Inbox<Packet>) -> Option<Packet> {
        let packet = inbox.pop();
        if inbox.resumes() {
            (self.packets, self.bytes) = (0, 0);
        }
        packet
    }
}

#[test]
fn the_engine_waits_from_the_hold_mark_until_the_page_is_under_it_again() {
    let mut inbox = Inbox::default();
    for i in 0..HOLD as u32 - 1 {
        push(&mut inbox, Packet::Chunk(i));
        assert!(!inbox.holds(), "the engine waited at {i} packets");
    }
    // The packet that reaches the mark, and two that were on their way.
    for i in 0..3 {
        push(&mut inbox, Packet::Chunk(i));
        assert!(inbox.holds());
    }
    for _ in 0..2 {
        inbox.pop();
        assert!(!inbox.resumes() && inbox.holds());
    }
    inbox.pop();
    assert_eq!(inbox.len(), HOLD - 1);
    assert!(inbox.resumes());
    // Only once, and the engine may send again.
    assert!(!inbox.resumes() && !inbox.holds());
}

#[test]
fn a_few_large_packets_make_the_engine_wait_too() {
    let mut inbox = Inbox::default();
    for i in 0..(HOLD_BYTES / PACKET) as u32 - 1 {
        assert_eq!(inbox.push(Packet::Chunk(i), PACKET, replaces), Ok(()));
        assert!(!inbox.holds());
    }
    assert_eq!(inbox.push(Packet::Chunk(0), PACKET, replaces), Ok(()));
    assert!(inbox.holds());
    inbox.pop();
    assert!(inbox.resumes());
}

/// While the engine waits, its port reads no input, and a character lets go
/// of its keys after 250 ms without one. So the wait ends with the packets
/// that caused it: the page admits as many as it kept back, and no more.
#[test]
fn the_engine_waits_no_longer_than_the_page_takes_for_what_it_kept_back() {
    for bytes in [10, 64 * 1024, PACKET] {
        let mut inbox = Inbox::default();
        let mut engine = Engine::default();
        while engine.may_send() {
            engine.send(&mut inbox, Packet::Chunk(0), bytes);
        }
        let kept_back = engine.packets;
        assert!((1..=Engine::PACKETS).contains(&kept_back));
        let mut admitted = 0;
        while !engine.may_send() {
            assert!(engine.admit(&mut inbox).is_some());
            admitted += 1;
        }
        assert_eq!(admitted, kept_back, "with packets of {bytes} bytes");
    }
}

#[test]
fn a_page_that_admits_nothing_never_fills_up() {
    // Small packets meet the limit on their number, the largest that on bytes.
    for bytes in [10, PACKET] {
        let mut inbox = Inbox::default();
        let mut engine = Engine::default();
        let mut sent = 0;
        while engine.may_send() {
            engine.send(&mut inbox, Packet::Chunk(sent), bytes);
            sent += 1;
        }
        assert!(inbox.holds());
        assert!(inbox.len() < HOLD + Engine::PACKETS);
        assert!(sent as usize * bytes < HOLD_BYTES + Engine::BYTES + PACKET);
        // Far from where the session would end.
        assert!(HOLD + Engine::PACKETS <= PACKETS / 2);
        assert!(HOLD_BYTES + Engine::BYTES + PACKET <= BYTES / 2);
    }
}

#[test]
fn a_page_slower_than_the_engine_gets_every_packet_in_order() {
    let mut inbox = Inbox::default();
    let mut engine = Engine::default();
    let (mut sent, mut admitted, mut waits, mut most) = (0u32, Vec::new(), 0, 0);
    while admitted.len() < 20_000 {
        // The engine has up to 48 packets for each frame. A frame admits 32.
        for _ in 0..48 {
            if !engine.may_send() {
                waits += 1;
                break;
            }
            engine.send(&mut inbox, Packet::Edit(sent), 10);
            sent += 1;
        }
        most = most.max(inbox.len());
        admitted.extend((0..32).map_while(|_| engine.admit(&mut inbox)));
    }
    assert!(waits > 0 && most < HOLD + Engine::PACKETS);
    let order: Vec<_> = (0..admitted.len() as u32).map(Packet::Edit).collect();
    assert_eq!(admitted, order);
    // The engine goes on as soon as the page has caught up.
    while engine.admit(&mut inbox).is_some() {}
    assert!(engine.may_send() && !inbox.holds());
}

#[test]
fn snapshots_that_replace_each_other_while_the_engine_waits_are_answered_for() {
    let mut inbox = Inbox::default();
    let mut engine = Engine::default();
    for i in 0..HOLD as u32 {
        engine.send(&mut inbox, Packet::Chunk(i), 10);
    }
    // The rest of the engine's window is snapshots. Each replaces the last.
    let mut snapshots = 0;
    while engine.may_send() {
        engine.send(&mut inbox, Packet::Snapshot(snapshots), 10);
        snapshots += 1;
    }
    assert_eq!(snapshots as usize, Engine::PACKETS - 1);
    assert_eq!(inbox.len(), HOLD + 1);
    while engine.admit(&mut inbox).is_some() {}
    assert!(engine.may_send());
}

#[test]
fn a_hidden_page_drains_until_the_engine_may_send_again() {
    // Too few packets for the high-water mark, held by their bytes alone.
    let mut inbox = Inbox::default();
    let mut engine = Engine::default();
    while engine.may_send() {
        engine.send(&mut inbox, Packet::Chunk(0), PACKET);
    }
    assert!(inbox.len() < HIGH_WATER);
    let mut events = 0;
    while inbox.wants_drain(true) {
        events += 1;
        assert!(inbox.drain_arrived(true));
        // A drain admits what fits into a millisecond, at least one packet.
        engine.admit(&mut inbox);
    }
    assert!(events > 0 && engine.may_send());
}

#[test]
fn a_page_that_hides_or_gets_its_renderer_while_the_engine_waits_can_ask_for_a_drain() {
    let mut inbox = Inbox::default();
    for i in 0..HOLD as u32 {
        push(&mut inbox, Packet::Chunk(i));
    }
    // Visible, so the frames were to admit them. Nothing more arrives now.
    assert!(inbox.holds() && !inbox.wants_drain(false));
    assert!(inbox.wants_drain(true));
}
