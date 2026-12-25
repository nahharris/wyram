//! Handles that note what passes through them. Each stands in for the one of `wgpu` with the same
//! name, and does no more than that one unless a capture is on.
use std::future::Future;
use std::hash::{DefaultHasher, Hash, Hasher};
use std::ops::{Deref, DerefMut, Range};
use std::pin::pin;
use std::sync::{Arc, Mutex, PoisonError};
use std::task::{Context, Poll, Waker};
use std::time::{Duration, Instant};

use wgpu::util::DeviceExt;

use super::ledger::{
    Allocation, AllocatorReport, Drawn, FrameReport, Message, Name, Notes, PipelineInfo,
    ShaderInfo, ShaderReport, Sort, Timing, Watch,
};
use crate::gpu_timer::GpuTimer;

/// The allocator lists every allocation, so it is not asked for each frame.
const ALLOCATOR_EVERY: Duration = Duration::from_secs(1);

macro_rules! stands_for {
    ($($name:ident)*) => {$(
        impl Deref for $name {
            type Target = wgpu::$name;
            fn deref(&self) -> &Self::Target {
                &self.inner
            }
        }
    )*};
}
stands_for!(BindGroup Buffer CommandEncoder Device Queue RenderPipeline ShaderModule Texture TextureView);

/// `wgpu` numbers its handles and never uses a number again.
fn identity(handle: &impl Hash) -> u64 {
    let mut hasher = DefaultHasher::new();
    handle.hash(&mut hasher);
    hasher.finish()
}

type Held = Option<Arc<Allocation>>;

pub struct Buffer {
    inner: wgpu::Buffer,
    held: Held,
}

pub struct Texture {
    inner: wgpu::Texture,
    held: Held,
    watch: Option<Arc<Watch>>,
}

impl Texture {
    pub fn create_view(&self, descriptor: &wgpu::TextureViewDescriptor<'_>) -> TextureView {
        let inner = self.inner.create_view(descriptor);
        if let (Some(watch), Some(held)) = (&self.watch, &self.held) {
            watch.lock().know(identity(&inner), held);
        }
        TextureView {
            inner,
            _held: self.held.clone(),
        }
    }
}

pub struct TextureView {
    inner: wgpu::TextureView,
    _held: Held,
}

pub struct BindGroup {
    inner: wgpu::BindGroup,
    _held: Vec<Arc<Allocation>>,
}

pub struct ShaderModule {
    inner: wgpu::ShaderModule,
    _info: Option<Arc<ShaderInfo>>,
}

pub struct RenderPipeline {
    inner: wgpu::RenderPipeline,
    info: Option<Arc<PipelineInfo>>,
}

/// Starts to note what goes through these handles if `capture` is set.
pub fn watch((device, queue): (wgpu::Device, wgpu::Queue), capture: bool) -> (Device, Queue) {
    let watch = capture.then(|| {
        let timed = device.features().contains(wgpu::Features::TIMESTAMP_QUERY);
        Watch::new(timed.then(|| GpuTimer::new(&device, &queue)))
    });
    let queue = Queue {
        inner: queue,
        watch: watch.clone(),
    };
    let device = Device {
        inner: device,
        watch,
        sampled: Mutex::new(None),
    };
    (device, queue)
}

pub struct Device {
    inner: wgpu::Device,
    watch: Option<Arc<Watch>>,
    /// When the allocator was asked last.
    sampled: Mutex<Option<Instant>>,
}

impl Device {
    fn hold_buffer(&self, inner: wgpu::Buffer, label: Option<&str>) -> Buffer {
        let held = self.watch.as_ref().map(|watch| {
            let held = watch.allocate(Sort::Buffer, label, inner.size());
            // Only these can be in a bind group. Meshes come and go too often to list them.
            if inner
                .usage()
                .intersects(wgpu::BufferUsages::UNIFORM | wgpu::BufferUsages::STORAGE)
            {
                watch.lock().know(identity(&inner), &held);
            }
            held
        });
        Buffer { inner, held }
    }

    pub fn create_buffer(&self, descriptor: &wgpu::BufferDescriptor<'_>) -> Buffer {
        self.hold_buffer(self.inner.create_buffer(descriptor), descriptor.label)
    }

    pub fn create_buffer_init(&self, descriptor: &wgpu::util::BufferInitDescriptor<'_>) -> Buffer {
        let buffer = self.hold_buffer(self.inner.create_buffer_init(descriptor), descriptor.label);
        if let (Some(watch), Some(held)) = (&self.watch, &buffer.held) {
            watch.lock().upload(held, descriptor.contents.len() as u64);
        }
        buffer
    }

