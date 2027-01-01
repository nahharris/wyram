// Runs at half the size of the picture. Fog is lit by the sun wherever it reaches.
@group(0) @binding(0) var depths: texture_depth_2d;

const STEPS = 24;
const FARTHEST = 420.0;
// Where there is nothing but sky.
const ENDLESS = 100000.0;
const CORNERS = 12;
// About 5% of the light behind 24 blocks of water reaches the eye.
const WATER_RANGE = 24.0;
const WATER_STEPS = 12;
const LAVA_DENSITY = 1.6;

@vertex fn vs_main(@builtin(vertex_index) index: u32) -> @builtin(position) vec4<f32> {
  let at = vec2<f32>(f32((index << 1u) & 2u), f32(index & 2u)) * 2.0 - 1.0;
  return vec4<f32>(at, 0.0, 1.0);
}

struct Output {
  // Light from the fog, then the share of the light behind it that gets through.
  @location(0) fog: vec4<f32>,
  // How open a surface is: corners get less light. Then what the darkness underground leaves
  // of the farthest of the four pixels that this one stands for.
  @location(1) open: vec2<f32>,
  // The same as fog, for clouds. The film puts both in order.
  @location(2) clouds: vec4<f32>,
}

fn ahead(depth: f32) -> f32 { return 0.05 / max(depth, 0.0000001); }

// Sixteen different values in each square of 4 by 4 pixels. The film averages them.
fn dither(pixel: vec2<i32>) -> f32 {
  let p = vec2<u32>(pixel) & vec2<u32>(3u);
  let order = array<u32, 16>(0u, 8u, 2u, 10u, 12u, 4u, 14u, 6u, 3u, 11u, 1u, 9u, 15u, 7u, 13u, 5u);
  return (f32(order[p.y * 4u + p.x]) + 0.5) / 16.0;
}

// Neighboring steps often fall inside the same noise square. Each fragment
// remembers one square per layer, keyed after the shift in noise3. Keep
// integer rolls: caching the rounded floats changes pixels on the lake.
struct NoiseSquare {
  base: vec2<f32>,
  corners: vec4<u32>,
}

// A floored coordinate cannot be half a block, even at the origin.
const EMPTY_SQUARE = NoiseSquare(vec2<f32>(0.5), vec4<u32>(0u));
var<private> squares = array<NoiseSquare, 2>(EMPTY_SQUARE, EMPTY_SQUARE);

// The same 24 bits as chance in paint.wgsl.
fn bits_at(p: vec2<f32>) -> u32 {
  return dice(vec3<i32>(vec2<i32>(p), 7)) >> 8u;
}

fn square_noise(p: vec2<f32>, index: u32) -> f32 {
  let i = floor(p);
  if any(i != squares[index].base) {
    squares[index].base = i;
    squares[index].corners = vec4<u32>(
      bits_at(i), bits_at(i + vec2<f32>(1.0, 0.0)),
      bits_at(i + vec2<f32>(0.0, 1.0)), bits_at(i + vec2<f32>(1.0, 1.0))
    );
  }
  let f = fract(p);
  let u = f * f * (3.0 - 2.0 * f);
  let v = vec4<f32>(squares[index].corners) / 16777215.0;
  return mix(mix(v.x, v.y, u.x), mix(v.z, v.w, u.x), u.y);
}

fn noise3(p: vec3<f32>) -> f32 {
  let layer = floor(p.y);
  let f = p.y - layer;
  let shift = vec2<f32>(37.0, 17.0);
  let lower = square_noise(p.xz + shift * layer, 0u);
  let upper = square_noise(p.xz + shift * (layer + 1.0), 1u);
  return mix(lower, upper, f * f * (3.0 - 2.0 * f));
}

// Fog lies low, in drifting wisps. None is above the rain clouds.
fn density(p: vec3<f32>) -> f32 {
  let drift = vec3<f32>(0.9, 0.0, 0.35) * light.heaven.z;
  let wisps = noise3((p + drift) / vec3<f32>(26.0, 9.0, 26.0));
  let low = exp(-max(p.y - 2.0, 0.0) / 110.0);
  let clouds = clouds_begin(RAIN_CLOUDS);
  let everywhere = 0.25 * (1.0 - smoothstep(clouds - 80.0, clouds, p.y));
  if light.origin.z > 0.0 {
    // Displace the bank edge continuously in world space. Never project a
    // straight grid crease along the skyline or extend the last row forever.
    let curl = vec2<f32>(sin(p.z*0.037+p.x*0.012),cos(p.x*0.041-p.z*0.016));
    let air = air_column(p.xz+curl*12.0);
    let limit = 1.0 - smoothstep(245.0,415.0,distance(light.eye.xz,p.xz));
    let bank = (1.0-smoothstep(air.y-14.0,air.y+12.0,p.y+wisps*9.0))*air.x;
    let curtain = (1.0-smoothstep(clouds-16.0,clouds,p.y))*air.w;
    return 0.00035 + limit*(bank*0.052+curtain*0.009)*(0.55+wisps);
  }
  return light.weather.x * (everywhere + low * (0.3 + 1.6 * smoothstep(0.3, 0.75, wisps)));
}

