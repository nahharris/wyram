// Draws distant terrain. Uses coverage.wgsl.
struct View {
  view_projection: mat4x4<f32>,
  // Eye position, then the distance where fog starts.
  eye: vec4<f32>,
  // The distance where fog hides everything.
  end: vec4<f32>,
}
@group(0) @binding(0) var<uniform> view: View;

struct Output {
  @builtin(position) position: vec4<f32>,
  @location(0) world: vec3<f32>,
  @location(1) @interpolate(flat) paint: u32,
  @location(2) @interpolate(flat) ring: u32,
  @location(3) @interpolate(flat) water: u32,
}

@vertex fn vs_main(
  @location(0) position: vec3<f32>,
  @location(1) paint: u32,
  @location(2) water: u32,
  @builtin(instance_index) ring: u32,
) -> Output {
  var output: Output;
  output.position = view.view_projection * vec4<f32>(position, 1.0);
  output.world = position;
  output.paint = paint;
  output.ring = ring;
  output.water = water;
  return output;
}

fn fogged(color: vec3<f32>, world: vec3<f32>) -> vec3<f32> {
  let away = world - view.eye.xyz;
  let hidden = smoothstep(view.eye.w, view.end.x, length(away.xz));
  if hidden == 0.0 { return color; }
  return mix(color, air(normalize(away)), hidden);
}

// Most pixels of tiles near the eye give way to loaded chunks, so they leave before they are
// lit.
@fragment fn fs_solid(input: Output) -> @location(0) vec4<f32> {
  let slopes = slopes_of(input.world);
  if gives_way(input.world, input.paint, input.ring) { discard; }
  let color = lit_at(input.world, input.paint, slopes, input.water);
  return vec4<f32>(fogged(color.rgb, input.world), 1.0);
}

@fragment fn fs_liquid(input: Output) -> @location(0) vec4<f32> {
  let slopes = slopes_of(input.world);
  if gives_way(input.world, input.paint, input.ring) { discard; }
  let color = lit_at(input.world, input.paint, slopes, input.water);
  return vec4<f32>(fogged(color.rgb, input.world), color.a);
}
