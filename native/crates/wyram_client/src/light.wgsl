// Light that falls on painted faces. See light.rs for the maps.
struct Light {
  // Four boxes seen from the sun, from fine to coarse, then one seen from above.
  maps: array<mat4x4<f32>, 5>,
  texels: vec4<f32>,
  // Then how bright glowing blocks are.
  eye: vec4<f32>,
  toward: vec4<f32>,
  sun: vec4<f32>,
  sky: vec4<f32>,
  ground: vec4<f32>,
  dark: vec4<f32>,
  horizon: vec4<f32>,
  zenith: vec4<f32>,
  // Direction of the sun or the moon, then 1 for the moon.
  body: vec4<f32>,
  // Share of clouds, stars, seconds, and 1 if any block nearby glows.
  heaven: vec4<f32>,
  // Fog, rain, lightning and the direction of its bolt.
  weather: vec4<f32>,
  // Middle, right and upper edge of the picture, one block ahead of the eye.
  rays: array<vec4<f32>, 3>,
}
@group(2) @binding(0) var<uniform> light: Light;
@group(2) @binding(1) var shadow_maps: texture_depth_2d_array;
@group(2) @binding(2) var shadow_sampler: sampler_comparison;
// Light from blocks that glow and where it comes from. See glow.rs.
@group(2) @binding(3) var glow_light: texture_3d<f32>;
@group(2) @binding(4) var glow_toward: texture_3d<f32>;
@group(2) @binding(5) var glow_sampler: sampler;

const OVERHEAD = 4;
const SHADOW_SIDE = 2048.0;
// Blocks that glow are brighter than anything the sun shines on.
const GLOW = 5.0;
// Same as in glow.rs.
const GLOW_MOST = 8.0;
const GLOW_SIDE = 128.0;
const LIGHTNING = vec3<f32>(0.40, 0.46, 0.60);

// Direction from the eye through a place in the picture, which runs from -1 to 1.
fn ray(at: vec2<f32>) -> vec3<f32> {
  return light.rays[0].xyz + light.rays[1].xyz * at.x + light.rays[2].xyz * at.y;
}

// The place in a map, with the depth last.
fn mapped(world: vec3<f32>, map: i32) -> vec3<f32> {
  let clip = light.maps[map] * vec4<f32>(world, 1.0);
  return vec3<f32>(clip.xy * vec2<f32>(0.5, -0.5) + 0.5, clip.z);
}

fn open_at(place: vec3<f32>, map: i32) -> f32 {
  return textureSampleCompareLevel(shadow_maps, shadow_sampler, place.xy, map, place.z - 0.00003);
}

// How much of the sun reaches a surface, from the finest map that knows the place.
fn sunlight(world: vec3<f32>, normal: vec3<f32>) -> f32 {
  for (var map = 0; map < OVERHEAD; map++) {
    let place = mapped(world + normal * light.texels[map] * 1.8, map);
    if any(abs(place.xy - 0.5) > vec2<f32>(0.485)) || place.z > 1.0 { continue; }
    var sum = 0.0;
    for (var x = -1; x <= 1; x++) {
      for (var y = -1; y <= 1; y++) {
        let step = vec2<f32>(f32(x), f32(y)) / SHADOW_SIDE;
        sum += open_at(vec3<f32>(place.xy + step, place.z), map);
      }
    }
    return sum / 9.0;
  }
  return 1.0;
}

// How much of the sky a place sees, from what lies above it and a few blocks around.
fn skylight(world: vec3<f32>) -> f32 {
  let start = world + vec3<f32>(0.0, 0.35, 0.0);
  let aside = abs(mapped(start, OVERHEAD).xy - 0.5);
  let edge = smoothstep(0.40, 0.48, max(aside.x, aside.y));
  if edge >= 1.0 { return 1.0; }
  var sum = 0.0;
  for (var i = 0; i < 16; i++) {
    let angle = f32(i) * 2.39996;
    let radius = sqrt((f32(i) + 0.5) / 16.0) * 5.5;
    // Farther around, only what is well above still counts.
    let lift = vec3<f32>(cos(angle) * radius, radius * 0.8, sin(angle) * radius);
    sum += open_at(mapped(start + lift, OVERHEAD), OVERHEAD);
  }
  return mix(sum / 16.0, 1.0, edge);
}

