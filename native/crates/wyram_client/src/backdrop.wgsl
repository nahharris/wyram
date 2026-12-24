struct Output {
  @builtin(position) position: vec4<f32>,
  @location(0) at: vec2<f32>,
}

// One triangle behind everything else.
@vertex fn vs_main(@builtin(vertex_index) index: u32) -> Output {
  let at = vec2<f32>(f32((index << 1u) & 2u), f32(index & 2u)) * 2.0 - 1.0;
  return Output(vec4<f32>(at, 0.0, 1.0), at);
}

@fragment fn fs_main(input: Output) -> @location(0) vec4<f32> {
  return vec4<f32>(heavens(normalize(ray(input.at))), 1.0);
}
