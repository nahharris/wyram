//! A face is always two triangles along the same diagonal. Only the four corners
//! differ between faces. All chunks can therefore share the same index buffer.
use std::num::NonZeroU32;
use std::ops::Range;

use crate::chunk_faces::{self, FIRST, Record};
use crate::facing::{self, Groups, Runs};
use crate::gpu::{Buffer, Device, Queue, RenderPass};
use crate::pages::{Kind, Pages};
use crate::rooms::Place;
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

/// Buffers for faces that keep whole corners.
pub fn corners(label: &'static str) -> Kind {
    Kind {
        label,
        unit: size_of::<Quad>() as u32,
        // 4 MiB.
        size: NonZeroU32::new(1 << 16).unwrap(),
        group: None,
    }
}

/// Whether a session of a development build starts with whole corners for the solid faces of chunks.
#[cfg(diagnostics)]
pub fn loose_wanted() -> bool {
    std::env::var("WYRAM_PACKED_CHUNKS").as_deref() == Ok("0")
}
#[cfg(all(test, not(diagnostics)))]
pub fn loose_wanted() -> bool {
    false
}

/// Faces of a chunk on the graphics card.
pub struct Mesh {
    pub place: Place,
    pub quads: u32,
    /// How the solid faces are sorted. Whole corners and sprays are not.
    groups: Option<Groups>,
}

impl Mesh {
    /// Sorts the solid faces of a chunk and writes them, as in `chunk_faces.rs`. In buffers for whole corners it
    /// writes those.
    pub fn solid(
        (device, queue): (&Device, &Queue),
        pages: &mut Pages,
        key: [i32; 3],
        quads: &[Quad],
    ) -> Self {
        if !pages.has_records() {
            return Self::loose((device, queue), pages, quads);
        }
        let chunk = chunk_faces::chunk(key);
        let mut records: Vec<Record> = Vec::with_capacity(FIRST as usize + quads.len());
        records.push(chunk);
        records.extend(quads.iter().map(|quad| {
            let paint = bytemuck::cast(quad[0].paint);
            chunk_faces::pack(chunk, quad.map(|corner| corner.position), paint)
        }));
        let groups = Groups::sort(&mut records[FIRST as usize..], chunk_faces::look, |face| {
            chunk_faces::corner(chunk, face, 0)
        });
        Self {
            place: pages.put(device, queue, &[bytemuck::cast_slice(&records)]),
            quads: quads.len() as u32,
            groups: Some(groups),
        }
    }

    /// Writes four whole corners for each face.
    pub fn loose((device, queue): (&Device, &Queue), pages: &mut Pages, quads: &[Quad]) -> Self {
        Self {
            place: pages.put(device, queue, &[bytemuck::cast_slice(quads)]),
            quads: quads.len() as u32,
            groups: None,
        }
    }

    /// The faces whose front an eye may see.
    pub fn runs(&self, eye: [f32; 3]) -> Runs {
        let groups = self.groups.as_ref();
        groups.map_or(facing::all(0..self.quads), |groups| groups.runs(eye))
    }

    /// Draws all faces.
    pub fn draw(&self, pass: &mut RenderPass<'_>, pages: &Pages, bound: &mut Option<usize>) {
        self.draw_some(pass, 0..self.quads, pages, bound);
    }

    /// Draws some faces with the pipeline and the shared indices that are set.
    pub fn draw_some(
        &self,
        pass: &mut RenderPass<'_>,
        quads: Range<u32>,
        pages: &Pages,
        bound: &mut Option<usize>,
    ) {
        pages.bind(pass, &self.place, bound);
        // The instance names the record of the chunk, which comes before its faces.
        let chunk = self.place.start();
        let (first, instance) = if pages.has_records() {
            (chunk + FIRST, chunk)
        } else {
            (chunk, 0)
        };
        let indices = 0..quads.len() as u32 * 6;
        let first = first + quads.start;
        pass.draw_indexed(indices, first as i32 * 4, instance..instance + 1);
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