    fn hold_texture(
        &self,
        inner: wgpu::Texture,
        descriptor: &wgpu::TextureDescriptor<'_>,
    ) -> Texture {
        let held = self.watch.as_ref().map(|watch| {
            let bytes: u64 = (0..descriptor.mip_level_count)
                .filter_map(|mip| descriptor.mip_level_size(mip))
                .map(|size| descriptor.format.theoretical_memory_footprint(size))
                .sum();
            let bytes = bytes * u64::from(descriptor.sample_count);
            let held = watch.allocate(Sort::Texture, descriptor.label, bytes);
            watch.lock().know(identity(&inner), &held);
            held
        });
        Texture {
            inner,
            held,
            watch: self.watch.clone(),
        }
    }

    pub fn create_texture(&self, descriptor: &wgpu::TextureDescriptor<'_>) -> Texture {
        self.hold_texture(self.inner.create_texture(descriptor), descriptor)
    }

    pub fn create_texture_with_data(
        &self,
        queue: &Queue,
        descriptor: &wgpu::TextureDescriptor<'_>,
        order: wgpu::util::TextureDataOrder,
        data: &[u8],
    ) -> Texture {
        let inner = self
            .inner
            .create_texture_with_data(queue, descriptor, order, data);
        let texture = self.hold_texture(inner, descriptor);
        if let (Some(watch), Some(held)) = (&self.watch, &texture.held) {
            watch.lock().upload(held, data.len() as u64);
        }
        texture
    }

    pub fn create_bind_group(&self, descriptor: &wgpu::BindGroupDescriptor<'_>) -> BindGroup {
        let inner = self.inner.create_bind_group(descriptor);
        let held = self.watch.as_ref().map_or(Vec::new(), |watch| {
            let ledger = watch.lock();
            let mut held = Vec::new();
            for entry in descriptor.entries {
                match &entry.resource {
                    wgpu::BindingResource::Buffer(bound) => {
                        held.extend(ledger.known(identity(bound.buffer)));
                    }
                    wgpu::BindingResource::BufferArray(all) => held.extend(
                        all.iter()
                            .filter_map(|bound| ledger.known(identity(bound.buffer))),
                    ),
                    wgpu::BindingResource::TextureView(view) => {
                        held.extend(ledger.known(identity(*view)));
                    }
                    wgpu::BindingResource::TextureViewArray(all) => {
                        held.extend(all.iter().filter_map(|view| ledger.known(identity(*view))));
                    }
                    _ => {}
                }
            }
            held
        });
        BindGroup { inner, _held: held }
    }

