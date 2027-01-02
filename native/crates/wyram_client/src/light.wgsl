// Light that falls on painted faces. See light.rs for the maps.
struct Light {
  // Four boxes seen from the sun, from fine to coarse, then one seen from above.
  maps: array<mat4x4<f32>, 5>,
  texels: vec4<f32>,
  // How far the part of each of these maps that pixels use lies beside its middle.
  asides: array<vec4<f32>, 4>,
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
  // How much clouds take from the light of the sky, stars, seconds, and 1 if any block nearby glows.
  heaven: vec4<f32>,
  // Fog, rain, lightning and the direction of its bolt.
  weather: vec4<f32>,
  wind: vec4<f32>,
  origin: vec4<f32>,
  field: array<vec4<f32>, 64>,
  water_grid: array<vec4<u32>, 256>,
  strike: vec4<f32>,
  // How far chunks, heights of the ground and all land reach, and how bright the deepest
  // places are. See underground.wgsl.
  deep: vec4<f32>,
  // No ground that a tile tells of is higher than the first value. All chunks are drawn up to
  // the second distance from the eye. See underground.wgsl.
  free: vec4<f32>,
  // Middle, right and upper edge of the picture, one block ahead of the eye.
  rays: array<vec4<f32>, 3>,
  // Liquid color, then 0 for air, 1 for ordinary liquid or -1 for glowing liquid.
  liquid: vec4<f32>,
  // Base, thickness and share of each layer of clouds, and how wide its squares are.
  layers: array<vec4<f32>, 3>,
  // How far each layer has drifted, in squares. Then, in the first, which one comes first above
  // the eye, and in the second, how many begin below it. See clouds.rs.
  drifts: array<vec4<f32>, 3>,
  // Where the storm flickers, how bright, and how bright a bolt rises there.
  storm: vec4<f32>,
  // The box seen from the sun of the last hour of the day, the direction of that sun and how
  // wide a texel is, then the light that blocks give back. It is black for most of the day.
  last_map: mat4x4<f32>,
  last_toward: vec4<f32>,
  last_light: vec4<f32>,
}
@group(2) @binding(0) var<uniform> light: Light;

// A single grid shared by the weather, sky and shadow passes. X varies fastest.
fn air_column(world: vec2<f32>) -> vec4<f32> {
  let p = clamp((world-light.origin.xy)/max(1.0,light.origin.z), vec2<f32>(0.0),vec2<f32>(7.0));
  let cell = min(vec2<u32>(p),vec2<u32>(6u));
  let i = cell.y*8u+cell.x;
  let uv = p-vec2<f32>(cell);
  let f = uv*uv*(3.0-2.0*uv);
  return mix(mix(light.field[i],light.field[i+1u],f.x),mix(light.field[i+8u],light.field[i+9u],f.x),f.y);
}

// Each world position samples the same four sites across chunk and detail boundaries.
fn water_site(index: u32) -> vec4<f32> {
  let sample = light.water_grid[index / 4u][index % 4u];
  return vec4<f32>(unpack4x8unorm(sample).rgb, f32(sample >> 24u));
}

fn local_water(world: vec2<f32>, base: vec3<f32>) -> vec4<f32> {
  let p = clamp((world-light.origin.xy)/max(1.0,light.origin.z)+12.0, vec2<f32>(0.0),vec2<f32>(31.0));
  let cell = min(vec2<u32>(p),vec2<u32>(30u));
  let i = cell.y*32u+cell.x;
  let uv = p-vec2<f32>(cell);
  let f = uv*uv*(3.0-2.0*uv);
  let tint = mix(mix(water_site(i),water_site(i+1u),f.x),
                 mix(water_site(i+32u),water_site(i+33u),f.x),f.y);
  return select(vec4<f32>(base,24.0),tint,tint.w>0.0);
}
@group(2) @binding(1) var shadow_maps: texture_depth_2d_array;
@group(2) @binding(2) var shadow_sampler: sampler_comparison;
// Light from blocks that glow and where it comes from. See glow.rs.
@group(2) @binding(3) var glow_light: texture_3d<f32>;
@group(2) @binding(4) var glow_toward: texture_3d<f32>;
@group(2) @binding(5) var glow_sampler: sampler;
// The topmost water from above. See water.wgsl.
@group(2) @binding(6) var water_colors: texture_2d<f32>;
@group(2) @binding(7) var water_heights: texture_depth_2d;
// Which squares hold clouds, with one layer in each channel. See clouds.rs.
@group(2) @binding(10) var cloud_squares: texture_2d<f32>;

const OVERHEAD = 4;
const LAST = 5;
const SHADOW_SIDE = 2048.0;
// Blocks that glow are brighter than anything the sun shines on.
const GLOW = 5.0;
// Same as in glow.rs.
const GLOW_MOST = 8.0;
const GLOW_SIDE = 128.0;
const WATER_SIDE = 1024.0;
// How fast water colors light, and how fast it takes it away. Same as in glow.rs.
const WATER_COLORS = 0.12;
const WATER_DIMS = 0.03;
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

