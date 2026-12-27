// Tells distant terrain where to give way. See coverage.rs. Every shader that draws distant
// terrain uses this, so that the picture and all shadows agree.

// The ring that draws each chunk column, repeating every 1024 columns.
@group(0) @binding(1) var owners: texture_2d<u32>;
// One bit for each layer of chunks in a column, repeating every 128 layers. It is set where
// a loaded chunk is drawn.
@group(0) @binding(2) var marks: texture_2d<u32>;

// Whether something else draws the place that a face of distant terrain belongs to.
fn gives_way(world: vec3<f32>, paint: u32, ring: u32) -> bool {
  // A face between two places belongs to the block behind it. Its direction is in the
  // paint as in paint.wgsl.
  let face = (paint >> 16u) & 7u;
  let axis = vec3<u32>(0u, 1u, 2u) == vec3<u32>(face / 2u);
  let inside = select(world, world + (f32(face % 2u) - 0.5) * select(1.0, 0.125, ring == 0u), axis);
  let place = vec3<i32>(floor(inside / 16.0));
  let column = place.xz & vec2<i32>(1023);
  if textureLoad(owners, column, 0).r != ring { return true; }
  let layer = u32(place.y & 127);
  return ((textureLoad(marks, column, 0)[layer / 32u] >> (layer % 32u)) & 1u) != 0u;
}
