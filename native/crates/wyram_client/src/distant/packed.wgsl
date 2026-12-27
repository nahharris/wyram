// Makes the corners of the faces of a tile. See packed.rs for what the bits mean and for the same
// steps in Rust, which are proved.

// The tile, then its faces.
@group(3) @binding(0) var<storage, read> records: array<vec4<u32>>;

struct Corner {
  world: vec3<f32>,
  paint: u32,
  water: u32,
  ring: u32,
}

// The tile is the record that a draw names as its instance. Each face has four corners in a row.
fn corner_of(vertex: u32, instance: u32) -> Corner {
  let tile = records[instance];
  let face = records[vertex / 4u];
  let paint = face.x & 0xfffffu;
  let corners = array<u32, 6>(3033u, 180u, 2034u, 2628u, 2493u, 720u)[(paint >> 16u) & 7u];
  let far = (vec3<u32>(corners) >> (vec3<u32>(0u, 1u, 2u) + (vertex % 4u) * 3u)) & vec3<u32>(1u);
  let first = (vec2<u32>(face.z) >> vec2<u32>(16u, 21u)) & vec2<u32>(31u);
  if (face.z >> 31u) != 0u {
    let base = vec2<f32>(bitcast<vec2<i32>>(tile.xy + first));
    let shift = vec2<u32>(20u, 26u) + 3u * far.xz;
    let inset = vec2<f32>((vec2<u32>(face.x) >> shift) & vec2<u32>(7u)) / 16.0;
    let xz = base + select(inset, 1.0 - inset, far.xz != vec2<u32>(0u));
    let bottom = f32(bitcast<i32>(face.z << 16u) >> 16u) + f32((face.z >> 26u) & 7u) / 16.0;
    return Corner(vec3<f32>(xz.x, select(bottom, bitcast<f32>(face.w), far.y != 0u), xz.y), paint, face.y, tile.w);
  }
  let cells = ((vec2<u32>(face.x) >> vec2<u32>(20u, 25u)) & vec2<u32>(31u)) + 1u;
  let place = bitcast<vec2<i32>>(tile.xy + (first + far.xz * cells) * tile.z);
  // Both heights are stored, so that no step can round them.
  let low = f32(bitcast<i32>(face.z << 16u) >> 16u);
  let y = select(bitcast<f32>(face.w), low, far.y == 0u);
  return Corner(vec3<f32>(f32(place.x), y, f32(place.y)), paint, face.y, tile.w);
}
