//! Plays the requests of an agent through the same functions as the keyboard and the mouse.
use std::collections::VecDeque;
use std::path::PathBuf;
use std::time::Instant;

use serde::{Deserialize, Serialize};
use winit::event::MouseButton;
use winit::keyboard::KeyCode;

use crate::Game;
use crate::packet::ClientPacket;
use crate::play::{Control, Refusal};

/// How long a picture may wait for a frame, in milliseconds. A minimized window shows none.
const PATIENCE: u64 = 1_000;

#[derive(Debug, Deserialize)]
#[serde(tag = "command", rename_all = "snake_case")]
pub enum Command {
    Take,
    Start {
        turn: u64,
        steps: Vec<Step>,
        /// Where pictures go. Each adds its number and `.png`.
        pictures: PathBuf,
    },
    Leave {
        turn: u64,
    },
}

/// One line of a script, such as `{"press": "KeyW"}`, `{"wait": 250}` or `"picture"`.
#[derive(Debug, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Step {
    /// Milliseconds until the next step.
    Wait(u64),
    Press(String),
    Release(String),
    /// Yaw and pitch.
    Look([f32; 2]),
    /// Changes yaw and pitch by this much.
    Turn([f32; 2]),
    /// Notches of the wheel.
    Scroll(f32),
    Picture,
}

enum Action {
    Press(KeyCode),
    Release(KeyCode),
    PressButton(MouseButton),
    ReleaseButton(MouseButton),
    Look([f32; 2]),
    Turn([f32; 2]),
    Scroll(f32),
    Picture,
}

/// What the engine hears of a request. `input` is the last input sent before the report.
#[derive(Serialize)]
pub struct Report {
    request: u64,
    outcome: &'static str,
    input: u64,
    #[serde(skip_serializing_if = "Option::is_none")]
    turn: Option<u64>,
    #[serde(skip_serializing_if = "Option::is_none")]
    reason: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    picture: Option<Shown>,
}

/// What a picture shows.
#[derive(Serialize)]
struct Shown {
    path: PathBuf,
    size: [u32; 2],
    /// Counts the frames that this client drew.
    frame: u64,
    /// The newest snapshot of the engine at that frame.
    snapshot: u64,
    epoch: u64,
    position: [f32; 3],
    look: [f32; 2],
}

struct Pending {
    path: PathBuf,
    since: u64,
}

pub struct Session {
    clock: Instant,
    control: Control<Action>,
    pictures: PathBuf,
    taken: usize,
    pending: Option<Pending>,
    frame: u64,
}

impl Default for Session {
    fn default() -> Self {
        Self {
            clock: Instant::now(),
            control: Control::default(),
            pictures: PathBuf::new(),
            taken: 0,
            pending: None,
            frame: 0,
        }
    }
}

impl Session {
    fn now(&self) -> u64 {
        self.clock.elapsed().as_millis() as u64
    }

    pub fn held(&self) -> bool {
        self.control.held()
    }

    /// Whether this frame should be read back.
    pub fn wants_picture(&self) -> bool {
        self.pending.is_some()
    }
}

/// The keys and buttons that the game uses, under the names of `winit`.
fn key(name: &str) -> Option<KeyCode> {
    use KeyCode::*;
    let keys = [
        KeyW,
        KeyA,
        KeyS,
        KeyD,
        KeyQ,
        KeyE,
        KeyR,
        KeyF,
        KeyV,
        KeyC,
        KeyB,
        KeyX,
        KeyZ,
        KeyM,
        Space,
        ShiftLeft,
        ControlLeft,
        Escape,
        F1,
        F3,
        F5,
        Digit1,
        Digit2,
        Digit3,
        Digit4,
        Digit5,
        Digit6,
        Digit7,
        Digit8,
        Digit9,
    ];
    keys.into_iter().find(|key| format!("{key:?}") == name)
}

fn button(name: &str) -> Option<MouseButton> {
    match name {
        "MouseLeft" => Some(MouseButton::Left),
        "MouseMiddle" => Some(MouseButton::Middle),
        "MouseRight" => Some(MouseButton::Right),
        _ => None,
    }
}

/// Gives every step its time. Fails as a whole, so that no part of a script with a mistake runs.
fn plan(steps: Vec<Step>) -> Result<(VecDeque<(u64, Action)>, u64), String> {
    let mut at = 0u64;
    let mut actions = VecDeque::new();
    let finite = |values: &[f32]| values.iter().all(|value| value.is_finite());
    for step in steps {
        let action = match step {
            Step::Wait(time) => {
                at = at.saturating_add(time);
                continue;
            }
            Step::Press(name) => match (key(&name), button(&name)) {
                (Some(key), _) => Action::Press(key),
                (_, Some(button)) => Action::PressButton(button),
                _ => return Err(format!("unknown key {name}")),
            },
            Step::Release(name) => match (key(&name), button(&name)) {
                (Some(key), _) => Action::Release(key),
                (_, Some(button)) => Action::ReleaseButton(button),
                _ => return Err(format!("unknown key {name}")),
            },
            Step::Look(look) if finite(&look) => Action::Look(look),
            Step::Turn(turn) if finite(&turn) => Action::Turn(turn),
            Step::Scroll(notches) if notches.is_finite() => Action::Scroll(notches),
            Step::Look(_) | Step::Turn(_) | Step::Scroll(_) => {
                return Err("a number is not finite".into());
            }
            Step::Picture => Action::Picture,
        };
        actions.push_back((at, action));
    }
    Ok((actions, at))
}

