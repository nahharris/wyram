// Draws the color of water as seen from above, for the light that falls into it. Uses
// paint.wgsl, distant/coverage.wgsl and distant/packed.wgsl.
@group(2) @binding(0) var<uniform> map: mat4x4<f32>;

struct Output {
  @builtin(position) position: vec4<f32>,
  @location(0) world: vec3<f32>,
  @location(1) @interpolate(flat) paint: u32,
  @location(2) @interpolate(flat) ring: u32,
}

fn shown(corner: Corner) -> Output {
  return Output(map * vec4<f32>(corner.world, 1.0), corner.world, corner.paint, corner.ring);
}

@vertex fn vs_near(@location(0) position: vec3<f32>, @location(1) paint: u32) -> Output {
  return shown(Corner(position, paint, 0u, 0u));
}

@vertex fn vs_far(
  @builtin(vertex_index) vertex: u32,
  @builtin(instance_index) tile: u32,
) -> Output {
  return shown(corner_of(vertex, tile));
}

// The brightest part of the color is 1, so that it tells what each block of water keeps.
fn tint(paint: u32) -> vec4<f32> {
  let surface = surface_of(paint);
  if (surface.look & LIQUID) == 0u { discard; }
  return vec4<f32>(liquid_tint(surface), 1.0);
}

@fragment fn fs_near(input: Output) -> @location(0) vec4<f32> { return tint(input.paint); }

// Distant tiles only count where they are shown, as in distant/far.wgsl.
@fragment fn fs_far(input: Output) -> @location(0) vec4<f32> {
  if gives_way(input.world, input.paint, input.ring) { discard; }
  return tint(input.paint);
}
