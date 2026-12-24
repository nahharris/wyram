//! Time of day and weather. The engine sends both about once a second. This keeps them
//! moving in between and turns them into the light and the colors of the world.
use glam::Vec3;
use serde::Deserialize;

use std::f32::consts::PI;

/// Angle between two directions that shadows can have. Each new one means that every
/// shadow map has to be drawn again.
const SHADOW_STEP: f32 = 0.2 * PI / 180.0;
/// How far the path of the sun leans to the side.
const TILT: f32 = 32.0 * PI / 180.0;
/// Speed at which the sky approaches what the engine says, per second.
const CATCH_UP: f32 = 2.0;
/// The clocks may differ by this many hours in either direction. Beyond that, the time
/// was skipped, which always goes forward.
const DRIFT: f32 = 0.2;

#[derive(Clone, Debug, Default, Deserialize)]
pub struct Message {
    pub hour: f32,
    pub hours_per_second: f32,
    /// Name of the weather that the player chose, or "changing".
    pub weather: String,
    pub clouds: f32,
}

/// What the light and the air look like. Colors may be brighter than white.
#[derive(Clone, Copy)]
pub struct Mood {
    /// Direction from the land to the light. It moves in small steps.
    pub toward: Vec3,
    /// Where the sun or the moon is seen.
    pub body: Vec3,
    pub sun: Vec3,
    /// Light that comes from the whole sky.
    pub sky: Vec3,
    /// What the ground throws back at things above it.
    pub ground: Vec3,
    /// What reaches even places without any sky.
    pub dark: Vec3,
    pub horizon: Vec3,
    pub zenith: Vec3,
    /// Share of the sky behind clouds.
    pub clouds: f32,
    pub stars: f32,
    /// 1 while the light comes from the moon, otherwise 0.
    pub moon: f32,
    pub exposure: f32,
    pub saturation: f32,
}

#[derive(Default)]
pub struct Sky {
    goal: Option<Message>,
    hour: f32,
    clouds: f32,
}

impl Sky {
    pub fn receive(&mut self, message: Message) {
        if self.goal.is_none() {
            self.hour = message.hour;
            self.clouds = message.clouds;
        }
        self.goal = Some(message);
    }

    pub fn advance(&mut self, seconds: f32) {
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
        self.hour = (self.hour + passed + behind * share).rem_euclid(24.0);
        self.clouds += (goal.clouds - self.clouds) * share;
    }

    /// The time and the name of the weather, once the engine has sent them.
    pub fn shown(&self) -> Option<(f32, &str)> {
        self.goal
            .as_ref()
            .map(|goal| (goal.hour, goal.weather.as_str()))
    }

    pub fn mood(&self) -> Mood {
        if self.goal.is_none() {
            return mood(10.0, 0.3);
        }
        mood(self.hour, self.clouds)
    }
}

/// Rises smoothly from 0 to 1 between two values.
fn ramp(from: f32, to: f32, x: f32) -> f32 {
    let x = ((x - from) / (to - from)).clamp(0.0, 1.0);
    x * x * (3.0 - 2.0 * x)
}

fn sun_at(angle: f32) -> Vec3 {
    let (up, along) = angle.sin_cos();
    Vec3::new(along, up * TILT.cos(), up * TILT.sin())
}

fn grey(color: Vec3) -> Vec3 {
    Vec3::splat(color.dot(Vec3::new(0.25, 0.6, 0.15)))
}

pub fn mood(hour: f32, clouds: f32) -> Mood {
    let angle = (hour - 6.0) / 12.0 * PI;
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
        Vec3::new(2.5, 1.05, 0.36).lerp(Vec3::new(2.25, 1.90, 1.42), ramp(0.05, 0.5, height))
            * ramp(-0.03, 0.10, height)
    };
    // Thick clouds hide the sun and take the color out of the sky.
    let covered = ramp(0.55, 1.0, clouds);
    let dull = |color: Vec3, tint: [f32; 3]| color.lerp(grey(color) * Vec3::from(tint), covered);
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
        toward: if moon { -stepped } else { stepped },
        body,
        sun: direct * (1.0 - 0.7 * covered),
        sky: dull(sky, [0.80, 0.86, 0.92]),
        ground: dull(ground, [0.72, 0.74, 0.74]),
        dark: Vec3::new(0.022, 0.026, 0.042).lerp(Vec3::new(0.150, 0.155, 0.175), day),
        horizon: dull(horizon, [0.62, 0.68, 0.74]),
        zenith: dull(zenith, [0.70, 0.80, 0.92]),
        clouds,
        stars: night * (1.0 - covered),
        moon: f32::from(u8::from(moon)),
        exposure: 0.64 * 3f32.powf(night),
        saturation: 1.0 - 0.38 * night - 0.12 * covered,
    }
}

#[cfg(test)]
#[path = "sky_tests.rs"]
mod tests;