// Whether a map from the sun tells about a place. A map that keeps its land moves in long steps.
// The part of it that counts moves on texel by texel, so that it ends where it always did.
fn covers(place: vec3<f32>, map: i32) -> bool {
  return all(abs(place.xy + light.asides[map].xy - 0.5) <= vec2<f32>(0.485)) && place.z <= 1.0;
}

fn open_at(place: vec3<f32>, map: i32) -> f32 {
  return textureSampleCompareLevel(shadow_maps, shadow_sampler, place.xy, map, place.z - 0.00003);
}

// How much of the sun reaches a surface, from the finest map that knows the place.
fn sunlight(world: vec3<f32>, normal: vec3<f32>) -> f32 {
  for (var map = 0; map < OVERHEAD; map++) {
    let place = mapped(world + normal * light.texels[map] * 1.8, map);
    if !covers(place, map) { continue; }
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

// The last sunlight of the day that a surface gives back at dusk, if it reached the surface.
// The land as it is now throws the shadows, so nothing has to remember them.
fn afterglow(world: vec3<f32>, normal: vec3<f32>, roof: Roof) -> vec3<f32> {
  let facing = dot(normal, light.last_toward.xyz);
  if facing <= 0.0 || light.last_light.r <= 0.0 { return vec3<f32>(0.0); }
  let clip = light.last_map * vec4<f32>(world + normal * light.last_toward.w * 1.8, 1.0);
  let place = vec3<f32>(clip.xy * vec2<f32>(0.5, -0.5) + 0.5, clip.z);
  let aside = abs(place.xy - 0.5);
  // Outside the map, nothing tells what lies in the shade.
  let known = 1.0 - smoothstep(0.40, 0.48, max(aside.x, aside.y));
  if known <= 0.0 || place.z > 1.0 { return vec3<f32>(0.0); }
  var sum = 0.0;
  for (var x = -1; x <= 1; x++) {
    for (var y = -1; y <= 1; y++) {
      let step = vec2<f32>(f32(x), f32(y)) / SHADOW_SIDE;
      sum += open_at(vec3<f32>(place.xy + step, place.z), LAST);
    }
  }
  // Caves stay dark even where the map misses the rock over them.
  let shallow = 1.0 - smoothstep(0.0, 0.1, roof.deep);
  return light.last_light.rgb * facing * known * shallow * sum / 9.0;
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
    let place = mapped(start + lift, OVERHEAD);
    // Below its end the map knows nothing. `roof_over` does.
    sum += select(open_at(place, OVERHEAD), 1.0, place.z >= 1.0);
  }
  return mix(sum / 16.0, 1.0, edge);
}

struct Water { color: vec3<f32>, depth: f32 }

// The water that one texel of its map shows over a place in the map from above. `inside`
// says that the place is known to lie in a liquid. For any other place the maps have to tell.
fn water_over(texel: vec2<i32>, place: vec3<f32>, inside: bool) -> Water {
  let color = textureLoad(water_colors, texel, 0);
  let top = textureLoad(water_heights, texel, 0);
  if color.a == 0.0 || top >= place.z { return Water(vec3<f32>(1.0), 0.0); }
  // Land under a lake that floats in the sky is not in its water: the ground of the lake is
  // far above it. A rock that hangs in the water looks the same from above, so this is only
  // asked for places that may be dry.
  let ground = textureLoad(shadow_maps, vec2<i32>(place.xy * SHADOW_SIDE), OVERHEAD, 0);
  let height = -1.0 / light.maps[OVERHEAD][1][2];
  if !inside && ground < 1.0 && ground > top && (place.z - ground) * height > 12.0 {
    return Water(vec3<f32>(1.0), 0.0);
  }
  return Water(color.rgb, (place.z - top) * height);
}

// Color of the water above a place and how much there is of it.
fn water_above(world: vec3<f32>, inside: bool) -> Water {
  return water_in_map(mapped(world, OVERHEAD), inside);
}

fn water_in_map(place: vec3<f32>, inside: bool) -> Water {
  if any(abs(place.xy - 0.5) >= vec2<f32>(0.5)) { return Water(vec3<f32>(1.0), 0.0); }
  return water_over(vec2<i32>(place.xy * WATER_SIDE), place, inside);
}

// The same for a place that lies in a liquid. A rock that rises out of the liquid hides its
// surface from above. Below such a rock the surface beside it counts, up to 12 blocks away.
fn water_around(world: vec3<f32>) -> Water {
  let place = mapped(world, OVERHEAD);
  if any(abs(place.xy - 0.5) >= vec2<f32>(0.5)) { return Water(vec3<f32>(1.0), 0.0); }
  let at = vec2<i32>(place.xy * WATER_SIDE);
  // The projection's X scale is the reciprocal half-width. Offsets below are in
  // half-blocks, so keep the search within 12 blocks even on the wider map.
  let scale = abs(light.maps[OVERHEAD][0][0]) * (WATER_SIDE * 0.25);
  var texel = at;
  for (var i = 0; i < 16 && textureLoad(water_colors, texel, 0).a == 0.0; i++) {
    let angle = f32(i) * 2.39996;
    let aside = vec2<f32>(cos(angle), sin(angle)) * (2.0 + 1.5 * f32(i));
    texel = clamp(at + vec2<i32>(round(aside * scale)), vec2<i32>(0), vec2<i32>(i32(WATER_SIDE) - 1));
  }
  return water_over(texel, place, true);
}

// A distant face outside the map knows the run of liquid directly against
// it. A lake separated from the face by an island cannot be that run. Inside the map, the
// run or the paint still says that the face lies in a liquid.
fn water_at_face(world: vec3<f32>, paint: u32, run: u32) -> Water {
  if run != 0u && any(abs(mapped(world, OVERHEAD).xy - 0.5) >= vec2<f32>(0.5)) {
    let surface = surface_of((run & 0xffffu) | (2u << 16u));
    let top = f32(bitcast<i32>(run) >> 16u) * 0.25;
    return Water(liquid_tint(surface), max(top - world.y, 0.0));
  }
  if run != 0u || in_liquid(paint) { return water_around(world); }
  return water_above(world, false);
}

// The share of light that is left after some blocks of water.
fn through_water(water: Water, blocks: f32) -> vec3<f32> {
  if water.depth <= 0.0 { return vec3<f32>(1.0); }
  return pow(max(water.color, vec3<f32>(0.01)), vec3<f32>(blocks * WATER_COLORS)) * exp(-blocks * WATER_DIMS);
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
fn lit(world: vec3<f32>, paint: u32) -> vec4<f32> { return lit_at(world, paint, slopes_of(world), 0u); }

// The same for shaders that discard some pixels first.
fn lit_at(world: vec3<f32>, paint: u32, slopes: Slopes, run: u32) -> vec4<f32> {
  var normal = normalize(cross(slopes.across, slopes.down));
  var color = painted(world, paint, light.heaven.z, slopes);
  // An empty pixel of a spray needs no light.
  if color.a == 0.0 { return color; }
  if glows(paint) {
    var shown = color.rgb * GLOW * light.eye.w;
    if light.liquid.w == 0.0 {
      // On its way out to the eye, its light crosses the water too. Lava would look dead with
      // all of it.
      let water = water_at_face(world + vec3<f32>(0.0, 0.1, 0.0), paint, run);
      shown *= through_water(water, water.depth * 0.3);
    }
    return vec4<f32>(shown, color.a);
  }
  // Without a name for the direction, it is the one that faces the eye.
  if (paint & PLAIN) == 0u {
    // Plants take the light of the ground that they stand on, on both sides alike.
    normal = select(normal_of(paint), vec3<f32>(0.0, 1.0, 0.0), is_cutout(paint));
  } else if dot(normal, light.eye.xyz - world) < 0.0 {
    normal = -normal;
  }
  // Nearby shadows fall in the same squares that the blocks are drawn in.
  var place = world;
  if (paint & PLAIN) == 0u && distance(world, light.eye.xyz) < 40.0 {
    place = mix((floor(world * 8.0) + 0.5) / 8.0, world, abs(normal));
  }
  let roof = roof_over(place + normal * 0.5);
  let dark = darkest(roof);
  let facing = dot(normal, light.toward.xyz);
  var sun = 0.0;
  if facing > 0.0 && roof.sun > 0.0 {
    sun = facing * roof.sun * sunlight(place, normal) * cloud_shade(world);
  }
  var open = 0.0;
  if roof.sky > 0.0 { open = roof.sky * skylight(place + normal * 0.3); }
  if color.a < 1.0 && normal.y > 0.5 && light.eye.y > world.y {
    let surface = surface_of(paint);
    var local = color;
    if (surface.look & (LIQUID | EMISSIVE)) == LIQUID {
      let here = local_water(world.xz,color.rgb);
      local = vec4<f32>(here.rgb, clamp(color.a + (24.0-here.w)*0.007, 0.1, 0.95));
    }
    let water = mirrored(world, local, motion_of(surface), sun, open, dark);
    return vec4<f32>(water.rgb + color.rgb * glowlight(world, normal) * 0.5, water.a);
  }
  let around = mix(light.ground.rgb, light.sky.rgb, normal.y * 0.5 + 0.5) + LIGHTNING * flash_at(world.y);
  let water = water_at_face(place + normal * 0.2, paint, run);
  let sunny = light.sun.rgb * sun * through_water(water, water.depth / max(light.toward.y, 0.35));
  let shady = (around * open + dark) * through_water(water, water.depth);
  let wet = select(rain_at(world.y) * open * max(normal.y, 0.0), 0.0, water.depth > 0.0 || is_cutout(paint));
  var shown = color.rgb * (1.0 - 0.35 * wet) * (sunny + shady + glowlight(place, normal));
  if wet > 0.0 {
    // Wet ground mirrors the air when one looks along it.
    let dir = normalize(world - light.eye.xyz);
    shown = mix(shown, air(reflect(dir, normal)), wet * 0.5 * pow(1.0 - saturate(-dir.y), 5.0));
  }
  if lasting > 0.0 {
    let crossed = through_water(water, water.depth / max(light.last_toward.y, 0.35));
    shown += color.rgb * lasting * crossed * afterglow(place, normal, roof);
  }
  return vec4<f32>(shown, color.a);
}

