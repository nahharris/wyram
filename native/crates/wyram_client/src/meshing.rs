use std::collections::{HashMap, HashSet, VecDeque};
#[cfg(not(target_arch = "wasm32"))]
use std::sync::mpsc::{self, Receiver, SyncSender};
#[cfg(not(target_arch = "wasm32"))]
use std::sync::{Arc, Mutex};
#[cfg(not(target_arch = "wasm32"))]
use std::thread::JoinHandle;
#[cfg(not(target_arch = "wasm32"))]
use std::time::{Duration, Instant};
#[cfg(target_arch = "wasm32")]
use web_time::{Duration, Instant};

use crate::passages::Passages;
use crate::world::{MeshJob, Vertex, VoxelWorld};

// Includes queued jobs, active jobs and completed results awaiting admission.
// A bounded window lets workers refill without waiting for a redraw.
#[cfg(not(target_arch = "wasm32"))]
const MAX_JOBS: usize = 128;
const MAX_UPLOADS: usize = 64;
const MAX_UPLOAD_BYTES: usize = 2 * 1024 * 1024;
const UPLOAD_TIME: Duration = Duration::from_millis(1);

/// Terrain generation and the operating system need most cores while a view loads.
#[cfg(not(target_arch = "wasm32"))]
fn worker_count() -> usize {
    std::thread::available_parallelism().map_or(2, |cores| (cores.get() / 4).clamp(2, 4))
}

#[cfg(diagnostics)]
pub fn upload_limit() -> usize {
    std::env::var("WYRAM_MESH_UPLOAD_LIMIT")
        .ok()
        .and_then(|v| v.parse().ok())
        .filter(|limit| (1..=MAX_UPLOADS).contains(limit))
        .unwrap_or(MAX_UPLOADS)
}

#[cfg(target_arch = "wasm32")]
const MAX_JOBS: usize = 16;

#[cfg_attr(target_arch = "wasm32", derive(serde::Serialize, serde::Deserialize))]
struct MeshResult {
    key: [i32; 3],
    generation: u64,
    vertices: Vec<Vertex>,
    passages: Passages,
    #[cfg(diagnostics)]
    mesh_ms: f64,
    #[cfg(diagnostics)]
    revision: u64,
}

/// What the last update did.
#[cfg(diagnostics)]
#[derive(Default)]
pub struct MeshStats {
    pub uploads: usize,
    pub upload_bytes: usize,
    pub upload_ms: f64,
    pub mesh_ms: f64,
    pub stale: usize,
}

struct UploadBudget {
    start: Instant,
    count: usize,
    bytes: usize,
    #[cfg(diagnostics)]
    limit: usize,
}

impl UploadBudget {
    fn new() -> Self {
        Self {
            start: Instant::now(),
            count: 0,
            bytes: 0,
            #[cfg(diagnostics)]
            limit: MAX_UPLOADS,
        }
    }

    fn allows(&self, bytes: usize) -> bool {
        #[cfg(diagnostics)]
        let limit = self.limit;
        #[cfg(not(diagnostics))]
        let limit = MAX_UPLOADS;
        // One indivisible oversized mesh must be allowed to progress. The time
        // limit controls admission, not the duration of a driver call.
        self.count == 0
            || (self.count < limit
                && self.bytes + bytes <= MAX_UPLOAD_BYTES
                && self.start.elapsed() < UPLOAD_TIME)
    }

    fn record(&mut self, bytes: usize) {
        self.count += 1;
        self.bytes += bytes;
    }
}

pub struct MeshPipeline {
    #[cfg(target_arch = "wasm32")]
    receiver: crate::browser::jobs::Worker,
    #[cfg(not(target_arch = "wasm32"))]
    sender: Option<SyncSender<MeshJob>>,
    #[cfg(not(target_arch = "wasm32"))]
    workers: Vec<JoinHandle<()>>,
    #[cfg(not(target_arch = "wasm32"))]
    receiver: Receiver<MeshResult>,
    in_flight: HashMap<[i32; 3], u64>,
    deferred: VecDeque<MeshResult>,
    #[cfg(diagnostics)]
    upload_limit: usize,
    #[cfg(diagnostics)]
    pub stats: MeshStats,
    #[cfg(diagnostics)]
    pub receipts: crate::events::Receipts,
}

