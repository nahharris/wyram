//! Diagnostic records share a bounded writer. Producers never wait for the
//! consumer or the disk. A full or closed channel is counted as missing data.
use crate::packet::ClientPacket;
use serde_json::{Value, json};
use std::fs::File;
use std::io::Write;
use std::sync::OnceLock;
use std::sync::atomic::{AtomicU64, Ordering::Relaxed};
use std::sync::mpsc::{SyncSender, sync_channel};
use std::thread::JoinHandle;
use std::time::Instant;

struct Sink {
    start: Instant,
    tx: SyncSender<Option<Value>>,
    lost: AtomicU64,
}
static SINK: OnceLock<Sink> = OnceLock::new();

pub struct Writer(JoinHandle<()>);

pub fn start() -> Option<Writer> {
    let path = std::env::var_os("WYRAM_CLIENT_EVENTS")?;
    let mut file = File::create_new(path)
        .map_err(|e| eprintln!("Event capture unavailable: {e}"))
        .ok()?;
    let (tx, rx) = sync_channel::<Option<Value>>(1024);
    SINK.set(Sink {
        start: Instant::now(),
        tx,
        lost: AtomicU64::new(0),
    })
    .ok()?;
    Some(Writer(std::thread::spawn(move || {
        let mut line = Vec::new();
        while let Ok(Some(row)) = rx.recv() {
            line.clear();
            if serde_json::to_writer(&mut line, &row).is_err() {
                break;
            }
            line.push(b'\n');
            if let Err(e) = file.write_all(&line) {
                eprintln!("Event capture failed: {e}");
                break;
            }
        }
    })))
}

impl Writer {
    // Only after the render loop has ended. No waiting on the game pipe.
    pub fn finish(self) {
        if let Some(sink) = SINK.get() {
            let _ = sink.tx.send(None);
        }
        let _ = self.0.join();
    }
}

pub fn enabled() -> bool {
    SINK.get().is_some()
}

fn record(mut row: Value) {
    if let Some(sink) = SINK.get() {
        row["time_us"] = (sink.start.elapsed().as_micros() as u64).into();
        row["dropped_events"] = sink.lost.load(Relaxed).into();
        if sink.tx.try_send(Some(row)).is_err() {
            sink.lost.fetch_add(1, Relaxed);
        }
    }
}

#[derive(Default)]
pub struct Packet {
    id: u64,
    pub bytes: usize,
}

impl Packet {
    pub fn new(packet: &ClientPacket) -> Self {
        static NEXT: AtomicU64 = AtomicU64::new(1);
        if !enabled() {
            return Self::default();
        }
        let bytes = serde_json::to_vec(packet).map_or(0, |body| body.len() + 4);
        Self {
            id: NEXT.fetch_add(1, Relaxed),
            bytes,
        }
    }

    pub fn note(&self, packet: &ClientPacket, fate: &str, queued: Option<usize>, at: Instant) {
        if self.id == 0 {
            return;
        }
        let mut row = match packet {
            ClientPacket::Input {
                epoch, sequence, ..
            } => json!({"kind":"input","sequence":sequence,"epoch":epoch}),
            ClientPacket::Edit { x, y, z, id } => json!({"kind":"edit","at":[x,y,z],"block":id}),
            _ => json!({"kind":"control"}),
        };
        row["packet"] = self.id.into();
        row["wire_bytes"] = self.bytes.into();
        row["queued_bytes"] = queued.into();
        row["age_us"] = (at.elapsed().as_micros() as u64).into();
        row["fate"] = fate.into();
        record(row);
    }
}

pub fn mesh(kind: &str, chunk: [i32; 3], revision: u64, generation: u64, frame: Option<u64>) {
    if revision > 0 && enabled() {
        record(
            json!({"kind":kind, "chunk":chunk, "revision":revision, "generation":generation,"frame_id":frame}),
        );
    }
}

// At most one entry per resident edited chunk. Invalidation can happen
// after upload and before the draw. Recheck the generation on presentation.
#[derive(Default)]
pub struct Receipts {
    uploaded: std::collections::HashMap<[i32; 3], (u64, u64, bool)>,
}

impl Receipts {
    pub fn upload(&mut self, key: [i32; 3], revision: u64, generation: u64, bytes: usize) {
        if bytes == 0 || revision == 0 {
            self.forget(key);
            mesh("empty", key, revision, generation, None);
            return;
        }
        let presented = self
            .uploaded
            .get(&key)
            .is_some_and(|(prior, _, seen)| *prior == revision && *seen);
        self.uploaded.insert(key, (revision, generation, presented));
        mesh("upload", key, revision, generation, None);
    }

    pub fn forget(&mut self, key: [i32; 3]) {
        self.uploaded.remove(&key);
    }

    pub fn present(
        &mut self,
        world: &crate::world::VoxelWorld,
        frame: u64,
        drawn: impl Fn(&[i32; 3]) -> bool,
    ) {
        for (&key, &mut (revision, generation, ref mut seen)) in &mut self.uploaded {
            if !*seen && frame > 0 && world.mesh_is_current(key, generation) && drawn(&key) {
                mesh("present", key, revision, generation, Some(frame));
                *seen = true;
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::world::VoxelWorld;

    #[test]
    fn old_geometry_cannot_acknowledge_a_replacement() {
        let mut receipts = Receipts::default();
        let mut world = VoxelWorld::default();
        let key = [2, 0, 0];
        assert!(world.receive_packed(key, 1, vec![1, 0]));
        let (_, old) = world.mesh_stamp(key).unwrap();
        receipts.upload(key, 1, old, 16);
        assert!(world.receive_packed(key, 2, vec![2, 0]));
        receipts.present(&world, 4, |_| true);
        assert!(!receipts.uploaded[&key].2);
        let (_, new) = world.mesh_stamp(key).unwrap();
        receipts.upload(key, 2, new, 16);
        receipts.present(&world, 5, |_| false);
        assert!(!receipts.uploaded[&key].2);
        receipts.present(&world, 6, |_| true);
        assert!(receipts.uploaded[&key].2);
        receipts.forget(key);
        assert!(receipts.uploaded.is_empty());
    }
}
