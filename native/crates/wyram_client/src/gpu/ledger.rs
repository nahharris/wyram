//! What a frame capture knows about the graphics card.
//!
//! Everything here is bounded and nothing waits: names, passes and messages have limits, and what
//! goes over one is counted instead of kept. A value that is not known is null or has a status
//! that says why. Zero always means that something was measured and was zero.
use std::collections::HashMap;
use std::sync::{Arc, Mutex, MutexGuard, PoisonError, Weak};

use serde::{Serialize, Serializer};

use crate::gpu_timer::{GpuTimer, TimingResult};

/// The pass that `egui_wgpu` draws. Its draw calls can't be seen from here.
pub const INTERFACE: &str = "Interface";
const MAX_KINDS: usize = 128;
const MAX_SHADERS: usize = 64;
const MAX_MESSAGES: usize = 16;
const MAX_TEXT: usize = 400;
const MAX_RESULTS: usize = 16;
pub const MAX_PASSES: usize = 32;
/// A record lists what changed. One in this many lists all, for readers that lost a record.
const COMPLETE_EVERY: u64 = 64;

/// A label that many records share.
#[derive(Clone, Debug, PartialEq, Eq, Hash)]
pub struct Name(Arc<str>);

impl Name {
    pub fn new(label: Option<&str>) -> Self {
        Self(label.unwrap_or("(unnamed)").into())
    }

    pub fn as_str(&self) -> &str {
        &self.0
    }
}

impl Serialize for Name {
    fn serialize<S: Serializer>(&self, serializer: S) -> Result<S::Ok, S::Error> {
        serializer.serialize_str(&self.0)
    }
}

/// Whether the times of a frame or pass will follow in a later record.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum Timing {
    /// The adapter can't take times.
    Unsupported,
    /// No pass was drawn, for example because the window had no surface.
    #[default]
    NotDrawn,
    /// Measured. A later record has the result, or says that it is missing.
    Pending,
    /// Not measured, because all readbacks were still under way or the frame had too many passes.
    Skipped,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum Sort {
    Buffer,
    Texture,
    /// Uploads into resources that a library owns. Only the uploads are known.
    Untracked,
}

#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize)]
pub struct Count {
    pub created: u64,
    pub created_bytes: u64,
    pub released: u64,
    pub released_bytes: u64,
    pub uploads: u64,
    pub uploaded_bytes: u64,
}

impl Count {
    fn since(self, earlier: Self) -> Self {
        Self {
            created: self.created - earlier.created,
            created_bytes: self.created_bytes - earlier.created_bytes,
            released: self.released - earlier.released,
            released_bytes: self.released_bytes - earlier.released_bytes,
            uploads: self.uploads - earlier.uploads,
            uploaded_bytes: self.uploaded_bytes - earlier.uploaded_bytes,
        }
    }

    fn live(self) -> (u64, u64) {
        (
            self.created - self.released,
            self.created_bytes - self.released_bytes,
        )
    }
}

struct Kind {
    sort: Sort,
    name: Name,
    total: Count,
    reported: Count,
}

/// Resources with one label.
#[derive(Debug, Serialize)]
pub struct KindReport {
    pub name: Name,
    pub sort: Sort,
    pub created: Option<u64>,
    pub created_bytes: Option<u64>,
    pub released: Option<u64>,
    pub released_bytes: Option<u64>,
    pub uploads: u64,
    pub uploaded_bytes: u64,
    pub live: Option<u64>,
    pub live_bytes: Option<u64>,
}

#[derive(Debug, Serialize)]
pub struct ResourceReport {
    /// Changes since the previous record.
    #[serde(flatten)]
    pub change: Count,
    /// What the client still holds, directly or through a view or a bind group.
    pub live: u64,
    pub live_bytes: u64,
    /// Everything since the start, which bridges records that were dropped.
    pub total: Count,
    /// Whether `kinds` lists all kinds, or only those that changed.
    pub complete: bool,
    pub kinds: Vec<KindReport>,
    /// What the operating system keeps in video memory. `wgpu` doesn't tell.
    pub os_residency: &'static str,
}

#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize)]
pub struct Drawn {
    pub draws: u64,
    /// Times instances, as for `indices`.
    pub vertices: u64,
    pub indices: u64,
    pub instances: u64,
}

impl Drawn {
    fn add(&mut self, other: Self) {
        self.draws += other.draws;
        self.vertices += other.vertices;
        self.indices += other.indices;
        self.instances += other.instances;
    }
}

#[derive(Debug, Serialize)]
pub struct Message {
    pub severity: &'static str,
    pub line: Option<u32>,
    pub text: String,
}

