use crate::world::VoxelWorld;
use glam::Vec3;
use serde::Deserialize;
#[cfg(not(target_arch = "wasm32"))]
use std::time::Instant;
#[cfg(target_arch = "wasm32")]
use web_time::Instant;

#[derive(Debug, Deserialize)]
pub struct Snapshot {
    pub id: String,
    #[serde(default = "default_model")]
    pub model: String,
    /// The name of the weapon that it holds.
    #[serde(default)]
    pub weapon: Option<String>,
    /// The names of what it wears in its gadget slots.
    #[serde(default)]
    pub worn: Vec<Option<String>>,
    #[serde(default)]
    pub mode: String,
    #[serde(default)]
    pub play_mode: String,
    #[serde(default)]
    pub health: Option<f32>,
    #[serde(default)]
    pub thirst: Option<f32>,
    #[serde(default)]
    pub breath: Option<f32>,
    #[serde(default)]
    pub hunger: Option<f32>,
    #[serde(default)]
    pub harm_sequence: u64,
    #[serde(default)]
    pub posture: String,
    #[serde(default)]
    pub grounded: bool,
    #[serde(default)]
    pub transition: String,
    pub x: f32,
    pub y: f32,
    pub z: f32,
    pub feet: [f32; 3],
    pub velocity: [f32; 3],
    pub radius: f32,
    pub height: f32,
    #[serde(default)]
    pub standing_height: Option<f32>,
    pub eye_height: f32,
    pub yaw: f32,
    pub pitch: f32,
    pub sequence: u64,
    #[cfg(diagnostics)]
    pub trace_jump: Option<u64>,
    pub epoch: u64,
    pub unavailable: bool,
    pub action: Option<Action>,
    #[serde(default)]
    pub pose: Option<ShownPose>,
    /// Where the body faces while it holds on to something. The look is free then.
    #[serde(default)]
    pub facing: Option<f32>,
    /// What abilities publish for presentation.
    #[serde(default)]
    pub shown: Vec<Shown>,
}

#[derive(Debug, Deserialize)]
pub struct Shown {
    pub kind: String,
    pub data: serde_json::Value,
}

/// How far a creature has drawn a bow or an arm, as `Wyram.Ability.Draw` shows it.
#[derive(Clone, Copy, Debug, Deserialize)]
pub struct Draw {
    pub part: f32,
    /// The weapon itself flew, and the hand is empty.
    #[serde(default)]
    pub away: bool,
    /// The other hand is at the string.
    #[serde(default)]
    pub pulls: bool,
}

/// The pose from a plugin that the engine asks for.
#[derive(Debug, Deserialize)]
pub struct ShownPose {
    pub id: String,
    /// Seconds since it began.
    pub elapsed: f32,
    /// How long it is shown, if that is known.
    pub seconds: Option<f32>,
    /// How much of it is done, if something else than time decides that.
    #[serde(default)]
    pub part: Option<f32>,
}

#[derive(Debug, Deserialize)]
pub struct Action {
    pub kind: String,
    pub target: Option<[f32; 3]>,
    #[serde(default)]
    pub elapsed: f32,
    #[serde(default)]
    pub duration: f32,
    #[serde(default)]
    pub local_direction: String,
}

impl Snapshot {
    pub fn draw(&self) -> Option<Draw> {
        let shown = self.shown.iter().find(|shown| shown.kind == "draw")?;
        Draw::deserialize(&shown.data).ok()
    }
    /// Where the body faces.
    pub fn heading(&self) -> f32 {
        self.facing.unwrap_or(self.yaw)
    }
    /// How far the body gets in this time. It never passes the place where its action ends.
    fn approved_delta(&self, seconds: f32) -> Vec3 {
        let delta = Vec3::from_array(self.velocity) * seconds;
        let Some(target) = self.action.as_ref().and_then(|action| action.target) else {
            return delta;
        };
        let remaining = Vec3::from_array(target) - Vec3::from_array(self.feet);
        delta.clamp(remaining.min(Vec3::ZERO), remaining.max(Vec3::ZERO))
    }
}
fn default_model() -> String {
    "default".into()
}

pub struct Replica {
    pub state: Option<Snapshot>,
    received_at: Instant,
    #[cfg(diagnostics)]
    frame: u64,
    #[cfg(diagnostics)]
    first_present: Option<[u64; 3]>,
}
impl Default for Replica {
    fn default() -> Self {
        Self {
            state: None,
            received_at: Instant::now(),
            #[cfg(diagnostics)]
            frame: 0,
            #[cfg(diagnostics)]
            first_present: None,
        }
    }
}
impl Replica {
    pub fn accept(&mut self, snapshot: Snapshot) -> bool {
        if self.state.as_ref().is_some_and(|old| {
            snapshot.epoch < old.epoch
                || (snapshot.epoch == old.epoch && snapshot.sequence <= old.sequence)
        }) {
            return false;
        }
        #[cfg(diagnostics)]
        if self.epoch() != snapshot.epoch || snapshot.trace_jump.is_none() {
            self.first_present = None;
        }
        self.state = Some(snapshot);
        self.received_at = Instant::now();
        true
    }
    pub fn age(&self) -> f32 {
        self.received_at.elapsed().as_secs_f32()
    }

    // Retain the first presentation until the engine clears the marker.
    // Regular input packets carry the receipt even if the writer coalesces them.
    #[cfg(diagnostics)]
    pub fn presented(&mut self) {
        self.frame += 1;
        if let Some(state) = &self.state
            && let Some(id) = state.trace_jump
            && self.first_present.is_none_or(|receipt| receipt[0] != id)
        {
            self.first_present = Some([id, state.sequence, self.frame]);
        }
    }

    #[cfg(diagnostics)]
    pub fn jump_frame(&self) -> Option<[u64; 3]> {
        self.first_present
    }
    pub fn epoch(&self) -> u64 {
        self.state.as_ref().map_or(0, |state| state.epoch)
    }
    /// The block that holds the feet of a player who looks from `eye`.
    pub fn standing_in(&self, eye: Vec3) -> Option<[i32; 3]> {
        let state = self.state.as_ref()?;
        // Feet on the ground may lie a hair below it.
        let feet = eye - Vec3::Y * (state.eye_height - 0.01);
        Some(feet.floor().as_ivec3().to_array())
    }
    pub fn sample(&self, world: &VoxelWorld) -> Vec3 {
        let Some(state) = &self.state else {
            return Vec3::new(0.5, 73.0, 0.5);
        };
        let eye = Vec3::new(state.x, state.y, state.z);
        if state.unavailable {
            return eye;
        }
        // Predict only a short interval of approved velocity; actions stay in Elixir.
        let seconds = self.received_at.elapsed().as_secs_f32().min(0.04);
        world
            .predict_body(
                state.feet,
                state.approved_delta(seconds),
                state.radius,
                state.height,
                state.eye_height,
            )
            .unwrap_or(eye)
    }
}

#[cfg(test)]
#[path = "replica_tests.rs"]
mod tests;
