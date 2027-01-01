// Three layers of clouds, made of drifting squares. The rules for them are in clouds.rs. Rain
// clouds and scattered ones are boxes on a flat base, and veils are flat. Uses `light` and
// `cloud_squares` from light.wgsl.
const RAIN_CLOUDS = 0;
const VEILS = 2;
// How much of the sun each layer takes from what lies below it.
const CLOUD_DIMS = vec3<f32>(0.7, 0.7, 0.12);
// Clouds dissolve between these distances from the eye. Mist takes their place there.
const CLOUD_NEAR = vec2<f32>(12.0, 60.0);
// How far mist goes beyond the edges of a cloud, in blocks.
const MIST_EDGE = 9.0;
const MIST = 0.12;

// The side of a box that a line of sight meets.
const TOP = 0;
const BOTTOM = 1;
const ALONG_X = 2;
const ALONG_Z = 3;

fn clouds_begin(layer: i32) -> f32 { return light.layers[layer].x; }

// A place among the squares of a layer.
fn cloud_place(layer: i32, place: vec2<f32>) -> vec2<f32> {
  return place / light.layers[layer].w + light.drifts[layer].xy;
}

fn empty_layer(layer: i32) -> bool {
  return light.layers[layer].z <= 0.0 && !(layer == RAIN_CLOUDS && light.origin.z > 0.0);
}

// Squares above this value hold clouds.
fn cloud_least(layer: i32) -> f32 { return mix(1.01, -0.01, light.layers[layer].z); }

// How far a square is above that. Without clouds it is negative.
fn cloud_over(layer: i32, square: vec2<i32>) -> f32 {
  var least = cloud_least(layer);
  if layer == RAIN_CLOUDS && light.origin.z > 0.0 {
    let world = (vec2<f32>(square) + 0.5 - light.drifts[layer].xy) * light.layers[layer].w;
    least = mix(1.01, -0.01, air_column(world).z);
  }
  return textureLoad(cloud_squares, square & vec2<i32>(511), 0)[layer] - least;
}

// How solid a cloud is. New ones fade in at the edges of the others.
fn cloud_solid(over: f32) -> f32 { return smoothstep(0.0, 0.05, over); }

// How high it rises, from 0 to 1. Most squares lie on one of a few steps. While the weather
// changes, they glide from one to the next.
fn cloud_height(layer: i32, over: f32) -> f32 {
  let full = clamp(over / max(light.layers[layer].z, 0.3), 0.0, 1.0);
  let steps = select(4.0, 8.0, layer == RAIN_CLOUDS);
  let height = full * sqrt(full) * steps;
  return 0.14 + 0.86 * (floor(height) + smoothstep(0.3, 0.7, fract(height))) / steps;
}

fn cloud_top(layer: i32, over: f32) -> f32 {
  return light.layers[layer].x + light.layers[layer].y * cloud_height(layer, over);
}

// How much of the sun gets through all clouds above a place in the world.
fn cloud_shade(world: vec3<f32>) -> f32 {
  let slant = light.body.xz / max(light.body.y, 0.12);
  var sun = 1.0;
  for (var layer = 0; layer < 3; layer++) {
    let above = light.layers[layer].x - world.y;
    if above <= 0.0 || empty_layer(layer) { continue; }
    let square = vec2<i32>(floor(cloud_place(layer, world.xz + slant * above)));
    sun *= 1.0 - CLOUD_DIMS[layer] * cloud_solid(cloud_over(layer, square));
  }
  return sun;
}

// How hard it rains at a height. All rain comes from the base of the rain clouds.
fn rain_at(height: f32) -> f32 {
  let base = clouds_begin(RAIN_CLOUDS);
  return light.weather.y * (1.0 - smoothstep(base - 16.0, base, height));
}

// How bright lightning is at a height. Little of it gets out at the top of the clouds.
fn flash_at(height: f32) -> f32 {
  let base = clouds_begin(RAIN_CLOUDS);
  return light.weather.z * (1.0 - 0.85 * smoothstep(base, base + 60.0, height));
}

