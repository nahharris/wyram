//! Page lifetime adapter for the same Game and Graphics as the Windows client.
use std::cell::{Cell, OnceCell, RefCell};
use std::sync::Arc;

use js_sys::{Function, Promise, Uint8Array};
use wasm_bindgen::prelude::*;
use web_sys::HtmlCanvasElement;
use winit::event_loop::{ActiveEventLoop, EventLoop, EventLoopProxy};
use winit::keyboard::KeyCode;
use winit::platform::web::{EventLoopExtWebSys, WindowAttributesExtWebSys};
use winit::window::Window;
use wyram_web_inbox::{Inbox, Lease};

use crate::{
    ClientPacket, Game, Graphics, Instant, ReceivedPacket, Screen, ServerPacket, Settings, Target,
    decode_packet, overlay,
};

pub mod jobs;

thread_local! {
    static ERROR: OnceCell<Function> = const { OnceCell::new() };
    static FAILED: Cell<bool> = const { Cell::new(false) };
    static INBOX: RefCell<Inbox<ReceivedPacket>> = RefCell::default();
    static PROXY: OnceCell<EventLoopProxy<UserEvent>> = const { OnceCell::new() };
    /// The WebGPU device from the moment it exists, for whoever ends the session.
    static DEVICE: RefCell<Lease<wgpu::Device>> = const { RefCell::new(Lease::new()) };
    /// What the engine waits for while the page is behind, and how to end the wait.
    static BEHIND: RefCell<Option<(Promise, Function)>> = const { RefCell::new(None) };
}

/// The session is over, whether it failed or the page stopped it.
pub fn failed() -> bool {
    FAILED.get()
}

/// Whether this call ended the session. The workers and the WebGPU device go
/// at once. The event loop wakes, also in a hidden tab without frames, to
/// exit. Nothing here waits for it: it can exit before the device exists, and
/// after a panic in one of its handlers it never runs again.
fn end() -> bool {
    if FAILED.replace(true) {
        return false;
    }
    jobs::stop();
    unwatch();
    destroy(DEVICE.with_borrow_mut(Lease::end));
    post(UserEvent::Stop);
    true
}

/// A browser frees a device only when told to. Dropping the handle does
/// nothing. The lease is no longer borrowed here, so a callback that the
/// browser runs for the lost device can end the session again.
fn destroy(device: Option<wgpu::Device>) {
    if let Some(device) = device {
        device.destroy();
    }
}

/// End the session and show the reason on the page. Only the first one counts.
pub fn fail(reason: &str) {
    if end() {
        ERROR.with(|callback| {
            if let Some(callback) = callback.get() {
                let _ = callback.call1(&JsValue::NULL, &reason.into());
            }
        });
    }
}

/// The page ends the session, for example after an engine error or a startup
/// timeout. It can call this at any time and any number of times, also
/// before `start` and after a failure.
#[wasm_bindgen]
pub fn stop() {
    end();
}

fn post(event: UserEvent) {
    PROXY.with(|proxy| {
        if let Some(proxy) = proxy.get() {
            let _ = proxy.send_event(event);
        }
    });
}

/// Incoming packets can precede WebGPU initialization. Keep them ordered until
/// Game has a device for the catalog. Never wait for space or drop an edit.
///
/// Returns nothing while the page keeps up. Once too many packets wait for a
/// frame, it returns a promise that resolves when the page has caught up. The
/// engine sends at most a few more packets before that (`web/engine/window.js`).
#[wasm_bindgen]
pub fn receive(bytes: &[u8]) -> Option<Promise> {
    if !FAILED.get() {
        match admit(bytes) {
            Ok(true) => return Some(behind()),
            Ok(false) => {}
            Err(reason) => fail(&reason),
        }
    }
    None
}

