//! Release builds contain no developer diagnostics, whatever the environment asks for. Every other
//! build keeps them, which also shows that these checks can find them.
use std::io::{Read, Write};
use std::path::{Path, PathBuf};
use std::process::{Child, Command, Stdio};

const CLIENT: &str = env!("CARGO_BIN_EXE_wyram_client");

/// Text that only diagnostics need. An executable without it can't read the switch, name the
/// measurement or label the GPU resource.
const TRACES: [&str; 28] = [
    "WYRAM_STACKS",
    "WYRAM_CLIENT_EVENTS",
    "dropped_events",
    "timing_results_omitted",
    "benchmark_yaw",
    "trace_jump",
    "jump_frame",
    // Switches.
    "WYRAM_CLIENT_METRICS",
    "WYRAM_FRUSTUM_CULLING",
    "WYRAM_CHUNK_PROTOCOL",
    "WYRAM_MESH_UPLOAD_LIMIT",
    "WYRAM_NEAR_VIEW_RADIUS",
    "WYRAM_DISTANT_RINGS",
    "model import failed",
    // Captures.
    "frame capture unavailable",
    "frame capture failed",
    "GPU capture metadata unavailable",
    "adapter.json",
    "build_profile",
    // One measurement of each part that takes them.
    "inbound_queue_max_ms",
    "worker_mesh_ms",
    "blended_sort_cpu_ms",
    "distant_cpu_ms",
    "waiting_near_columns",
    "outbound_write_max_ms",
    // The timer on the GPU.
    "Pass timestamps",
    "GPU timestamp resolve",
    "GPU timestamp readback",
];

/// Cargo names the folder after the profile, so this doesn't rely on the gate that it checks.
fn is_release() -> bool {
    Path::new(CLIENT).parent().unwrap().ends_with("release")
}

#[test]
fn only_development_executables_contain_diagnostics() {
    let program = std::fs::read(CLIENT).unwrap();
    // Searching text is fast without optimization as well.
    let program = String::from_utf8_lossy(&program);
    let (found, missing): (Vec<_>, Vec<_>) =
        TRACES.into_iter().partition(|text| program.contains(text));
    if is_release() {
        assert!(found.is_empty(), "the release contains {found:?}");
    } else {
        assert!(missing.is_empty(), "this build lost {missing:?}");
    }
}

struct Launched(Child);
impl Drop for Launched {
    fn drop(&mut self) {
        let _ = self.0.kill();
        let _ = self.0.wait();
    }
}

fn packet(input: &mut impl Read) -> Option<serde_json::Value> {
    let mut length = [0; 4];
    input.read_exact(&mut length).ok()?;
    let mut bytes = vec![0; u32::from_be_bytes(length) as usize];
    input.read_exact(&mut bytes).ok()?;
    serde_json::from_slice(&bytes).ok()
}

/// Everything that the client says during its first frames. It repeats its input every 100 ms.
fn launch(folder: &Path) -> Vec<serde_json::Value> {
    let mut client = Launched(
        Command::new(std::env::var_os("WYRAM_TEST_CLIENT").unwrap_or_else(|| CLIENT.into()))
            .env("WYRAM_DATA_DIR", folder)
            .env("WYRAM_CLIENT_METRICS", folder.join("frames.jsonl"))
            .env("WYRAM_FRUSTUM_CULLING", "0")
            .env("WYRAM_CHUNK_PROTOCOL", "0")
            .env("WYRAM_MESH_UPLOAD_LIMIT", "1")
            .env("WYRAM_NEAR_VIEW_RADIUS", "3")
            // A radius of 3 needs 3 rings at least, which are also the usual ones.
            .env("WYRAM_DISTANT_RINGS", "4")
            .stdin(Stdio::piped())
            .stdout(Stdio::piped())
            .spawn()
            .unwrap(),
    );
    let mut engine = client.0.stdin.take().unwrap();
    // Feed the same marked snapshot to both builds. The epoch on subsequent
    // inputs confirms that even the release processed this snapshot.
    let snapshot = serde_json::json!({
        "type": "character_states",
        "characters": [{
            "id": "player", "sequence": 57, "epoch": 7, "trace_jump": 19,
            "x": 0.5, "y": 13.25, "z": 0.5, "feet": [0.5, 11.75, 0.5],
            "radius": 0.375, "height": 1.75, "eye_height": 1.5,
            "velocity": [0.0, 6.0, 0.0], "yaw": 0.0, "pitch": 0.0,
            "unavailable": false
        }]
    });
    let bytes = serde_json::to_vec(&snapshot).unwrap();
    engine
        .write_all(&(bytes.len() as u32).to_be_bytes())
        .unwrap();
    engine.write_all(&bytes).unwrap();
    let mut output = client.0.stdout.take().unwrap();
    let mut said = Vec::new();
    let mut inputs = 0;
    while inputs < 6
        && let Some(packet) = packet(&mut output)
    {
        inputs += u8::from(packet["type"] == "input");
        said.push(packet);
    }
    // The client closes with the engine, and then it finishes its capture.
    drop(engine);
    assert!(client.0.wait().unwrap().success());
    said
}