#[cfg(target_arch = "wasm32")]
pub fn build(bytes: &[u8], descriptors: &std::sync::Arc<crate::world::Descriptors>) -> Vec<u8> {
    let job = MeshJob::received(bytes, descriptors.clone());
    bincode::serialize(&MeshResult {
        key: job.key,
        generation: job.generation,
        vertices: job.build(),
        passages: job.passages(),
    })
    .expect("chunk mesh")
}

impl MeshPipeline {
    #[cfg(target_arch = "wasm32")]
    pub fn new() -> Self {
        Self {
            receiver: crate::browser::jobs::Worker::Mesh,
            in_flight: HashMap::new(),
            deferred: VecDeque::new(),
        }
    }

    #[cfg(not(target_arch = "wasm32"))]
    pub fn new() -> Self {
        let (sender, jobs) = mpsc::sync_channel::<MeshJob>(MAX_JOBS);
        let jobs = Arc::new(Mutex::new(jobs));
        let (results, receiver) = mpsc::sync_channel(MAX_JOBS);
        let workers = (0..worker_count())
            .map(|_| {
                let jobs = Arc::clone(&jobs);
                let results = results.clone();
                std::thread::spawn(move || {
                    loop {
                        // The receive lock is released before meshing. Render-thread
                        // admission never locks this mutex or waits for workers.
                        let job = jobs.lock().expect("mesh queue poisoned").recv();
                        if let Ok(job) = job {
                            #[cfg(diagnostics)]
                            let start = Instant::now();
                            let vertices = job.build();
                            let passages = job.passages();
                            let result = MeshResult {
                                key: job.key,
                                generation: job.generation,
                                #[cfg(diagnostics)]
                                revision: job.revision(),
                                vertices,
                                passages,
                                #[cfg(diagnostics)]
                                mesh_ms: start.elapsed().as_secs_f64() * 1000.0,
                            };
                            if results.send(result).is_err() {
                                break;
                            }
                        } else {
                            break;
                        }
                    }
                })
            })
            .collect();
        Self {
            sender: Some(sender),
            workers,
            receiver,
            in_flight: HashMap::new(),
            deferred: VecDeque::new(),
            #[cfg(diagnostics)]
            upload_limit: upload_limit(),
            #[cfg(diagnostics)]
            stats: MeshStats::default(),
            #[cfg(diagnostics)]
            receipts: crate::events::Receipts::default(),
        }
    }

    #[cfg(any(test, diagnostics))]
    pub fn in_flight(&self) -> usize {
        self.in_flight.len()
    }

    /// Whether nothing can be seen through a block, as far as the present meshes show. One may
    /// be where an older mesh still has a block, so nothing is certain until the new one is here.
    pub fn may_hide(&self, world: &VoxelWorld, cell: [i32; 3]) -> bool {
        let key = cell.map(|v| v.div_euclid(16));
        world.hides(cell) || world.awaits_mesh(key) || self.in_flight.contains_key(&key)
    }

