//! Page lifetime adapter for the same Game and Graphics as the Windows client.
use std::cell::{Cell, OnceCell, RefCell};
use std::collections::VecDeque;
use std::sync::Arc;

use js_sys::{Function, Uint8Array};
use wasm_bindgen::prelude::*;
use web_sys::HtmlCanvasElement;
use winit::event_loop::{ActiveEventLoop, EventLoop, EventLoopProxy};
use winit::keyboard::KeyCode;
use winit::platform::web::{EventLoopExtWebSys, WindowAttributesExtWebSys};
use winit::window::Window;

use crate::{
    ClientPacket, Game, Graphics, Instant, ReceivedPacket, Screen, ServerPacket, Settings, Target,
    decode_packet, overlay,
};

pub mod jobs;

thread_local! {
    static ERROR: OnceCell<Function> = const { OnceCell::new() };
    static FAILED: Cell<bool> = const { Cell::new(false) };
    static INBOX: RefCell<Inbox> = RefCell::default();
    static PROXY: OnceCell<EventLoopProxy<UserEvent>> = const { OnceCell::new() };
}

pub fn failed() -> bool {
    FAILED.get()
}

fn fail(reason: &str) {
    if !FAILED.replace(true) {
        jobs::stop();
        ERROR.with(|callback| {
            if let Some(callback) = callback.get() {
                let _ = callback.call1(&JsValue::NULL, &reason.into());
            }
        });
    }
}

#[derive(Default)]
struct Inbox {
    packets: VecDeque<ReceivedPacket>,
    bytes: usize,
}

/// Incoming packets can precede WebGPU initialization. Keep them ordered until
/// Game has a device for the catalog. Never wait for space or drop an edit.
#[wasm_bindgen]
pub fn receive(bytes: &[u8]) {
    if FAILED.get() {
        return;
    }
    let start = Instant::now();
    if bytes.len() > 4 * 1024 * 1024 {
        return fail("The engine sent an oversized game packet.");
    }
    let Some(packet) = decode_packet(bytes) else {
        return fail("The browser client could not decode a game packet.");
    };
    if matches!(packet, ServerPacket::Hello { .. })
        && let Err(reason) = jobs::start(bytes)
    {
        return fail(reason);
    }
    let queued = INBOX.with_borrow_mut(|queue| {
        // A hidden tab can go minutes without a redraw. Consecutive snapshots
        // contain the entire character set, and sky updates are complete too.
        if let Some(last) = queue.packets.back()
            && matches!(
                (&last.packet, &packet),
                (
                    ServerPacket::CharacterStates { .. },
                    ServerPacket::CharacterStates { .. }
                ) | (ServerPacket::Sky(_), ServerPacket::Sky(_))
            )
        {
            queue.bytes -= last.wire_bytes;
            queue.packets.pop_back();
        }
        if queue.packets.len() >= 2048 || queue.bytes + bytes.len() > 64 * 1024 * 1024 {
            return None;
        }
        queue.bytes += bytes.len();
        queue.packets.push_back(ReceivedPacket {
            packet,
            decode_cpu_ms: start.elapsed().as_secs_f64() * 1000.0,
            wire_bytes: bytes.len(),
            queued_at: Instant::now(),
        });
        Some(queue.packets.len())
    });
    let Some(queued) = queued else {
        return fail("The browser could not keep up with the world stream.");
    };
    // Hidden tabs may stop animation frames altogether. At the high-water
    // mark drain a batch on the event loop without drawing or waiting.
    if queued >= 64 {
        PROXY.with(|proxy| {
            if let Some(proxy) = proxy.get() {
                let _ = proxy.send_event(UserEvent::Drain);
            }
        });
    }
}

pub fn next_packet() -> Option<ReceivedPacket> {
    INBOX.with_borrow_mut(|queue| {
        let packet = queue.packets.pop_front()?;
        queue.bytes -= packet.wire_bytes;
        Some(packet)
    })
}

pub enum UserEvent {
    Initialized(Box<Result<Graphics, String>>),
    Drain,
    Pointer(bool),
    Blur,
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
    fn capture(canvas: &HtmlCanvasElement, on: bool);
}

#[wasm_bindgen]
pub fn start(
    canvas: HtmlCanvasElement,
    on_packet: Function,
    on_error: Function,
    on_ready: Function,
) {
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
            let result = graphics(window).await;
            PROXY.with(|proxy| {
                let _ = proxy
                    .get()
                    .unwrap()
                    .send_event(UserEvent::Initialized(Box::new(result)));
            });
        });
    }

    pub fn browser_event(&mut self, event_loop: &ActiveEventLoop, event: UserEvent) {
        match event {
            UserEvent::Drain => {
                if self.graphics.is_some() {
                    self.receive_packets();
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
            }
        }
    }

    pub fn capture(&mut self, on: bool) {
        // A request can fail or arrive after Escape. Only pointerlockchange
        // confirms capture, so a failed request still leaves "Click to play".
        self.hud.captured = false;
        capture(&self.browser.canvas, on && self.browser.ready.is_none());
    }

    pub fn browser_key(&self, code: KeyCode, repeat: bool) -> bool {
        self.browser.ready.is_none()
            && (self.hud.screen != Screen::Play || self.hud.captured || code == KeyCode::Escape)
            && (!repeat || self.pressed.contains(&code))
    }
}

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
    device.on_uncaptured_error(Arc::new(|e| fail(&format!("WebGPU error. {e}"))));
    device.set_device_lost_callback(|_, reason| fail(&format!("Lost the WebGPU device. {reason}")));
    let size = window.inner_size();
    let config = surface
        .get_default_config(&adapter, size.width.max(1), size.height.max(1))
        .ok_or("The browser cannot display a WebGPU canvas.")?;
    Graphics::build(Target::Window(surface), (device, queue), config, false)
}
