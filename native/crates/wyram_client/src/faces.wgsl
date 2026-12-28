// What the packed faces of chunks and of distant tiles share. See faces.rs.

// The chunk or tile, then its faces.
@group(3) @binding(0) var<storage, read> records: array<vec4<u32>>;

// 1 where a corner lies at the far end of its face along X, Y and Z.
fn far_ends(paint: u32, corner: u32) -> vec3<u32> {
  let corners = array<u32, 6>(3033u, 180u, 2034u, 2628u, 2493u, 720u)[(paint >> 16u) & 7u];
  return (vec3<u32>(corners) >> (vec3<u32>(0u, 1u, 2u) + corner * 3u)) & vec3<u32>(1u);
}
