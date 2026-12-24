struct Camera { view_projection: mat4x4<f32> }
@group(0) @binding(0) var<uniform> camera: Camera;

struct Output {
  @builtin(position) position: vec4<f32>,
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
  return painted(input.world, input.paint);
}
