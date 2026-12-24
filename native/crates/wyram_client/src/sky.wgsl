// The sky, its clouds and what water mirrors of it. Uses `light` from light.wgsl.
const CLOUDS_AT = 420.0;
const CLOUD_CELL = 14.0;

fn chance(p: vec2<f32>) -> f32 {
  return f32(dice(vec3<i32>(vec2<i32>(p), 7)) >> 8u) / 16777215.0;
}

fn noise2(p: vec2<f32>) -> f32 {
  let i = floor(p);
  let f = fract(p);
  let u = f * f * (3.0 - 2.0 * f);
  return mix(mix(chance(i), chance(i + vec2<f32>(1.0, 0.0)), u.x),
             mix(chance(i + vec2<f32>(0.0, 1.0)), chance(i + vec2<f32>(1.0, 1.0)), u.x), u.y);
}

// The air in a direction, without anything in it. Far land fades into this.
fn air(dir: vec3<f32>) -> vec3<f32> {
  let height = max(dir.y, 0.0);
  let color = mix(light.horizon.rgb, light.zenith.rgb, 1.0 - pow(1.0 - height, 3.5));
  let toward = max(dot(dir, light.body.xyz), 0.0);
  return color + light.sun.rgb * (0.12 * pow(toward, 6.0) + 0.20 * pow(toward, 60.0));
}

// How thick the clouds are above a place at their height. They are made of squares.
fn clouds(place: vec2<f32>) -> f32 {
  let cover = light.heaven.x;
  let time = light.heaven.z;
  let at = floor((place + vec2<f32>(5.0, 1.7) * time) / CLOUD_CELL) * CLOUD_CELL;
  let n = noise2(at / 310.0) * 0.55 + noise2(at / 120.0) * 0.3 + noise2(at / 45.0) * 0.15;
  let edge = mix(0.80, 0.12, cover);
  return smoothstep(edge, edge + 0.07, n);
}

// How much of the sun gets through the clouds to a place in the world.
fn cloud_shade(world: vec3<f32>) -> f32 {
  let toward = light.body.xyz;
  let above = max(CLOUDS_AT - world.y, 0.0) / max(toward.y, 0.12);
  return 1.0 - 0.7 * clouds(world.xz + toward.xz * above);
}

// Small squares on the inside of a cube around the world.
fn starlight(dir: vec3<f32>) -> vec3<f32> {
  let size = abs(dir);
  var side = vec3<f32>(dir.xz / size.y, 1.0);
  if size.x > size.y && size.x > size.z { side = vec3<f32>(dir.yz / size.x, 2.0 + sign(dir.x)); }
  else if size.z > size.y { side = vec3<f32>(dir.xy / size.z, 5.0 + sign(dir.z)); }
  let cell = side.xy * 90.0;
  let luck = dice(vec3<i32>(vec2<i32>(floor(cell)), i32(side.z)));
  let own = f32(luck >> 20u) / 4095.0;
  let away = abs(fract(cell) - 0.5);
  if luck % 1000u >= 9u || max(away.x, away.y) > 0.10 + 0.16 * own { return vec3<f32>(0.0); }
  let twinkle = 0.7 + 0.3 * sin(light.heaven.z * (1.0 + own) + own * 900.0);
  return vec3<f32>(0.75, 0.85, 1.0) * twinkle * (0.2 + 0.6 * own);
}

// The sky as the eye sees it: stars, a square sun or moon, and clouds.
fn heavens(dir: vec3<f32>) -> vec3<f32> {
  var color = air(dir);
  let body = light.body.xyz;
  let moon = light.body.w;
  let stars = light.heaven.y * smoothstep(0.0, 0.25, dir.y);
  if stars > 0.01 { color += starlight(dir) * stars; }
  let side = normalize(cross(vec3<f32>(0.0, 1.0, 0.0), body));
  let at = vec2<f32>(dot(dir, side), dot(dir, cross(body, side)));
  let wide = mix(0.034, 0.026, moon);
  if dot(dir, body) > 0.0 && max(abs(at.x), abs(at.y)) < wide {
    let crater = step(0.62, chance(floor(at / wide * 4.0) + 40.0)) * 0.35;
    // Both rise out of the haze at the horizon.
    let rise = smoothstep(-0.03, 0.05, dir.y) * (1.0 - 0.9 * smoothstep(0.6, 1.0, light.heaven.x));
    let bright = light.sun.rgb / max(light.sun.r, 0.001) * 6.0;
    color += mix(bright, vec3<f32>(0.9, 0.95, 1.05) * (1.0 - crater), moon) * rise;
  }
  if dir.y > 0.01 {
    let place = light.eye.xz + dir.xz / dir.y * (CLOUDS_AT - light.eye.y);
    let cover = clouds(place) * smoothstep(0.02, 0.16, dir.y);
    if cover > 0.0 {
      // Clouds are darker where there is more of them on the way to the sun.
      let thick = clouds(place + body.xz * 40.0);
      let toward = pow(max(dot(dir, body), 0.0), 4.0);
      let heavy = smoothstep(0.6, 1.0, light.heaven.x);
      let bright = light.horizon.rgb * 0.8 + light.sun.rgb * (0.20 + 0.30 * toward);
      let dark = mix(light.zenith.rgb, light.horizon.rgb, 0.6) * mix(0.8, 0.5, heavy);
      color = mix(color, mix(bright, dark, thick * (0.45 + 0.4 * heavy)), cover * 0.93);
    }
  }
  return color;
}

// Light from the top of a clear liquid: its own color below a mirror of the sky.
fn mirrored(world: vec3<f32>, color: vec4<f32>, sun: f32, open: f32) -> vec4<f32> {
  let away = world - light.eye.xyz;
  let reach = length(away);
  let dir = away / reach;
  let square = floor(world.xz * 4.0) / 4.0;
  let time = light.heaven.z;
  let rough = 0.22 * exp(-reach / 90.0);
  let normal = normalize(vec3<f32>(
    (noise2(square * 0.55 + vec2<f32>(0.35, 0.2) * time) - 0.5) * rough,
    1.0,
    (noise2(square * 1.6 - vec2<f32>(0.4, -0.3) * time) - 0.5) * rough,
  ));
  let bounce = reflect(dir, normal);
  let mirror = 0.03 + 0.97 * pow(1.0 - max(dot(-dir, normal), 0.0), 5.0);
  let glint = pow(max(dot(bounce, light.body.xyz), 0.0), 220.0) * 6.0;
  let inside = color.rgb * (light.sun.rgb * sun * 0.35 + light.sky.rgb * open * 0.5 + light.dark.rgb);
  let shown = mix(inside, air(vec3<f32>(bounce.x, abs(bounce.y), bounce.z)) * open, mirror);
  return vec4<f32>(shown + light.sun.rgb * glint * sun, mix(color.a, 1.0, mirror));
}
