//! A face is always two triangles along the same diagonal. Only the four corners
//! differ between faces. All chunks can therefore share the same index buffer.
use crate::gpu::{Buffer, Device, Queue, RenderPass};
use crate::world::Vertex;

/// All quads in their order, and then once more from the last to the first.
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
            .chain((0..quads).rev())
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

    /// Where the indices of some quads are from the last one to the first. Of two faces of a mesh in
    /// the same place, the other one is then drawn last.
    pub fn backwards(&self, quads: std::ops::Range<u32>) -> std::ops::Range<u32> {
        let size = self.0.as_ref().map_or(0, |(_, size)| *size);
        (2 * size - quads.end) * 6..(2 * size - quads.start) * 6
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