fn reason(refusal: Refusal) -> String {
    match refusal {
        Refusal::PersonPlays => "person_plays",
        Refusal::OldTurn => "old_turn",
        Refusal::Busy => "busy",
        Refusal::BadScript => "bad_script",
    }
    .into()
}

impl Game {
    fn report(
        &mut self,
        request: u64,
        outcome: &'static str,
        turn: Option<u64>,
        reason: Option<String>,
        picture: Option<Shown>,
    ) {
        let input = self.input_sequence;
        self.send_packet(ClientPacket::Play(Report {
            request,
            outcome,
            input,
            turn,
            reason,
            picture,
        }));
    }

    /// Answers a request of an agent.
    pub(crate) fn play(&mut self, request: u64, command: serde_json::Value) {
        let command = match serde_json::from_value(command) {
            Ok(command) => command,
            Err(error) => {
                let reason = format!("invalid_request: {error}");
                return self.report(request, "refused", None, Some(reason), None);
            }
        };
        let now = self.play.now();
        let answer = match command {
            Command::Take => {
                let taken = self.play.control.take(now).map_err(reason);
                if taken.is_ok() {
                    self.release_input();
                    self.capture(false);
                    self.show_controller();
                }
                taken.map(|turn| ("taken", Some(turn)))
            }
            Command::Start {
                turn,
                steps,
                pictures,
            } => plan(steps).and_then(|(actions, end)| {
                self.play
                    .control
                    .start(turn, request, now, actions, end)
                    .map_err(reason)?;
                self.play.pictures = pictures;
                self.play.taken = 0;
                Ok(("started", Some(turn)))
            }),
            Command::Leave { turn } => {
                let script = self.play.control.script();
                if self.play.control.leave(turn) {
                    self.stop(script, "left");
                    Ok(("left", None))
                } else {
                    Err(reason(Refusal::OldTurn))
                }
            }
        };
        match answer {
            Ok((outcome, turn)) => self.report(request, outcome, turn, None, None),
            Err(reason) => self.report(request, "refused", None, Some(reason), None),
        }
    }

    /// Lets go of everything after a turn ended.
    fn stop(&mut self, script: Option<u64>, reason: &str) {
        self.play.pending = None;
        self.release_input();
        self.show_controller();
        if let Some(script) = script {
            self.report(script, "interrupted", None, Some(reason.into()), None);
        }
    }

    fn show_controller(&mut self) {
        self.hud.agent = self.play.held();
        if let Some(window) = &self.window {
            window.set_title(if self.play.held() {
                "Wyram (an agent plays, press any key to take over)"
            } else {
                "Wyram"
            });
        }
    }

    /// A person touched the controls. Call this before the touch does anything else.
    pub(crate) fn touched(&mut self) {
        let now = self.play.now();
        if let Some(script) = self.play.control.touch(now) {
            self.stop(script, "person_plays");
        }
    }

    /// Does what is due in the script that runs.
    pub(crate) fn play_script(&mut self) {
        let now = self.play.now();
        let late = |pending: &Pending| now.saturating_sub(pending.since) > PATIENCE;
        if self.play.pending.as_ref().is_some_and(late) {
            self.pictured(Err("no frame was shown".into()));
        }
        // A picture shows the frame of its step, so later steps wait for it.
        while self.play.pending.is_none()
            && let Some(action) = self.play.control.next(now)
        {
            match action {
                Action::Press(key) => self.press_key(key, false),
                Action::Release(key) => self.release_key(key),
                Action::PressButton(button) => self.press_button(button),
                Action::ReleaseButton(button) => self.release_button(button),
                Action::Look([yaw, pitch]) => self.look_at(yaw, pitch),
                Action::Turn([yaw, pitch]) => self.look_at(self.yaw + yaw, self.pitch + pitch),
                Action::Scroll(notches) => self.scroll(notches),
                Action::Picture => {
                    self.play.taken += 1;
                    let mut path = self.play.pictures.clone().into_os_string();
                    path.push(format!("-{}.png", self.play.taken));
                    self.play.pending = Some(Pending {
                        path: path.into(),
                        since: now,
                    });
                }
            }
        }
        if self.play.pending.is_none()
            && let Some(script) = self.play.control.finish(now)
        {
            self.release_input();
            self.report(script, "finished", None, None, None);
        }
    }

    /// Saves the frame that was just drawn if a script asked for it.
    pub(crate) fn frame_drawn(&mut self) {
        self.play.frame += 1;
        let Some(graphics) = &mut self.graphics else {
            return;
        };
        let Some(readback) = graphics.readback.take() else {
            return;
        };
        if let Some(pending) = &self.play.pending {
            let saved = readback.and_then(|frame| frame.save(&graphics.device, &pending.path));
            self.pictured(saved);
        }
    }

    fn pictured(&mut self, saved: Result<[u32; 2], String>) {
        let (Some(pending), Some(script)) = (self.play.pending.take(), self.play.control.script())
        else {
            return;
        };
        match saved {
            Ok(size) => {
                let shown = Shown {
                    path: pending.path,
                    size,
                    frame: self.play.frame,
                    snapshot: self.replica.state.as_ref().map_or(0, |s| s.sequence),
                    epoch: self.replica.epoch(),
                    position: self.position.to_array(),
                    look: [self.yaw, self.pitch],
                };
                self.report(script, "picture", None, None, Some(shown));
            }
            Err(error) => self.report(script, "picture_failed", None, Some(error), None),
        }
    }
}

#[cfg(test)]
#[path = "play_session_tests.rs"]
mod tests;
