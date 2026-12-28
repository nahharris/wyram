//! Keeps the faces of many chunks or tiles in a few large buffers.
//!
//! Each buffer that a draw binds costs the processor far more than the draw itself, and most of that
//! is spent in the driver.
use std::num::NonZeroU32;

use crate::gpu::{BindGroup, Buffer, Device, Queue, RenderPass};
use crate::rooms::{Place, Rooms};

/// What the buffers hold and how shaders read them.
pub struct Kind {
    pub label: &'static str,
    /// Bytes of one unit. Rooms are counted in these.
    pub unit: u32,
    /// Units in one buffer. A mesh that needs more gets a larger one.
    pub size: NonZeroU32,
    /// The number and layout of the group that shaders read a buffer from. Without it, the buffers
    /// hold vertices.
    pub group: Option<(u32, wgpu::BindGroupLayout)>,
}

pub struct Pages {
    kind: Kind,
    rooms: Rooms,
    buffers: Vec<Option<(Buffer, Option<BindGroup>)>>,
}

impl Pages {
    pub fn new(kind: Kind) -> Self {
        #[cfg_attr(not(diagnostics), expect(unused_mut))]
        let mut rooms = Rooms::new(kind.size);
        #[cfg(diagnostics)]
        {
            rooms.alone = std::env::var("WYRAM_SHARED_BUFFERS").as_deref() == Ok("0");
        }
        Self {
            kind,
            rooms,
            buffers: Vec::new(),
        }
    }

    /// Finds room for a mesh and writes all of it. Every frame that is submitted from now on finds it
    /// there. Frames that were submitted before still find what was there then, because the graphics
    /// card writes in the same order.
    pub fn put(&mut self, device: &Device, queue: &Queue, parts: &[&[u8]]) -> Place {
        let bytes: usize = parts.iter().map(|part| part.len()).sum();
        debug_assert!(bytes.is_multiple_of(self.kind.unit as usize));
        let units = u32::try_from(bytes / self.kind.unit as usize).ok();
        let units = units.and_then(NonZeroU32::new);
        let (place, new) = self.rooms.take(units.expect("a mesh has faces"));
        if let Some(size) = new {
            self.buffers
                .resize_with(self.buffers.len().max(place.page() + 1), || None);
            self.buffers[place.page()] = Some(self.kind.buffer(device, size));
        }
        let (buffer, _) = self.buffer(&place);
        let mut at = u64::from(place.start()) * u64::from(self.kind.unit);
        for part in parts {
            queue.write_buffer(buffer, at, part);
            at += part.len() as u64;
        }
        place
    }

    /// Whether shaders read records out of the buffers. Otherwise they hold vertices.
    pub fn has_records(&self) -> bool {
        self.kind.group.is_some()
    }

    /// Makes room for others.
    pub fn give(&mut self, place: Place) {
        if let Some(page) = self.rooms.give(place) {
            self.buffers[page] = None;
        }
    }

    fn buffer(&self, place: &Place) -> &(Buffer, Option<BindGroup>) {
        self.buffers[place.page()]
            .as_ref()
            .expect("a buffer stays while something is in it")
    }

    /// Binds the buffer of a place unless it is `bound` already. Start with none in each pass, and
    /// after something else was bound in its stead.
    pub fn bind(&self, pass: &mut RenderPass<'_>, place: &Place, bound: &mut Option<usize>) {
        if bound.replace(place.page()) == Some(place.page()) {
            return;
        }
        match (&self.kind.group, self.buffer(place)) {
            (Some((number, _)), (_, Some(group))) => pass.set_bind_group(*number, group, &[]),
            (_, (buffer, _)) => pass.set_vertex_buffer(0, buffer.slice(..)),
        }
    }

    /// Gives every mesh that comes from now on a buffer of its own.
    #[cfg(all(test, diagnostics))]
    pub fn separate(&mut self) {
        self.rooms.alone = true;
    }

    /// How many buffers there are, and their bytes.
    #[cfg(diagnostics)]
    pub fn held(&self) -> [usize; 2] {
        let buffers = self.buffers.iter().flatten();
        buffers.fold([0; 2], |[count, bytes], (buffer, _)| {
            [count + 1, bytes + buffer.size() as usize]
        })
    }
}

impl Kind {
    fn buffer(&self, device: &Device, units: NonZeroU32) -> (Buffer, Option<BindGroup>) {
        let usage = if self.group.is_some() {
            wgpu::BufferUsages::STORAGE
        } else {
            wgpu::BufferUsages::VERTEX
        };
        let buffer = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some(self.label),
            size: u64::from(units.get()) * u64::from(self.unit),
            usage: usage | wgpu::BufferUsages::COPY_DST,
            mapped_at_creation: false,
        });
        let group = self.group.as_ref().map(|(_, layout)| {
            device.create_bind_group(&wgpu::BindGroupDescriptor {
                label: Some(self.label),
                layout,
                entries: &[wgpu::BindGroupEntry {
                    binding: 0,
                    resource: buffer.as_entire_binding(),
                }],
            })
        });
        (buffer, group)
    }
}