/// What the compiler said about a shader. It is in the record of the frame that compiled it.
#[derive(Debug, Serialize)]
pub struct ShaderReport {
    pub name: Name,
    pub source_bytes: Option<usize>,
    /// `ready`, or `missing` if the compiler had not answered at once.
    pub status: &'static str,
    pub errors: Option<usize>,
    pub warnings: Option<usize>,
    pub messages: Vec<Message>,
    pub messages_omitted: usize,
}

impl ShaderReport {
    pub fn new(name: Name, source_bytes: Option<usize>, messages: Option<Vec<Message>>) -> Self {
        let count = |severity| {
            let messages = messages.as_ref()?;
            Some(messages.iter().filter(|m| m.severity == severity).count())
        };
        let (errors, warnings) = (count("error"), count("warning"));
        let status = if messages.is_some() {
            "ready"
        } else {
            "missing"
        };
        let mut messages = messages.unwrap_or_default();
        let messages_omitted = messages.len().saturating_sub(MAX_MESSAGES);
        messages.truncate(MAX_MESSAGES);
        for message in &mut messages {
            if let Some((end, _)) = message.text.char_indices().nth(MAX_TEXT) {
                message.text.truncate(end);
            }
        }
        Self {
            name,
            source_bytes,
            status,
            errors,
            warnings,
            messages,
            messages_omitted,
        }
    }
}

/// What later records repeat of a shader, so that each stands on its own.
#[derive(Clone, Debug, Serialize)]
pub struct ShaderInfo {
    #[serde(rename = "shader")]
    pub name: Name,
    #[serde(rename = "shader_status")]
    pub status: &'static str,
    #[serde(rename = "shader_errors")]
    pub errors: Option<usize>,
    #[serde(rename = "shader_warnings")]
    pub warnings: Option<usize>,
}

#[derive(Debug, Serialize)]
pub struct PipelineInfo {
    pub id: u64,
    pub name: Name,
    pub vertex_entry: Option<String>,
    pub fragment_entry: Option<String>,
    pub blended: bool,
    #[serde(flatten)]
    pub shader: Option<ShaderInfo>,
}

fn pipeline_info<S: Serializer>(
    info: &Arc<PipelineInfo>,
    serializer: S,
) -> Result<S::Ok, S::Error> {
    info.as_ref().serialize(serializer)
}

/// The draw calls of a pass that used one pipeline.
#[derive(Debug, Serialize)]
pub struct PipelineUse {
    #[serde(flatten, serialize_with = "pipeline_info")]
    pub pipeline: Arc<PipelineInfo>,
    #[serde(flatten)]
    pub drawn: Drawn,
}

#[derive(Debug, Serialize)]
pub struct PassReport {
    /// Its number in the frame, which results of the timer repeat.
    pub pass: u32,
    pub name: Name,
    pub timing: Timing,
    /// Null for a pass that a library draws.
    pub drawn: Option<Drawn>,
    /// What such a library was asked to draw instead.
    pub primitives: Option<usize>,
    pub pipelines: Vec<PipelineUse>,
}

/// Collects one pass and hands it over when the pass ends.
pub struct Notes {
    watch: Arc<Watch>,
    report: Option<PassReport>,
    current: Option<usize>,
}

impl Notes {
    pub fn pipeline(&mut self, info: &Arc<PipelineInfo>) {
        let Some(report) = &mut self.report else {
            return;
        };
        let uses = &mut report.pipelines;
        let known = uses.iter().position(|used| used.pipeline.id == info.id);
        self.current = Some(known.unwrap_or_else(|| {
            uses.push(PipelineUse {
                pipeline: info.clone(),
                drawn: Drawn::default(),
            });
            uses.len() - 1
        }));
    }

    pub fn draw(&mut self, drawn: Drawn) {
        let Some(report) = &mut self.report else {
            return;
        };
        if let Some(total) = &mut report.drawn {
            total.add(drawn);
        }
        if let Some(current) = self.current {
            report.pipelines[current].drawn.add(drawn);
        }
    }

    /// A library draws this pass, and its draw calls stay unknown.
    pub fn unseen(&mut self, primitives: usize) {
        if let Some(report) = &mut self.report {
            report.drawn = None;
            report.primitives = Some(primitives);
        }
    }
}

impl Drop for Notes {
    fn drop(&mut self) {
        if let Some(report) = self.report.take() {
            self.watch.lock().passes.push(report);
        }
    }
}

/// What the allocator of the backend holds, which includes everything of `egui_wgpu` and staging
/// memory. Freed resources leave it once the card has finished with them.
#[derive(Debug, Default, Serialize)]
pub struct AllocatorReport {
    /// `ready`, `not_sampled` in this record, or `unsupported` by the backend.
    pub status: &'static str,
    pub allocations: Option<usize>,
    pub allocated_bytes: Option<u64>,
    pub blocks: Option<usize>,
    pub reserved_bytes: Option<u64>,
    /// What it took to ask, which is part of `redraw_cpu_ms`.
    pub sample_cpu_ms: Option<f64>,
}

