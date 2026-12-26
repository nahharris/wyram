//! Faces of tiles as four whole corners of 20 bytes each, as they were before `packed.rs`. Only
//! development builds have them, to compare both ways of drawing, and tests to read a mesh.
use super::packed::{self, PAINT, Record};
use crate::paint::Paint;

#[repr(C)]
#[derive(Clone, Copy, Debug, bytemuck::Pod, bytemuck::Zeroable)]
pub struct TileVertex {
    pub position: [f32; 3],
    pub paint: Paint,
    pub water: u32,
}

pub type Quad = [TileVertex; 4];

/// The corners of a face as the shaders find them.
pub fn quad(tile: Record, face: Record) -> Quad {
    std::array::from_fn(|i| TileVertex {
        position: packed::corner(tile, face, i as u32),
        paint: bytemuck::cast(face[0] & PAINT),
        water: face[1],
    })
}

#[cfg(diagnostics)]
impl TileVertex {
    pub fn layout() -> wgpu::VertexBufferLayout<'static> {
        const ATTRIBUTES: [wgpu::VertexAttribute; 3] =
            wgpu::vertex_attr_array![0 => Float32x3, 1 => Uint32, 2 => Uint32];
        wgpu::VertexBufferLayout {
            array_stride: size_of::<Self>() as u64,
            step_mode: wgpu::VertexStepMode::Vertex,
            attributes: &ATTRIBUTES,
        }
    }
}

/// Starts a shader that also draws packed faces.
#[cfg(diagnostics)]
pub const SHADER: &str = "
@vertex fn vs_loose(
  @location(0) position: vec3<f32>,
  @location(1) paint: u32,
  @location(2) water: u32,
  @builtin(instance_index) ring: u32,
) -> Output {
  return shown(Corner(position, paint, water, ring));
}
";

/// Whether a session of a development build starts with these faces.
#[cfg(diagnostics)]
pub fn wanted() -> bool {
    std::env::var("WYRAM_PACKED_FACES").as_deref() == Ok("0")
}
