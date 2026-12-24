// Draws the land into a shadow map.
@group(1) @binding(0) var<uniform> map: mat4x4<f32>;

@vertex fn vs_near(@location(0) position: vec3<f32>) -> @builtin(position) vec4<f32> {
  return map * vec4<f32>(position, 1.0);
}

// Distant tiles only cast where they are shown, as in distant/far.wgsl.
@group(0) @binding(1) var owners: texture_2d<u32>;

struct Output {
  @builtin(position) position: vec4<f32>,
  @location(0) world: vec3<f32>,
  @location(1) @interpolate(flat) ring: u32,
}

@vertex fn vs_far(
  @location(0) position: vec3<f32>,
  @builtin(instance_index) ring: u32,
) -> Output {
  return Output(map * vec4<f32>(position, 1.0), position, ring);
}

fn hidden(input: Output) -> bool {
  let column = vec2<i32>(floor(input.world.xz / 16.0)) & vec2<i32>(511);
  return textureLoad(owners, column, 0).r != input.ring;
}

@fragment fn fs_far(input: Output) {
  if hidden(input) { discard; }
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
  if hidden(input) || dissolved(input.position, upper) { discard; }
}