struct Glow { light: vec3<f32>, toward: vec3<f32> }

// Light from glowing blocks at an open place, from any direction.
fn glow_at(world: vec3<f32>) -> Glow {
  let away = abs(world - light.eye.xyz);
  let seen = light.heaven.w * (1.0 - smoothstep(42.0, 54.0, max(max(away.x, away.y), away.z)));
  if seen <= 0.0 { return Glow(vec3<f32>(0.0), vec3<f32>(0.0)); }
  // Rows run along X, then Z, then Y.
  let at = world.xzy / GLOW_SIDE;
  let found = textureSampleLevel(glow_light, glow_sampler, at, 0.0);
  // Solid places count for nothing.
  if found.a < 0.01 { return Glow(vec3<f32>(0.0), vec3<f32>(0.0)); }
  let root = found.rgb / found.a;
  let toward = textureSampleLevel(glow_toward, glow_sampler, at, 0.0).xyz / found.a;
  return Glow(root * root * GLOW_MOST * GLOW * light.eye.w * seen, toward);
}

// How much of it falls on a surface.
fn glowlight(world: vec3<f32>, normal: vec3<f32>) -> vec3<f32> {
  let glow = glow_at(world + normal * 0.5);
  // The more directions the light has, the less the side matters. Walls give some back.
  let spread = 0.5 * (1.0 - min(length(glow.toward), 1.0));
  return glow.light * (0.35 + 0.65 * (spread + max(dot(glow.toward, normal), 0.0)));
}

// Light and opacity of a face at a place in the world.
fn lit(world: vec3<f32>, paint: u32) -> vec4<f32> {
  var normal = normalize(cross(dpdx(world), dpdy(world)));
  var color = painted(world, paint);
  if glows(paint) { return vec4<f32>(color.rgb * GLOW * light.eye.w, color.a); }
  // Without a name for the direction, it is the one that faces the eye.
  if (paint & PLAIN) == 0u {
    normal = normal_of(paint);
  } else if dot(normal, light.eye.xyz - world) < 0.0 {
    normal = -normal;
  }
  // Nearby shadows fall in the same squares that the blocks are drawn in.
  var place = world;
  if (paint & PLAIN) == 0u && distance(world, light.eye.xyz) < 40.0 {
    place = mix((floor(world * 8.0) + 0.5) / 8.0, world, abs(normal));
  }
  let facing = dot(normal, light.toward.xyz);
  var sun = 0.0;
  if facing > 0.0 { sun = facing * sunlight(place, normal) * cloud_shade(world); }
  let open = skylight(place + normal * 0.3);
  if color.a < 1.0 && normal.y > 0.5 && light.eye.y > world.y {
    let water = mirrored(world, color, sun, open);
    return vec4<f32>(water.rgb + color.rgb * glowlight(world, normal) * 0.5, water.a);
  }
  let around = mix(light.ground.rgb, light.sky.rgb, normal.y * 0.5 + 0.5) + LIGHTNING * light.weather.z;
  let wet = light.weather.y * open * max(normal.y, 0.0);
  var shown = color.rgb * (1.0 - 0.35 * wet) * (light.sun.rgb * sun + around * open + light.dark.rgb + glowlight(place, normal));
  if wet > 0.0 {
    // Wet ground mirrors the air when one looks along it.
    let dir = normalize(world - light.eye.xyz);
    shown = mix(shown, air(reflect(dir, normal)), wet * 0.5 * pow(1.0 - max(-dir.y, 0.0), 5.0));
  }
  return vec4<f32>(shown, color.a);
}

