struct Camera { view_projection: mat4x4<f32> }
@group(0) @binding(0) var<uniform> camera: Camera;

const DROPS = 6000u;
const AROUND = 36.0;

struct Drop {
  @builtin(position) position: vec4<f32>,
  @location(0) @interpolate(flat) color: vec4<f32>,
}

fn luck(index: u32, salt: i32) -> f32 {
  return f32(dice(vec3<i32>(i32(index), salt, 5)) >> 8u) / 16777215.0;
}

fn corner(index: u32) -> vec2<f32> {
  let corners = array<u32, 6>(0u, 1u, 3u, 0u, 3u, 2u);
  return vec2<f32>(f32(corners[index] & 1u), f32(corners[index] >> 1u)) * 2.0 - 1.0;
}

fn hidden() -> Drop { return Drop(vec4<f32>(0.0, 0.0, 2.0, 1.0), vec4<f32>(0.0)); }

// The drops fill a box that moves with the eye. The last ones are splashes on the ground.
@vertex fn vs_main(@builtin(vertex_index) vertex: u32, @builtin(instance_index) index: u32) -> Drop {
  let eye = light.eye.xyz;
  let time = light.heaven.z;
  let side = corner(vertex);
  let right = normalize(light.rays[1].xyz);
  let color = light.horizon.rgb * 0.9 + 0.02 + LIGHTNING * light.weather.z;
  let own = vec3<f32>(luck(index, 1), luck(index, 2), luck(index, 3));
  let phase = light.wind.z;
  let dust = phase >= 8.0;
  let snow = phase == 1.0 || (phase == 2.0 && own.z < 0.55);
  let ice = phase == 3.0 || phase == 4.0;
  let drift = select(vec2<f32>(3.0,1.0),light.wind.xy,light.origin.z>0.0);
  if index >= DROPS {
    if snow || phase >= 7.0 {return hidden();}
    let life = fract(time * 2.5 + own.y);
    let turn = i32(floor(time * 2.5 + own.y));
    let spot = vec2<f32>(luck(index, 10 + turn), luck(index, 11 + turn));
    let place = eye.xz + (fract(spot - eye.xz / AROUND) - 0.5) * AROUND;
    let above = mapped(vec3<f32>(place.x, eye.y, place.y), OVERHEAD);
    if any(abs(above.xy - 0.5) > vec2<f32>(0.49)) { return hidden(); }
    // The map from above knows how high the ground is.
    let depth = textureLoad(shadow_maps, vec2<i32>(above.xy * SHADOW_SIDE), OVERHEAD, 0);
    let ground = eye.y + (depth - above.z) / light.maps[OVERHEAD][1][2];
    if depth >= 1.0 || abs(ground - eye.y) > AROUND * 0.5 || ground > clouds_begin(RAIN_CLOUDS) { return hidden(); }
    if roof_over(vec3<f32>(place.x, ground, place.y)).sky < 0.5 { return hidden(); }
    let size = 0.015 + 0.03 * life;
    let world = vec3<f32>(place.x, ground + 0.03 + 0.12 * life, place.y) + (right * side.x + vec3<f32>(0.0, side.y * 0.6, 0.0)) * size;
    return Drop(camera.view_projection * vec4<f32>(world, 1.0), vec4<f32>(color, 0.45 * (1.0 - life)));
  }
  let speed = select(select(17.0,9.0,phase==6.0),2.0,snow || dust)+own.x*3.0;
  let fall = vec3<f32>(drift.x, -speed, drift.y) * time;
  let place = eye + (fract(own + (fall - eye) / AROUND) - 0.5) * AROUND;
  if !dust && place.y > clouds_begin(RAIN_CLOUDS) { return hidden(); }
  if phase == 7.0 && place.y < clouds_begin(RAIN_CLOUDS) - 48.0 { return hidden(); }
  let away = distance(place, eye);
  let covered = open_at(mapped(place, OVERHEAD), OVERHEAD) * roof_over(place).sky;
  let seen = 0.34 * covered * smoothstep(18.0, 8.0, away) * smoothstep(0.8, 2.0, away);
  if seen < 0.01 { return hidden(); }
  let size = select(0.009,0.025+own.y*0.028,snow || ice || dust);
  let length = select(select(0.34,0.12,phase==6.0),size,snow || ice || dust);
  let world = place + right * side.x * size + vec3<f32>(-drift.x/speed, 1.0, -drift.y/speed) * side.y * length;
  var bright = select(color,vec3<f32>(0.88,0.94,1.0),snow || ice || dust);
  if dust {
    bright = select(vec3<f32>(0.84,0.54,0.23),vec3<f32>(0.2),phase == 9.0);
    if phase == 10.0 { bright = vec3<f32>(1.0,0.93,0.51); }
  }
  return Drop(camera.view_projection * vec4<f32>(world, 1.0), vec4<f32>(bright, seen*select(1.0,2.0,snow || ice || dust)));
}

@fragment fn fs_main(input: Drop) -> @location(0) vec4<f32> { return input.color; }
