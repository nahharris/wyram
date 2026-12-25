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
        inbox.answers();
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

// web/check.sh imports the shipped JS constants. Standalone cargo tests need no Node.
#[test]
fn the_workers_window_matches_the_inbox() {
    if let Ok(limits) = std::env::var("WYRAM_WINDOW") {
        assert_eq!(limits, format!("{WINDOW_PACKETS} {WINDOW_BYTES}"));
    }
    assert_eq!(WINDOW_BYTES % WINDOW_PACKETS, 0);
    assert!(2 * PACKET <= WINDOW_BYTES);
    assert!(PREBUFFER + WINDOW_BYTES + PACKET <= BYTES);
    assert!((PREBUFFER + WINDOW_BYTES + PACKET) / charge(0) <= PACKETS);
}

const SMALL_LIMIT: usize = PREBUFFER / (WINDOW_BYTES / WINDOW_PACKETS);

/// The worker counts each packet until it hears that packet's answer.
#[derive(Default)]
struct Engine {
    waiting: VecDeque<usize>,
}

impl Engine {
    fn may_send(&self) -> bool {
        self.waiting.len() < WINDOW_PACKETS && self.waiting.iter().sum::<usize>() < WINDOW_BYTES
    }

    fn send(&mut self, inbox: &mut Inbox<Packet>, packet: Packet, bytes: usize) {
        assert!(self.may_send());
        assert_eq!(inbox.push(packet, bytes, replaces), Ok(()));
        if inbox.holds() {
            self.waiting
                .push_back(bytes.max(WINDOW_BYTES / WINDOW_PACKETS));
        }
    }

    fn admit(&mut self, inbox: &mut Inbox<Packet>) -> Option<Packet> {
        let packet = inbox.pop();
        for _ in 0..inbox.answers() {
            self.waiting.pop_front().unwrap();
        }
        packet
    }
}

#[test]
fn each_admission_returns_only_the_credit_it_freed() {
    let mut inbox = Inbox::default();
    for i in 0..SMALL_LIMIT as u32 {
        push(&mut inbox, Packet::Edit(i));
        assert!(!inbox.holds());
    }
    // Eight tiny admissions pay for the first maximum packet, never both.
    for i in 0..2 {
        inbox.push(Packet::Chunk(i), PACKET, replaces).unwrap();
        assert!(inbox.holds());
    }
    for i in 0..16 {
        assert_eq!(inbox.pop(), Some(Packet::Edit(i)));
        assert_eq!(inbox.answers(), usize::from(i == 7 || i == 15));
    }
    assert!(!inbox.holds());
}

#[test]
fn empty_batches_followed_by_full_batches_never_cost_more_than_16_admissions_per_wait() {
    // WYC2 magic and count, then 16 keys, revisions, sizes and optional block data.
    let empty = 6 + 16 * 22;
    let full = empty + 16 * 8192;
    let mut inbox = Inbox::default();
    let mut engine = Engine::default();
    let mut admitted = 0;
    for i in 0..175 {
        engine.send(
            &mut inbox,
            Packet::Chunk(i),
            if i < 32 { empty } else { full },
        );
        let start = admitted;
        while !engine.may_send() {
            assert_eq!(engine.admit(&mut inbox), Some(Packet::Chunk(admitted)));
            admitted += 1;
        }
        assert!(
            admitted - start <= 16,
            "needed {} admissions",
            admitted - start
        );
    }
}

#[test]
fn repeated_tiny_and_maximum_bursts_return_only_whole_answers_without_overflow() {
    let mut inbox = Inbox::default();
    let mut engine = Engine::default();
    let mut admitted = 0;
    let mut longest = 0;
    // Seven extra tiny packets put the window just below its limit after one
    // maximum packet. The next maximum packet takes it to 11.5 MiB.
    let bursts = [10; 71]
        .into_iter()
        .chain([PACKET; 64])
        .cycle()
        .take(10_000);
    for (i, bytes) in bursts.enumerate() {
        engine.send(&mut inbox, Packet::Edit(i as u32), bytes);
        let start = admitted;
        while !engine.may_send() {
            assert_eq!(engine.admit(&mut inbox), Some(Packet::Edit(admitted)));
            admitted += 1;
        }
        longest = longest.max(admitted - start);
    }
    assert_eq!(longest, 15);
    for i in admitted..10_000 {
        assert_eq!(engine.admit(&mut inbox), Some(Packet::Edit(i)));
    }
    assert!(engine.waiting.is_empty() && inbox.is_empty());
}

#[test]
fn a_page_that_admits_nothing_never_fills_up() {
    for (bytes, limit) in [(10, 80), (PACKET, 10)] {
        let mut inbox = Inbox::default();
        let mut engine = Engine::default();
        while engine.may_send() {
            engine.send(&mut inbox, Packet::Chunk(0), bytes);
        }
        assert_eq!(inbox.len(), limit);
        assert!(inbox.holds());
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
    assert!(waits > 0 && most <= SMALL_LIMIT + WINDOW_PACKETS);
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
    for i in 0..=SMALL_LIMIT as u32 {
        engine.send(&mut inbox, Packet::Chunk(i), 10);
    }
    // The rest of the engine's window is snapshots. Each replaces the last.
    let mut snapshots = 0;
    while engine.may_send() {
        engine.send(&mut inbox, Packet::Snapshot(snapshots), 10);
        snapshots += 1;
    }
    assert_eq!(snapshots as usize, WINDOW_PACKETS - 1);
    assert_eq!(inbox.len(), SMALL_LIMIT + 2);
    while engine.admit(&mut inbox).is_some() {}
    assert!(engine.waiting.is_empty());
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
    for i in 0..=SMALL_LIMIT as u32 {
        push(&mut inbox, Packet::Chunk(i));
    }
    // Visible, so the frames were to admit them. Nothing more arrives now.
    assert!(inbox.holds() && !inbox.wants_drain(false));
    assert!(inbox.wants_drain(true));
}