#[derive(Debug, Serialize)]
pub struct FrameReport {
    #[serde(skip)]
    pub frame_id: u64,
    /// Whether this frame was measured.
    pub timing: Timing,
    /// Results that arrived now. Each names the frame that it measured.
    pub timing_results: Vec<TimingResult>,
    pub timing_results_omitted: usize,
    pub passes: Vec<PassReport>,
    pub passes_omitted: usize,
    pub resources: ResourceReport,
    pub shaders: Vec<ShaderReport>,
    pub shaders_omitted: usize,
    pub allocator: AllocatorReport,
}

/// Finds what is known about a handle of `wgpu`, without keeping anything alive.
struct Lookup<T> {
    known: HashMap<u64, Weak<T>>,
    sweep_at: usize,
}

impl<T> Default for Lookup<T> {
    fn default() -> Self {
        Self {
            known: HashMap::new(),
            sweep_at: 256,
        }
    }
}

impl<T> Lookup<T> {
    fn insert(&mut self, handle: u64, value: &Arc<T>) {
        if self.known.len() >= self.sweep_at {
            self.known.retain(|_, value| value.strong_count() > 0);
            self.sweep_at = (self.known.len() * 2).max(256);
        }
        self.known.insert(handle, Arc::downgrade(value));
    }

    fn get(&self, handle: u64) -> Option<Arc<T>> {
        self.known.get(&handle)?.upgrade()
    }
}

/// A buffer or texture that exists. All that keep it alive share this, so that it is released
/// when the last of them goes: a bind group may outlive every handle to its textures.
pub struct Allocation {
    watch: Arc<Watch>,
    kind: usize,
    bytes: u64,
}

impl Drop for Allocation {
    fn drop(&mut self) {
        let mut ledger = self.watch.lock();
        for count in ledger.counts(self.kind) {
            count.released += 1;
            count.released_bytes += self.bytes;
        }
    }
}

pub struct Watch(Mutex<Ledger>);

impl Watch {
    pub fn new(timer: Option<GpuTimer>) -> Arc<Self> {
        Arc::new(Self(Mutex::new(Ledger {
            frame: 1,
            timer,
            timing: Timing::NotDrawn,
            results: Vec::new(),
            results_omitted: 0,
            passes: Vec::new(),
            next_pass: 0,
            kinds: Vec::new(),
            total: Count::default(),
            reported: Count::default(),
            allocations: Lookup::default(),
            shaders: Lookup::default(),
            compiled: Vec::new(),
            compiled_omitted: 0,
            next_pipeline: 0,
        })))
    }

    /// Only the thread that draws takes this lock, so nobody waits for it.
    pub fn lock(&self) -> MutexGuard<'_, Ledger> {
        self.0.lock().unwrap_or_else(PoisonError::into_inner)
    }

    pub fn allocate(
        self: &Arc<Self>,
        sort: Sort,
        label: Option<&str>,
        bytes: u64,
    ) -> Arc<Allocation> {
        let mut ledger = self.lock();
        let kind = ledger.kind(sort, label);
        for count in ledger.counts(kind) {
            count.created += 1;
            count.created_bytes += bytes;
        }
        Arc::new(Allocation {
            watch: self.clone(),
            kind,
            bytes,
        })
    }

    /// Begins to note a pass. The number is for the timer, unless there are too many passes.
    pub fn begin_pass(
        self: &Arc<Self>,
        ledger: &mut Ledger,
        label: Option<&str>,
    ) -> (Notes, Option<u32>) {
        let pass = ledger.next_pass;
        ledger.next_pass += 1;
        let kept = (pass as usize) < MAX_PASSES;
        let notes = Notes {
            watch: self.clone(),
            report: kept.then(|| PassReport {
                pass,
                name: Name::new(label),
                timing: Timing::Skipped,
                drawn: Some(Drawn::default()),
                primitives: None,
                pipelines: Vec::new(),
            }),
            current: None,
        };
        (notes, kept.then_some(pass))
    }
}

impl Notes {
    pub fn timed(&mut self, timing: Timing) {
        if let Some(report) = &mut self.report {
            report.timing = timing;
        }
    }
}

pub struct Ledger {
    /// The frame that is being prepared or drawn. It ends when it is recorded.
    pub frame: u64,
    pub timer: Option<GpuTimer>,
    pub timing: Timing,
    results: Vec<TimingResult>,
    results_omitted: usize,
    passes: Vec<PassReport>,
    next_pass: u32,
    kinds: Vec<Kind>,
    total: Count,
    reported: Count,
    allocations: Lookup<Allocation>,
    shaders: Lookup<ShaderInfo>,
    compiled: Vec<ShaderReport>,
    compiled_omitted: usize,
    next_pipeline: u64,
}

