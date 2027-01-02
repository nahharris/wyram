//! Time of day and weather. The engine sends both about once a second. This keeps them
//! moving in between and turns them into the light and the colors of the world.
mod weather;
pub use weather::Weather;

use crate::clouds::{self, Heights, LAYERS, Rising, ramp};
use glam::Vec3;
use serde::Deserialize;

use std::f32::consts::PI;

/// Angle between two directions that shadows can have. Each new one means that every
/// shadow map has to be drawn again.
const SHADOW_STEP: f32 = 0.2 * PI / 180.0;
/// How far the path of the sun leans to the side.
const TILT: f32 = 32.0 * PI / 180.0;
/// Exposure of the picture during the day.
pub const DAYLIGHT: f32 = 0.64;
/// Share of the light that a block of clear air takes away.
const CLEAR_AIR: f32 = 0.0011;
/// The hour whose sun counts as the last of the day. Later it stands so low that hardly any
/// place still sees it.
const LAST_HOUR: f32 = 17.0;
/// Hours over which the weather of an evening counts.
const EVENING: f32 = 0.25;
/// Between these hours, what holds the last sunlight grows dark again.
const FADES: [f32; 2] = [18.75, 20.0];
/// Share of the sun that each layer of clouds takes where it is. Same as in `clouds.wgsl`.
const CLOUD_DIMS: [f32; LAYERS] = [0.7, 0.7, 0.12];
/// Speed at which the sky approaches what the engine says, per second.
const CATCH_UP: f32 = 2.0;
/// The clocks may differ by this many hours in either direction. Beyond that, the time
/// was skipped, which always goes forward.
const DRIFT: f32 = 0.2;

#[derive(Clone, Debug, Default, Deserialize)]
pub struct Message {
    #[serde(default)]
    pub biome: Option<String>,
    pub hour: f32,
    pub hours_per_second: f32,
    /// Name of the weather that the player chose, or "changing".
    pub weather: String,
    #[serde(flatten)]
    pub now: Weather,
    #[serde(flatten)]
    pub air: Air,
    #[serde(default)]
    pub cloud_heights: Heights,
    #[serde(flatten)]
    pub atmosphere: Atmosphere,
}

#[derive(Clone, Debug, Default, Deserialize)]
#[serde(default)]
pub struct Atmosphere {
    pub wind: [f32; 3],
    pub weather_origin: [f32; 2],
    pub weather_grid: Vec<[f32; 4]>,
    pub water_grid: Vec<[f32; 4]>,
    pub water_indices: String,
    pub weather_clock: f64,
    pub water: Fall,
    pub temperature: f32,
    pub humidity: f32,
    pub gust: f32,
    pub strike: Option<[f32; 3]>,
    pub ice_crack: Option<[f32; 3]>,
    pub cloud_flash: Option<[f32; 3]>,
    pub prevailing: f32,
    pub dust: Option<String>,
}

#[derive(Clone, Debug, Default, Deserialize)]
#[serde(default)]
pub struct Fall {
    phase: String,
    source: f32,
}

impl Fall {
    fn code(&self) -> f32 {
        match self.phase.as_str() {
            "snow" => 1.,
            "wet_snow" => 2.,
            "ice_pellets" => 3.,
            "hail" => 4.,
            "freezing_rain" => 5.,
            "drizzle" => 6.,
            "virga" => 7.,
            _ => 0.,
        }
    }
}

/// What the air of a place is like in any weather.
#[derive(Clone, Copy, Debug, Deserialize)]
#[serde(default)]
pub struct Air {
    /// How much thicker than usual the air is without rain and fog.
    pub haze: f32,
    /// Colors the sky and the fog. White changes nothing.
    pub tint: [f32; 3],
}

impl Default for Air {
    fn default() -> Self {
        Self {
            haze: 1.0,
            tint: [1.0; 3],
        }
    }
}

