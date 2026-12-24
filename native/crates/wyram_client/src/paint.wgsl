// Turns the paint of a face into its color. See paint.rs for the tables.
struct Surface {
  // Average color as sRGB bytes, then the opacity.
  color: u32,
  // First pick (16 bits), number of picks (8 bits), then flags.
  look: u32,
}
@group(1) @binding(0) var<storage, read> surfaces: array<Surface>;
@group(1) @binding(1) var<storage, read> picks: array<u32>;
@group(1) @binding(2) var drawings: texture_2d_array<f32>;
@group(1) @binding(3) var drawing_sampler: sampler;

const PLAIN = 0x80000000u;
const EMISSIVE = 0x1000000u;
const UPRIGHT = 0x2000000u;

fn face_of(paint: u32) -> u32 { return (paint >> 16u) & 7u; }

// Faces come in pairs along X, Y and Z, the positive direction first.
fn normal_of(paint: u32) -> vec3<f32> {
  let face = face_of(paint);
  var normal = vec3<f32>(0.0);
  normal[face / 2u] = 1.0 - 2.0 * f32(face % 2u);
  return normal;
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

// Unrelated numbers for neighboring blocks, always the same for one block.
fn dice(block: vec3<i32>) -> u32 {
  let p = bitcast<vec3<u32>>(block);
  var h = p.x * 0x8da6b343u ^ p.y * 0xd8163841u ^ p.z * 0xcb1ab31fu;
  h = (h ^ (h >> 15u)) * 0x2c1b3c6du;
  h = (h ^ (h >> 12u)) * 0x297a2d39u;
  return h ^ (h >> 15u);
}

// Color and opacity of a face at a place in the world.
fn painted(world: vec3<f32>, paint: u32) -> vec4<f32> {
  let across = dpdx(world);
  let down = dpdy(world);
  if (paint & PLAIN) != 0u { return vec4<f32>(to_light(unpack4x8unorm(paint).rgb), 1.0); }

  let face = face_of(paint);
  let level = face / 2u == 1u;
  let normal = normal_of(paint);
  let surface = surface_of(paint);
  let average = unpack4x8unorm(surface.color);
  var color = to_light(average.rgb);
  let count = (surface.look >> 16u) & 0xffu;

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
  if count > 0u && near > 0.0 {
    let block = vec3<i32>(floor(world - normal * 0.05));
    let luck = dice(block);
    let layer = picks[(surface.look & 0xffffu) + luck % count];
    var texel = fract(uv) * 8.0;
    var turn = luck >> 8u;
    if (surface.look & UPRIGHT) != 0u && !level {
      turn = (dice(vec3<i32>(block.x, 0, block.z)) >> 8u) & 1u;
    }
    if (turn & 1u) != 0u { texel.x = 8.0 - texel.x; }
    if (turn & 2u) != 0u { texel.y = 8.0 - texel.y; }
    if (turn & 4u) != 0u { texel = texel.yx; dx = dx.yx; dy = dy.yx; }
    // Pixels keep crisp edges that are one screen pixel wide.
    let width = max((abs(dx) + abs(dy)) * 8.0, vec2<f32>(0.0001));
    let edge = floor(texel + 0.5);
    let crisp = edge + clamp((texel - edge) / width, vec2<f32>(-0.5), vec2<f32>(0.5));
    let drawn = textureSampleGrad(drawings, drawing_sampler, crisp / 8.0, layer, dx, dy).rgb;
    let tone = 0.965 + 0.07 * f32(luck >> 24u) / 255.0;
    color = mix(color, drawn * tone, near);
  }
  return vec4<f32>(color, average.a);
}