/// Whether the engine has to wait for the page from this packet on.
fn admit(bytes: &[u8]) -> Result<bool, String> {
    let start = Instant::now();
    if bytes.len() > wyram_web_inbox::PACKET {
        return Err("The engine sent an oversized game packet.".into());
    }
    let Some(packet) = decode_packet(bytes) else {
        return Err("The browser client could not decode a game packet.".into());
    };
    if let ServerPacket::Hello { connecting, .. } = &packet {
        // The game refuses these shapes too, but it draws no frame before the
        // workers are ready, and they cannot start with them.
        if let Err(reason) = wyram_core::shape::Shapes::new(connecting.clone()) {
            return Err(format!(
                "The browser client could not read the shapes of connecting blocks. {reason}"
            ));
        }
        jobs::start(bytes)?;
    }
    let received = ReceivedPacket {
        packet,
        decode_cpu_ms: start.elapsed().as_secs_f64() * 1000.0,
        wire_bytes: bytes.len(),
        queued_at: Instant::now(),
    };
    let flow = INBOX.with_borrow_mut(|inbox| {
        // A hidden tab can go minutes without a redraw. Consecutive snapshots
        // contain the entire character set, and sky updates are complete too.
        inbox.push(received, bytes.len(), |last, new| {
            matches!(
                (&last.packet, &new.packet),
                (
                    ServerPacket::CharacterStates { .. },
                    ServerPacket::CharacterStates { .. }
                ) | (ServerPacket::Sky(_), ServerPacket::Sky(_))
            )
        })?;
        Ok((inbox.wants_drain(hidden()), inbox.holds()))
    });
    match flow {
        Ok((drain, holds)) => {
            if drain {
                post(UserEvent::Drain);
            }
            Ok(holds)
        }
        // The engine waits long before this, so only a broken engine gets here.
        Err(wyram_web_inbox::Full) => {
            Err("The browser could not keep up with the world stream.".into())
        }
    }
}

/// One promise for every packet that arrives while the page is behind.
fn behind() -> Promise {
    BEHIND.with_borrow_mut(|behind| {
        let (promise, _) = behind.get_or_insert_with(|| {
            let mut resume = None;
            let promise = Promise::new(&mut |resolve, _| resume = Some(resolve));
            (
                promise,
                resume.expect("a promise runs its executor at once"),
            )
        });
        promise.clone()
    })
}

pub fn next_packet() -> Option<ReceivedPacket> {
    let (packet, resumes) = INBOX.with_borrow_mut(|inbox| (inbox.pop(), inbox.resumes()));
    if resumes && let Some((_, resume)) = BEHIND.take() {
        // The engine hears of it after this frame or drain, not within it.
        let _ = resume.call0(&JsValue::NULL);
    }
    packet
}

/// Nothing arrives while the engine waits for the page, so no packet asks for
/// the drain that a hidden page needs. Ask when the page hides and when the
/// renderer is ready.
fn drain_if_behind() {
    if INBOX.with_borrow_mut(|inbox| inbox.wants_drain(hidden())) {
        post(UserEvent::Drain);
    }
}

pub enum UserEvent {
    Initialized(Box<Result<Graphics, String>>),
    /// A hidden tab gets no frames. One of these at a time admits a batch.
    Drain,
    Pointer(bool),
    Blur,
    Stop,
}

pub struct Browser {
    canvas: HtmlCanvasElement,
    packet: Function,
    ready: Option<Function>,
    next: Option<Instant>,
}

impl Browser {
    pub fn playing(&self) -> bool {
        self.ready.is_none()
    }

    pub fn frame_due(&mut self, limit: Option<u16>) -> bool {
        // In particular, do not render a sky or send input every 100 ms
        // while the official engine is still starting.
        if !self.playing() && !jobs::ready() {
            return false;
        }
        let Some(limit) = limit else {
            self.next = None;
            return true;
        };
        let period = crate::Duration::from_secs(1) / u32::from(limit);
        let now = Instant::now();
        let due = self.next.unwrap_or(now);
        if due.saturating_duration_since(now) > crate::Duration::from_millis(1) {
            return false;
        }
        self.next = Some(if now > due + period { now } else { due } + period);
        true
    }

    pub fn ready(&mut self) {
        if let Some(ready) = self.ready.take()
            && !FAILED.get()
            && ready.call0(&JsValue::NULL).is_err()
        {
            fail("The page could not show the game.");
        }
    }
}

