// Draws the color of water as seen from above, for the light that falls into it. Uses
// paint.wgsl.
@group(2) @binding(0) var<uniform> map: mat4x4<f32>;
// Distant tiles only count where they are shown, as in distant/far.wgsl.
@group(0) @binding(1) var owners: texture_2d<u32>;

struct Output {
  @builtin(position) position: vec4<f32>,
  @location(0) world: vec3<f32>,
  @location(1) @interpolate(flat) paint: u32,
  @location(2) @interpolate(flat) ring: u32,
}

@vertex fn vs_main(
  @location(0) position: vec3<f32>,
  @location(1) paint: u32,
  @builtin(instance_index) ring: u32,
) -> Output {
  return Output(map * vec4<f32>(position, 1.0), position, paint, ring);
}

// The brightest part of the color is 1, so that it tells what each block of water keeps.
fn tint(paint: u32) -> vec4<f32> {
  let surface = surface_of(paint);
  if (surface.look & LIQUID) == 0u { discard; }
  let color = to_light(unpack4x8unorm(surface.color).rgb);
  return vec4<f32>(color / max(max(color.r, color.g), max(color.b, 0.001)), 1.0);
}

@fragment fn fs_near(input: Output) -> @location(0) vec4<f32> { return tint(input.paint); }

@fragment fn fs_far(input: Output) -> @location(0) vec4<f32> {
  let column = vec2<i32>(floor(input.world.xz / 16.0)) & vec2<i32>(511);
  if textureLoad(owners, column, 0).r != input.ring { discard; }
  return tint(input.paint);
}