impl Ledger {
    fn kind(&mut self, sort: Sort, label: Option<&str>) -> usize {
        let find = |kinds: &[Kind], label: &str| {
            kinds
                .iter()
                .position(|kind| kind.sort == sort && kind.name.as_str() == label)
        };
        let mut label = label.unwrap_or("(unnamed)");
        if let Some(kind) = find(&self.kinds, label) {
            return kind;
        }
        if self.kinds.len() >= MAX_KINDS {
            label = "(other)";
            if let Some(kind) = find(&self.kinds, label) {
                return kind;
            }
        }
        self.kinds.push(Kind {
            sort,
            name: Name::new(Some(label)),
            total: Count::default(),
            reported: Count::default(),
        });
        self.kinds.len() - 1
    }

    fn counts(&mut self, kind: usize) -> [&mut Count; 2] {
        [&mut self.kinds[kind].total, &mut self.total]
    }

    /// Lets later calls find a resource by the handle of `wgpu`, or of a view.
    pub fn know(&mut self, handle: u64, allocation: &Arc<Allocation>) {
        self.allocations.insert(handle, allocation);
    }

    pub fn known(&self, handle: u64) -> Option<Arc<Allocation>> {
        self.allocations.get(handle)
    }

    pub fn upload(&mut self, allocation: &Allocation, bytes: u64) {
        self.uploaded(allocation.kind, 1, bytes);
    }

    /// Uploads that a library does with resources of its own.
    pub fn upload_untracked(&mut self, label: &str, uploads: u64, bytes: u64) {
        let kind = self.kind(Sort::Untracked, Some(label));
        self.uploaded(kind, uploads, bytes);
    }

    fn uploaded(&mut self, kind: usize, uploads: u64, bytes: u64) {
        for count in self.counts(kind) {
            count.uploads += uploads;
            count.uploaded_bytes += bytes;
        }
    }

    pub fn compiled(&mut self, handle: u64, report: ShaderReport) -> Arc<ShaderInfo> {
        let info = Arc::new(ShaderInfo {
            name: report.name.clone(),
            status: report.status,
            errors: report.errors,
            warnings: report.warnings,
        });
        self.shaders.insert(handle, &info);
        if self.compiled.len() < MAX_SHADERS {
            self.compiled.push(report);
        } else {
            self.compiled_omitted += 1;
        }
        info
    }

    pub fn shader(&self, handle: u64) -> Option<ShaderInfo> {
        self.shaders.get(handle).map(|info| info.as_ref().clone())
    }

    pub fn next_pipeline(&mut self) -> u64 {
        self.next_pipeline += 1;
        self.next_pipeline
    }

    pub fn arrived(&mut self, results: Vec<TimingResult>) {
        let room = MAX_RESULTS - self.results.len();
        self.results_omitted += results.len().saturating_sub(room);
        self.results.extend(results.into_iter().take(room));
    }

    /// Ends the frame and tells all about it.
    pub fn take(&mut self, allocator: AllocatorReport) -> FrameReport {
        let frame_id = self.frame;
        self.frame += 1;
        let complete = frame_id % COMPLETE_EVERY == 1;
        let kinds = self
            .kinds
            .iter_mut()
            .filter(|kind| complete || kind.total != kind.reported)
            .map(|kind| {
                let change = kind.total.since(kind.reported);
                kind.reported = kind.total;
                let (live, live_bytes) = kind.total.live();
                let known = |value| (kind.sort != Sort::Untracked).then_some(value);
                KindReport {
                    name: kind.name.clone(),
                    sort: kind.sort,
                    created: known(change.created),
                    created_bytes: known(change.created_bytes),
                    released: known(change.released),
                    released_bytes: known(change.released_bytes),
                    uploads: change.uploads,
                    uploaded_bytes: change.uploaded_bytes,
                    live: known(live),
                    live_bytes: known(live_bytes),
                }
            })
            .collect();
        let (live, live_bytes) = self.total.live();
        let resources = ResourceReport {
            change: self.total.since(self.reported),
            live,
            live_bytes,
            total: self.total,
            complete,
            kinds,
            os_residency: "unsupported",
        };
        self.reported = self.total;
        let timing = std::mem::take(&mut self.timing);
        let passes = std::mem::take(&mut self.passes);
        FrameReport {
            frame_id,
            timing: if self.timer.is_none() {
                Timing::Unsupported
            } else {
                timing
            },
            timing_results: std::mem::take(&mut self.results),
            timing_results_omitted: std::mem::take(&mut self.results_omitted),
            passes_omitted: std::mem::take(&mut self.next_pass) as usize - passes.len(),
            passes,
            resources,
            shaders: std::mem::take(&mut self.compiled),
            shaders_omitted: std::mem::take(&mut self.compiled_omitted),
            allocator,
        }
    }
}

#[cfg(test)]
#[path = "ledger_tests.rs"]
mod tests;
