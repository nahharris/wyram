// The sky, its clouds and what water mirrors of it. Uses `light` from light.wgsl.
// Same as in sky.rs.
const CLOUDS_AT = 420.0;
const CLOUD_CELL = 14.0;

// The air in a direction, without anything in it. Far land fades into this.
fn air(dir: vec3<f32>) -> vec3<f32> {
  let height = max(dir.y, 0.0);
  let color = mix(light.horizon.rgb, light.zenith.rgb, 1.0 - pow(1.0 - height, 3.5));
  let toward = max(dot(dir, light.body.xyz), 0.0);
  return color + light.sun.rgb * (0.12 * pow(toward, 6.0) + 0.20 * pow(toward, 60.0));
}

// The square of the drifting clouds that holds a place.
fn cloud_cell(place: vec2<f32>) -> vec2<f32> {
  return floor((place + vec2<f32>(5.0, 1.7) * light.heaven.z) / CLOUD_CELL) * CLOUD_CELL;
}

// How thick the clouds are above a place at their height. They are made of squares.
fn clouds(place: vec2<f32>) -> f32 {
  let cover = light.heaven.x;
  let at = cloud_cell(place);
  let n = noise2(at / 310.0) * 0.55 + noise2(at / 120.0) * 0.3 + noise2(at / 45.0) * 0.15;
  let edge = mix(0.80, 0.12, cover);
  return smoothstep(edge, edge + 0.07, n);
}

// How much of the sun gets through the clouds to a place in the world.
fn cloud_shade(world: vec3<f32>) -> f32 {
  if world.y >= CLOUDS_AT { return 1.0; }
  let toward = light.body.xyz;
  let above = (CLOUDS_AT - world.y) / max(toward.y, 0.12);
  return 1.0 - 0.7 * clouds(world.xz + toward.xz * above);
}

// How hard it rains at a height. No rain comes from above the clouds.
fn rain_at(height: f32) -> f32 { return select(0.0, light.weather.y, height < CLOUDS_AT); }

// How far away a line of sight meets the clouds, or something negative if it never does.
fn clouds_along(dir: vec3<f32>) -> f32 {
  if abs(dir.y) < 0.001 { return -1.0; }
  return (CLOUDS_AT - light.eye.y) / dir.y;
}