    pub fn update(
        &mut self,
        world: &mut VoxelWorld,
        center: [i32; 3],
        mut upload: impl FnMut([i32; 3], &[Vertex], Passages),
    ) {
        let mut budget = UploadBudget::new();
        #[cfg(diagnostics)]
        {
            self.stats = MeshStats::default();
            budget.limit = self.upload_limit;
        }
        while self.deferred.len() < MAX_JOBS {
            match self.receiver.try_recv() {
                Ok(result) => self.deferred.push_back(result),
                Err(_) => break,
            }
        }
        // Scan each ready result once. A deferred geometry upload must not
        // prevent cheap empty completions or stale-result rejection behind it.
        let ready = self.deferred.len();
        for _ in 0..ready {
            let result = self.deferred.pop_front().expect("ready result exists");
            if !world.mesh_is_current(result.key, result.generation) {
                self.in_flight.remove(&result.key);
                #[cfg(diagnostics)]
                {
                    crate::events::mesh(
                        "superseded",
                        result.key,
                        result.revision,
                        result.generation,
                        None,
                    );
                    self.stats.stale += 1;
                    self.stats.mesh_ms += result.mesh_ms;
                }
                continue;
            }
            let bytes = result.vertices.len() * size_of::<Vertex>();
            if bytes > 0 && !budget.allows(bytes) {
                self.deferred.push_back(result);
                continue;
            }
            self.in_flight.remove(&result.key);
            #[cfg(diagnostics)]
            let start = Instant::now();
            upload(result.key, &result.vertices, result.passages);
            #[cfg(diagnostics)]
            {
                if crate::events::enabled() {
                    self.receipts
                        .upload(result.key, result.revision, result.generation, bytes);
                }
                self.stats.upload_ms += start.elapsed().as_secs_f64() * 1000.0;
                self.stats.mesh_ms += result.mesh_ms;
                self.stats.upload_bytes += bytes;
                self.stats.uploads += usize::from(bytes > 0);
            }
            if bytes > 0 {
                budget.record(bytes);
            }
        }
        let busy: HashSet<_> = self.in_flight.keys().copied().collect();
        let available = MAX_JOBS - self.in_flight.len();
        let work = world.next_mesh_jobs(center, &busy, available);
        for key in work.empty {
            upload(key, &[], world.passages(key));
            #[cfg(diagnostics)]
            if let Some((rev, generation)) = world.mesh_stamp(key) {
                self.receipts.upload(key, rev, generation, 0);
            }
        }
        for job in work.jobs {
            #[cfg(diagnostics)]
            crate::events::mesh("mesh", job.key, job.revision(), job.generation, None);
            self.in_flight.insert(job.key, job.generation);
            #[cfg(target_arch = "wasm32")]
            job.dispatch(&self.receiver);
            #[cfg(not(target_arch = "wasm32"))]
            if self
                .sender
                .as_ref()
                .expect("mesh queue open")
                .try_send(job)
                .is_err()
            {
                panic!("mesh worker unavailable or admission bound violated");
            }
        }
    }
}

