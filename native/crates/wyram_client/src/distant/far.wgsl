struct View {
  view_projection: mat4x4<f32>,
  // Eye position, then the distance where fog starts.
  eye: vec4<f32>,
  // The distance where fog hides everything.
  end: vec4<f32>,
}
@group(0) @binding(0) var<uniform> view: View;
// The terrain that owns each chunk column, repeating every 512 columns.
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
  var output: Output;
  output.position = view.view_projection * vec4<f32>(position, 1.0);
  output.world = position;
  output.paint = paint;
  output.ring = ring;
  return output;
}

fn hidden(place: vec2<f32>, ring: u32) -> bool {
  let column = vec2<i32>(floor(place / 16.0)) & vec2<i32>(511);
  return textureLoad(owners, column, 0).r != ring;
}

fn fogged(color: vec3<f32>, world: vec3<f32>) -> vec3<f32> {
  let away = world - view.eye.xyz;
  let hidden = smoothstep(view.eye.w, view.end.x, length(away.xz));
  if hidden == 0.0 { return color; }
  return mix(color, air(normalize(away)), hidden);
}

@fragment fn fs_solid(input: Output) -> @location(0) vec4<f32> {
  let color = lit(input.world, input.paint);
  // A wall between two columns belongs to the one behind it.
  var inward = vec2<f32>(0.0);
  switch face_of(input.paint) {
    case 0u: { inward.x = -0.5; }
    case 1u: { inward.x = 0.5; }
    case 4u: { inward.y = -0.5; }
    case 5u: { inward.y = 0.5; }
    default: {}
  }
  if hidden(input.world.xz + inward, input.ring) { discard; }
  return vec4<f32>(fogged(color.rgb, input.world), 1.0);
}

@fragment fn fs_liquid(input: Output) -> @location(0) vec4<f32> {
  let color = lit(input.world, input.paint);
  if hidden(input.world.xz, input.ring) { discard; }
  return vec4<f32>(fogged(color.rgb, input.world), color.a);
}
