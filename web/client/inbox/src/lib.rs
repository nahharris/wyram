//! Packets from the engine that wait for the canvas thread, and when a page
//! may admit them outside a frame.
//!
//! A visible page admits packets only in its frames, within the same budget
//! as the Windows client. A hidden page gets no frames, so it drains with one
//! event at a time from the high-water mark. Each event admits one batch.
use std::collections::VecDeque;

/// Beyond either limit the session ends. Nothing is dropped to make room.
pub const PACKETS: usize = 2048;
pub const BYTES: usize = 64 * 1024 * 1024;
/// A hidden page starts to drain at this many waiting packets.
pub const HIGH_WATER: usize = 64;

/// The page is not keeping up with the world.
#[derive(Debug, PartialEq, Eq)]
pub struct Full;

pub struct Inbox<P> {
    packets: VecDeque<(P, usize)>,
    bytes: usize,
    drain_posted: bool,
}

impl<P> Default for Inbox<P> {
    fn default() -> Self {
        Self {
            packets: VecDeque::new(),
            bytes: 0,
            drain_posted: false,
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
        Ok(())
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
    /// and after each batch that a drain admitted.
    pub fn wants_drain(&mut self, hidden: bool) -> bool {
        let post = hidden && !self.drain_posted && self.packets.len() >= HIGH_WATER;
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
