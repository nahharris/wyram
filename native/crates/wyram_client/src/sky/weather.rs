//! How strong each part of the weather is. The proofs in `verification/kani` read this very
//! file, so it needs only the heights of the clouds.
use super::clouds::{Heights, LAYERS, overhead};
use serde::Deserialize;

/// Every value lies between 0 and 1.
#[derive(Clone, Copy, Debug, Default, Deserialize)]
pub struct Weather {
    /// Share of the sky behind each layer of clouds, from the lowest to the highest.
    pub rain_clouds: f32,
    pub scattered: f32,
    pub veils: f32,
    pub rain: f32,
    /// Whether the rain comes with lightning.
    pub storm: f32,
    pub fog: f32,
}

impl Weather {
    pub fn approach(&mut self, goal: Self, share: f32) {
        for (value, goal) in [
            (&mut self.rain_clouds, goal.rain_clouds),
            (&mut self.scattered, goal.scattered),
            (&mut self.veils, goal.veils),
            (&mut self.rain, goal.rain),
            (&mut self.storm, goal.storm),
            (&mut self.fog, goal.fog),
        ] {
            *value += (goal - *value) * share;
        }
    }

    /// What is left of it for an eye at some height. Rain and its darkness stay below the
    /// clouds that they come from.
    pub fn seen_from(self, eye: f32, heights: Heights) -> Self {
        let slabs = heights.slabs();
        let [rain, scattered, veils]: [f32; LAYERS] =
            std::array::from_fn(|i| overhead(slabs[i], eye));
        Self {
            rain_clouds: self.rain_clouds * rain,
            scattered: self.scattered * scattered,
            veils: self.veils * veils,
            rain: self.rain * rain,
            ..self
        }
    }
}
