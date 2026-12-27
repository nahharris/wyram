//! A face is always two triangles along the same diagonal. Only the four corners
//! differ between faces. All chunks can therefore share the same index buffer.
use std::num::NonZeroU32;

use crate::gpu::{Buffer, Device, Queue, RenderPass};
use crate::pages::{Kind, Pages};
use crate::rooms::Place;
use crate::world::Vertex;

/// The buffers for faces of chunks.
pub const FACES: Kind = Kind {
    label: "Chunk faces",
    unit: 4 * size_of::<Vertex>() as u32,
    // 16 MiB. A view of 11 chunks fills one to three.
    size: NonZeroU32::new(1 << 18).unwrap(),
    group: None,
};

/// Faces of a chunk on the graphics card.
pub struct Mesh {
    pub place: Place,
    pub quads: u32,
}

impl Mesh {
    /// Draws all faces with the pipeline and the shared indices that are set.
    pub fn draw(&self, pass: &mut RenderPass<'_>, faces: &Pages, bound: &mut Option<usize>) {
        faces.bind(pass, &self.place, bound);
        pass.draw_indexed(0..self.quads * 6, self.place.start() as i32 * 4, 0..1);
    }
}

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

/// Blended faces keep their own ordering. Sprays are drawn after the solid faces.
pub fn split(vertices: &[Vertex]) -> [Vec<[Vertex; 4]>; 2] {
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