// Light from the clouds at that distance, then how much they hide. They dissolve close to the
// eye, so that one can fly through them.
fn cloud_seen(dir: vec3<f32>, distance: f32) -> vec4<f32> {
  let body = light.body.xyz;
  let place = light.eye.xz + dir.xz * distance;
  let cover = clouds(place) * smoothstep(0.02, 0.16, abs(dir.y)) * smoothstep(8.0, 60.0, distance);
  if cover <= 0.0 { return vec4<f32>(0.0); }
  // Clouds are darker where there is more of them on the way to the sun.
  var thick = clouds(place + body.xz * 40.0);
  var toward = pow(max(dot(dir, body), 0.0), 4.0);
  var heavy = smoothstep(0.6, 1.0, light.heaven.x);
  if dir.y < 0.0 {
    // The upper side lies in the sun, with hollows.
    let at = cloud_cell(place);
    thick = smoothstep(0.2, 0.8, noise2(at / 90.0) * 0.65 + noise2(at / 33.0) * 0.35);
    toward = 0.3;
    heavy = 0.0;
  }
  let bright = light.horizon.rgb * 0.8 + light.sun.rgb * (0.20 + 0.30 * toward);
  let dark = mix(light.zenith.rgb, light.horizon.rgb, 0.6) * mix(0.8, 0.5, heavy);
  let color = mix(bright, dark, thick * (0.45 + 0.4 * heavy));
  return vec4<f32>(color + LIGHTNING * light.weather.z / 0.93, cover * 0.93);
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

// A bolt from the clouds to the horizon, in steps like everything else.
fn lightning_bolt(dir: vec3<f32>) -> vec3<f32> {
  let angle = atan2(dir.x, -dir.z) - light.weather.w;
  let aside = angle - round(angle / 6.2832) * 6.2832;
  if abs(aside) > 0.3 || dir.y < 0.0 || dir.y > 0.42 { return vec3<f32>(0.0); }
  let step = floor(dir.y * 70.0);
  let ends = vec2<f32>(bolt_bend(step), bolt_bend(step + 1.0));
  // A branch leaves it on the way down.
  let branch = ends + (0.26 - vec2<f32>(step, step + 1.0) / 70.0) * 0.45;
  let thick = 0.0015 + 0.003 * dir.y;
  var hit = bolt_part(aside, ends, thick);
  if dir.y < 0.26 && dir.y > 0.12 { hit = max(hit, 0.6 * bolt_part(aside, branch, thick * 0.6)); }
  return vec3<f32>(14.0, 16.0, 20.0) * hit;
}

fn bolt_bend(step: f32) -> f32 {
  let place = vec2<f32>(step * 0.17, floor(light.weather.w * 100.0));
  return (noise2(place) - 0.5) * 0.14 + (noise2(place * 5.3) - 0.5) * 0.05;
}

// Each step reaches sideways to where the next one begins.
fn bolt_part(aside: f32, ends: vec2<f32>, thick: f32) -> f32 {
  return f32(aside > min(ends.x, ends.y) - thick && aside < max(ends.x, ends.y) + thick);
}

// The sky as the eye sees it: stars, a square sun or moon, and clouds above the eye. The fog
// pass draws those below it, because they hide the land.
fn heavens(dir: vec3<f32>) -> vec3<f32> {
  var color = air(dir);
  let body = light.body.xyz;
  let moon = light.body.w;
  let above = light.eye.y > CLOUDS_AT;
  let stars = light.heaven.y * smoothstep(0.0, 0.25, dir.y);
  if stars > 0.01 { color += starlight(dir) * stars; }
  let side = normalize(cross(vec3<f32>(0.0, 1.0, 0.0), body));
  let at = vec2<f32>(dot(dir, side), dot(dir, cross(body, side)));
  let wide = mix(0.034, 0.026, moon);
  if dot(dir, body) > 0.0 && max(abs(at.x), abs(at.y)) < wide {
    let crater = step(0.62, chance(floor(at / wide * 4.0) + 40.0)) * 0.35;
    // Both rise out of the haze at the horizon.
    let rise = smoothstep(-0.03, 0.05, dir.y) * (1.0 - 0.9 * smoothstep(0.6, 1.0, select(light.heaven.x, 0.0, above)));
    let bright = light.sun.rgb / max(light.sun.r, 0.001) * 6.0;
    color += mix(bright, vec3<f32>(0.9, 0.95, 1.05) * (1.0 - crater), moon) * rise;
  }
  if above { return color; }
  let distance = clouds_along(dir);
  if distance > 0.0 {
    let cloud = cloud_seen(dir, distance);
    color = mix(color, cloud.rgb, cloud.a);
  }
  if light.weather.z > 0.02 { color += lightning_bolt(dir) * light.weather.z; }
  return color;
}

// Light from the top of a clear liquid: its own color below a mirror of the sky. The ripples
// follow the speed of its drawing.
fn mirrored(world: vec3<f32>, color: vec4<f32>, motion: f32, sun: f32, open: f32, dark: vec3<f32>) -> vec4<f32> {
  let away = world - light.eye.xyz;
  let reach = length(away);
  let dir = away / reach;
  let square = floor(world.xz * 4.0) / 4.0;
  let time = light.heaven.z * (0.15 + 0.6 * motion);
  let rough = (0.22 + 0.25 * rain_at(world.y)) * exp(-reach / 90.0);
  let normal = normalize(vec3<f32>(
    (noise2(square * 0.55 + vec2<f32>(0.35, 0.2) * time) - 0.5) * rough,
    1.0,
    (noise2(square * 1.6 - vec2<f32>(0.4, -0.3) * time) - 0.5) * rough,
  ));
  let bounce = reflect(dir, normal);
  let mirror = 0.03 + 0.97 * pow(1.0 - max(dot(-dir, normal), 0.0), 5.0);
  let glint = pow(max(dot(bounce, light.body.xyz), 0.0), 220.0) * 6.0;
  let inside = color.rgb * (light.sun.rgb * sun * 0.35 + light.sky.rgb * open * 0.5 + dark);
  let shown = mix(inside, air(vec3<f32>(bounce.x, abs(bounce.y), bounce.z)) * open, mirror);
  return vec4<f32>(shown + light.sun.rgb * glint * sun, mix(color.a, 1.0, mirror));
}