impl Air {
    fn approach(&mut self, goal: Self, share: f32) {
        self.haze += (goal.haze - self.haze) * share;
        for (value, goal) in self.tint.iter_mut().zip(goal.tint) {
            *value += (goal - *value) * share;
        }
    }
}

/// What the light and the air look like. Colors may be brighter than white.
#[derive(Clone, Copy)]
pub struct Mood {
    pub field: [[f32; 4]; 64],
    pub water_grid: [[u32; 4]; 256],
    pub origin: [f32; 4],
    pub wind: [f32; 4],
    pub drift: [[f32; 2]; LAYERS],
    pub tower: f32,
    pub strike: Option<[f32; 3]>,
    pub cloud_flash: Option<[f32; 3]>,
    /// Direction from the land to the light. It moves in small steps.
    pub toward: Vec3,
    /// Where the sun or the moon is seen.
    pub body: Vec3,
    pub sun: Vec3,
    /// The last sunlight of the day, as some blocks give it back at dusk.
    pub afterglow: Vec3,
    /// Light that comes from the whole sky.
    pub sky: Vec3,
    /// What the ground throws back at things above it.
    pub ground: Vec3,
    /// What reaches even places without any sky.
    pub dark: Vec3,
    pub horizon: Vec3,
    pub zenith: Vec3,
    /// Share of the sky behind each layer of clouds, and their heights.
    pub clouds: [f32; LAYERS],
    pub heights: Heights,
    /// How much of the light of the sky the clouds above the eye take away.
    pub covered: f32,
    pub stars: f32,
    /// 1 while the light comes from the moon, otherwise 0.
    pub moon: f32,
    pub exposure: f32,
    pub saturation: f32,
    /// Share of the light that a block of air takes away.
    pub fog: f32,
    pub rain: f32,
    /// Lightning right now, and the direction of its bolt around the horizon.
    pub flash: f32,
    pub bolt: f32,
    /// Light inside the storm, seen from the eye, and whether a strike rises from there.
    pub flicker: Rising,
    pub rises: bool,
    /// Time that moves clouds, waves and rain.
    pub seconds: f32,
}

pub struct Sky {
    field: [[f32; 4]; 64],
    received: f32,
    goal: Option<Message>,
    hour: f32,
    now: Weather,
    /// The weather while the sun was last up.
    evening: Weather,
    air: Air,
    seconds: f32,
}

impl Default for Sky {
    fn default() -> Self {
        Self {
            field: [[0.; 4]; 64],
            received: 0.,
            goal: None,
            hour: 0.,
            now: Weather::default(),
            evening: Weather::default(),
            air: Air::default(),
            seconds: 0.,
        }
    }
}

fn water_samples(air: &Atmosphere) -> [[u32; 4]; 256] {
    let mut samples = [[0; 4]; 256];
    if air.water_indices.len() == 1024 {
        for (slot, index) in samples
            .as_flattened_mut()
            .iter_mut()
            .zip(air.water_indices.bytes())
        {
            if let Some(&[r, g, b, range]) = air.water_grid.get(index.wrapping_sub(b'A') as usize) {
                let rgb = [r, g, b].map(|c| (c * 255.).round() as u8);
                *slot = u32::from_le_bytes([rgb[0], rgb[1], rgb[2], range as u8]);
            }
        }
    }
    samples
}

impl Sky {
    pub fn receive(&mut self, message: Message) {
        if self.goal.is_none() {
            self.hour = message.hour;
            self.now = message.now;
            self.evening = message.now;
            self.air = message.air;
        }
        let air = &message.atmosphere;
        if air.weather_grid.len() == 64 {
            // Preserve the overlapping columns when the observer crosses a grid line.
            let old = self.goal.as_ref().map(|g| g.atmosphere.weather_origin);
            let [dx, dz] = std::array::from_fn(|i| {
                old.map_or(8, |p| ((air.weather_origin[i] - p[i]) / 96.) as i32)
            });
            self.field = std::array::from_fn(|i| {
                let x = i as i32 % 8 + dx;
                let z = i as i32 / 8 + dz;
                if (0..8).contains(&x) && (0..8).contains(&z) {
                    self.field[(8 * z + x) as usize]
                } else {
                    air.weather_grid[i]
                }
            });
        }
        self.received = self.seconds;
        self.goal = Some(message);
    }

