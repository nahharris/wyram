//! Cooperative CPU sampling on mesh workers. Capturing unwinds the current
//! stack. Resolving symbols and writing results happen on a separate thread.
use serde_json::{Value, json};
use std::backtrace::Backtrace;
use std::collections::BTreeMap;
use std::path::{Path, PathBuf};
use std::sync::OnceLock;
use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::mpsc::{Receiver, SyncSender, sync_channel};
use std::time::{Duration, Instant};

static REQUEST: AtomicU64 = AtomicU64::new(0);
static SAMPLES: OnceLock<SyncSender<(u64, Backtrace)>> = OnceLock::new();

#[inline(never)]
pub fn sample() {
    if REQUEST.load(Ordering::Relaxed) != 0 {
        let token = REQUEST.swap(0, Ordering::AcqRel);
        if token != 0
            && let Some(tx) = SAMPLES.get()
        {
            let _ = tx.try_send((token, Backtrace::force_capture()));
        }
    }
}

pub fn start() {
    let Some(path) = std::env::var_os("WYRAM_STACKS").map(PathBuf::from) else {
        return;
    };
    let (sender, rx) = sync_channel(1);
    if SAMPLES.set(sender).is_err() {
        return;
    }
    std::thread::spawn(move || {
        let path = path.as_path();
        let request = sibling(path, "request");
        let _ = std::fs::write(sibling(path, "listening"), []);
        let mut serial = 0;
        loop {
            std::thread::sleep(Duration::from_millis(15));
            let Ok(input) = std::fs::read(&request) else {
                continue;
            };
            if std::fs::remove_file(&request).is_err() {
                continue;
            }
            let Ok(args) = serde_json::from_slice::<Value>(&input) else {
                continue;
            };
            let report = capture(&args, &rx, &mut serial);
            let next = sibling(path, "tmp");
            if std::fs::write(&next, report.to_string()).is_ok() {
                let _ = std::fs::rename(next, path);
            }
        }
    });
}

fn sibling(path: &Path, suffix: &str) -> PathBuf {
    let mut name = path.as_os_str().to_owned();
    name.push(".");
    name.push(suffix);
    PathBuf::from(name)
}

fn capture(args: &Value, rx: &Receiver<(u64, Backtrace)>, serial: &mut u64) -> Value {
    let span = Duration::from_millis(args["duration_ms"].as_u64().unwrap_or(300).clamp(50, 1500));
    let period = Duration::from_millis(args["interval_ms"].as_u64().unwrap_or(5).clamp(2, 100));
    let until = Instant::now() + span;
    if args["workload"] == "known" {
        std::thread::spawn(move || known_mesh(until));
    }

    let mut stacks = BTreeMap::new();
    let mut gaps = 0;
    let mut samples = 0;
    while Instant::now() < until && samples < 64 {
        let next = (Instant::now() + period).min(until);
        *serial += 1;
        REQUEST.store(*serial, Ordering::Release);
        match rx.recv_timeout(next.saturating_duration_since(Instant::now())) {
            Ok((token, trace)) if token == *serial => {
                *stacks.entry(trace.to_string()).or_insert(0) += 1;
                samples += 1;
            }
            _ => gaps += 1,
        }
        REQUEST.store(0, Ordering::Release);
        std::thread::sleep(next.saturating_duration_since(Instant::now()));
    }
    let rows: Vec<_> = stacks
        .into_iter()
        .map(|(stack, count)| {
            let frames = parse(&stack);
            json!({"count":count,"process":"mesh","frames":frames,"truncated":frames.len()==64})
        })
        .collect();
    json!({"id":args["id"],"status":"captured","samples":samples,"gaps":gaps,"stacks":rows,
        "limitations":["Cooperative mesh samples only, biased to layer boundaries. No samples from sleeping or unrelated native code. Symbols require debug information."]})
}

#[inline(never)]
fn known_mesh(until: Instant) {
    let mut world = crate::world::VoxelWorld::default();
    let cells = (0..4096)
        .flat_map(|n| u16::from(n % 5 == 0).to_le_bytes())
        .collect();
    if world.receive_packed([0; 3], 1, cells)
        && let Some(job) = world.mesh_job([0; 3])
    {
        while Instant::now() < until {
            std::hint::black_box(job.build());
        }
    }
}

// Standard library display is leaf first. Unknown source lines are null.
fn parse(text: &str) -> Vec<Value> {
    let mut frames = Vec::new();
    for line in text.lines().map(str::trim) {
        if let Some((index, symbol)) = line.split_once(':')
            && index.parse::<usize>().is_ok()
        {
            if frames.len() == 64 {
                break;
            }
            frames.push(json!({"symbol":symbol.trim(),"file":null,"line":null}));
        } else if let Some(loc) = line.strip_prefix("at ")
            && let Some(frame) = frames.last_mut()
            && let Some((prefix, last)) = loc.rsplit_once(':')
        {
            let (file, number) = prefix
                .rsplit_once(':')
                .filter(|(_, n)| n.parse::<usize>().is_ok())
                .unwrap_or((prefix, last));
            frame["file"] = json!(file.rsplit(['\\', '/']).next());
            frame["line"] = json!(number.parse::<usize>().ok());
        }
    }
    if frames.is_empty() {
        frames.push(json!({"symbol":null,"file":null,"line":null}));
    }
    frames.reverse();
    frames
}

#[test]
fn stack_locations_are_optional_and_paths_are_not_exported() {
    let frames =
        parse("   0: mesh::build\n           at C:\\repo\\src\\mesh.rs:12:5\n   1: main\n");
    assert_eq!(frames[0]["symbol"], "main");
    assert!(frames[0]["line"].is_null());
    assert_eq!(frames[1]["line"], 12);
    assert_eq!(frames[1]["file"], "mesh.rs");
}
