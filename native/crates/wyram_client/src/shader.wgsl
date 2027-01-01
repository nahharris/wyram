struct Camera {
  view_projection: mat4x4<f32>,
  // The same for places relative to the eye.
  around_eye: mat4x4<f32>,
}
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

// A spray's upper vertices bend in the same gust as the falling snow.
@vertex fn vs_spray(@location(0) position: vec3<f32>, @location(1) paint: u32) -> Output {
  var output = shown(position, paint);
  if light.origin.z > 0.0 {
    let wave = sin(light.heaven.z*3.1 - dot(position.xz, normalize(light.wind.xy+vec2<f32>(0.001)))*0.42);
    let bent = light.wind.xy * (0.009 + wave*0.007) * fract(position.y-0.001);
    output.position = camera.view_projection * vec4<f32>(position + vec3<f32>(bent.x,0.0,bent.y),1.0);
  }
  return output;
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

struct InHand {
  @builtin(position) position: vec4<f32>,
  @location(0) place: vec3<f32>,
  @location(1) @interpolate(flat) paint: u32,
}

// What the player holds is small and close. Far from the center of the world, places in the world
// are rounded to more than a pixel of it, so its places are relative to the eye.
@vertex fn vs_hand(@location(0) place: vec3<f32>, @location(1) paint: u32) -> InHand {
  return InHand(camera.around_eye * vec4<f32>(place, 1.0), place, paint);
}

@fragment fn fs_hand(input: InHand) -> @location(0) vec4<f32> {
  return lit_at(light.eye.xyz + input.place, input.paint, slopes_of(input.place), 0u);
}

// Sprays leave out the empty pixels of their drawings.
@fragment fn fs_spray(input: Output) -> @location(0) vec4<f32> {
  let color = lit(input.world, input.paint);
  if color.a == 0.0 { discard; }
  return color;
}