fn sun_reaches(p: vec3<f32>) -> f32 {
  for (var map = 0; map < OVERHEAD; map++) {
    let place = mapped(p, map);
    if !covers(place, map) { continue; }
    return open_at(place, map);
  }
  return 1.0;
}

fn sky_reaches(place: vec3<f32>) -> f32 {
  if any(abs(place.xy - 0.5) > vec2<f32>(0.485)) || place.z > 1.0 { return 1.0; }
  return open_at(place, OVERHEAD);
}

// The depth and the ray must come from the same full-size pixel. The center
// of a half-size fragment drifts farther away when the window has an odd side.
fn pixel_ray(pixel: vec2<i32>, size: vec2<i32>) -> vec3<f32> {
  let at = (vec2<f32>(pixel) + 0.5) / vec2<f32>(size) * vec2<f32>(2.0, -2.0) + vec2<f32>(-1.0, 1.0);
  return ray(at);
}

fn world_at(pixel: vec2<i32>, size: vec2<i32>) -> vec3<f32> {
  let inside = clamp(pixel, vec2<i32>(0), size - 1);
  return light.eye.xyz + pixel_ray(inside, size) * ahead(textureLoad(depths, inside, 0));
}

fn openness(pixel: vec2<i32>, world: vec3<f32>, dir: vec3<f32>, jitter: f32) -> f32 {
  let size = vec2<i32>(textureDimensions(depths));
  let right = world_at(pixel + vec2<i32>(2, 0), size) - world;
  let left = world - world_at(pixel - vec2<i32>(2, 0), size);
  let below = world_at(pixel + vec2<i32>(0, 2), size) - world;
  let above = world - world_at(pixel - vec2<i32>(0, 2), size);
  let dx = select(left, right, dot(right, right) < dot(left, left));
  let dy = select(above, below, dot(below, below) < dot(above, above));
  var normal = normalize(cross(dx, dy));
  if dot(normal, dir) > 0.0 { normal = -normal; }
  let middle = light.rays[0].xyz;
  let across = light.rays[1].xyz / dot(light.rays[1].xyz, light.rays[1].xyz);
  let up = light.rays[2].xyz / dot(light.rays[2].xyz, light.rays[2].xyz);
  var hits = 0.0;
  for (var i = 0; i < CORNERS; i++) {
    let h = (f32(i) + 0.5) / f32(CORNERS);
    let angle = f32(i) * 2.39996 + jitter * 6.2832;
    let side = sqrt(1.0 - h * h);
    var out = vec3<f32>(cos(angle) * side, h, sin(angle) * side);
    if dot(out, normal) < 0.0 { out = -out; }
    let p = world + normal * 0.03 + out * 1.1 * (0.15 + 0.85 * fract(f32(i) * 0.618 + jitter)) - light.eye.xyz;
    let depth = dot(p, middle);
    let at = vec2<f32>(dot(p, across), -dot(p, up)) / depth * 0.5 + 0.5;
    if depth <= 0.05 || any(at < vec2<f32>(0.0)) || any(at >= vec2<f32>(1.0)) { continue; }
    let there = ahead(textureLoad(depths, vec2<i32>(at * vec2<f32>(size)), 0));
    if there < depth - 0.04 && depth - there < 1.6 { hits += 1.0; }
  }
  return 1.0 - hits / f32(CORNERS);
}

