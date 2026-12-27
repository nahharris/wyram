struct Camera { view_projection: mat4x4<f32> }
@group(0) @binding(0) var<uniform> camera: Camera;

struct Output {
  @builtin(position) position: vec4<f32>,
  @location(0) world: vec3<f32>,
  @location(1) @interpolate(flat) paint: u32,
}

fn shown(position: vec3<f32>, paint: u32) -> Output {
  var output: Output;
  output.position = camera.view_projection * vec4<f32>(position, 1.0);
  output.world = position;
  output.paint = paint;
  return output;
}

@vertex fn vs_main(@location(0) position: vec3<f32>, @location(1) paint: u32) -> Output {
  return shown(position, paint);
}

// Solid faces of chunks. Uses chunk_faces.wgsl.
@vertex fn vs_chunk(
  @builtin(vertex_index) vertex: u32,
  @builtin(instance_index) chunk: u32,
) -> Output {
  let corner = chunk_corner(vertex, chunk);
  return shown(corner.world, corner.paint);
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
