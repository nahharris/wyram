//! Packets from the engine that wait for the canvas thread, and when a page
//! may admit them outside a frame.
//!
//! A visible page admits packets only in its frames, within the same budget
//! as the Windows client. A hidden page gets no frames, so it drains with one
//! event at a time from the high-water mark. Each event admits one batch.
//!
//! A page that admits less than the engine sends makes the engine wait. From
//! a hold mark on it answers for no packet until it is under the mark again.
//! The engine sends on while fewer than 16 packets and 8 MiB are unanswered
//! (`web/engine/window.js`), so no more than `HOLD + 15` packets and
//! `HOLD_BYTES` + 8 MiB + one packet ever wait here. Both are less than half
//! of what ends the session.
//!
//! The engine's port reads no input while it waits, so the wait is as short
//! as the limit allows: it ends once the page has admitted as many packets
//! as it kept back, 16 at most. There is no lower mark to reach first.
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
/// The engine waits while this many packets or bytes wait here, or more.
pub const HOLD: usize = 512;
pub const HOLD_BYTES: usize = 16 * 1024 * 1024;

/// The page is not keeping up with the world.
#[derive(Debug, PartialEq, Eq)]
pub struct Full;

pub struct Inbox<P> {
    packets: VecDeque<(P, usize)>,
    bytes: usize,
    drain_posted: bool,
    holding: bool,
}

impl<P> Default for Inbox<P> {
    fn default() -> Self {
        Self {
            packets: VecDeque::new(),
            bytes: 0,
            drain_posted: false,
            holding: false,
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
        self.holding |= self.over();
        Ok(())
    }

    /// Whether the engine has to wait for the page. Ask after each push. The
    /// caller answers for no packet while this holds, whatever becomes of the
    /// packet: one that a later snapshot replaces still gets its answer.
    pub fn holds(&self) -> bool {
        self.holding
    }

    /// Whether the page is under the mark again since it made the engine
    /// wait. True once. The caller then answers for every packet it kept
    /// back. Ask after each pop.
    pub fn resumes(&mut self) -> bool {
        let resumes = self.holding && !self.over();
        self.holding &= !resumes;
        resumes
    }

    fn over(&self) -> bool {
        self.packets.len() >= HOLD || self.bytes >= HOLD_BYTES
    }

    pub fn pop(&mut self) -> Option<P> {
        let (packet, bytes) = self.packets.pop_front()?;
        self.bytes -= bytes;
        Some(packet)
    }

    fn pop_back(&mut self) {
        if let Some((_, bytes)) = self.packets.pop_back() {
            self.bytes -= bytes;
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
        let behind = self.holding || self.packets.len() >= HIGH_WATER;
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
