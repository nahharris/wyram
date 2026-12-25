//! The packets that wait to be sent, and which of them a newer one replaces.
use crate::packet::ClientPacket;
use std::collections::VecDeque;
#[cfg(diagnostics)]
use std::time::Instant;

pub const EDIT_CAPACITY: usize = 128;

pub struct Pending {
    pub packet: ClientPacket,
    #[cfg(diagnostics)]
    pub queued_at: Instant,
}

/// There are too many edits already.
#[derive(Debug, PartialEq, Eq)]
pub struct Full;

pub struct Queue {
    pending: VecDeque<Pending>,
    edits: usize,
    capabilities_announced: bool,
    #[cfg(diagnostics)]
    pub coalesced_inputs: u64,
}

impl Default for Queue {
    fn default() -> Self {
        Self {
            pending: VecDeque::with_capacity(EDIT_CAPACITY + 2),
            edits: 0,
            capabilities_announced: false,
            #[cfg(diagnostics)]
            coalesced_inputs: 0,
        }
    }
}

impl Queue {
    pub fn push(&mut self, packet: ClientPacket) -> Result<(), Full> {
        match packet {
            ClientPacket::Capabilities { .. } => {
                if self.capabilities_announced {
                    return Ok(());
                }
                self.capabilities_announced = true;
            }
            // Only the latest view distance matters.
            ClientPacket::View { .. } => {
                self.pending
                    .retain(|p| !matches!(p.packet, ClientPacket::View { .. }));
            }
            ClientPacket::PassTime { .. } | ClientPacket::SetWeather { .. } => {}
            // Nothing is lost, because every input carries the counted presses.
            ClientPacket::Input { .. } => {
                if let Some(index) = self
                    .pending
                    .iter()
                    .position(|p| matches!(p.packet, ClientPacket::Input { .. }))
                {
                    self.pending.remove(index);
                    #[cfg(diagnostics)]
                    {
                        self.coalesced_inputs += 1;
                    }
                }
            }
            ClientPacket::Edit { .. } => {
                if self.edits == EDIT_CAPACITY {
                    return Err(Full);
                }
                self.edits += 1;
            }
        }
        self.pending.push_back(Pending {
            packet,
            #[cfg(diagnostics)]
            queued_at: Instant::now(),
        });
        Ok(())
    }

    pub fn pop(&mut self) -> Option<Pending> {
        let next = self.pending.pop_front()?;
        if matches!(next.packet, ClientPacket::Edit { .. }) {
            self.edits -= 1;
        }
        Some(next)
    }

    pub fn len(&self) -> usize {
        self.pending.len()
    }

    pub fn clear(&mut self) {
        self.pending.clear();
        self.edits = 0;
    }
}

#[cfg(test)]
#[path = "queue_tests.rs"]
mod tests;
