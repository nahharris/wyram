// The sky and what water mirrors of it. Uses `light` from light.wgsl.

// The air in a direction, without anything in it. Far land fades into this.
fn air(dir: vec3<f32>) -> vec3<f32> {
  let height = max(dir.y, 0.0);
  let color = mix(light.horizon.rgb, light.zenith.rgb, 1.0 - pow(1.0 - saturate(height), 3.5));
  let toward = max(dot(dir, light.body.xyz), 0.0);
  return color + light.sun.rgb * (0.12 * pow(toward, 6.0) + 0.20 * pow(toward, 60.0));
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
// pass draws all others, because they hide the land.
fn heavens(dir: vec3<f32>) -> vec3<f32> {
  var color = air(dir);
  let body = light.body.xyz;
  let moon = light.body.w;
  let above = light.eye.y > clouds_begin(RAIN_CLOUDS);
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
  let clouds = clouds_on_sky(dir);
  if light.origin.z > 0.0 {
    let cosine = dot(dir,body);
    let halo = 1.0-smoothstep(0.0,0.018,abs(cosine-0.927));
    color += vec3<f32>(0.12,0.14,0.16)*halo*light.layers[2].z*light.origin.w;
    let wet = air_column(light.eye.xz+dir.xz*160.0).w;
    let angle = (cosine+0.74)*110.0;
    let rainbow = exp(-pow(abs(vec3<f32>(angle)+vec3<f32>(0.9,0.0,-0.9)),vec3<f32>(2.0)));
    color += rainbow*wet*(1.0-moon)*smoothstep(0.0,0.2,body.y)*0.42;
  }
  color = color * (1.0 - clouds.a) + clouds.rgb;
  if !above && light.weather.z > 0.02 && light.strike.w == 0.0 { color += lightning_bolt(dir) * light.weather.z; }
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
  let mirror = 0.03 + 0.97 * pow(1.0 - saturate(dot(-dir, normal)), 5.0);
  let glint = pow(max(dot(bounce, light.body.xyz), 0.0), 220.0) * 6.0;
  let inside = color.rgb * (light.sun.rgb * sun * 0.35 + light.sky.rgb * open * 0.5 + dark);
  let shown = mix(inside, air(vec3<f32>(bounce.x, abs(bounce.y), bounce.z)) * open, mirror);
  return vec4<f32>(shown + light.sun.rgb * glint * sun, mix(color.a, 1.0, mirror));
}