/// Measurements must also be there, and not only the files for them.
fn check_capture(folder: &Path) {
    let read = |name: &str| std::fs::read_to_string(folder.join(name)).unwrap();
    let samples: Vec<serde_json::Value> = read("frames.jsonl")
        .lines()
        .map(|line| serde_json::from_str(line).unwrap())
        .collect();
    let measured = |name: &str| {
        samples
            .iter()
            .any(|sample| sample[name].as_f64().is_some_and(|value| value > 0.0))
    };
    let adapter: serde_json::Value = serde_json::from_str(&read("frames.adapter.json")).unwrap();
    let names = ["redraw_cpu_ms", "render_encode_cpu_ms", "outbound_sent"];
    if adapter["timestamp_queries"] == true {
        assert!(
            samples.iter().any(
                |row| row["timing_results"]
                    .as_array()
                    .is_some_and(|results| results.iter().any(|result| {
                        result["render_ms"].as_f64().is_some_and(|ms| ms > 0.0)
                            && samples
                                .iter()
                                .any(|origin| origin["frame_id"] == result["frame_id"])
                    }))
            ),
            "no GPU timing with an issuing frame"
        );
    }
    for name in names {
        assert!(measured(name), "no frame measured {name}");
    }
    assert_eq!(adapter["culling"], false);
    assert_eq!(adapter["mesh_upload_limit"], 1);
}

#[test]
#[ignore = "opens the game window and needs a graphics adapter"]
fn a_launched_release_ignores_every_development_switch() {
    let folder: PathBuf = std::env::temp_dir().join(format!("wyram-launch-{}", std::process::id()));
    std::fs::create_dir_all(&folder).unwrap();
    let said = launch(&folder);
    let mut files: Vec<_> = std::fs::read_dir(&folder)
        .unwrap()
        .map(|file| file.unwrap().file_name().into_string().unwrap())
        .collect();
    files.sort();
    if !is_release() {
        check_capture(&folder);
    }
    std::fs::remove_dir_all(&folder).unwrap();

    let find = |kind: &str| said.iter().find(|packet| packet["type"] == kind);
    let inputs: Vec<_> = said
        .iter()
        .filter(|packet| packet["type"] == "input" && packet["epoch"] == 7)
        .collect();
    assert!(!inputs.is_empty(), "the client missed the player snapshot");
    let view = find("view").expect("the client asks for a view distance");
    let packed = find("capabilities").is_some();
    if is_release() {
        assert!(said.iter().all(|packet| packet.get("jump_frame").is_none()));
        assert_eq!(files, Vec::<String>::new());
        assert_ne!(view["near"], 3);
        assert_ne!(view["rings"], 4);
        assert!(packed);
    } else {
        let receipt = &inputs.last().unwrap()["jump_frame"];
        assert_eq!(receipt[0], 19);
        assert_eq!(receipt[1], 57);
        assert!(receipt[2].as_u64().is_some_and(|frame| frame > 0));
        assert_eq!(files, ["frames.adapter.json", "frames.jsonl"]);
        assert_eq!((&view["near"], &view["rings"]), (&3.into(), &4.into()));
        assert!(!packed);
    }
}