#[wasm_bindgen(module = "/page.js")]
extern "C" {
    fn watch(canvas: &HtmlCanvasElement, pointer: JsValue, blur: JsValue);
    fn unwatch();
    fn hidden() -> bool;
    fn capture(canvas: &HtmlCanvasElement, on: bool);
}

#[wasm_bindgen]
pub fn start(
    canvas: HtmlCanvasElement,
    on_packet: Function,
    on_error: Function,
    on_ready: Function,
) {
    if FAILED.get() {
        return;
    }
    if ERROR.with(|cell| cell.set(on_error)).is_err() {
        return fail("Wyram is already running on this page.");
    }
    std::panic::set_hook(Box::new(|info| {
        fail(&format!("Wyram could not continue. {info}"))
    }));
    let event_loop = match EventLoop::with_user_event().build() {
        Ok(event_loop) => event_loop,
        Err(error) => return fail(&format!("Could not start canvas input. {error}")),
    };
    PROXY.with(|proxy| {
        let _ = proxy.set(event_loop.create_proxy());
    });
    let pointer = event_loop.create_proxy();
    let blur = event_loop.create_proxy();
    watch(
        &canvas,
        Closure::<dyn Fn(bool)>::new(move |locked| {
            let _ = pointer.send_event(UserEvent::Pointer(locked));
        })
        .into_js_value(),
        Closure::<dyn Fn()>::new(move || {
            let _ = blur.send_event(UserEvent::Blur);
        })
        .into_js_value(),
    );
    let mut game = Game::new(Browser {
        canvas,
        packet: on_packet,
        ready: Some(on_ready),
        next: None,
    });
    game.install_settings(Settings::default());
    game.send_packet(ClientPacket::Capabilities {
        chunk_protocol: 2,
        forget_protocol: 1,
        distant_protocol: 1,
    });
    event_loop.spawn_app(game);
}

impl Game {
    pub fn send_packet(&mut self, packet: ClientPacket) {
        let bytes = serde_json::to_vec(&packet).expect("serializable client packet");
        if self
            .browser
            .packet
            .call1(&JsValue::NULL, &Uint8Array::from(bytes.as_slice()))
            .is_err()
        {
            fail("Could not deliver game input to the engine.");
        }
    }

    pub fn start_graphics(&mut self, event_loop: &ActiveEventLoop) {
        if self.window.is_some() {
            return;
        }
        let attributes = Window::default_attributes()
            .with_canvas(Some(self.browser.canvas.clone()))
            .with_prevent_default(true)
            .with_focusable(true);
        let window = match event_loop.create_window(attributes) {
            Ok(window) => Arc::new(window),
            Err(error) => return fail(&format!("Could not attach the game canvas. {error}")),
        };
        self.window = Some(window.clone());
        wasm_bindgen_futures::spawn_local(async move {
            post(UserEvent::Initialized(Box::new(graphics(window).await)));
        });
    }

    pub fn browser_event(&mut self, event_loop: &ActiveEventLoop, event: UserEvent) {
        if FAILED.get() {
            // Whoever ended the session has destroyed the device, and a
            // renderer that arrives now was built on a destroyed one. Let go
            // of what is left. The loop exits when this event returns.
            self.graphics = None;
            return;
        }
        match event {
            UserEvent::Stop => {}
            UserEvent::Drain => {
                let hidden = hidden();
                if INBOX.with_borrow_mut(|inbox| inbox.drain_arrived(hidden))
                    && self.graphics.is_some()
                {
                    // One batch within the frame budget, then back to the
                    // browser. Keep going while the backlog is high.
                    self.receive_packets();
                    if INBOX.with_borrow_mut(|inbox| inbox.wants_drain(hidden)) {
                        post(UserEvent::Drain);
                    }
                }
            }
            UserEvent::Initialized(result) => match *result {
                Ok(mut graphics) => {
                    let window = self.window.as_ref().unwrap();
                    let size = window.inner_size();
                    graphics.resize(size.width, size.height);
                    let largest = graphics.device.limits().max_texture_dimension_2d;
                    self.interface = Some(overlay::Input::new(window, largest as usize));
                    self.graphics = Some(graphics);
                    self.last_redraw = Instant::now();
                    window.request_redraw();
                    drain_if_behind();
                }
                Err(error) => {
                    fail(&format!("WebGPU initialization failed. {error}"));
                    event_loop.exit();
                }
            },
            UserEvent::Pointer(true) if self.hud.screen == Screen::Play => self.hud.captured = true,
            UserEvent::Pointer(true) => self.capture(false),
            UserEvent::Pointer(false) | UserEvent::Blur => {
                if self.hud.captured {
                    self.hud.screen = Screen::Menu;
                }
                self.capture(false);
                self.release_input();
                // Losing focus ends nothing. A page that is now hidden gets
                // no frames to admit what waits.
                drain_if_behind();
            }
        }
    }

