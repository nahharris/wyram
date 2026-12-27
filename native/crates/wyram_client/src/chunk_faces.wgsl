// Makes the corners of the solid faces of a chunk. See chunk_faces.rs for what the bits mean and for
// the same steps in Rust, which are proved. Uses faces.wgsl.

struct ChunkCorner {
  world: vec3<f32>,
  paint: u32,
}

// The chunk is the record that a draw names as its instance. Each face has four corners in a row.
fn chunk_corner(vertex: u32, instance: u32) -> ChunkCorner {
  let chunk = records[instance];
  let face = records[vertex / 4u];
  let corner = (vertex * (1u + 2u * ((face.x >> 22u) & 1u))) & 3u;
  let far = far_ends(face.x, corner) == vec3<u32>(1u);
  let low = vec2<u32>(face.x >> 23u, face.y >> 9u);
  let high = vec2<u32>(face.y, face.y >> 18u);
  let place = bitcast<vec2<i32>>(chunk.xy + (select(low, high, far.xz) & vec2<u32>(511u)));
  // Sixteenths of a block. Both heights are stored, so that no step can round them.
  let beside = vec2<f32>(place) * 0.0625;
  let y = bitcast<f32>(select(face.z, face.w, far.y));
  return ChunkCorner(vec3<f32>(beside.x, y, beside.y), face.x & 0x3fffffu);
}
