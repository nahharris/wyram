//! What the client tells the engine.
use serde::Serialize;

/// Counts the presses of keys that act once per press, until the character is teleported. Every
/// packet carries the counts, so a press between two packets or steps isn't lost.
#[derive(Default)]
pub struct Presses {
    pub jump: u64,
    pub roll: u64,
    pub flight: u64,
    pub hook: u64,
    /// Where the player looked at the last press of the hook, as yaw and pitch.
    pub hook_look: [f32; 2],
    pub punch: u64,
    pub kick: u64,
}

#[derive(Clone, Copy, PartialEq, Serialize)]
pub struct Intent {
    pub forward: f32,
    pub right: f32,
    pub yaw: f32,
    pub pitch: f32,
    pub running: bool,
    pub jump: bool,
    pub jump_request: u64,
    pub roll_request: u64,
    pub flight_request: u64,
    pub hook_request: u64,
    pub hook_yaw: f32,
    pub hook_pitch: f32,
    /// Whether the key of the hook is still held.
    pub hook: bool,
    /// Pulls the player to the hook for as long as it is held.
    pub reeling: bool,
    pub sneaking: bool,
    pub crawling: bool,
    pub rolling: bool,
    pub punch_request: u64,
    pub punching: bool,
    /// A kick charges while this is held and lands when it ends.
    pub kick_request: u64,
    pub kicking: bool,
    pub left_handed: bool,
    /// The number of the selected weapon.
    pub weapon: Option<u16>,
    pub cancel_actions: bool,
}

#[derive(Serialize)]
#[serde(tag = "type", rename_all = "snake_case")]
pub enum ClientPacket {
    Capabilities {
        chunk_protocol: u8,
        forget_protocol: u8,
        distant_protocol: u8,
    },
    /// How far the player wants to see: chunks in full detail, then rings beyond.
    View {
        near: i32,
        rings: u8,
        #[serde(skip_serializing_if = "Option::is_none")]
        detail: Option<i32>,
    },
    /// Lets hours pass at once.
    PassTime {
        hours: f32,
    },
    SetWeather {
        weather: &'static str,
    },
    SetPlayMode {
        mode: &'static str,
    },
    Input {
        sequence: u64,
        epoch: u64,
        #[cfg(diagnostics)]
        #[serde(skip_serializing_if = "Option::is_none")]
        jump_frame: Option<[u64; 3]>,
        #[serde(flatten)]
        intent: Intent,
    },
    UseHand {
        epoch: u64,
        held: Option<u16>,
        yaw: f32,
        pitch: f32,
    },
    Edit {
        x: i32,
        y: i32,
        z: i32,
        id: u16,
    },
    /// What became of a request to play.
    #[cfg(diagnostics)]
    Play(crate::play_session::Report),
}