// How far away a line of sight meets the base of the rain clouds, or something negative.
fn clouds_along(dir: vec3<f32>) -> f32 {
  if abs(dir.y) < 0.001 { return -1.0; }
  return (clouds_begin(RAIN_CLOUDS) - light.eye.y) / dir.y;
}

// Lightning inside the rain clouds near a place.
fn cloud_flicker(place: vec2<f32>) -> vec3<f32> {
  if light.storm.z <= 0.001 { return vec3<f32>(0.0); }
  let away = (place - light.storm.xy) / 210.0;
  return vec3<f32>(0.62, 0.66, 1.0) * light.storm.z * exp(-dot(away, away));
}

// Few steps between light and dark.
fn drawn(value: f32) -> f32 { return floor(value * 6.0 + 0.5) / 6.0; }

// How much sun reaches a place on a cloud past the clouds around it.
fn cloud_open(layer: i32, place: vec3<f32>) -> f32 {
  let body = light.body.xyz;
  let flat = max(length(body.xz), 0.01);
  let ahead = body.xz / flat;
  let rise = body.y / flat;
  var open = 1.0;
  for (var i = 0; i < 4; i++) {
    let far = light.layers[layer].w * (0.8 + f32(i * i) * 0.8);
    let square = vec2<i32>(floor(cloud_place(layer, place.xz + ahead * far)));
    let over = cloud_over(layer, square);
    if over <= 0.0 { continue; }
    open *= 1.0 - 0.8 * smoothstep(2.0, 16.0, cloud_top(layer, over) - place.y - rise * far);
  }
  return open;
}

fn cloud_color(layer: i32, side: i32, over: f32, dir: vec3<f32>, distance: f32) -> vec3<f32> {
  let body = light.body.xyz;
  let sun = light.sun.rgb;
  let world = light.eye.xyz + dir * distance;
  let base = light.layers[layer].x;
  let heavy = select(0.0, smoothstep(0.3, 1.0, light.layers[layer].z), layer == RAIN_CLOUDS);
  let toward = pow(max(dot(dir, body), 0.0), 4.0);
  // Eight pixels along each square in three tones, like the blocks. They calm down with distance.
  let near = 1.0 - smoothstep(120.0, 420.0, distance);
  var plane = world.xz;
  if side == ALONG_X { plane = world.zy; }
  if side == ALONG_Z { plane = world.xy; }
  let pixel = floor(plane / light.layers[layer].w * 8.0);
  let grain = 1.0 + 0.05 * near * (floor(chance(pixel) * 3.0) - 1.0);
  if side == BOTTOM {
    // Clouds are darker where there is more of them on the way to the sun.
    let square = vec2<i32>(floor(cloud_place(layer, world.xz + body.xz * 40.0)));
    let thick = cloud_height(layer, max(cloud_over(layer, square), 0.0));
    let bright = light.horizon.rgb * 0.8 + sun * (0.20 + 0.30 * toward);
    let dark = mix(light.zenith.rgb, light.horizon.rgb, 0.6) * mix(0.8, 0.5, heavy);
    let color = mix(bright, dark, thick * (0.45 + 0.4 * heavy));
    return color + LIGHTNING * light.weather.z + cloud_flicker(world.xz) * 0.6;
  }
  // Tops use the exact height of their square. The tones would flicker with a measured one.
  var up = (world.y - base) / light.layers[layer].y;
  if side == TOP { up = cloud_height(layer, over); }
  let level = vec3<f32>(world.x, base + up * light.layers[layer].y + 0.5, world.z);
  var facing = body.y;
  if side == ALONG_X { facing = -sign(dir.x) * body.x; }
  if side == ALONG_Z { facing = -sign(dir.z) * body.z; }
  let open = cloud_open(layer, level);
  let sunny = drawn((0.25 + 0.75 * max(facing, 0.0)) * open);
  let hollow = drawn(0.15 + 0.85 * smoothstep(0.0, 0.9, up));
  // Low clouds lie in the shade of those above them.
  var shade = 1.0;
  if layer == RAIN_CLOUDS { shade = cloud_shade(vec3<f32>(world.x, base + light.layers[layer].y, world.z)); }
  let around = mix(light.horizon.rgb, light.zenith.rgb, 0.45);
  let lit = sun * sunny * shade * mix(0.55, 1.0, up) * (0.42 + 0.30 * toward);
  let color = (lit + around * (0.10 + 0.26 * hollow) * mix(1.0, 0.8, heavy)) * grain;
  let flash = LIGHTNING * flash_at(world.y) + cloud_flicker(world.xz) * mix(4.0, 1.4, up);
  return color + select(flash * 0.3, flash, layer == RAIN_CLOUDS);
}