    pub fn create_shader_module(
        &self,
        descriptor: wgpu::ShaderModuleDescriptor<'_>,
    ) -> ShaderModule {
        let Some(watch) = &self.watch else {
            return ShaderModule {
                inner: self.inner.create_shader_module(descriptor),
                _info: None,
            };
        };
        let name = Name::new(descriptor.label);
        let source_bytes = match &descriptor.source {
            wgpu::ShaderSource::Wgsl(source) => Some(source.len()),
            #[allow(
                unreachable_patterns,
                reason = "other sources depend on the features of wgpu"
            )]
            _ => None,
        };
        let inner = self.inner.create_shader_module(descriptor);
        // Native backends have the answer at once. Nothing waits for one that does not.
        let answer =
            pin!(inner.get_compilation_info()).poll(&mut Context::from_waker(Waker::noop()));
        let messages = match answer {
            Poll::Ready(info) => Some(info.messages.into_iter().map(message).collect()),
            Poll::Pending => None,
        };
        let report = ShaderReport::new(name, source_bytes, messages);
        let info = watch.lock().compiled(identity(&inner), report);
        ShaderModule {
            inner,
            _info: Some(info),
        }
    }

    pub fn create_render_pipeline(
        &self,
        descriptor: &wgpu::RenderPipelineDescriptor<'_>,
    ) -> RenderPipeline {
        let inner = self.inner.create_render_pipeline(descriptor);
        let info = self.watch.as_ref().map(|watch| {
            let mut ledger = watch.lock();
            let fragment = descriptor.fragment.as_ref();
            let blends = |target: &Option<wgpu::ColorTargetState>| {
                target.as_ref().is_some_and(|target| target.blend.is_some())
            };
            Arc::new(PipelineInfo {
                id: ledger.next_pipeline(),
                name: Name::new(descriptor.label),
                vertex_entry: descriptor.vertex.entry_point.map(Into::into),
                fragment_entry: fragment.and_then(|f| f.entry_point).map(Into::into),
                blended: fragment.is_some_and(|f| f.targets.iter().any(blends)),
                shader: ledger.shader(identity(descriptor.vertex.module)),
            })
        });
        RenderPipeline { inner, info }
    }

    pub fn create_command_encoder(
        &self,
        descriptor: &wgpu::CommandEncoderDescriptor<'_>,
    ) -> CommandEncoder {
        CommandEncoder {
            inner: self.inner.create_command_encoder(descriptor),
            watch: self.watch.clone(),
            slot: Slot::Untouched,
        }
    }

    /// Ends the frame and returns what a capture has noted since the last one ended.
    pub fn take_frame(&self) -> Option<FrameReport> {
        let watch = self.watch.as_ref()?;
        // Tells which readbacks are done, and waits for none of them.
        let _ = self.inner.poll(wgpu::PollType::Poll);
        let allocator = self.sample_allocator();
        let mut ledger = watch.lock();
        let now = ledger.frame;
        if let Some(timer) = &mut ledger.timer {
            let results = timer.collect(now);
            ledger.arrived(results);
        }
        Some(ledger.take(allocator))
    }

    fn sample_allocator(&self) -> AllocatorReport {
        let mut sampled = self.sampled.lock().unwrap_or_else(PoisonError::into_inner);
        if sampled.is_some_and(|last| last.elapsed() < ALLOCATOR_EVERY) {
            return AllocatorReport {
                status: "not_sampled",
                ..Default::default()
            };
        }
        let start = Instant::now();
        *sampled = Some(start);
        let Some(report) = self.inner.generate_allocator_report() else {
            return AllocatorReport {
                status: "unsupported",
                ..Default::default()
            };
        };
        AllocatorReport {
            status: "ready",
            allocations: Some(report.allocations.len()),
            allocated_bytes: Some(report.total_allocated_bytes),
            blocks: Some(report.blocks.len()),
            reserved_bytes: Some(report.total_reserved_bytes),
            sample_cpu_ms: Some(start.elapsed().as_secs_f64() * 1000.0),
        }
    }
}

fn message(message: wgpu::CompilationMessage) -> Message {
    Message {
        severity: match message.message_type {
            wgpu::CompilationMessageType::Error => "error",
            wgpu::CompilationMessageType::Warning => "warning",
            wgpu::CompilationMessageType::Info => "info",
        },
        line: message.location.map(|place| place.line_number),
        text: message.message,
    }
}

pub struct Queue {
    inner: wgpu::Queue,
    watch: Option<Arc<Watch>>,
}

impl Queue {
    pub fn write_buffer(&self, buffer: &Buffer, offset: wgpu::BufferAddress, data: &[u8]) {
        if let (Some(watch), Some(held)) = (&self.watch, &buffer.held) {
            watch.lock().upload(held, data.len() as u64);
        }
        self.inner.write_buffer(buffer, offset, data);
    }

    pub fn write_texture(
        &self,
        texture: wgpu::TexelCopyTextureInfo<'_>,
        data: &[u8],
        layout: wgpu::TexelCopyBufferLayout,
        size: wgpu::Extent3d,
    ) {
        if let Some(watch) = &self.watch {
            let known = watch.lock().known(identity(texture.texture));
            if let Some(held) = known {
                watch.lock().upload(&held, data.len() as u64);
            }
        }
        self.inner.write_texture(texture, data, layout, size);
    }

    /// Notes uploads that a library does with buffers and textures of its own.
    pub fn upload_untracked(&self, label: &str, uploads: u64, bytes: u64) {
        if let Some(watch) = &self.watch {
            watch.lock().upload_untracked(label, uploads, bytes);
        }
    }

    pub fn submit(
        &self,
        commands: impl IntoIterator<Item = wgpu::CommandBuffer>,
    ) -> wgpu::SubmissionIndex {
        let submission = self.inner.submit(commands);
        if let Some(watch) = &self.watch
            && let Some(timer) = &mut watch.lock().timer
        {
            timer.submitted();
        }
        submission
    }
}

/// The readback for the times of an encoder. It is taken with the first pass, so that encoders
/// that only copy leave it for others.
enum Slot {
    Untouched,
    Busy,
    Taken(usize),
}

