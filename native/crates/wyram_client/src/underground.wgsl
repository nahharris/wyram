// Tells how deep a place lies, and which chunks are drawn. The shadow maps only know what is
// loaded, and little of what is far above the eye. Follows light.wgsl.

// One bit for each layer of chunks, as in distant/coverage.wgsl.
@group(2) @binding(8) var drawn_chunks: texture_2d<u32>;
// Heights of the ground for each cell of 2 by 2 blocks. See distant/ground.rs.
@group(2) @binding(9) var grounds: texture_2d<i32>;

// Light from the sky ends between these depths.
const DIM = 64.0;
const DARK = 96.0;
// Where no tile has told the height of the ground yet, it counts as this high.
const UNKNOWN = -32.0;
const NOWHERE = -30000.0;
// What the deepest places keep, so that one can still make out the walls.
const FAINT = vec3<f32>(0.085, 0.092, 0.115);

// Heights right above the ground: in a cell, the lowest around it, and the lowest with the
// rock over caves. Then the underside of that rock.
// `known` is false where a tile will tell all this but has not come yet.
struct Ground { own: f32, floor: f32, cover: f32, under: f32, known: bool }

fn ground_at(place: vec2<f32>) -> Ground {
  // Heights reach as far as `light.deep.y` says. The texture repeats, and holds only a window
  // of tiles around the eye that is wider than this, see `REACH` in distant/ground.rs. Games
  // without distant terrain have no heights.
  let away = abs(place - light.eye.xz);
  if max(away.x, away.y) >= light.deep.y { return Ground(NOWHERE, NOWHERE, NOWHERE, -NOWHERE, true); }
  let found = textureLoad(grounds, vec2<i32>(floor(place / 2.0)) & vec2<i32>(511), 0);
  if f32(found.x) < NOWHERE { return Ground(UNKNOWN, UNKNOWN, UNKNOWN, -NOWHERE, false); }
  return Ground(f32(found.x), f32(found.y), f32(found.z), f32(found.w), true);
}

// Whether distant terrain has solid ground at a height, or closed caves that it leaves out.
// It closes the uppermost 4 blocks itself.
fn is_inside(ground: Ground, height: f32) -> bool {
  return height < ground.own - 4.0 || (height > ground.under + 1.0 && height < ground.cover - 4.0);
}

// How far darkness may close in at a height. Places below an overhang stay open.
fn below(ground: Ground, height: f32) -> f32 {
  return max(smoothstep(6.0, 12.0, ground.floor - height), smoothstep(24.0, 40.0, ground.cover - height));
}

// Whether a loaded chunk is drawn, or known to be empty.
fn is_drawn(chunk: vec3<i32>) -> bool {
  let layer = u32(chunk.y & 127);
  let marks = textureLoad(drawn_chunks, chunk.xz & vec2<i32>(1023), 0);
  return ((marks[layer / 32u] >> (layer % 32u)) & 1u) != 0u;
}

// The shares of the sky and the sun that the depth leaves to a place, and how far it has
// changed to the light of the deepest places. The shadow maps tell the rest.
struct Roof { sky: f32, sun: f32, deep: f32 }

fn roof_over(world: vec3<f32>) -> Roof {
  // Nothing covers a place above all ground.
  if world.y > light.free.x { return Roof(1.0, 1.0, 0.0); }
  let ground = ground_at(world.xz);
  let cover = ground.cover;
  let buried = cover - world.y;
  // The map from above ends more than 1,000 blocks below the eye. Down there, only the heights
  // of the ground tell what is covered. Without them the eye most likely looks from outside.
  let map = light.maps[OVERHEAD];
  let beyond = world.y < (1.0 - map[3][2]) / map[1][2];
  if buried < 4.0 || (beyond && !ground.known) { return Roof(1.0, 1.0, 0.0); }
  var sky = 1.0 - smoothstep(DIM, DARK, buried);
  // The map from above starts at this height and misses all rock above it. The land may rise
  // steeply between this place and the ones around it that `skylight` looks at.
  let start = -map[3][2] / map[1][2];
  let missed = select(smoothstep(start - 48.0, start - 24.0, cover), 1.0, beyond);
  sky *= 1.0 - missed * smoothstep(4.0, 12.0, buried);
  // A low sun could shine in below the end of the land.
  let steep = light.toward.y / max(length(light.toward.xz), 0.001);
  let limit = clamp(light.deep.z * steep, 24.0, DIM);
  let sun = 1.0 - smoothstep(limit, limit * 1.5, buried);
  return Roof(sky, sun, smoothstep(24.0, DARK, buried));
}

// What reaches a place without any light. Deep down it no longer follows the time of day.
fn darkest(roof: Roof) -> vec3<f32> {
  return mix(light.dark.rgb, FAINT * light.deep.w, roof.deep);
}

// Where a line of sight leaves all that is drawn underground, or its length, and how dark the
// end of it has become. Darkness closes in before the last loaded chunks.
struct Edge { distance: f32, dark: f32 }

fn darkness(distance: f32) -> f32 {
  return smoothstep(light.deep.x * 0.7, light.deep.x, distance);
}

fn edge_along(dir: vec3<f32>, reach: f32) -> Edge {
  if light.deep.x <= 0.0 { return Edge(reach, 0.0); }
  let eye = light.eye.xyz;
  let end = min(reach, light.deep.x + 48.0);
  // A line that stays above all ground meets nothing below. Neither does one that ends before
  // darkness begins, where all chunks are drawn.
  let lowest = eye.y - 0.3 + min(dir.y * (end + 0.05), 0.0);
  if lowest >= light.free.x || reach <= min(light.free.y, light.deep.x * 0.7) { return Edge(reach, 0.0); }
  let ahead = select(vec3<f32>(-1.0), vec3<f32>(1.0), dir >= vec3<f32>(0.0));
  let across = 16.0 / max(abs(dir), vec3<f32>(0.000001));
  var chunk = floor(eye / 16.0);
  var next = abs((chunk + max(ahead, vec3<f32>(0.0))) * 16.0 - eye) / max(abs(dir), vec3<f32>(0.000001));
  var distance = 0.0;
  var dark = 0.0;
  // At radius 16, end <= 16 * 16 - 8 + 48 = 296 blocks. A unit ray crosses
  // at most sqrt(3) * 296 / 16 + 3 chunk planes (round up on each axis).
  // Even counting the first chunk, 48 iterations leave room for rounding.
  for (var i = 0; i < 48; i++) {
    let place = eye + dir * (distance + 0.05);
    let ground = ground_at(place.xz);
    dark = max(dark, darkness(distance) * below(ground, place.y));
    let missing = is_inside(ground, place.y) && !is_drawn(vec3<i32>(chunk));
    // Fog behind the darkness must not shine through it.
    if missing || dark >= 1.0 { return Edge(distance, 1.0); }
    distance = min(next.x, min(next.y, next.z));
    if distance + 0.25 >= end { break; }
    let crossed = next <= vec3<f32>(distance);
    chunk += select(vec3<f32>(0.0), ahead, crossed);
    next += select(vec3<f32>(0.0), across, crossed);
  }
  if reach <= end {
    let last = eye + dir * (reach - 0.3);
    dark = max(dark, darkness(reach) * below(ground_at(last.xz), last.y));
  }
  return Edge(reach, dark);
}