    pub fn advance(&mut self, seconds: f32) {
        self.seconds += seconds;
        let Some(goal) = &mut self.goal else {
            return;
        };
        let passed = goal.hours_per_second * seconds;
        goal.hour = (goal.hour + passed).rem_euclid(24.0);
        let share = 1.0 - (-seconds * CATCH_UP).exp();
        let mut behind = (goal.hour - self.hour - passed).rem_euclid(24.0);
        if behind > 24.0 - DRIFT {
            behind -= 24.0;
        }
        let turned = passed + behind * share;
        self.hour = (self.hour + turned).rem_euclid(24.0);
        self.now.approach(goal.now, share);
        let air = &goal.atmosphere;
        if air.weather_grid.len() == 64 {
            for (row, target) in self.field.iter_mut().zip(&air.weather_grid) {
                for (a, b) in row.iter_mut().zip(target) {
                    *a += (*b - *a) * share;
                }
            }
        }
        if (6.0..18.0).contains(&self.hour) {
            let share = 1.0 - (-turned.max(0.0) / EVENING).exp();
            self.evening.approach(self.now, share);
        }
        self.air.approach(goal.air, share);
    }

    /// The time and the name of the weather, once the engine has sent them.
    pub fn shown(&self) -> Option<(f32, &str)> {
        self.goal
            .as_ref()
            .map(|goal| (goal.hour, goal.weather.as_str()))
    }

    /// What an eye at some height sees. Above the clouds, they and their rain no longer take
    /// anything from the light. One still sees them from there.
    pub fn mood(&self, height: f32) -> Mood {
        if self.goal.is_none() {
            return mood(10.0, Weather::default());
        }
        let air = &self.goal.as_ref().unwrap().atmosphere;
        let elapsed = self.seconds - self.received;
        let regional = air.weather_grid.len() == 64;
        let clock = if regional {
            (air.weather_clock % 86400.0) as f32 + elapsed
        } else {
            self.seconds
        };
        let (mut flash, bolt) = lightning(clock);
        if regional {
            flash = if air.strike.is_some() || air.cloud_flash.is_some() {
                (-elapsed * 7.).exp()
            } else {
                0.
            };
        }
        let heights = self.goal.as_ref().map(|goal| goal.cloud_heights);
        let heights = heights.unwrap_or_default();
        let below = mood(self.hour, self.now);
        let mood = mood(self.hour, self.now.seen_from(height, heights));
        // Eyes that are used to the dark see the same flash much brighter.
        let flash_seen = if regional && flash > 0. {
            1.
        } else {
            self.now.storm
        } * DAYLIGHT
            / mood.exposure;
        let flicker = clouds::flicker(clock);
        let tint = Vec3::from(self.air.tint);
        Mood {
            field: self.field,
            water_grid: water_samples(air),
            origin: [
                air.weather_origin[0],
                air.weather_origin[1],
                if regional { 96. } else { 0. },
                air.humidity,
            ],
            wind: [
                air.wind[0],
                air.wind[2],
                match air.dust.as_deref() {
                    Some("sand") if air.water.source == 0. => 8.,
                    Some("ash") if air.water.source == 0. => 9.,
                    Some("pollen") if air.water.source == 0. => 10.,
                    _ => air.water.code(),
                },
                air.water.source,
            ],
            drift: if regional {
                // A world clock fixes the pattern on reconnect. Upper currents
                // follow the prevailing belt even during a local reversal.
                let direction = if air.prevailing > 0.5 { -1. } else { 1. };
                std::array::from_fn(|i| {
                    let [east, south] = clouds::drift(i, clock);
                    [direction * east, -south]
                })
            } else {
                std::array::from_fn(|i| clouds::drift(i, clock))
            },
            tower: if regional { self.now.storm } else { 0. },
            strike: air.strike,
            cloud_flash: air.cloud_flash,
            horizon: mood.horizon * tint,
            zenith: mood.zenith * tint,
            afterglow: afterglow(self.hour, self.evening.seen_from(height, heights)),
            clouds: below.clouds,
            heights,
            rain: below.rain,
            fog: below.fog + CLEAR_AIR * (self.air.haze - 1.0),
            flash: flash * flash_seen,
            bolt,
            flicker: Rising {
                light: if regional {
                    if air.cloud_flash.is_some() {
                        flash * flash_seen
                    } else {
                        0.
                    }
                } else {
                    flicker.light * flash_seen
                },
                ..flicker
            },
            rises: clouds::rises(clock),
            seconds: self.seconds,
            ..mood
        }
    }
}