@fragment fn fs_main(@builtin(position) position: vec4<f32>) -> Output {
  let half = vec2<i32>(position.xy);
  let pixel = half * 2;
  let size = vec2<i32>(textureDimensions(depths));
  let depth = textureLoad(depths, pixel, 0);
  let line = pixel_ray(pixel, size);
  let dir = normalize(line);
  let reach = select(ahead(depth) * length(line), ENDLESS, depth == 0.0);
  if light.liquid.w < 0.0 {
    // The liquid itself shines, even where no glowing face is exposed. Integrate
    // it in one step, with slow variations in brightness close to the eye.
    let passed = exp(-LAVA_DENSITY * reach);
    let near = light.eye.xyz + dir * min(reach, 1.0);
    let heat = noise3(near * 2.5 - vec3<f32>(0.0, light.heaven.z * 0.3, 0.0));
    let emission = light.liquid.rgb * GLOW * light.eye.w * (0.18 + 0.34 * heat);
    // It hides the clouds with everything else.
    return Output(vec4<f32>((1.0 - passed) * emission, passed), vec2<f32>(1.0), vec4<f32>(0.0, 0.0, 0.0, 1.0));
  }
  // Behind the last chunk underground there is only darkness.
  let edge = edge_along(dir, reach);
  let submerged = light.liquid.w > 0.0;
  var start = 0.0;
  var far = edge.distance;
  if !submerged {
    // All fog lies below the rain clouds, so from above it begins behind them.
    let crossing = clouds_along(dir);
    let crosses = crossing > 0.0 && crossing < edge.distance;
    if light.eye.y > clouds_begin(RAIN_CLOUDS) { start = select(far, crossing, crosses); }
    else if crosses { far = crossing; }
  }
  // Beyond twice the range less than one part in 400 gets through water.
  far = min(far, start + select(FARTHEST, 96.0, submerged));
  let steps = select(STEPS, WATER_STEPS, submerged);
  let jitter = dither(half);
  let clouds = clouds_before(dir, edge.distance, depth == 0.0);
  var through = 1.0;
  var glow = vec3<f32>(0.0);
  // A ray above the clouds can end before entering fog. Zero-length
  // steps transmit all light and add no glow. Clouds and edges still count.
  if start != far {
    // Fog is brightest when one looks towards the light.
    let phase = 0.35 + 0.17 / pow(1.36 - 1.2 * dot(dir, light.toward.xyz), 1.5);
    let direct = light.sun.rgb * phase * 0.45;
    let around = mix(light.horizon.rgb, light.zenith.rgb, 0.35) * 0.55 + LIGHTNING * light.weather.z * 0.5;
    var last = start;

    // The water that the eye is in.
    var around_eye = Water(vec3<f32>(1.0), 0.0);
    if submerged { around_eye = water_around(light.eye.xyz); }
    for (var i = 0; i < steps; i++) {
      let next = start + (far - start) * pow(f32(i + 1) / f32(steps), 1.8);
      let p = light.eye.xyz + dir * mix(last, next, jitter);
      var thick = 3.0 / WATER_RANGE;
      let roof = roof_over(p);
      var sunny = vec3<f32>(0.0);
      if roof.sun > 0.0 { sunny = direct * roof.sun * sun_reaches(p); }
      // Sky and water use the same projection, with different margins.
      let overhead = mapped(p, OVERHEAD);
      var shady = around * 0.06 * (1.0 - roof.deep);
      if roof.sky > 0.0 { shady += around * 0.94 * roof.sky * sky_reaches(overhead); }
      var own = vec3<f32>(1.0);
      if submerged {
        // What one sees from inside water is water, up to its surface, also below a rock that
        // hangs in it. Below a rock that rises out of it, the map shows no surface. Then it is
        // the one over the eye.
        var water = water_in_map(overhead, true);
        let below = around_eye.depth + light.eye.y - p.y;
        if water.depth <= 0.0 && around_eye.depth > 0.0 && below > 0.0 {
          water = Water(around_eye.color, below);
        }
        sunny *= through_water(water, water.depth / max(light.toward.y, 0.35));
        shady *= through_water(water, water.depth);
        let here = local_water(p.xz,light.liquid.rgb);
        thick = 3.0 / here.w;
        own = mix(vec3<f32>(1.0), here.rgb, 0.7);
      } else {
        thick = density(p);
      }
      let passed = exp(-thick * (next - last));
      let lit = (sunny + shady + glow_at(p).light * 0.2) * own;
      glow += through * (1.0 - passed) * lit;
      through *= passed;
      last = next;
    }
  }
  through *= 1.0 - edge.dark;
  var open = 1.0;
  if reach < 160.0 {
    open = mix(openness(pixel, light.eye.xyz + line * ahead(depth), dir, jitter), 1.0, smoothstep(90.0, 160.0, reach));
  }
  var farthest = depth;
  for (var i = 1; i < 4; i++) {
    let neighbor = min(pixel + vec2<i32>(i & 1, i >> 1u), size - 1);
    farthest = min(farthest, textureLoad(depths, neighbor, 0));
  }
  var dark = edge.dark;
  if farthest < depth * 0.9 {
    dark = edge_along(dir, select(ahead(farthest) * length(line), ENDLESS, farthest == 0.0)).dark;
  }
  var bolt = rising_bolt(dir, edge.distance);
  // Project the impact into this ray's vertical plane. The same world
  // position lights the struck block and ends the visible channel.
  if light.strike.w > 0.0 && light.weather.z > 0.001 {
    let offset = light.strike.xyz - light.eye.xyz;
    let t = dot(offset.xz,dir.xz) / max(0.00001,dot(dir.xz,dir.xz));
    let relative = t*dir - offset;
    if t > 0.0 && t < edge.distance && relative.y >= 0.0 && relative.y < clouds_begin(RAIN_CLOUDS)-light.strike.y {
      let kink = (noise2(vec2<f32>(floor(relative.y*2.0),light.strike.x))-0.5)*min(0.65,relative.y*0.14);
      let width = 0.075 + 0.003*t;
      let gap = length(relative.xz + vec2<f32>(kink,-kink));
      bolt += vec3<f32>(9.0,11.0,14.0)*light.weather.z*(1.0-smoothstep(width,width*2.0,gap));
    }
  }
  return Output(vec4<f32>(glow, through), vec2<f32>(open, 1.0 - dark), vec4<f32>(clouds.rgb + bolt, 1.0 - clouds.a));
}