#[cfg(not(target_arch = "wasm32"))]
impl Drop for MeshPipeline {
    fn drop(&mut self) {
        self.sender.take();
        // Wake workers blocked on a full result queue before joining them.
        let (_, closed) = mpsc::channel();
        drop(std::mem::replace(&mut self.receiver, closed));
        for worker in self.workers.drain(..) {
            let _ = worker.join();
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use base64::Engine;
    use std::collections::HashMap;
    use wyram_core::BYTE_COUNT;

    fn block() -> String {
        let mut bytes = vec![0; BYTE_COUNT];
        bytes[0] = 1;
        base64::engine::general_purpose::STANDARD.encode(bytes)
    }

    #[test]
    fn work_is_bounded_and_stale_results_never_upload() {
        let mut world = VoxelWorld::default();
        for x in [0, 4, 8] {
            world.receive_chunk([x, 0, 0], 0, &block());
        }
        let mut pipeline = MeshPipeline::new();
        pipeline.update(&mut world, [0, 0, 0], |_, _, _| {
            panic!("first update only dispatches")
        });
        assert_eq!(pipeline.in_flight(), 3);
        assert_eq!(world.dirty_count(), 0);
        world.forget([0, 0, 0]);
        world.receive_chunk(
            [4, 0, 0],
            1,
            &base64::engine::general_purpose::STANDARD.encode(vec![0; BYTE_COUNT]),
        );
        let mut uploaded = HashMap::new();
        let deadline = Instant::now() + Duration::from_secs(10);
        while pipeline.in_flight() != 0 || world.dirty_count() != 0 {
            assert!(Instant::now() < deadline, "workers did not finish");
            let mut uploads = 0;
            pipeline.update(&mut world, [0, 0, 0], |key, vertices, _| {
                uploads += usize::from(!vertices.is_empty());
                uploaded.insert(key, vertices.len());
            });
            assert!(uploads <= MAX_UPLOADS);
            assert!(pipeline.in_flight() <= MAX_JOBS);
            std::thread::sleep(Duration::from_millis(1));
        }
        assert!(!uploaded.contains_key(&[0, 0, 0]));
        assert_eq!(uploaded[&[4, 0, 0]], 0);
        assert_eq!(uploaded[&[8, 0, 0]], 36);
    }

    #[test]
    fn oversized_upload_can_progress_but_budget_stops_following_uploads() {
        let mut budget = UploadBudget::new();
        assert!(budget.allows(MAX_UPLOAD_BYTES + 1));
        budget.record(MAX_UPLOAD_BYTES + 1);
        assert!(!budget.allows(1));
        let mut budget = UploadBudget::new();
        budget.record(MAX_UPLOAD_BYTES / 2);
        assert!(!budget.allows(MAX_UPLOAD_BYTES));
    }

    #[test]
    fn cheap_uploads_use_the_available_time_budget_with_a_finite_count_bound() {
        let mut budget = UploadBudget::new();
        // A future start fixes elapsed() at zero, independent of CI scheduling.
        budget.start = Instant::now() + Duration::from_secs(60);
        for _ in 0..MAX_UPLOADS {
            assert!(budget.allows(1024));
            budget.record(1024);
        }
        assert!(!budget.allows(1024));
        budget.start = Instant::now() - Duration::from_secs(1);
        assert!(!budget.allows(1));
    }

    #[test]
    fn a_dug_block_may_hide_until_its_new_mesh_is_drawn() {
        let mut world = VoxelWorld::default();
        let mut pipeline = MeshPipeline::new();
        let settle = |world: &mut VoxelWorld, pipeline: &mut MeshPipeline| {
            let deadline = Instant::now() + Duration::from_secs(10);
            while pipeline.in_flight() > 0 || world.dirty_count() > 0 {
                assert!(Instant::now() < deadline, "bounded queue did not drain");
                assert!(pipeline.may_hide(world, [0; 3]));
                pipeline.update(world, [0; 3], |_, _, _| {});
                std::thread::yield_now();
            }
        };
        world.receive_chunk([0; 3], 0, &block());
        settle(&mut world, &mut pipeline);
        assert!(pipeline.may_hide(&world, [0; 3]));
        assert!(!pipeline.may_hide(&world, [1, 0, 0]));
        assert!(!pipeline.may_hide(&world, [-1, 0, 0]));
        world.receive_packed([0; 3], 1, vec![0; BYTE_COUNT]);
        assert!(!world.hides([0; 3]));
        settle(&mut world, &mut pipeline);
        assert!(!pipeline.may_hide(&world, [0; 3]));
    }

    #[test]
    fn one_admission_keeps_workers_busy_between_redraws() {
        let mut world = VoxelWorld::default();
        for x in 0..8 {
            world.receive_chunk([x * 4, 0, 0], 0, &block());
        }
        let mut pipeline = MeshPipeline::new();
        pipeline.update(&mut world, [0, 0, 0], |_, _, _| panic!("admission only"));
        let deadline = Instant::now() + Duration::from_secs(10);
        let mut completed = 0;
        while completed < 8 {
            assert!(
                Instant::now() < deadline,
                "workers need another redraw to receive work"
            );
            if pipeline.receiver.try_recv().is_ok() {
                completed += 1;
            } else {
                std::thread::yield_now();
            }
        }
    }

    #[test]
    fn empty_results_do_not_consume_geometry_upload_slots() {
        let mut world = VoxelWorld::default();
        let mut pipeline = MeshPipeline::new();
        let (sender, receiver) = mpsc::sync_channel(8);
        for x in [0, 4] {
            world.receive_chunk([x, 0, 0], 0, &block());
            let job = world.mesh_job([x, 0, 0]).unwrap();
            pipeline.in_flight.insert(job.key, job.generation);
            // A mixed chunk between solid neighbors has no faces, but needs a job to know.
            let result = MeshResult {
                key: job.key,
                generation: job.generation,
                #[cfg(diagnostics)]
                revision: job.revision(),
                vertices: Vec::new(),
                passages: job.passages(),
                #[cfg(diagnostics)]
                mesh_ms: 0.0,
            };
            sender.send(result).unwrap();
        }
        pipeline.receiver = receiver;
        pipeline.update(&mut world, [0, 0, 0], |_, vertices, _| {
            assert!(vertices.is_empty())
        });
        #[cfg(diagnostics)]
        assert_eq!(
            pipeline.stats.uploads, 0,
            "empty completions cannot consume vertex upload admission"
        );
        assert_eq!(pipeline.in_flight(), 0);
    }

    #[test]
    fn sky_completes_in_one_update_without_workers_and_clears_old_meshes() {
        let mut world = VoxelWorld::default();
        for x in 0..MAX_JOBS as i32 * 4 {
            world.receive_packed([x, 0, 0], 0, vec![0; BYTE_COUNT]);
        }
        let mut pipeline = MeshPipeline::new();
        let mut cleared = 0;
        pipeline.update(&mut world, [0, 0, 0], |_, vertices, _| {
            assert!(vertices.is_empty());
            cleared += 1;
        });
        assert_eq!(cleared, MAX_JOBS * 4);
        assert_eq!((pipeline.in_flight(), world.dirty_count()), (0, 0));
    }

    #[test]
    fn admission_is_bounded_and_an_empty_revision_removes_the_old_mesh() {
        let mut world = VoxelWorld::default();
        const CHUNKS: usize = MAX_JOBS + 40;
        for x in 0..CHUNKS as i32 {
            world.receive_chunk([x * 4, 0, 0], 0, &block());
        }
        let mut pipeline = MeshPipeline::new();
        pipeline.update(&mut world, [0, 0, 0], |_, _, _| {});
        assert_eq!(pipeline.in_flight(), MAX_JOBS);
        assert_eq!(world.dirty_count(), CHUNKS - MAX_JOBS);
        let mut meshes = HashMap::new();
        let deadline = Instant::now() + Duration::from_secs(10);
        while pipeline.in_flight() > 0 || world.dirty_count() > 0 {
            assert!(Instant::now() < deadline, "bounded queue did not drain");
            let mut uploads = 0;
            pipeline.update(&mut world, [0, 0, 0], |key, vertices, _| {
                uploads += usize::from(!vertices.is_empty());
                meshes.insert(key, vertices.len());
            });
            assert!(uploads <= MAX_UPLOADS);
            #[cfg(diagnostics)]
            assert_eq!(pipeline.stats.uploads, uploads);
            assert!(pipeline.in_flight() <= MAX_JOBS);
            std::thread::yield_now();
        }
        assert_eq!(meshes.len(), CHUNKS);
        assert_eq!(meshes[&[0, 0, 0]], 36);
        let air = base64::engine::general_purpose::STANDARD.encode(vec![0; BYTE_COUNT]);
        world.receive_chunk([0, 0, 0], 1, &air);
        while pipeline.in_flight() > 0 || world.dirty_count() > 0 {
            assert!(Instant::now() < deadline, "empty revision did not drain");
            pipeline.update(&mut world, [0, 0, 0], |key, vertices, _| {
                assert!(vertices.is_empty());
                meshes.insert(key, vertices.len());
            });
            std::thread::yield_now();
        }
        assert_eq!(meshes[&[0, 0, 0]], 0);
    }
}
