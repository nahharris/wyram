// Gives a part of a shadow map the land that it kept, where something that moves was drawn
// before. See light.rs.
@group(0) @binding(0) var kept: texture_depth_2d;

// One triangle that covers the whole map. A scissor cuts out the part.
fn corner_of(corner: u32, depth: f32) -> vec4<f32> {
  let at = vec2<f32>(f32((corner << 1u) & 2u), f32(corner & 2u));
  return vec4<f32>(at * 2.0 - 1.0, depth, 1.0);
}

@vertex fn vs_main(@builtin(vertex_index) corner: u32) -> @builtin(position) vec4<f32> {
  return corner_of(corner, 0.0);
}

// Writes the depth of a map in which nothing was drawn.
@vertex fn vs_empty(@builtin(vertex_index) corner: u32) -> @builtin(position) vec4<f32> {
  return corner_of(corner, 1.0);
}

@fragment fn fs_main(@builtin(position) position: vec4<f32>) -> @builtin(frag_depth) f32 {
  return textureLoad(kept, vec2<i32>(position.xy), 0);
}