/// Brightness and direction of the lightning at a time. Each strike flares up again once.
fn lightning(seconds: f32) -> (f32, f32) {
    const EVERY: f32 = 8.0;
    let turn = (seconds / EVERY).floor();
    let luck = |salt: f32| ((turn * 12.9898 + salt).sin() * 43758.547).rem_euclid(1.0);
    let since = seconds - turn * EVERY - luck(1.0) * (EVERY - 1.5);
    let flare = |since: f32| {
        if since < 0.0 {
            0.0
        } else {
            (-since * 7.0).exp()
        }
    };
    let flash = flare(since).max(flare(since - 0.35) * 0.6);
    (flash, (luck(2.0) * 2.0 - 1.0) * PI)
}

fn sun_at(angle: f32) -> Vec3 {
    let (up, along) = angle.sin_cos();
    Vec3::new(along, up * TILT.cos(), up * TILT.sin())
}

/// How the hour turns the sun around the land.
fn angle_at(hour: f32) -> f32 {
    (hour - 6.0) / 12.0 * PI
}

/// Direction to the sun whose light some blocks hold until dusk.
pub fn last_toward() -> Vec3 {
    sun_at(angle_at(LAST_HOUR))
}

/// What the sun gives at a height in the sky.
fn sunshine(height: f32) -> Vec3 {
    Vec3::new(2.5, 1.05, 0.36).lerp(Vec3::new(2.25, 1.90, 1.42), ramp(0.05, 0.5, height))
        * ramp(-0.03, 0.10, height)
}

/// How much thick clouds hide.
fn covered(weather: Weather) -> f32 {
    1.0 - (1.0 - ramp(0.25, 1.0, weather.rain_clouds))
        * (1.0 - 0.4 * ramp(0.5, 1.0, weather.scattered))
}

/// Share of the light of the sun or the moon that the weather lets through.
fn passing(weather: Weather) -> f32 {
    (1.0 - 0.7 * covered(weather)) * (1.0 - 0.6 * weather.rain)
}

/// The last sunlight that blocks give back after an evening with some weather. It takes over
/// while the sun goes, and fades before the night is deep.
fn afterglow(hour: f32, evening: Weather) -> Vec3 {
    if hour < 12.0 {
        return Vec3::ZERO;
    }
    let gone = 1.0 - ramp(-0.03, 0.10, sun_at(angle_at(hour)).y);
    let left = gone * (1.0 - ramp(FADES[0], FADES[1], hour));
    // Clouds drift on, but the light was stored under all of them. So their average counts.
    let shares = [evening.rain_clouds, evening.scattered, evening.veils];
    let shade: f32 = (0..LAYERS)
        .map(|i| 1.0 - CLOUD_DIMS[i] * shares[i])
        .product();
    sunshine(last_toward().y) * passing(evening) * shade * left
}