// What the boxes of a layer add along a line of sight up to some distance, and how much of
// what lies behind them they hide.
fn cloud_boxes(layer: i32, dir: vec3<f32>, reach: f32) -> vec4<f32> {
  let eye = light.eye.xyz;
  let base = light.layers[layer].x;
  let climb = select(min(dir.y, -0.0004), max(dir.y, 0.0004), dir.y >= 0.0);
  // From below, clouds give way to the air of the horizon. From all other places they take on
  // its color, because the land behind them must stay hidden.
  let fade = select(1.0, smoothstep(0.02, 0.16, dir.y), eye.y < base);
  let ends = (vec2<f32>(base, base + light.layers[layer].y) - eye.y) / climb;
  let enter = max(min(ends.x, ends.y), CLOUD_NEAR.x);
  let leave = min(max(ends.x, ends.y), reach);
  if enter >= leave || fade <= 0.0 { return vec4<f32>(0.0); }
  let along = dir.xz / light.layers[layer].w;
  let start = cloud_place(layer, eye.xz + dir.xz * enter);
  let span = 1.0 / max(abs(along), vec2<f32>(0.000001));
  let forward = along > vec2<f32>(0.0);
  let step = select(vec2<i32>(-1), vec2<i32>(1), forward);
  var next = enter + select(fract(start), 1.0 - fract(start), forward) * span;
  var square = vec2<i32>(floor(start));
  var side = select(TOP, BOTTOM, climb > 0.0);
  var here = enter;
  var color = vec3<f32>(0.0);
  var left = 1.0;
  for (var i = 0; i < 48; i++) {
    let over = cloud_over(layer, square);
    let out = min(min(next.x, next.y), leave);
    if over > 0.0 {
      let top = cloud_top(layer, over);
      var hit = -1.0;
      var met = side;
      if eye.y + climb * here <= top + 0.01 { hit = here; }
      else if climb < 0.0 {
        let down = (top - eye.y) / climb;
        if down < out { hit = down; met = TOP; }
      }
      // Far away along the layer, the search ends at the next cloud.
      if hit < 0.0 && i == 47 { hit = here; met = TOP; }
      if hit >= 0.0 {
        let solid = cloud_solid(over) * smoothstep(CLOUD_NEAR.x, CLOUD_NEAR.y, hit);
        if solid > 0.0 {
          let hazy = select(1.0 - exp(-hit / 6500.0), 0.0, eye.y < base);
          color += left * solid * mix(cloud_color(layer, met, over, dir, hit), air(dir), hazy);
          left *= 1.0 - solid;
          if left < 0.02 { left = 0.0; break; }
        }
      }
    }
    if out >= leave { break; }
    here = out;
    if next.x < next.y {
      next.x += span.x;
      square.x += step.x;
      side = ALONG_X;
    } else {
      next.y += span.y;
      square.y += step.y;
      side = ALONG_Z;
    }
  }
  return vec4<f32>(color, 1.0 - left) * fade;
}