pub struct CommandEncoder {
    inner: wgpu::CommandEncoder,
    watch: Option<Arc<Watch>>,
    slot: Slot,
}

impl DerefMut for CommandEncoder {
    fn deref_mut(&mut self) -> &mut Self::Target {
        &mut self.inner
    }
}

impl CommandEncoder {
    pub fn begin_render_pass<'encoder>(
        &'encoder mut self,
        descriptor: &wgpu::RenderPassDescriptor<'_>,
    ) -> RenderPass<'encoder> {
        let Some(watch) = &self.watch else {
            return RenderPass {
                inner: self.inner.begin_render_pass(descriptor),
                notes: None,
            };
        };
        let mut ledger = watch.lock();
        let ledger = &mut *ledger;
        let (mut notes, number) = watch.begin_pass(ledger, descriptor.label);
        let Some(timer) = &mut ledger.timer else {
            notes.timed(Timing::Unsupported);
            return RenderPass {
                inner: self.inner.begin_render_pass(descriptor),
                notes: Some(notes),
            };
        };
        let mut abandoned = Vec::new();
        if let Slot::Untouched = self.slot {
            let slot;
            (slot, abandoned) = timer.start(ledger.frame);
            self.slot = slot.map_or(Slot::Busy, Slot::Taken);
        }
        let times = match self.slot {
            Slot::Taken(slot) => {
                timer.pass(slot, number.map(|pass| (pass, Name::new(descriptor.label))))
            }
            _ => None,
        };
        let timing = if times.is_some() {
            Timing::Pending
        } else {
            Timing::Skipped
        };
        notes.timed(timing);
        // One pass with a time is enough for a result.
        if ledger.timing != Timing::Pending {
            ledger.timing = timing;
        }
        let inner = self.inner.begin_render_pass(&wgpu::RenderPassDescriptor {
            timestamp_writes: times,
            ..descriptor.clone()
        });
        ledger.arrived(abandoned);
        RenderPass {
            inner,
            notes: Some(notes),
        }
    }

    pub fn finish(mut self) -> wgpu::CommandBuffer {
        if let (Some(watch), Slot::Taken(slot)) = (&self.watch, &self.slot)
            && let Some(timer) = &mut watch.lock().timer
        {
            timer.finish(*slot, &mut self.inner);
        }
        self.inner.finish()
    }
}

pub struct RenderPass<'encoder> {
    // The pass ends before its notes are handed over.
    inner: wgpu::RenderPass<'encoder>,
    notes: Option<Notes>,
}

impl<'encoder> Deref for RenderPass<'encoder> {
    type Target = wgpu::RenderPass<'encoder>;
    fn deref(&self) -> &Self::Target {
        &self.inner
    }
}

impl DerefMut for RenderPass<'_> {
    fn deref_mut(&mut self) -> &mut Self::Target {
        &mut self.inner
    }
}

impl RenderPass<'_> {
    pub fn set_pipeline(&mut self, pipeline: &RenderPipeline) {
        if let (Some(notes), Some(info)) = (&mut self.notes, &pipeline.info) {
            notes.pipeline(info);
        }
        self.inner.set_pipeline(pipeline);
    }

    pub fn set_bind_group(&mut self, index: u32, group: &BindGroup, offsets: &[u32]) {
        self.inner.set_bind_group(index, &group.inner, offsets);
    }

    pub fn draw(&mut self, vertices: Range<u32>, instances: Range<u32>) {
        if let Some(notes) = &mut self.notes {
            notes.draw(Drawn {
                draws: 1,
                vertices: vertices.len() as u64 * instances.len() as u64,
                indices: 0,
                instances: instances.len() as u64,
            });
        }
        self.inner.draw(vertices, instances);
    }

    pub fn draw_indexed(&mut self, indices: Range<u32>, base_vertex: i32, instances: Range<u32>) {
        if let Some(notes) = &mut self.notes {
            notes.draw(Drawn {
                draws: 1,
                vertices: 0,
                indices: indices.len() as u64 * instances.len() as u64,
                instances: instances.len() as u64,
            });
        }
        self.inner.draw_indexed(indices, base_vertex, instances);
    }

    /// Notes that a library draws this pass, and what it was given.
    pub fn unseen(&mut self, primitives: usize) {
        if let Some(notes) = &mut self.notes {
            notes.unseen(primitives);
        }
    }

    pub fn forget_lifetime(self) -> RenderPass<'static> {
        RenderPass {
            inner: self.inner.forget_lifetime(),
            notes: self.notes,
        }
    }
}
