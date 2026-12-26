// Turns the paint of a face into its color. See paint.rs for the tables.
struct Surface {
  // Average color as sRGB bytes, then the opacity.
  color: u32,
  // First pick (16 bits), number of picks (7 bits), then flags.
  look: u32,
}
@group(1) @binding(0) var<storage, read> surfaces: array<Surface>;
@group(1) @binding(1) var<storage, read> picks: array<u32>;
@group(1) @binding(2) var drawings: texture_2d_array<f32>;
@group(1) @binding(3) var drawing_sampler: sampler;

const PLAIN = 0x80000000u;
// The alpha of the drawings tells which pixels hold sunlight.
const LASTING = 0x800000u;
const EMISSIVE = 0x1000000u;
const UPRIGHT = 0x2000000u;
const LIQUID = 0x4000000u;

// A face against a clear liquid, or of a thin block that stands in one. See paint.rs.
const WET = 0x200000u;
// A sheet of a spray, which shows only a part of its drawing. See paint.rs.
const CUTOUT = 0x400000u;

fn face_of(paint: u32) -> u32 { return (paint >> 16u) & 7u; }

fn in_liquid(paint: u32) -> bool { return (paint & (PLAIN | WET)) == WET; }

fn is_cutout(paint: u32) -> bool { return (paint & (PLAIN | CUTOUT)) == CUTOUT; }

// Faces come in pairs along X, Y and Z, the positive direction first.
fn normal_of(paint: u32) -> vec3<f32> {
  let face = face_of(paint);
  // FXC cannot write a vector component through a runtime index.
  let axis = vec3<u32>(0u, 1u, 2u) == vec3<u32>(face / 2u);
  return select(vec3<f32>(0.0), vec3<f32>(1.0 - 2.0 * f32(face % 2u)), axis);
}

fn surface_of(paint: u32) -> Surface {
  // The top comes first in the table, then the sides and the bottom.
  let kind = array<u32, 6>(1u, 1u, 0u, 2u, 1u, 1u)[face_of(paint)];
  return surfaces[(paint & 0xffffu) * 3u + kind];
}

fn glows(paint: u32) -> bool {
  return (paint & PLAIN) == 0u && (surface_of(paint).look & EMISSIVE) != 0u;
}

fn to_light(color: vec3<f32>) -> vec3<f32> {
  return select(pow((color + 0.055) / 1.055, vec3<f32>(2.4)), color / 12.92, color <= vec3<f32>(0.04045));
}

// The brightest channel keeps all its light. Used by both the water map
// and submerged faces of distant terrain beyond the map.
fn liquid_tint(surface: Surface) -> vec3<f32> {
  let color = to_light(unpack4x8unorm(surface.color).rgb);
  return color / max(max(color.r, color.g), max(color.b, 0.001));
}

// Unrelated numbers for neighboring blocks, always the same for one block.
fn dice(block: vec3<i32>) -> u32 {
  let p = bitcast<vec3<u32>>(block);
  var h = (p.x * 0x8da6b343u) ^ (p.y * 0xd8163841u) ^ (p.z * 0xcb1ab31fu);
  h = (h ^ (h >> 15u)) * 0x2c1b3c6du;
  h = (h ^ (h >> 12u)) * 0x297a2d39u;
  return h ^ (h >> 15u);
}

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

// The pixel of a plane full of moving drawings that has come to another pixel. It moves by
// whole pixels. What lies level is stirred without going anywhere.
fn moved(pixel: vec2<f32>, way: f32, level: bool) -> vec2<f32> {
  let at = pixel / 24.0;
  let slow = way * 0.3;
  let stir = vec2<f32>(
    noise2(at + vec2<f32>(slow, 0.4 * slow)),
    noise2(at + vec2<f32>(40.0 - 0.6 * slow, slow)),
  ) - 0.5;
  if level { return pixel + round(stir * 22.0); }
  return pixel + round(vec2<f32>(stir.x * 6.0, stir.y * 6.0 - way * 8.0));
}

