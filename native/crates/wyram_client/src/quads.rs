//! A face is always two triangles along the same diagonal. Only the four corners
//! differ between faces. All chunks can therefore share the same index buffer.
#[cfg(not(diagnostics))]
use wgpu::util::DeviceExt;

use crate::chunk_faces::{self, FIRST, Record};
use crate::gpu::{BindGroup, Buffer, Device, Queue, RenderPass};
use crate::world::Vertex;

/// Draws solid chunks and all that has whole corners, together with `light::SOURCE`.
pub const SHADER: &str = concat!(
    include_str!("faces.wgsl"),
    include_str!("chunk_faces.wgsl"),
    include_str!("shader.wgsl"),
);

#[derive(Default)]
pub struct Indices(Option<(Buffer, u32)>);

const CORNERS: [u32; 6] = [0, 1, 2, 0, 2, 3];

impl Indices {
    pub fn reserve(&mut self, device: &Device, queue: &Queue, quads: u32, label: &'static str) {
        if self.0.as_ref().is_some_and(|(_, size)| *size >= quads) {
            return;
        }
        let quads = quads.next_power_of_two().max(4096);
        let indices: Vec<u32> = (0..quads)
            .flat_map(|quad| CORNERS.map(|corner| quad * 4 + corner))
            .collect();
        let buffer = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some(label),
            size: (indices.len() * size_of::<u32>()) as u64,
            usage: wgpu::BufferUsages::INDEX | wgpu::BufferUsages::COPY_DST,
            mapped_at_creation: false,
        });
        queue.write_buffer(&buffer, 0, bytemuck::cast_slice(&indices));
        self.0 = Some((buffer, quads));
    }

    pub fn bind(&self, pass: &mut RenderPass<'_>) {
        if let Some((indices, _)) = &self.0 {
            pass.set_index_buffer(indices.slice(..), wgpu::IndexFormat::Uint32);
        }
    }
}

/// The four corners of a face.
type Quad = [Vertex; 4];

/// Faces that keep whole corners.
pub fn corners(device: &Device, label: &'static str, quads: &[Quad]) -> Buffer {
    device.create_buffer_init(&wgpu::util::BufferInitDescriptor {
        label: Some(label),
        contents: bytemuck::cast_slice(quads),
        usage: wgpu::BufferUsages::VERTEX,
    })
}

/// The solid faces of a chunk on the graphics card and their number.
pub enum Mesh {
    /// The chunk and then its faces, as in `chunk_faces.rs`.
    Packed(BindGroup, u32),
    /// Four corners of 16 bytes for each face, as before. Only to compare both ways of drawing.
    #[cfg(diagnostics)]
    Loose(Buffer, u32),
}

/// Whether a session of a development build starts with whole corners.
#[cfg(diagnostics)]
pub fn loose_wanted() -> bool {
    std::env::var("WYRAM_PACKED_CHUNKS").as_deref() == Ok("0")
}
#[cfg(all(test, not(diagnostics)))]
pub fn loose_wanted() -> bool {
    false
}

impl Mesh {
    pub fn packed(
        device: &Device,
        layout: &wgpu::BindGroupLayout,
        key: [i32; 3],
        quads: &[Quad],
    ) -> Self {
        let chunk = chunk_faces::chunk(key);
        let mut records: Vec<Record> = Vec::with_capacity(FIRST as usize + quads.len());
        records.push(chunk);
        records.extend(quads.iter().map(|quad| {
            let paint = bytemuck::cast(quad[0].paint);
            chunk_faces::pack(chunk, quad.map(|corner| corner.position), paint)
        }));
        let buffer = device.create_buffer_init(&wgpu::util::BufferInitDescriptor {
            label: Some("Chunk faces"),
            contents: bytemuck::cast_slice(&records),
            usage: wgpu::BufferUsages::STORAGE,
        });
        let group = device.create_bind_group(&wgpu::BindGroupDescriptor {
            label: Some("Chunk faces"),
            layout,
            entries: &[wgpu::BindGroupEntry {
                binding: 0,
                resource: buffer.as_entire_binding(),
            }],
        });
        Self::Packed(group, quads.len() as u32)
    }

    #[cfg(diagnostics)]
    pub fn loose(device: &Device, quads: &[Quad]) -> Self {
        Self::Loose(corners(device, "Chunk mesh", quads), quads.len() as u32)
    }

    /// Draws all faces with the pipeline that is set.
    pub fn draw(&self, pass: &mut RenderPass<'_>) {
        match self {
            Self::Packed(group, quads) => {
                pass.set_bind_group(crate::distant::FACES, group, &[]);
                // The instance names the record of the chunk.
                pass.draw_indexed(FIRST * 6..(FIRST + quads) * 6, 0, 0..1);
            }
            #[cfg(diagnostics)]
            Self::Loose(corners, quads) => {
                pass.set_vertex_buffer(0, corners.slice(..));
                pass.draw_indexed(0..quads * 6, 0, 0..1);
            }
        }
    }

    #[cfg(diagnostics)]
    pub fn quads(&self) -> u32 {
        match self {
            Self::Packed(_, quads) | Self::Loose(_, quads) => *quads,
        }
    }

    #[cfg(diagnostics)]
    pub fn bytes(&self) -> usize {
        match self {
            Self::Packed(_, quads) => (FIRST + quads) as usize * size_of::<Record>(),
            Self::Loose(_, quads) => *quads as usize * size_of::<Quad>(),
        }
    }
}

/// Blended faces keep their own ordering. Sprays are drawn after the solid faces.
pub fn split(vertices: &[Vertex]) -> [Vec<Quad>; 2] {
    let mut batches = [Vec::new(), Vec::new()];
    let (faces, rest) = vertices.as_chunks::<6>();
    debug_assert!(rest.is_empty());
    for face in faces {
        let paint = face[0].paint;
        if !paint.is_clear() {
            let quad = [face[0], face[1], face[2], face[5]];
            debug_assert_eq!(CORNERS.map(|i| quad[i as usize]), *face);
            batches[usize::from(paint.is_cutout())].push(quad);
        }
    }
    batches
}
