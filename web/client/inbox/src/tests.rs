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
        assert_eq!(inbox.push(Packet::Snapshot(i), BYTES / 4, replaces), Ok(()));
        assert!(!inbox.wants_drain(true));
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
