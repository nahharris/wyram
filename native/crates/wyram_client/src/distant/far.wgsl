// Draws distant terrain. Uses coverage.wgsl and packed.wgsl.
struct View {
  view_projection: mat4x4<f32>,
  // Eye position, then the distance where fog starts.
  eye: vec4<f32>,
  // The distance where fog hides everything.
  end: vec4<f32>,
}
@group(0) @binding(0) var<uniform> view: View;

struct Output {
  // The depth is drawn first, and light only where it matches. See `Graphics::render`.
  @invariant @builtin(position) position: vec4<f32>,
  @location(0) world: vec3<f32>,
  @location(1) @interpolate(flat) paint: u32,
  @location(2) @interpolate(flat) ring: u32,
  @location(3) @interpolate(flat) water: u32,
}

fn shown(corner: Corner) -> Output {
  var output: Output;
  output.position = view.view_projection * vec4<f32>(corner.world, 1.0);
  output.world = corner.world;
  output.paint = corner.paint;
  output.ring = corner.ring;
  output.water = corner.water;
  return output;
}

@vertex fn vs_main(
  @builtin(vertex_index) vertex: u32,
  @builtin(instance_index) tile: u32,
) -> Output {
  return shown(corner_of(vertex, tile));
}

fn fogged(color: vec3<f32>, world: vec3<f32>) -> vec3<f32> {
  let away = world - view.eye.xyz;
  let hidden = smoothstep(view.eye.w, view.end.x, length(away.xz));
  if hidden == 0.0 { return color; }
  return mix(color, air(normalize(away)), hidden);
}

// Only the depth of what stays.
@fragment fn fs_depth(input: Output) {
  if gives_way(input.world, input.paint, input.ring) { discard; }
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
