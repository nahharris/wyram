//! Packets from the engine that wait for the canvas thread, and when a page
//! may admit them outside a frame.
//!
//! A visible page admits packets only in its frames, within the same budget
//! as the Windows client. A hidden page gets no frames, so it drains with one
//! event at a time from the high-water mark. Each event admits one batch.
//!
//! Each packet costs at least one window slot. The inbox answers immediately
//! up to PREBUFFER. Above it, each answer needs its own space. The total cost
//! minus unanswered cost never exceeds PREBUFFER, even when snapshots merge.
//! The worker stops at WINDOW_BYTES, overshooting by less than one PACKET.
//! Thus less than 44 MiB (at most 87 packets) can wait here.
//!
//! A full window needs to recover at most PACKET to send again. Rounding up
//! to whole FIFO answers costs less than another PACKET. Even 16 tiny pops
//! free that much. This bounds admissions, assuming messages and answers are
//! delivered and frames or hidden drains run. It doesn't bound elapsed time.
use std::collections::VecDeque;

mod lease;
pub use lease::Lease;

/// Beyond either limit the session ends. Nothing is dropped to make room.
pub const PACKETS: usize = 2048;
pub const BYTES: usize = 64 * 1024 * 1024;
/// The largest packet the client takes from the engine.
pub const PACKET: usize = 4 * 1024 * 1024;
/// A hidden page starts to drain at this many waiting packets.
pub const HIGH_WATER: usize = 64;
/// Keep one full frame's worth of ordinary packets ready, plus another
/// frame to absorb bursts. The worker's window is additional.
const PREBUFFER: usize = 32 * 1024 * 1024;
const WINDOW_PACKETS: usize = 16;
const WINDOW_BYTES: usize = 8 * 1024 * 1024;

fn charge(bytes: usize) -> usize {
    bytes.max(WINDOW_BYTES / WINDOW_PACKETS)
}

/// The page is not keeping up with the world.
#[derive(Debug, PartialEq, Eq)]
pub struct Full;

pub struct Inbox<P> {
    packets: VecDeque<(P, usize)>,
    bytes: usize,
    drain_posted: bool,
    cost: usize,
    unanswered: VecDeque<usize>,
    debt: usize,
}

impl<P> Default for Inbox<P> {
    fn default() -> Self {
        Self {
            packets: VecDeque::new(),
            bytes: 0,
            drain_posted: false,
            cost: 0,
            unanswered: VecDeque::new(),
            debt: 0,
        }
    }
}

impl<P> Inbox<P> {
    /// `replaces(last, new)` tells whether the new packet makes the one just
    /// before it redundant. Packets further back keep their place, so nothing
    /// overtakes an edit.
    pub fn push(
        &mut self,
        packet: P,
        bytes: usize,
        replaces: impl FnOnce(&P, &P) -> bool,
    ) -> Result<(), Full> {
        if let Some((last, _)) = self.packets.back()
            && replaces(last, &packet)
        {
            self.pop_back();
        }
        if self.packets.len() >= PACKETS || self.bytes + bytes > BYTES {
            return Err(Full);
        }
        self.bytes += bytes;
        self.packets.push_back((packet, bytes));
        let cost = charge(bytes);
        self.cost += cost;
        if self.cost > PREBUFFER || self.holds() {
            self.unanswered.push_back(cost);
            self.debt += cost;
        }
        Ok(())
    }

    /// Defer this packet's answer if true after a push. A replaced snapshot
    /// still needs its own answer, even though it no longer takes up space.
    pub fn holds(&self) -> bool {
        !self.unanswered.is_empty()
    }

    /// After a pop, return credit for whole packets in arrival order.
    pub fn answers(&mut self) -> usize {
        let before = self.unanswered.len();
        while let Some(&cost) = self.unanswered.front() {
            if self.cost > PREBUFFER + (self.debt - cost) {
                break;
            }
            self.debt -= cost;
            self.unanswered.pop_front();
        }
        before - self.unanswered.len()
    }

    pub fn pop(&mut self) -> Option<P> {
        let (packet, bytes) = self.packets.pop_front()?;
        self.bytes -= bytes;
        self.cost -= charge(bytes);
        Some(packet)
    }

    fn pop_back(&mut self) {
        if let Some((_, bytes)) = self.packets.pop_back() {
            self.bytes -= bytes;
            self.cost -= charge(bytes);
        }
    }

    pub fn len(&self) -> usize {
        self.packets.len()
    }

    pub fn is_empty(&self) -> bool {
        self.packets.is_empty()
    }

    /// Whether the caller must post one drain event now. Ask after each push
    /// and after each batch that a drain admitted. Nothing arrives while the
    /// engine waits, so then ask also when the page hides and when it gets
    /// its renderer.
    pub fn wants_drain(&mut self, hidden: bool) -> bool {
        let behind = self.holds() || self.packets.len() >= HIGH_WATER;
        let post = hidden && !self.drain_posted && behind;
        self.drain_posted |= post;
        post
    }

    /// The posted event arrived. Whether to admit one batch now. A page that
    /// became visible in the meantime leaves the packets to its next frame.
    pub fn drain_arrived(&mut self, hidden: bool) -> bool {
        self.drain_posted = false;
        hidden
    }
}

#[cfg(test)]
mod tests;