fn cloud_veils(dir: vec3<f32>, reach: f32) -> vec4<f32> {
  let distance = (light.layers[VEILS].x - light.eye.y) / dir.y;
  if abs(dir.y) < 0.001 || distance <= 0.0 || distance >= reach { return vec4<f32>(0.0); }
  let place = light.eye.xz + dir.xz * distance;
  let over = cloud_over(VEILS, vec2<i32>(floor(cloud_place(VEILS, place))));
  if over <= 0.0 { return vec4<f32>(0.0); }
  let toward = pow(max(dot(dir, light.body.xyz), 0.0), 4.0);
  let thin = 0.34 * smoothstep(0.0, 0.6, over) * smoothstep(0.03, 0.22, abs(dir.y)) * smoothstep(8.0, 90.0, distance);
  let color = light.horizon.rgb * 0.75 + light.sun.rgb * (0.22 + 0.30 * toward);
  return vec4<f32>(color, 1.0) * thin;
}

// Inside a cloud there is only mist. It begins softly around it, so that its edge is never seen.
fn cloud_mist(dir: vec3<f32>, reach: f32) -> vec4<f32> {
  let eye = light.eye.xyz;
  var color = vec3<f32>(0.0);
  var left = 1.0;
  for (var layer = 0; layer < VEILS; layer++) {
    let base = light.layers[layer].x;
    let thick = light.layers[layer].y;
    let low = base - MIST_EDGE - eye.y;
    let high = base + thick + MIST_EDGE - eye.y;
    if empty_layer(layer) || low > CLOUD_NEAR.y || high < -CLOUD_NEAR.y { continue; }
    let climb = select(min(dir.y, -0.0004), max(dir.y, 0.0004), dir.y >= 0.0);
    let ends = vec2<f32>(low, high) / climb;
    let enter = max(min(ends.x, ends.y), 0.0);
    let leave = min(max(ends.x, ends.y), min(reach, CLOUD_NEAR.y));
    if enter >= leave { continue; }
    let long = (leave - enter) / 10.0;
    let heavy = select(0.0, smoothstep(0.3, 1.0, light.layers[layer].z), layer == RAIN_CLOUDS);
    for (var i = 0; i < 10; i++) {
      let p = eye + dir * (enter + (f32(i) + 0.5) * long);
      let found = textureSampleLevel(cloud_squares, glow_sampler, cloud_place(layer, p.xz) / 512.0, 0.0)[layer];
      let over = found - cloud_least(layer);
      let top = cloud_top(layer, max(over, 0.0));
      let inside = smoothstep(0.0, 0.12, over)
        * smoothstep(base - MIST_EDGE, base + MIST_EDGE, p.y)
        * (1.0 - smoothstep(top - MIST_EDGE, top + MIST_EDGE, p.y));
      if inside <= 0.0 { continue; }
      let up = clamp((p.y - base) / (top - base), 0.0, 1.0);
      let around = mix(light.horizon.rgb, light.zenith.rgb, 0.45 * max(heavy, up));
      let lit = around * mix(mix(0.8, 0.35, heavy), 0.46, up) + light.sun.rgb * (0.1 + 0.2 * light.body.y) * up;
      let flash = LIGHTNING * light.weather.z + cloud_flicker(p.xz);
      let passed = exp(-MIST * inside * long);
      color += left * (1.0 - passed) * (lit + flash);
      left *= passed;
    }
  }
  return vec4<f32>(color, 1.0 - left);
}

fn cloud_layer(layer: i32, dir: vec3<f32>, reach: f32) -> vec4<f32> {
  if empty_layer(layer) { return vec4<f32>(0.0); }
  if layer == VEILS { return cloud_veils(dir, reach); }
  return cloud_boxes(layer, dir, reach);
}

