// Draws the land into a shadow map. Uses distant/coverage.wgsl, distant/packed.wgsl and
// chunk_faces.wgsl.
@group(1) @binding(0) var<uniform> map: mat4x4<f32>;

@vertex fn vs_near(@location(0) position: vec3<f32>) -> @builtin(position) vec4<f32> {
  return map * vec4<f32>(position, 1.0);
}

@vertex fn vs_chunk(
  @builtin(vertex_index) vertex: u32,
  @builtin(instance_index) chunk: u32,
) -> @builtin(position) vec4<f32> {
  return map * vec4<f32>(chunk_corner(vertex, chunk).world, 1.0);
}

// Water depth for surfaces and fog uses this map to find the lake bed.
// Clip submerged solids here only. They still cast shadows towards the sun.
fn overhead(position: vec3<f32>, paint: u32) -> vec4<f32> {
  let plain = 0x80000000u;
  let submerged = 0x100000u;
  if (paint & (plain | submerged)) == submerged { return vec4<f32>(0.0, 0.0, -1.0, 1.0); }
  return map * vec4<f32>(position, 1.0);
}

@vertex fn vs_near_overhead(
  @location(0) position: vec3<f32>,
  @location(1) paint: u32,
) -> @builtin(position) vec4<f32> {
  return overhead(position, paint);
}

@vertex fn vs_chunk_overhead(
  @builtin(vertex_index) vertex: u32,
  @builtin(instance_index) chunk: u32,
) -> @builtin(position) vec4<f32> {
  let corner = chunk_corner(vertex, chunk);
  return overhead(corner.world, corner.paint);
}

// Distant tiles only cast where they are shown, as in distant/far.wgsl.
struct Output {
  @builtin(position) position: vec4<f32>,
  @location(0) world: vec3<f32>,
  @location(1) @interpolate(flat) paint: u32,
  @location(2) @interpolate(flat) ring: u32,
}

fn shown(corner: Corner) -> Output {
  return Output(map * vec4<f32>(corner.world, 1.0), corner.world, corner.paint, corner.ring);
}

@vertex fn vs_far(
  @builtin(vertex_index) vertex: u32,
  @builtin(instance_index) tile: u32,
) -> Output {
  return shown(corner_of(vertex, tile));
}

@fragment fn fs_far(input: Output) {
  if gives_way(input.world, input.paint, input.ring) { discard; }
}

// The map from above starts a certain height over the eye. The undersides of things that
// cross this height dissolve, so that a floating island does not suddenly make the land
// below it dark. Ground there still counts, because there may be a cave in it.
// 1296 is the height of that map, CEILING + DEPTH in light.rs.
fn dissolved(position: vec4<f32>, upper: bool) -> bool {
  let dots = fract(52.9829189 * fract(dot(position.xy, vec2<f32>(0.06711056, 0.00583715))));
  return !upper && position.z * 1296.0 < dots * 32.0;
}

@fragment fn fs_near_overhead(
  @builtin(position) position: vec4<f32>,
  @builtin(front_facing) upper: bool,
) {
  if dissolved(position, upper) { discard; }
}

@fragment fn fs_far_overhead(input: Output, @builtin(front_facing) upper: bool) {
  if gives_way(input.world, input.paint, input.ring) || dissolved(input.position, upper) { discard; }
}
