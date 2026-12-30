//! What the client tells the engine.
use serde::Serialize;
use serde::ser::SerializeMap;

/// Counts the presses of keys that act once per press, until the character is teleported. Every
/// packet carries the counts, so a press between two packets or steps isn't lost.
#[derive(Default)]
pub struct Presses {
    pub jump: u64,
    pub roll: u64,
    pub flight: u64,
    pub gadgets: [Press; 3],
    pub punch: u64,
    pub kick: u64,
}

/// The presses of the key of one gadget slot.
#[derive(Clone, Copy, Default, PartialEq, Debug)]
pub struct Press {
    pub count: u64,
    /// Where the player looked at the last one, as yaw and pitch.
    pub look: [f32; 2],
}

/// What the engine learns about a gadget slot.
#[derive(Clone, Copy, Default, PartialEq, Debug)]
pub struct Slot {
    pub press: Press,
    pub held: bool,
}

/// Three slots side by side, as `gadget_1`, `gadget_1_request` and so on.
#[derive(Clone, Copy, Default, PartialEq, Debug)]
pub struct Slots(pub [Slot; 3]);

impl Serialize for Slots {
    fn serialize<S: serde::Serializer>(&self, serializer: S) -> Result<S::Ok, S::Error> {
        const NAMES: [[&str; 4]; 3] = [
            [
                "gadget_1",
                "gadget_1_request",
                "gadget_1_yaw",
                "gadget_1_pitch",
            ],
            [
                "gadget_2",
                "gadget_2_request",
                "gadget_2_yaw",
                "gadget_2_pitch",
            ],
            [
                "gadget_3",
                "gadget_3_request",
                "gadget_3_yaw",
                "gadget_3_pitch",
            ],
        ];
        let mut map = serializer.serialize_map(None)?;
        for (slot, [held, request, yaw, pitch]) in self.0.iter().zip(NAMES) {
            map.serialize_entry(held, &slot.held)?;
            map.serialize_entry(request, &slot.press.count)?;
            map.serialize_entry(yaw, &slot.press.look[0])?;
            map.serialize_entry(pitch, &slot.press.look[1])?;
        }
        map.end()
    }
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
    #[serde(flatten)]
    pub gadgets: Slots,
    pub sneaking: bool,
    pub crawling: bool,
    pub rolling: bool,
    pub punch_request: u64,
    pub punching: bool,
    /// A kick charges while this is held and lands when it ends.
    pub kick_request: u64,
    pub kicking: bool,
    pub left_handed: bool,
    /// The selected slot of the hotbar. The engine knows what lies there.
    pub slot: u8,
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
        /// The selected slot at the click.
        slot: u8,
        yaw: f32,
        pitch: f32,
    },
    Edit {
        x: i32,
        y: i32,
        z: i32,
        /// The slot of the hotbar to place from, or none to break the block.
        slot: Option<u8>,
    },
    /// Fills a slot with an item, or empties it. Only in Creative.
    Take {
        item: Option<u16>,
        slot: usize,
        amount: Option<u16>,
    },
    /// Moves what lies in a slot to another one.
    Move {
        from: usize,
        to: usize,
        amount: Option<u16>,
    },
    /// What became of a request to play.
    #[cfg(diagnostics)]
    Play(crate::play_session::Report),
}
