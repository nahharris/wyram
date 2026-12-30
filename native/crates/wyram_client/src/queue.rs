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
    #[cfg(diagnostics)]
    pub evidence: crate::events::Packet,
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
    #[cfg(diagnostics)]
    pub bytes: usize,
}

impl Default for Queue {
    fn default() -> Self {
        Self {
            pending: VecDeque::with_capacity(EDIT_CAPACITY + 2),
            edits: 0,
            capabilities_announced: false,
            #[cfg(diagnostics)]
            coalesced_inputs: 0,
            #[cfg(diagnostics)]
            bytes: 0,
        }
    }
}

impl Queue {
    pub fn push(&mut self, packet: ClientPacket) -> Result<(), Full> {
        #[cfg(diagnostics)]
        let queued_at = Instant::now();
        #[cfg(diagnostics)]
        let evidence = crate::events::Packet::new(&packet);
        match packet {
            ClientPacket::Capabilities { .. } => {
                if self.capabilities_announced {
                    return Ok(());
                }
                self.capabilities_announced = true;
            }
            // Only the latest view distance matters.
            ClientPacket::View { .. } => {
                #[cfg(diagnostics)]
                if let Some(old) = self
                    .pending
                    .iter()
                    .find(|p| matches!(p.packet, ClientPacket::View { .. }))
                {
                    self.bytes -= old.evidence.bytes;
                    old.evidence
                        .note(&old.packet, "coalesced", Some(self.bytes), old.queued_at);
                }
                self.pending
                    .retain(|p| !matches!(p.packet, ClientPacket::View { .. }));
            }
            ClientPacket::PassTime { .. }
            | ClientPacket::SetWeather { .. }
            | ClientPacket::Take { .. }
            | ClientPacket::Move { .. }
            | ClientPacket::SetPlayMode { .. } => {}
            #[cfg(diagnostics)]
            ClientPacket::Play(_) => {}
            // Nothing is lost, because every input carries the counted presses.
            ClientPacket::Input { .. } => {
                if let Some(index) = self
                    .pending
                    .iter()
                    .position(|p| matches!(p.packet, ClientPacket::Input { .. }))
                {
                    #[cfg(diagnostics)]
                    {
                        let old = &self.pending[index];
                        self.bytes -= old.evidence.bytes;
                        old.evidence.note(
                            &old.packet,
                            "coalesced",
                            Some(self.bytes),
                            old.queued_at,
                        );
                    }
                    self.pending.remove(index);
                    #[cfg(diagnostics)]
                    {
                        self.coalesced_inputs += 1;
                    }
                }
            }
            ClientPacket::Edit { .. } | ClientPacket::UseHand { .. } => {
                if self.edits == EDIT_CAPACITY {
                    #[cfg(diagnostics)]
                    evidence.note(&packet, "dropped_full", Some(self.bytes), queued_at);
                    return Err(Full);
                }
                self.edits += 1;
            }
        }
        #[cfg(diagnostics)]
        {
            self.bytes += evidence.bytes;
            evidence.note(&packet, "queued", Some(self.bytes), queued_at);
        }
        self.pending.push_back(Pending {
            #[cfg(diagnostics)]
            evidence,
            packet,
            #[cfg(diagnostics)]
            queued_at,
        });
        Ok(())
    }

    pub fn pop(&mut self) -> Option<Pending> {
        let next = self.pending.pop_front()?;
        #[cfg(diagnostics)]
        {
            self.bytes -= next.evidence.bytes;
            next.evidence
                .note(&next.packet, "writing", Some(self.bytes), next.queued_at);
        }
        if matches!(
            next.packet,
            ClientPacket::Edit { .. } | ClientPacket::UseHand { .. }
        ) {
            self.edits -= 1;
        }
        Some(next)
    }

    pub fn len(&self) -> usize {
        self.pending.len()
    }

    pub fn clear(&mut self) {
        #[cfg(diagnostics)]
        {
            for pending in &self.pending {
                pending.evidence.note(
                    &pending.packet,
                    "lost_disconnect",
                    Some(0),
                    pending.queued_at,
                );
            }
            self.bytes = 0;
        }
        self.pending.clear();
        self.edits = 0;
    }
}

#[cfg(test)]
#[path = "queue_tests.rs"]
mod tests;