    pub fn capture(&mut self, on: bool) {
        // A request can fail or arrive after Escape. Only pointerlockchange
        // confirms capture, so a failed request still leaves "Click to play".
        self.hud.captured = false;
        capture(&self.browser.canvas, on && self.browser.ready.is_none());
    }

    /// The key as the game knows it, or nothing if the page keeps it.
    pub fn browser_key(&self, code: KeyCode, repeat: bool) -> Option<KeyCode> {
        let code = game_key(code)?;
        (self.browser.ready.is_none()
            && (self.hud.screen != Screen::Play || self.hud.captured || code == KeyCode::Escape)
            && (!repeat || self.pressed.contains(&code)))
        .then_some(code)
    }
}

/// Browsers close the tab on Ctrl+W, switch tabs on Ctrl+1 to 9 and offer no
/// way to prevent either. Left Ctrl runs and zooms on Windows, where W and the
/// number keys are also held or pressed. In the browser Z does both instead
/// and Ctrl does nothing, so the game never asks for those chords.
const RUN: (KeyCode, &str) = (KeyCode::KeyZ, "Z");

fn game_key(code: KeyCode) -> Option<KeyCode> {
    match code {
        KeyCode::ControlLeft => None,
        code if code == RUN.0 => Some(KeyCode::ControlLeft),
        code => Some(code),
    }
}

/// A key's name on the controls screen.
pub fn key_name(name: &str) -> String {
    name.replace("Left Ctrl", RUN.1)
}

/// Nobody reads this: a session that has ended reports nothing more.
const ENDED: &str = "The session ended while WebGPU was starting.";

async fn graphics(window: Arc<Window>) -> Result<Graphics, String> {
    let instance = wgpu::Instance::default();
    let surface = instance
        .create_surface(window.clone())
        .map_err(|e| e.to_string())?;
    let adapter = instance
        .request_adapter(&wgpu::RequestAdapterOptions {
            compatible_surface: Some(&surface),
            ..Default::default()
        })
        .await
        .map_err(|e| format!("No compatible graphics adapter. {e}"))?;
    // The session can end during either wait. Ask for no device then.
    if FAILED.get() {
        return Err(ENDED.into());
    }
    let (device, queue) = adapter
        .request_device(&wgpu::DeviceDescriptor {
            label: Some("Wyram WebGPU device"),
            required_limits: wgpu::Limits {
                max_texture_array_layers: adapter.limits().max_texture_array_layers,
                ..wgpu::Limits::default()
            },
            ..Default::default()
        })
        .await
        .map_err(|e| e.to_string())?;
    // From here on `end` destroys the device, whether or not a renderer comes
    // of it. If the session has ended meanwhile, it comes back to go now.
    destroy(DEVICE.with_borrow_mut(|lease| lease.keep(device.clone())));
    if FAILED.get() {
        return Err(ENDED.into());
    }
    device.on_uncaptured_error(Arc::new(|e| fail(&format!("WebGPU error. {e}"))));
    device.set_device_lost_callback(|_, reason| fail(&format!("Lost the WebGPU device. {reason}")));
    let size = window.inner_size();
    let config = surface
        .get_default_config(&adapter, size.width.max(1), size.height.max(1))
        .ok_or("The browser cannot display a WebGPU canvas.")?;
    Graphics::build(Target::Window(surface), (device, queue), config, false)
}