fn grey(color: Vec3) -> Vec3 {
    Vec3::splat(color.dot(Vec3::new(0.25, 0.6, 0.15)))
}

pub fn mood(hour: f32, weather: Weather) -> Mood {
    let Weather {
        rain_clouds,
        scattered,
        veils,
        rain,
        fog,
        ..
    } = weather;
    let angle = angle_at(hour);
    let sun = sun_at(angle);
    let height = sun.y;
    let day = ramp(-0.12, 0.25, height);
    let dusk = (-(height / 0.17).powi(2)).exp();
    // Eyes and stars wait until the sun is gone.
    let night = 1.0 - ramp(-0.30, -0.02, height);
    let moon = height < -0.03;
    // The colors of the night, the day and the time between them.
    let blend = |night: [f32; 3], bright: [f32; 3], low: [f32; 3], share: f32| {
        Vec3::from(night)
            .lerp(bright.into(), day)
            .lerp(low.into(), dusk * share)
    };
    let direct = if moon {
        Vec3::new(0.11, 0.16, 0.29) * ramp(-0.03, -0.20, height)
    } else {
        sunshine(height)
    };
    // Thick clouds hide the sun and take the color out of the sky.
    let covered = covered(weather);
    let dull = |color: Vec3, tint: [f32; 3]| {
        color.lerp(grey(color) * Vec3::from(tint), covered) * (1.0 - 0.3 * rain * day)
    };
    let sky = blend(
        [0.030, 0.045, 0.085],
        [0.50, 0.62, 0.84],
        [0.40, 0.35, 0.46],
        0.6,
    );
    let ground = blend(
        [0.018, 0.022, 0.034],
        [0.50, 0.49, 0.42],
        [0.38, 0.27, 0.21],
        0.6,
    );
    let horizon = blend(
        [0.020, 0.034, 0.075],
        [0.62, 0.98, 1.50],
        [1.50, 0.66, 0.32],
        0.8,
    );
    let zenith = blend(
        [0.006, 0.011, 0.034],
        [0.20, 0.50, 1.22],
        [0.22, 0.26, 0.62],
        0.7,
    );
    let body = if moon { -sun } else { sun };
    let stepped = sun_at((angle / SHADOW_STEP).round() * SHADOW_STEP);
    Mood {
        field: [[0.; 4]; 64],
        water_grid: [[0; 4]; 256],
        origin: [0.; 4],
        wind: [0.; 4],
        drift: [[0.; 2]; LAYERS],
        tower: 0.,
        strike: None,
        cloud_flash: None,
        toward: if moon { -stepped } else { stepped },
        body,
        sun: direct * passing(weather),
        afterglow: afterglow(hour, weather),
        sky: dull(sky, [0.80, 0.86, 0.92]),
        ground: dull(ground, [0.72, 0.74, 0.74]),
        dark: Vec3::new(0.022, 0.026, 0.042).lerp(Vec3::new(0.150, 0.155, 0.175), day),
        horizon: dull(horizon, [0.62, 0.68, 0.74]),
        zenith: dull(zenith, [0.70, 0.80, 0.92]),
        clouds: [rain_clouds, scattered, veils],
        heights: Heights::default(),
        covered,
        stars: night * (1.0 - covered),
        moon: f32::from(u8::from(moon)),
        fog: CLEAR_AIR + 0.0013 * dusk + 0.0030 * rain + 0.022 * fog,
        rain,
        flash: 0.0,
        bolt: 0.0,
        flicker: Rising {
            away: Vec3::ZERO,
            light: 0.0,
        },
        rises: false,
        seconds: 0.0,
        exposure: DAYLIGHT * (3.0 + 1.6 * covered).powf(night),
        saturation: 1.0 - 0.38 * night - 0.12 * covered,
    }
}

#[cfg(test)]
#[path = "sky_tests.rs"]
mod tests;
