use crate::packet::ClientPacket;
use crate::queue::{Full, Queue};
use std::io::{self, Write};
use std::sync::{Arc, Condvar, Mutex};
use std::thread::JoinHandle;
#[cfg(diagnostics)]
use std::time::Instant;

#[derive(Debug, PartialEq, Eq)]
pub enum SendError {
    Full,
    Closed,
}

#[cfg(diagnostics)]
#[derive(Clone, Copy, Default)]
pub struct Snapshot {
    pub queued: usize,
    pub coalesced_inputs: u64,
    pub sent: u64,
    pub queue_max_ms: f64,
    pub write_max_ms: f64,
}

struct State {
    queue: Queue,
    closing: bool,
    failed: bool,
    #[cfg(diagnostics)]
    stats: Snapshot,
}

struct Shared {
    state: Mutex<State>,
    ready: Condvar,
}

pub struct Outbound {
    shared: Arc<Shared>,
}

impl Outbound {
    pub fn start<W, F>(mut output: W, on_error: F) -> (Self, JoinHandle<io::Result<W>>)
    where
        W: Write + Send + 'static,
        F: FnOnce(io::Error) + Send + 'static,
    {
        let shared = Arc::new(Shared {
            state: Mutex::new(State {
                queue: Queue::default(),
                closing: false,
                failed: false,
                #[cfg(diagnostics)]
                stats: Snapshot::default(),
            }),
            ready: Condvar::new(),
        });
        let worker_shared = shared.clone();
        let worker = std::thread::spawn(move || {
            loop {
                let pending = {
                    let mut state = worker_shared.state.lock().unwrap();
                    while state.queue.len() == 0 && !state.closing {
                        state = worker_shared.ready.wait(state).unwrap();
                    }
                    let Some(pending) = state.queue.pop() else {
                        break;
                    };
                    #[cfg(diagnostics)]
                    {
                        state.stats.queued = state.queue.len();
                        state.stats.queue_max_ms = state
                            .stats
                            .queue_max_ms
                            .max(pending.queued_at.elapsed().as_secs_f64() * 1000.0);
                    }
                    pending
                };
                // No queue lock is held while serializing, writing or flushing.
                #[cfg(diagnostics)]
                let start = Instant::now();
                if let Err(error) = write_packet(&mut output, &pending.packet) {
                    {
                        let mut state = worker_shared.state.lock().unwrap();
                        #[cfg(diagnostics)]
                        pending.evidence.note(
                            &pending.packet,
                            "disconnected",
                            Some(state.queue.bytes),
                            pending.queued_at,
                        );
                        state.failed = true;
                        state.queue.clear();
                        #[cfg(diagnostics)]
                        {
                            state.stats.queued = 0;
                        }
                    }
                    let returned = io::Error::new(error.kind(), error.to_string());
                    on_error(error);
                    return Err(returned);
                }
                #[cfg(diagnostics)]
                {
                    let mut state = worker_shared.state.lock().unwrap();
                    pending.evidence.note(
                        &pending.packet,
                        "sent",
                        Some(state.queue.bytes),
                        pending.queued_at,
                    );
                    state.stats.sent += 1;
                    state.stats.write_max_ms = state
                        .stats
                        .write_max_ms
                        .max(start.elapsed().as_secs_f64() * 1000.0);
                }
            }
            Ok(output)
        });
        (Self { shared }, worker)
    }

    pub fn send(&self, packet: ClientPacket) -> Result<(), SendError> {
        let mut state = self.shared.state.lock().unwrap();
        if state.failed || state.closing {
            #[cfg(diagnostics)]
            crate::events::Packet::new(&packet).note(
                &packet,
                "closed",
                Some(state.queue.bytes),
                Instant::now(),
            );
            return Err(SendError::Closed);
        }
        state.queue.push(packet).map_err(|Full| SendError::Full)?;
        #[cfg(diagnostics)]
        {
            state.stats.coalesced_inputs = state.queue.coalesced_inputs;
            state.stats.queued = state.queue.len();
        }
        drop(state);
        self.shared.ready.notify_one();
        Ok(())
    }

