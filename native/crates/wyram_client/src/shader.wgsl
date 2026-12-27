struct Camera { view_projection: mat4x4<f32> }
@group(0) @binding(0) var<uniform> camera: Camera;

struct Output {
  // The depth is drawn first, and light only where it matches. See `Graphics::render`.
  @invariant @builtin(position) position: vec4<f32>,
  @location(0) world: vec3<f32>,
  @location(1) @interpolate(flat) paint: u32,
}

@vertex fn vs_main(@location(0) position: vec3<f32>, @location(1) paint: u32) -> Output {
  var output: Output;
  output.position = camera.view_projection * vec4<f32>(position, 1.0);
  output.world = position;
  output.paint = paint;
  return output;
}

@fragment fn fs_main(input: Output) -> @location(0) vec4<f32> {
  return lit(input.world, input.paint);
}

// Sprays leave out the empty pixels of their drawings.
@fragment fn fs_spray(input: Output) -> @location(0) vec4<f32> {
  let color = lit(input.world, input.paint);
  if color.a == 0.0 { discard; }
  return color;
}