// Clouds along a line of sight, the nearest first: some layers going up, or all below the eye.
fn cloud_layers(dir: vec3<f32>, reach: f32, first: i32, end: i32) -> vec4<f32> {
  var seen = vec4<f32>(0.0);
  if dir.y >= 0.0 {
    for (var layer = first; layer < end; layer++) {
      if seen.a < 0.98 { seen += (1.0 - seen.a) * cloud_layer(layer, dir, reach); }
    }
    return seen;
  }
  for (var layer = i32(light.drifts[1].z) - 1; layer >= 0; layer--) {
    if seen.a < 0.98 { seen += (1.0 - seen.a) * cloud_layer(layer, dir, reach); }
  }
  return seen;
}

// Clouds that only hide the sky above the eye. The backdrop draws them.
fn clouds_on_sky(dir: vec3<f32>) -> vec4<f32> {
  if dir.y <= 0.0 { return vec4<f32>(0.0); }
  return cloud_layers(dir, 100000.0, i32(light.drifts[1].z), 3);
}

// All others up to a distance: those around and below the eye, and those in front of something.
fn clouds_before(dir: vec3<f32>, reach: f32, sky: bool) -> vec4<f32> {
  let mist = cloud_mist(dir, reach);
  let end = select(3, i32(light.drifts[1].z), sky);
  return mist + (1.0 - mist.a) * cloud_layers(dir, reach, i32(light.drifts[0].z), end);
}

// Now and then lightning rises from the top of a storm. It stands upright in the world and
// goes up in steps.
fn rising_bolt(dir: vec3<f32>, reach: f32) -> vec3<f32> {
  let eye = light.eye.xyz;
  let base = clouds_begin(RAIN_CLOUDS);
  if light.storm.w <= 0.01 || eye.y < base { return vec3<f32>(0.0); }
  let away = light.storm.xy - eye.xz;
  let far = length(away);
  let ahead = away / far;
  let along = dot(dir.xz, ahead);
  if along <= 0.05 { return vec3<f32>(0.0); }
  let distance = far / along;
  let root = base + light.layers[RAIN_CLOUDS].y * 0.35;
  let up = (eye.y + dir.y * distance - root) / 330.0;
  if up < 0.0 || up > 1.0 || distance > reach { return vec3<f32>(0.0); }
  let aside = (dir.x * ahead.y - dir.z * ahead.x) * distance;
  if abs(aside) > 150.0 { return vec3<f32>(0.0); }
  let step = floor(up * 26.0);
  let ends = vec2<f32>(rising_bend(step, 0.0), rising_bend(step + 1.0, 0.0));
  let thick = 1.8 * (1.0 - up) + 0.5;
  var hit = bolt_part(aside, ends, thick);
  // It fans out on the way up.
  for (var i = 1.0; i < 4.0; i += 1.0) {
    let begins = 5.0 + 4.0 * i;
    if step < begins { continue; }
    let out = (vec2<f32>(step, step + 1.0) - begins) * 4.6 * select(-1.0, 1.0, i == 2.0);
    let branch = ends + out + vec2<f32>(rising_bend(step, i), rising_bend(step + 1.0, i)) * 0.4 * min(step - begins, 1.0);
    hit = max(hit, 0.65 * bolt_part(aside, branch, thick * 0.6));
  }
  let halo = 0.05 * exp(-abs(aside - ends.x) / 16.0) * (1.0 - up);
  let shown = (hit * (1.0 - 0.7 * up) + halo) * light.storm.w;
  if shown < 0.002 { return vec3<f32>(0.0); }
  let hidden = cloud_layers(dir, distance, i32(light.drifts[0].z), 3).a;
  return vec3<f32>(9.0, 10.0, 18.0) * shown * (1.0 - hidden);
}

fn rising_bend(step: f32, branch: f32) -> f32 {
  let place = vec2<f32>(step * 0.31 + branch * 17.0, floor(length(light.storm.xy - light.eye.xz)));
  return (noise2(place) - 0.5) * 60.0 + (noise2(place * 4.7) - 0.5) * 22.0;
}
