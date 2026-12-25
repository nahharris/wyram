@group(0) @binding(0) var picture: texture_2d<f32>;
// Exposure, saturation, and 1 if the eye is above the fog, so that clouds come before it.
@group(0) @binding(1) var<uniform> mood: vec4<f32>;
@group(0) @binding(2) var depths: texture_depth_2d;
// Half as large as the picture. See fog.wgsl.
@group(0) @binding(3) var fogs: texture_2d<f32>;
@group(0) @binding(4) var corners: texture_2d<f32>;
@group(0) @binding(5) var clouds: texture_2d<f32>;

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
  let pixel = vec2<i32>(position.xy);
  var light = textureLoad(picture, pixel, 0).rgb;
  // Fog repeats its pattern every four pixels, so a square of that size averages it.
  // Only pixels at a similar distance count, which keeps the edges of things sharp.
  let size = vec2<i32>(textureDimensions(fogs));
  let here = 0.05 / max(textureLoad(depths, pixel, 0), 0.0000001);
  var fog = vec4<f32>(0.0);
  var nearest = pixel / 2;
  var best = 0.0;
  var open = 0.0;
  var total = 0.0;
  for (var x = -2; x < 2; x++) {
    for (var y = -2; y < 2; y++) {
      let at = clamp(pixel / 2 + vec2<i32>(x, y) + (pixel & vec2<i32>(1)), vec2<i32>(0), size - 1);
      let there = 0.05 / max(textureLoad(depths, at * 2, 0), 0.0000001);
      let weight = 0.0001 + max(0.0, 1.0 - abs(there - here) / (0.04 * here + 0.05));
      fog += textureLoad(fogs, at, 0) * weight;
      open += textureLoad(corners, at, 0).r * weight;
      total += weight;
      // Clouds have no pattern to average. Taking one pixel keeps their squares sharp.
      let fits = weight + select(0.0, 0.5, all(at == pixel / 2));
      if fits > best {
        best = fits;
        nearest = at;
      }
    }
  }
  let cloud = textureLoad(clouds, nearest, 0);
  fog /= total;
  open /= total;
  // Nothing around is as far away as this pixel. It could be a gap that shows the sky.
  if total < 0.01 { fog.a = min(fog.a, textureLoad(corners, pixel / 2, 0).g); }
  light *= mix(0.42, 1.0, open * open);
  if mood.z > 0.0 { light = (light * fog.a + fog.rgb) * cloud.a + cloud.rgb; }
  else { light = (light * cloud.a + cloud.rgb) * fog.a + fog.rgb; }
  var color = curve(light * mood.x);
  // Eyes lose color in the dark, but not where something shines.
  let bright = dot(color, vec3<f32>(0.25, 0.65, 0.10));
  color = mix(vec3<f32>(bright), color, mix(mood.y, 1.0, smoothstep(0.2, 0.6, bright)));
  // A little noise hides the steps between colors.
  return vec4<f32>(color + (noise(position.xy) - 0.5) / 255.0, 1.0);
}