// Speed of a drawing in blocks per second.
fn motion_of(surface: Surface) -> f32 { return f32(surface.look >> 27u) / 8.0; }

// How a place changes from one pixel to the next, to the right and downwards. All pixels of
// a face must take this before any of them is discarded.
struct Slopes { across: vec3<f32>, down: vec3<f32> }

fn slopes_of(world: vec3<f32>) -> Slopes { return Slopes(dpdx(world), dpdy(world)); }

// How much of the place that `painted` looked at last gives back the last sunlight of the day.
var<private> lasting: f32 = 0.0;

// Color and opacity of a face at a place in the world. An empty pixel of a spray has none.
fn painted(world: vec3<f32>, paint: u32, time: f32, slopes: Slopes) -> vec4<f32> {
  let across = slopes.across;
  let down = slopes.down;
  if (paint & PLAIN) != 0u { return vec4<f32>(to_light(unpack4x8unorm(paint).rgb), 1.0); }

  let face = face_of(paint);
  let level = face / 2u == 1u;
  let normal = normal_of(paint);
  let surface = surface_of(paint);
  let average = unpack4x8unorm(surface.color);
  var color = to_light(average.rgb);
  let count = (surface.look >> 16u) & 0x7fu;

  var uv = vec2<f32>(world.x, -world.y);
  var dx = vec2<f32>(across.x, -across.y);
  var dy = vec2<f32>(down.x, -down.y);
  if face < 2u {
    uv.x = world.z; dx.x = across.z; dy.x = down.z;
  } else if level {
    uv = world.xz; dx = across.xz; dy = down.xz;
  }
  // Blocks smaller than a pixel would only shimmer, so far ones show their average.
  let near = 1.0 - smoothstep(0.35, 0.9, max(length(dx), length(dy)));
  let cutout = is_cutout(paint);
  if count > 0u && (near > 0.0 || cutout) {
    var block = vec3<i32>(floor(world - normal * 0.05));
    let motion = motion_of(surface);
    if motion > 0.0 {
      let pixel = floor(uv * 8.0);
      uv += (moved(pixel, motion * time, level) - pixel) / 8.0;
      // The drawing belongs to the block that it came from.
      let from_block = vec2<i32>(floor(uv));
      if level { block.x = from_block.x; block.z = from_block.y; }
      else {
        block.y = -1 - from_block.y;
        if face < 2u { block.z = from_block.x; } else { block.x = from_block.x; }
      }
    }
    let luck = dice(block);
    let layer = picks[(surface.look & 0xffffu) + luck % count];
    var texel = fract(uv) * 8.0;
    var turn = luck >> 8u;
    if ((surface.look & UPRIGHT) != 0u && !level) || cutout {
      turn = (dice(vec3<i32>(block.x, 0, block.z)) >> 8u) & 1u;
    }
    if (turn & 1u) != 0u { texel.x = 8.0 - texel.x; }
    if (turn & 2u) != 0u { texel.y = 8.0 - texel.y; }
    if (turn & 4u) != 0u { texel = texel.yx; dx = dx.yx; dy = dy.yx; }
    // Pixels keep crisp edges that are one screen pixel wide.
    let width = max((abs(dx) + abs(dy)) * 8.0, vec2<f32>(0.0001));
    let edge = floor(texel + 0.5);
    let crisp = edge + clamp((texel - edge) / width, vec2<f32>(-0.5), vec2<f32>(0.5));
    let sampled = textureSampleGrad(drawings, drawing_sampler, crisp / 8.0, layer, dx, dy);
    if cutout && sampled.a < 0.5 { return vec4<f32>(0.0); }
    let drawn = sampled.rgb;
    if (surface.look & LASTING) != 0u { lasting = sampled.a * near; }
    let tone = 0.965 + 0.07 * f32(luck >> 24u) / 255.0;
    color = mix(color, drawn * tone, near);
  }
  return vec4<f32>(color, average.a);
}