    #[cfg(diagnostics)]
    pub fn snapshot(&self) -> Snapshot {
        self.shared.state.lock().unwrap().stats
    }
}

impl Drop for Outbound {
    fn drop(&mut self) {
        self.shared.state.lock().unwrap().closing = true;
        self.shared.ready.notify_one();
        // Do not join: an OS pipe write may be stuck indefinitely. Process exit
        // terminates the worker; shutdown does not promise delivery or engine ACK.
    }
}

fn write_packet(output: &mut impl Write, packet: &ClientPacket) -> io::Result<()> {
    let bytes = serde_json::to_vec(packet).map_err(io::Error::other)?;
    let length = u32::try_from(bytes.len()).map_err(io::Error::other)?;
    output.write_all(&length.to_be_bytes())?;
    output.write_all(&bytes)?;
    output.flush()
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::queue::EDIT_CAPACITY;
    use std::sync::mpsc;
    use std::time::{Duration, Instant};

    fn edit(x: i32) -> ClientPacket {
        ClientPacket::Edit {
            x,
            y: 2,
            z: -3,
            id: 7,
        }
    }

    fn input(sequence: u64, running: bool) -> ClientPacket {
        ClientPacket::Input {
            #[cfg(diagnostics)]
            jump_frame: None,
            sequence,
            epoch: 0,
            intent: crate::Intent {
                forward: 1.0,
                right: 0.0,
                yaw: 0.0,
                pitch: 0.0,
                running,
                jump: false,
                jump_request: 0,
                roll_request: 0,
                flight_request: 0,
                hook_request: 0,
                hook_yaw: 0.0,
                hook_pitch: 0.0,
                hook: false,
                reeling: false,
                sneaking: false,
                crawling: false,
                rolling: false,
                punch_request: 0,
                punching: false,
                kick_request: 0,
                kicking: false,
                left_handed: false,
                weapon: None,
                cancel_actions: false,
            },
        }
    }

    struct GateWriter {
        entered: mpsc::Sender<()>,
        release: mpsc::Receiver<()>,
        bytes: Vec<u8>,
    }

    impl Write for GateWriter {
        fn write(&mut self, bytes: &[u8]) -> io::Result<usize> {
            if self.bytes.is_empty() {
                self.entered.send(()).unwrap();
                self.release.recv().unwrap();
            }
            self.bytes.extend_from_slice(bytes);
            Ok(bytes.len())
        }
        fn flush(&mut self) -> io::Result<()> {
            Ok(())
        }
    }

    fn waiting(outbound: &Outbound) -> usize {
        outbound.shared.state.lock().unwrap().queue.len()
    }

    fn decode(mut bytes: &[u8]) -> Vec<serde_json::Value> {
        let mut packets = Vec::new();
        while !bytes.is_empty() {
            let length = u32::from_be_bytes(bytes[..4].try_into().unwrap()) as usize;
            packets.push(serde_json::from_slice(&bytes[4..4 + length]).unwrap());
            bytes = &bytes[4 + length..];
        }
        packets
    }

    #[test]
    fn blocked_receiver_keeps_admission_bounded_and_edits_ordered() {
        let (entered_tx, entered_rx) = mpsc::channel();
        let (release_tx, release_rx) = mpsc::channel();
        let (outbound, worker) = Outbound::start(
            GateWriter {
                entered: entered_tx,
                release: release_rx,
                bytes: Vec::new(),
            },
            |_| panic!("unexpected connection failure"),
        );
        outbound.send(edit(-1)).unwrap();
        entered_rx.recv_timeout(Duration::from_secs(5)).unwrap();
        // If admission touches the pipe or the writer holds the queue lock,
        // this producer cannot finish until the gate is released.
        let producer = std::thread::spawn(move || {
            for x in 0..EDIT_CAPACITY as i32 {
                outbound.send(edit(x)).unwrap();
                outbound.send(input(x as u64, x % 2 == 0)).unwrap();
            }
            assert_eq!(outbound.send(edit(999)), Err(SendError::Full));
            assert_eq!(waiting(&outbound), EDIT_CAPACITY + 1);
            #[cfg(diagnostics)]
            assert_eq!(
                outbound.snapshot().coalesced_inputs,
                EDIT_CAPACITY as u64 - 1
            );
            outbound
        });
        let deadline = Instant::now() + Duration::from_secs(5);
        while !producer.is_finished() && Instant::now() < deadline {
            std::thread::sleep(Duration::from_millis(1));
        }
        let finished_without_receiver = producer.is_finished();
        release_tx.send(()).unwrap();
        let outbound = producer.join().unwrap();
        drop(outbound);
        let bytes = worker.join().unwrap().unwrap().bytes;
        assert!(finished_without_receiver, "producer waited for pipe I/O");
        let packets = decode(&bytes);
        assert_eq!(packets.len(), EDIT_CAPACITY + 2);
        for (index, packet) in packets[..EDIT_CAPACITY + 1].iter().enumerate() {
            assert_eq!(packet["type"], "edit");
            assert_eq!(packet["x"], index as i32 - 1);
            assert_eq!(packet["id"], 7);
        }
        assert_eq!(packets.last().unwrap()["type"], "input");
        assert_eq!(
            packets.last().unwrap()["sequence"],
            EDIT_CAPACITY as u64 - 1
        );
        assert_eq!(packets.last().unwrap()["running"], false);
    }

    #[test]
    fn repeated_capabilities_cannot_grow_a_blocked_outbound_queue() {
        let (entered_tx, entered_rx) = mpsc::channel();
        let (release_tx, release_rx) = mpsc::channel();
        let (outbound, worker) = Outbound::start(
            GateWriter {
                entered: entered_tx,
                release: release_rx,
                bytes: Vec::new(),
            },
            |_| panic!("unexpected connection failure"),
        );
        outbound.send(edit(-1)).unwrap();
        entered_rx.recv_timeout(Duration::from_secs(5)).unwrap();
        for _ in 0..1000 {
            outbound
                .send(ClientPacket::Capabilities {
                    chunk_protocol: 2,
                    forget_protocol: 1,
                    distant_protocol: 1,
                })
                .unwrap();
        }
        assert_eq!(waiting(&outbound), 1);
        release_tx.send(()).unwrap();
        drop(outbound);
        let packets = decode(&worker.join().unwrap().unwrap().bytes);
        assert_eq!(packets.len(), 2);
        assert_eq!(packets[1]["type"], "capabilities");
        assert_eq!(packets[1]["chunk_protocol"], 2);
    }

    #[test]
    fn counted_presses_survive_coalescing_with_released_keys() {
        let (entered_tx, entered_rx) = mpsc::channel();
        let (release_tx, release_rx) = mpsc::channel();
        let (outbound, worker) = Outbound::start(
            GateWriter {
                entered: entered_tx,
                release: release_rx,
                bytes: Vec::new(),
            },
            |_| panic!("unexpected connection failure"),
        );
        outbound.send(edit(1)).unwrap();
        entered_rx.recv_timeout(Duration::from_secs(5)).unwrap();
        let mut pressed = input(1, false);
        if let ClientPacket::Input { intent, .. } = &mut pressed {
            intent.jump = true;
            intent.jump_request = 1;
            intent.roll_request = 1;
            intent.flight_request = 1;
            intent.hook_request = 1;
        }
        outbound.send(pressed).unwrap();
        let mut released = input(2, false);
        if let ClientPacket::Input { intent, .. } = &mut released {
            intent.jump_request = 1;
            intent.roll_request = 1;
            intent.flight_request = 1;
            intent.hook_request = 1;
        }
        outbound.send(released).unwrap();
        release_tx.send(()).unwrap();
        drop(outbound);
        let packets = decode(&worker.join().unwrap().unwrap().bytes);
        assert_eq!(packets.len(), 2);
        assert_eq!(packets[1]["sequence"], 2);
        assert_eq!(packets[1]["jump_request"], 1);
        assert_eq!(packets[1]["roll_request"], 1);
        assert_eq!(packets[1]["flight_request"], 1);
        assert_eq!(packets[1]["hook_request"], 1);
        assert_eq!(packets[1]["jump"], false);
    }

    struct ClosedWriter;
    impl Write for ClosedWriter {
        fn write(&mut self, _: &[u8]) -> io::Result<usize> {
            Err(io::Error::new(io::ErrorKind::BrokenPipe, "receiver closed"))
        }
        fn flush(&mut self) -> io::Result<()> {
            Ok(())
        }
    }

    #[test]
    fn closed_receiver_notifies_once_and_rejects_further_packets() {
        let (tx, rx) = mpsc::channel();
        let (outbound, worker) = Outbound::start(ClosedWriter, move |error| {
            tx.send(error.kind()).unwrap();
        });
        outbound.send(edit(1)).unwrap();
        assert_eq!(
            rx.recv_timeout(Duration::from_secs(5)).unwrap(),
            io::ErrorKind::BrokenPipe
        );
        assert_eq!(outbound.send(edit(2)), Err(SendError::Closed));
        assert!(worker.join().unwrap().is_err());
        assert!(rx.try_recv().is_err());
    }

    #[cfg(windows)]
    #[test]
    fn windows_delayed_pipe_receiver_gets_every_admitted_edit() {
        use std::io::Read;
        use std::process::{Command, Stdio};
        let mut receiver = Command::new("powershell.exe")
            .args(["-NoProfile", "-NonInteractive", "-Command",
                "Start-Sleep -Milliseconds 200; [Console]::OpenStandardInput().CopyTo([Console]::OpenStandardOutput())"])
            .stdin(Stdio::piped()).stdout(Stdio::piped()).stderr(Stdio::null())
            .spawn().unwrap();
        let input = receiver.stdin.take().unwrap();
        let mut output = receiver.stdout.take().unwrap();
        let reader = std::thread::spawn(move || {
            let mut bytes = Vec::new();
            output.read_to_end(&mut bytes).unwrap();
            bytes
        });
        let (outbound, worker) = Outbound::start(input, |_| panic!("write failed"));
        let mut expected = Vec::new();
        for x in 0..EDIT_CAPACITY as i32 {
            outbound.send(edit(x)).unwrap();
            write_packet(&mut expected, &edit(x)).unwrap();
        }
        drop(outbound);
        drop(worker.join().unwrap().unwrap()); // Close stdin so CopyTo reaches EOF.
        assert!(receiver.wait().unwrap().success());
        assert_eq!(reader.join().unwrap(), expected);
    }

    #[cfg(windows)]
    #[test]
    fn windows_closed_anonymous_pipe_reports_broken_connection() {
        use std::process::{Command, Stdio};
        let mut receiver = Command::new("powershell.exe")
            .args(["-NoProfile", "-NonInteractive", "-Command", "exit 0"])
            .stdin(Stdio::piped())
            .stdout(Stdio::null())
            .stderr(Stdio::null())
            .spawn()
            .unwrap();
        let input = receiver.stdin.take().unwrap();
        assert!(receiver.wait().unwrap().success());
        let (tx, rx) = mpsc::channel();
        let (outbound, worker) = Outbound::start(input, move |error| {
            tx.send(error.kind()).unwrap();
        });
        outbound.send(edit(1)).unwrap();
        rx.recv_timeout(Duration::from_secs(5)).unwrap();
        assert_eq!(outbound.send(edit(2)), Err(SendError::Closed));
        assert!(worker.join().unwrap().is_err());
    }

    struct SlowWriter {
        bytes: Vec<u8>,
    }

    #[cfg(diagnostics)]
    #[test]
    #[ignore = "run separately with WYRAM_CLIENT_EVENTS set to a fresh JSONL path"]
    fn capture_stalled_connection() {
        let capture = crate::events::start().expect("fresh capture path");
        blocked_receiver_keeps_admission_bounded_and_edits_ordered();
        closed_receiver_notifies_once_and_rejects_further_packets();
        capture.finish();
        let bytes =
            std::fs::read_to_string(std::env::var_os("WYRAM_CLIENT_EVENTS").unwrap()).unwrap();
        let rows: Vec<serde_json::Value> = bytes
            .lines()
            .map(|s| serde_json::from_str(s).unwrap())
            .collect();
        assert!(rows.iter().all(|row| row["dropped_events"] == 0));
        let count = |fate: &str| rows.iter().filter(|r| r["fate"] == fate).count();
        assert_eq!(count("coalesced"), EDIT_CAPACITY - 1);
        assert_eq!(count("dropped_full"), 1);
        assert_eq!(count("disconnected"), 1);
        assert_eq!(count("closed"), 1);
        assert!(
            rows.iter()
                .any(|row| row["queued_bytes"].as_u64().unwrap() > 1000)
        );
        for queued in rows.iter().filter(|r| r["fate"] == "queued") {
            let terminal: Vec<_> = rows
                .iter()
                .filter(|r| {
                    r["packet"] == queued["packet"]
                        && matches!(
                            r["fate"].as_str(),
                            Some("sent" | "disconnected" | "coalesced" | "lost_disconnect")
                        )
                })
                .collect();
            assert_eq!(terminal.len(), 1);
            assert!(terminal[0]["age_us"].as_u64() >= queued["age_us"].as_u64());
        }
    }
    impl Write for SlowWriter {
        fn write(&mut self, bytes: &[u8]) -> io::Result<usize> {
            self.bytes.extend_from_slice(bytes);
            Ok(bytes.len())
        }
        fn flush(&mut self) -> io::Result<()> {
            std::thread::sleep(Duration::from_millis(2));
            Ok(())
        }
    }

    #[test]
    #[ignore = "manual matched slow-receiver benchmark; no timing thresholds in CI"]
    fn benchmark_outbound_backpressure() {
        let path = std::env::var_os("WYRAM_OUTBOUND_BENCH_OUTPUT").expect("set benchmark output");
        let mut capture = std::fs::File::create_new(path).unwrap();
        for round in 0..6 {
            for asynchronous in if round % 2 == 0 {
                [false, true]
            } else {
                [true, false]
            } {
                let mut durations = Vec::new();
                let start = Instant::now();
                let bytes = if asynchronous {
                    let (outbound, worker) =
                        Outbound::start(SlowWriter { bytes: Vec::new() }, |_| {
                            panic!("write failed")
                        });
                    for x in 0..64 {
                        let send = Instant::now();
                        outbound.send(edit(x)).unwrap();
                        durations.push(send.elapsed().as_secs_f64() * 1000.0);
                    }
                    drop(outbound);
                    worker.join().unwrap().unwrap().bytes
                } else {
                    let mut writer = SlowWriter { bytes: Vec::new() };
                    for x in 0..64 {
                        let send = Instant::now();
                        write_packet(&mut writer, &edit(x)).unwrap();
                        durations.push(send.elapsed().as_secs_f64() * 1000.0);
                    }
                    writer.bytes
                };
                let elapsed = start.elapsed().as_secs_f64() * 1000.0;
                let packets = decode(&bytes);
                assert_eq!(packets.len(), 64);
                for (x, packet) in packets.iter().enumerate() {
                    assert_eq!(packet["x"], x as i32);
                }
                serde_json::to_writer(
                    &mut capture,
                    &serde_json::json!({
                        "round": round, "async": asynchronous,
                        "profile": env!("WYRAM_NATIVE_PROFILE"),
                        "send_ms": durations, "drained_ms": elapsed,
                        "bytes": bytes.len(), "packets": packets.len(),
                    }),
                )
                .unwrap();
                capture.write_all(b"\n").unwrap();
            }
        }
    }
}
