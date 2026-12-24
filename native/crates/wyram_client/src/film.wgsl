@group(0) @binding(0) var picture: texture_2d<f32>;
// Exposure, then saturation.
@group(0) @binding(1) var<uniform> mood: vec4<f32>;

// One triangle that covers the screen.
@vertex fn vs_main(@builtin(vertex_index) index: u32) -> @builtin(position) vec4<f32> {
  let at = vec2<f32>(f32((index << 1u) & 2u), f32(index & 2u));
  return vec4<f32>(at * 2.0 - 1.0, 0.0, 1.0);
}

// Bright light fades towards white instead of being cut off.
fn curve(x: vec3<f32>) -> vec3<f32> {
  return clamp((x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14), vec3<f32>(0.0), vec3<f32>(1.0));
}

fn noise(pixel: vec2<f32>) -> f32 {
  return fract(52.9829189 * fract(dot(pixel, vec2<f32>(0.06711056, 0.00583715))));
}

@fragment fn fs_main(@builtin(position) position: vec4<f32>) -> @location(0) vec4<f32> {
  let light = textureLoad(picture, vec2<i32>(position.xy), 0).rgb;
  var color = curve(light * mood.x);
  color = mix(vec3<f32>(dot(color, vec3<f32>(0.25, 0.65, 0.10))), color, mood.y);
  // A little noise hides the steps between colors.
  return vec4<f32>(color + (noise(position.xy) - 0.5) / 255.0, 1.0);
}
