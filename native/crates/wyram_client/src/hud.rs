//! Everything drawn over the world: crosshair, hotbar, inventory and menus.
use egui::{Align2, Painter, Rect, Response, Sense, Ui, Vec2, vec2};
use winit::keyboard::KeyCode;

use crate::gadgets::{GADGET_KEYS, Gadgets};
use crate::hits::Label;
use crate::hotbar::{Hotbar, Item, SLOTS, Stack};
use crate::icon::Icon;
use crate::pixel;
use crate::rings;
use crate::settings::{self, Settings};

#[path = "inventory.rs"]
pub mod inventory;

#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub enum Screen {
    #[default]
    Play,
    Inventory,
    Map,
    Menu,
    Settings,
    Controls,
}

/// How an item shows in the inventory.
pub struct Entry {
    pub item: Item,
    /// Full name, such as `wyram:stone`.
    pub name: String,
    pub limit: u16,
    pub icon: Icon,
}

impl Entry {
    fn label(&self) -> String {
        let name = self.name.rsplit(':').next().unwrap_or(&self.name);
        let mut letters = name.replace('_', " ").chars().collect::<Vec<_>>();
        if let Some(first) = letters.first_mut() {
            *first = first.to_ascii_uppercase();
        }
        letters.into_iter().collect()
    }
}

/// What the player asks of the world in the menu.
#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Wish {
    /// Lets this many hours pass at once.
    Hours(f32),
    Weather(&'static str),
    PlayMode(&'static str),
}

/// What the player did in the inventory. The engine decides and answers with the slots, so nothing changes here
/// before.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Ask {
    /// Creative only. None for the item discards. None for the amount means a full stack.
    Take {
        item: Option<u16>,
        slot: usize,
        amount: Option<u16>,
    },
    /// A specified amount may merge but cannot swap. None moves the entire stack.
    Move {
        from: usize,
        to: usize,
        amount: Option<u16>,
    },
}

/// The engine numbers the slots of the hotbar first, then those of the pack, then those of the gadgets.
const PACK: usize = 27;
const FIRST_GADGET: usize = SLOTS + PACK;

/// The weather takes these turns in the menu.
const WEATHER: [&str; 6] = ["changing", "clear", "cloudy", "fog", "rain", "storm"];
const SKIP: f32 = 3.0;

/// Every key and mouse button with a short name. The controls screen shows them in this order.
const CONTROLS: &[(&str, &str)] = &[
    ("W A S D", "Move"),
    ("Mouse", "Look"),
    ("Space", "Jump"),
    ("Left Ctrl or W W", "Run"),
    ("Left Shift", "Sneak"),
    ("E", "Crawl"),
    ("Q", "Roll"),
    ("V", "Toggle flight"),
    ("Left Ctrl or W W", "Fly fast"),
    ("Space", "Fly up or rise"),
    ("Left Shift", "Down or dive"),
    ("Z X C", "Use gadget"),
    ("Tap its key", "Shoot hook"),
    ("Tap on rope", "Let go"),
    ("Hold on rope", "Reel in"),
    ("W A S D on rope", "Swing"),
    ("Space in swing", "Kick off"),
    ("Left Shift", "Let out rope"),
    ("Left click", "Strike or break"),
    ("Right click", "Use or place"),
    ("Hold right click", "Heavy strike"),
    ("B", "Inventory"),
    ("M", "Map"),
    ("1 to 9", "Hotbar slot"),
    ("Wheel", "Scroll slots"),
    ("Middle click", "Pick block"),
    ("F1", "Hide interface"),
    ("F3", "Diagnostics"),
    ("F5", "Camera"),
    ("Left Ctrl + Wheel", "Zoom"),
    ("Escape", "Menu"),
];

/// Something being dragged onto a slot.
#[derive(Clone, Copy)]
enum Drag {
    /// Pieces offered by the creative picker.
    Item(Stack),
    /// From the slot with this number.
    Slot(usize, Stack),
}

#[derive(Default)]
pub struct Hud {
    pub screen: Screen,
    pub settings: Settings,
    pub hotbar: Hotbar,
    pub gadgets: Gadgets,
    pub pack: [Option<Stack>; PACK],
    /// Whether the engine has told what lies in the slots.
    told: bool,
    /// What the engine doesn't know yet, in order.
    pub asks: Vec<Ask>,
    cursor: Option<Drag>,
    hovered_slot: Option<usize>,
    pub navigation: crate::navigation::Navigation,
    /// Every item of the game.
    pub items: Vec<Entry>,
    pub picker: inventory::Picker,
    /// The name of what is under the mouse in the inventory, and a second line.
    tip: std::cell::RefCell<Option<(String, String)>>,
    pub crosshair: bool,
    /// How much of a full draw a bow or an arm has.
    pub draw: Option<f32>,
    /// Where a hook would hold, from the middle of the window to the right and down, in halves of its
    /// height.
    pub landing: Option<[f32; 2]>,
    /// What creatures show about the last hit they took.
    pub hits: Vec<Label>,
    /// The block that the player stands in.
    pub position: Option<[i32; 3]>,
    /// Whether the mouse steers the view.
    pub captured: bool,
    /// Whether an agent steers it instead.
    pub agent: bool,
    pub quit: bool,
    /// Hour of the day and the name of the chosen weather.
    pub sky: Option<(f32, String)>,
    pub wish: Option<Wish>,
    pub survival: bool,
    health: Option<f32>,
    thirst: Option<f32>,
    hunger: Option<f32>,
    thirst_warning: Warning,
    pub breath: Option<f32>,
    breath_warning: Warning,
    hunger_warning: Warning,
    last_harm: u64,
    warning: Warning,
    /// What the engine has to tell the player, such as why a world did not open.
    pub notices: Vec<String>,
    /// Seconds of play since the notices came.
    noticed: f32,
    /// Whether nothing is drawn over the world while playing.
    hidden: bool,
    /// Fractional shortcut at the midpoint. Placement always uses hotbar.selected.
    midpoint: f32,
    /// Tenths of a second until the last slot disappears.
    carousel_time: f32,
    /// The same for the bar of the gadgets.
    gadget_time: f32,
    /// The carousel also opens on repeated input. Only a different selection earns a label.
    last_selection: (usize, Option<Item>),
    last_carousel: settings::Visibility,
    label_seconds: f32,
    /// The field choices persist, but each session starts with diagnostics closed.
    diagnostics: bool,
    fps: Fps,
}

/// Fade the icon, expand the bar, hold for three seconds, then reverse.
#[derive(Default)]
struct Warning {
    open: f32,
    hold: f32,
}

enum Vital {
    Health,
    Thirst,
    Hunger,
    Breath,
}

impl Warning {
    fn advance(&mut self, active: bool, dt: f32) {
        if active {
            self.open = (self.open + dt).min(0.3);
            self.hold = 3.;
            return;
        }
        let opening = dt.min(self.hold);
        self.hold -= opening;
        self.open = ((self.open + opening).min(0.3) - (dt - opening)).max(0.);
    }
}

/// Space between the interface and the window.
pub(crate) const EDGE: f32 = 6.0;
/// Space between a slot of a bar and its key, and how far its key moves what comes after it.
const KEY_GAP: f32 = 4.;
const KEY_WIDTH: f32 = 10.;
const CAROUSEL_WIDTH: f32 = EDGE + pixel::SLOT + KEY_WIDTH;
/// Inner width of the pause menu.
const MENU: f32 = 220.0;
/// Three HUD columns keep the panel within 360 points tall.
const SETTINGS_WIDTH: f32 = 420.0;
/// How long notices stay, in seconds of play.
const NOTICE_SECONDS: f32 = 15.0;

impl Hud {
    pub fn set_vitals(&mut self, snapshot: &crate::replica::Snapshot) {
        self.thirst = snapshot.thirst;
        self.hunger = snapshot.hunger;
        self.breath = snapshot.breath;
        self.set_health(
            snapshot.play_mode == "survival",
            snapshot.health,
            snapshot.harm_sequence,
        );
    }

    /// Keep the left hand clear of the carousel throughout a Dynamic reveal.
    pub fn hand_inset(&self) -> f32 {
        if self.settings.left_handed {
            CAROUSEL_WIDTH
        } else {
            0.
        }
    }

    fn set_health(&mut self, survival: bool, health: Option<f32>, harm: u64) {
        if self.survival && !survival {
            self.warning = Warning::default();
            self.thirst_warning = Warning::default();
            self.breath_warning = Warning::default();
            self.hunger_warning = Warning::default();
        } else if survival && harm != self.last_harm && harm != 0 {
            self.warning.hold = 3.3;
        }
        if self.survival != survival {
            self.cursor = None;
        }
        self.survival = survival;
        self.health = health;
        self.last_harm = harm;
    }

    pub fn new(settings: Settings) -> Self {
        Self {
            settings,
            ..Self::default()
        }
    }

    /// Takes the items of a new session. The engine tells what lies in the slots after that.
    pub fn set_items(&mut self, items: Vec<Entry>) {
        self.items = items;
        self.hotbar.slots = [None; SLOTS];
        self.gadgets.slots = [None; GADGET_KEYS.len()];
        self.pack = [None; PACK];
        self.told = false;
        self.cursor = None;
        self.asks.clear();
        self.last_selection = (self.hotbar.selected, None);
        self.last_carousel = self.settings.carousel;
        self.label_seconds = 0.;
    }

    /// Takes what lies in every slot: the number of its item and the amount. A bar shows itself when something
    /// changes in it.
    pub fn set_slots(&mut self, slots: &[Option<(u16, u16)>]) {
        let stack = |slot: usize| {
            let (number, amount) = (*slots.get(slot)?)?;
            let entry = self
                .items
                .iter()
                .find(|entry| entry.item.number == number)?;
            let item = entry.item;
            Some(Stack { item, amount })
        };
        let hotbar = std::array::from_fn(stack);
        let pack = std::array::from_fn(|i| stack(SLOTS + i));
        let gadgets: [_; GADGET_KEYS.len()] = std::array::from_fn(|i| stack(FIRST_GADGET + i));
        let changed = (0..gadgets.len()).rfind(|i| gadgets[*i] != self.gadgets.slots[*i]);
        if self.told {
            self.hotbar.triggered |= hotbar != self.hotbar.slots;
            if let Some(slot) = changed {
                self.gadgets.touch(slot);
            }
        }
        (self.hotbar.slots, self.pack, self.gadgets.slots) = (hotbar, pack, gadgets);
        if let Some(Drag::Slot(from, held)) = self.cursor
            && self
                .stack(from)
                .is_none_or(|source| source.item != held.item || source.amount < held.amount)
        {
            self.cursor = None;
        }
        if !std::mem::replace(&mut self.told, true) {
            self.last_selection = (self.hotbar.selected, self.hotbar.item());
        }
    }

    /// What lies in the slot with this number.
    fn stack(&self, slot: usize) -> Option<Stack> {
        let slots = self.hotbar.slots.iter().chain(&self.pack);
        *slots.chain(&self.gadgets.slots).nth(slot)?
    }

    /// Handles a key for the interface. Other keys belong to the game while playing.
    pub fn press(&mut self, key: KeyCode) {
        let before = self.screen;
        // Every other key writes in the search.
        let searching = !self.survival && self.picker.searches();
        if before == Screen::Inventory && searching && key != KeyCode::Escape {
            return;
        }
        if key == KeyCode::F1 && self.screen == Screen::Play {
            self.hidden = !self.hidden;
        }
        if key == KeyCode::F3 && self.screen == Screen::Play {
            self.diagnostics = !self.diagnostics;
        }
        const DIGITS: [KeyCode; SLOTS] = [
            KeyCode::Digit1,
            KeyCode::Digit2,
            KeyCode::Digit3,
            KeyCode::Digit4,
            KeyCode::Digit5,
            KeyCode::Digit6,
            KeyCode::Digit7,
            KeyCode::Digit8,
            KeyCode::Digit9,
        ];
        self.screen = match (key, self.screen) {
            (KeyCode::Escape, Screen::Play | Screen::Settings | Screen::Controls) => Screen::Menu,
            (KeyCode::Escape, _) | (KeyCode::KeyB, Screen::Inventory) => Screen::Play,
            (KeyCode::KeyM, Screen::Map) => Screen::Play,
            (KeyCode::KeyM, Screen::Play) => Screen::Map,
            (KeyCode::KeyB, Screen::Play) => Screen::Inventory,
            (_, screen) => screen,
        };
        if self.screen != Screen::Inventory {
            self.cursor = None;
            self.hovered_slot = None;
        }
        if self.screen == Screen::Inventory && before != Screen::Inventory {
            self.picker.show();
        }
        if matches!(self.screen, Screen::Play | Screen::Inventory)
            && let Some(slot) = DIGITS.iter().position(|digit| *digit == key)
        {
            if self.screen == Screen::Inventory
                && let Some(from) = self.hovered_slot
            {
                if self.cursor.is_none() && from != slot {
                    if let Some(stack) = self.stack(from) {
                        self.deposit(Drag::Slot(from, stack), slot, false);
                    } else if let Some(stack) = self.stack(slot) {
                        self.deposit(Drag::Slot(slot, stack), from, false);
                    }
                }
            } else {
                self.hotbar.select(slot);
            }
        }
    }

    /// Shows the bar when a gadget is used. An empty slot has nothing to use.
    pub fn use_gadget(&mut self, slot: usize) {
        if self.gadgets.slots[slot].is_some() {
            self.gadgets.touch(slot);
        }
    }

    fn advance_label(&mut self, seconds: f32) {
        // Compare inventory edits with the last selection the player saw in play.
        if self.screen == Screen::Inventory {
            self.label_seconds = 0.;
            return;
        }
        let selection = (self.hotbar.selected, self.hotbar.item());
        self.label_seconds = if self.screen != Screen::Play
            || self.hidden
            || self.settings.carousel == settings::Visibility::Hidden
            || self.settings.carousel != self.last_carousel
            || selection.1.is_none()
        {
            0.
        } else if selection != self.last_selection {
            2.
        } else {
            (self.label_seconds - seconds).max(0.)
        };
        self.last_selection = selection;
        self.last_carousel = self.settings.carousel;
    }

    pub fn biome(&mut self, name: String) {
        self.navigation.biome(name, self.settings.minimap);
    }

    /// `seconds` is the time since the last frame, if this is a new one.
    pub fn draw(&mut self, ui: &mut Ui, seconds: Option<f32>) {
        if let Some(seconds) = seconds {
            self.fps.record(seconds);
            self.advance_label(seconds);
            self.navigation.advance(seconds, self.settings.minimap);
            if self.screen == Screen::Play {
                self.thirst_warning
                    .advance(self.survival && self.thirst.unwrap_or(1.) <= 0.5, seconds);
                self.breath_warning
                    .advance(self.survival && self.breath.unwrap_or(1.) < 1., seconds);
                self.hunger_warning
                    .advance(self.survival && self.hunger.unwrap_or(1.) <= 0.5, seconds);
                self.warning
                    .advance(self.survival && self.health.unwrap_or(1.) < 1., seconds);
                let used = std::mem::take(&mut self.hotbar.triggered);
                self.carousel_time = shown_for(self.carousel_time, used, seconds);
                let used = std::mem::take(&mut self.gadgets.triggered);
                self.gadget_time = shown_for(self.gadget_time, used, seconds);
            }
            // When opening from hidden there is no previous row to scroll from.
            let target = self.hotbar.selected as f32;
            let opening = self.settings.carousel == settings::Visibility::Dynamic
                && reveal(self.carousel_time) <= 1.;
            let remaining = cyclic_distance(self.midpoint - target) * (-seconds / 0.053).exp();
            self.midpoint = if self.screen == Screen::Play && !opening && remaining.abs() > 0.014 {
                target + remaining
            } else {
                target
            };
        }
        if self.hidden && self.screen == Screen::Play {
            return;
        }
        let screen = ui.ctx().content_rect();
        if self.screen != Screen::Play {
            ui.painter()
                .rect_filled(screen, 0.0, egui::Color32::from_black_alpha(110));
        }
        match self.screen {
            Screen::Play => {
                if self.diagnostics {
                    self.draw_diagnostics(ui, screen);
                }
                for label in &self.hits {
                    let [x, y] = label.place;
                    let mut place = screen.center() + vec2(x, y) * screen.height() * 0.5;
                    // All of it stays on the screen, also right before a creature.
                    let least = EDGE + label.lines.len() as f32 * pixel::LINE;
                    place.y = place.y.max(screen.top() + least);
                    for line in label.lines.iter().rev() {
                        pixel::text(
                            ui.painter(),
                            place,
                            Align2::CENTER_BOTTOM,
                            line,
                            pixel::TEXT,
                        );
                        place.y -= pixel::LINE;
                    }
                }
                self.navigation.draw(ui, screen, &self.settings, false);
                self.draw_hotbar(ui, screen);
                self.draw_gadgets(ui, screen);
                self.draw_vital(ui, screen, Vital::Health);
                self.draw_vital(ui, screen, Vital::Thirst);
                self.draw_vital(ui, screen, Vital::Breath);
                self.draw_vital(ui, screen, Vital::Hunger);
                self.draw_notices(ui, screen, seconds);
                if !self.captured && !self.agent {
                    let place = screen.center() + vec2(0.0, 24.0);
                    let text = "Click to play";
                    pixel::text(
                        ui.painter(),
                        place,
                        Align2::CENTER_CENTER,
                        text,
                        pixel::TEXT,
                    );
                } else {
                    if self.crosshair {
                        pixel::crosshair(ui.painter(), screen.center());
                        if let Some(part) = self.draw.filter(|part| *part > 0.) {
                            pixel::drawn(ui.painter(), screen.center(), part);
                        }
                    }
                    if let Some([x, y]) = self.landing {
                        let place = screen.center() + vec2(x, y) * screen.height() * 0.5;
                        pixel::corners(ui.painter(), place);
                    }
                }
            }
            Screen::Map => self.navigation.draw(ui, screen, &self.settings, true),
            Screen::Inventory => {
                self.hovered_slot = None;
                self.draw_inventory(ui, screen, seconds.is_some());
                self.draw_hotbar(ui, screen);
                self.draw_gadgets(ui, screen);
                self.draw_dragged(ui);
                self.draw_tip(ui, screen);
            }
            Screen::Menu => self.draw_menu(ui),
            Screen::Settings => self.draw_settings(ui),
            Screen::Controls => self.draw_controls(ui),
        }
    }

    fn draw_vital(&self, ui: &Ui, screen: Rect, vital: Vital) {
        use egui::Color32;
        if !self.survival {
            return;
        }
        let (visibility, warning, value, offset, color) = match vital {
            Vital::Health => (
                self.settings.health,
                &self.warning,
                self.health,
                0.,
                Color32::from_rgb(232, 53, 65),
            ),
            Vital::Thirst => (
                self.settings.thirst,
                &self.thirst_warning,
                self.thirst,
                13.,
                Color32::from_rgb(49, 146, 250),
            ),
            Vital::Breath => (
                self.settings.breath,
                &self.breath_warning,
                self.breath,
                39.,
                Color32::from_rgb(64, 223, 248),
            ),
            Vital::Hunger => (
                self.settings.hunger,
                &self.hunger_warning,
                self.hunger,
                26.,
                Color32::from_rgb(248, 175, 49),
            ),
        };
        let open = match visibility {
            settings::Visibility::Always => 0.3,
            settings::Visibility::Dynamic => warning.open,
            settings::Visibility::Hidden => return,
        };
        if open <= 0. {
            return;
        }
        let origin = screen.left_top() + vec2(EDGE, EDGE + offset);
        let alpha = (open * 10.).min(1.);
        let width = ((open - 0.1).max(0.) * 400.).round();
        let paint = |x, y, w, h, color: Color32| {
            let rect = Rect::from_min_size(origin + vec2(x, y), vec2(w, h));
            ui.painter()
                .rect_filled(rect, 0., color.gamma_multiply(alpha));
        };

        match vital {
            Vital::Breath => {
                // A bubble with a glint.
                for i in [2., 8.] {
                    paint(4., i, 3., 1., color);
                    paint(i, 4., 1., 3., color);
                }
                for x in [3., 7.] {
                    for y in [3., 7.] {
                        paint(x, y, 1., 1., color);
                    }
                }
                paint(4., 4., 1., 1., Color32::WHITE);
            }
            Vital::Health => {
                paint(2., 2., 3., 1., color);
                paint(6., 2., 3., 1., color);
                paint(1., 3., 9., 2., color);
                for row in 0..4 {
                    let i = row as f32;
                    paint(2. + i, 5. + i, 7. - 2. * i, 1., color);
                }
                paint(3., 3., 1., 1., Color32::from_rgb(255, 175, 166));
            }
            Vital::Hunger => {
                // A cluster of three berries on a bent stem.
                paint(5., 1., 3., 1., color);
                paint(5., 2., 1., 1., color);
                for (x, y) in [(2., 3.), (6., 3.), (4., 7.)] {
                    paint(x, y + 1., 3., 1., color);
                    paint(x + 1., y, 1., 3., color);
                }
            }
            Vital::Thirst => {
                for (row, span) in [1., 3., 3., 5., 7., 7., 5., 3.].into_iter().enumerate() {
                    paint((11. - span) / 2., 1. + row as f32, span, 1., color);
                }
                paint(3., 5., 1., 2., Color32::from_rgb(183, 226, 255));
            }
        }
        if width > 0. {
            let filled = (width * value.unwrap_or(1.).clamp(0., 1.)).ceil();
            paint(11., 3., filled, 5., color);
        }
    }

    fn draw_diagnostics(&self, ui: &Ui, screen: Rect) {
        let mut place = screen.right_top() + vec2(-EDGE, EDGE);
        if self.settings.minimap != settings::Visibility::Hidden {
            place.y = crate::navigation::minimap_bottom(screen) + EDGE;
        }
        let mut line = |text: String| {
            pixel::text(ui.painter(), place, Align2::RIGHT_TOP, &text, pixel::TEXT);
            place.y += pixel::LINE;
        };
        if self.settings.show_fps {
            line(format!("{} FPS", self.fps.shown));
        }
        if self.settings.show_position
            && let Some([x, y, z]) = self.position
        {
            line(format!("XYZ {x} {y} {z}"));
        }
    }

    /// Notices wait for the player, then leave after a while.
    fn draw_notices(&mut self, ui: &Ui, screen: Rect, seconds: Option<f32>) {
        if self.captured {
            self.noticed += seconds.unwrap_or(0.0);
        }
        if self.noticed > NOTICE_SECONDS {
            return;
        }
        let mut place = screen.center_top() + vec2(0.0, 2.0 * pixel::LINE);
        for notice in &self.notices {
            place.y += pixel::paragraph(ui.painter(), place, notice, 1.5 * MENU, pixel::ACCENT);
        }
    }

    fn draw_hotbar(&mut self, ui: &mut Ui, screen: Rect) {
        let open = self.screen == Screen::Inventory;
        let reveal = match self.settings.carousel {
            _ if open => 5.,
            settings::Visibility::Always => 5.,
            settings::Visibility::Dynamic => reveal(self.carousel_time),
            settings::Visibility::Hidden => return,
        };
        if reveal <= 0. {
            return;
        }
        // Neighbours share their outline.
        let step = pixel::SLOT - 1.0;
        // Freeze the view for this frame, including all hit tests. Clicking a
        // shortcut changes the selection before the remaining rows are drawn.
        let center = self.hotbar.selected;
        let midpoint = if open { center as f32 } else { self.midpoint };
        let place = |i: usize| {
            let row = cyclic_distance(i as f32 - midpoint);
            let y = screen.center().y + step * row - pixel::SLOT / 2.;
            let corner = egui::pos2(screen.left() + EDGE, y);
            Rect::from_min_size(corner, Vec2::splat(pixel::SLOT))
        };
        for i in 0..SLOTS {
            let distance = cyclic_distance(i as f32 - center as f32).abs();
            let edge = 4.5 - cyclic_distance(i as f32 - midpoint).abs();
            let alpha = (reveal - distance).clamp(0., 1.) * (edge * 2.).min(1.);
            if alpha < 0.001 {
                continue;
            }
            let mut painter = ui.painter().clone();
            painter.multiply_opacity(alpha);
            let rect = place(i);
            let sense = if open {
                Sense::click_and_drag()
            } else {
                Sense::hover()
            };
            let response = ui.interact(rect, ui.scope_id().with(("slot", i)), sense);
            let selected = i == center;
            let hovered = open && response.contains_pointer();
            let entry = self.draw_slot(&painter, rect, i, hovered);
            // The number stands on the side of the world, and the name after it.
            let mut beside = rect.right_center() + vec2(KEY_GAP, 0.0);
            if self.settings.shortcuts {
                let color = if selected { pixel::ACCENT } else { pixel::TEXT };
                let number = (i + 1).to_string();
                pixel::text(&painter, beside, Align2::LEFT_CENTER, &number, color);
                beside.x += KEY_WIDTH;
            }
            if let Some(entry) = entry
                && selected
                && !open
                && self.label_seconds > 0.
            {
                painter.multiply_opacity((self.label_seconds / 0.3).min(1.));
                let label = entry.label();
                let mut clip = painter.clip_rect();
                clip.max.x = screen.center().x - 16.;
                pixel::text(
                    &painter.with_clip_rect(clip),
                    beside,
                    Align2::LEFT_CENTER,
                    &label,
                    pixel::TEXT,
                );
            }
            if open {
                self.change_slot(i, &response);
            }
        }
        let mut painter = ui.painter().clone();
        painter.multiply_opacity(reveal.min(1.));
        pixel::frame(&painter, place(center));
    }

    /// The gadgets that the player wears, at the right side, each with its key.
    fn draw_gadgets(&mut self, ui: &mut Ui, screen: Rect) {
        let open = self.screen == Screen::Inventory;
        let reveal = match self.settings.gadget_bar {
            _ if open => 5.,
            settings::Visibility::Always => 5.,
            settings::Visibility::Dynamic => reveal(self.gadget_time),
            settings::Visibility::Hidden => return,
        };
        let step = pixel::SLOT - 1.0;
        let top = screen.center().y - (step * GADGET_KEYS.len() as f32 + 1.) / 2.;
        let used = self.gadgets.used;
        for (i, (_, key)) in GADGET_KEYS.iter().enumerate() {
            // It opens from the one in use, one more on each side at a time.
            let alpha = (reveal - i.abs_diff(used) as f32).clamp(0., 1.);
            if alpha < 0.001 {
                continue;
            }
            let mut painter = ui.painter().clone();
            painter.multiply_opacity(alpha);
            let corner = egui::pos2(screen.right() - EDGE - pixel::SLOT, top + step * i as f32);
            let rect = Rect::from_min_size(corner, Vec2::splat(pixel::SLOT));
            let sense = if open {
                Sense::click_and_drag()
            } else {
                Sense::hover()
            };
            let response = ui.interact(rect, ui.scope_id().with(("gadget", i)), sense);
            let hovered = open && response.contains_pointer();
            self.draw_slot(&painter, rect, FIRST_GADGET + i, hovered);
            if self.settings.shortcuts {
                let place = rect.left_center() - vec2(KEY_GAP, 0.0);
                pixel::text(&painter, place, Align2::RIGHT_CENTER, key, pixel::TEXT);
            }
            if open {
                self.change_slot(FIRST_GADGET + i, &response);
            }
        }
    }

    /// Draws the slot with this number, and tells what lies in it.
    fn draw_slot(
        &self,
        painter: &Painter,
        rect: Rect,
        slot: usize,
        hovered: bool,
    ) -> Option<&Entry> {
        let held = self
            .cursor
            .or_else(|| egui::DragAndDrop::payload::<Drag>(painter.ctx()).map(|d| *d));
        let mut stack = self.stack(slot);
        if let Some(Drag::Slot(from, offered)) = held
            && from == slot
        {
            stack = stack.and_then(|mut source| {
                source.amount = source.amount.saturating_sub(offered.amount);
                (source.amount > 0).then_some(source)
            });
        }
        let entry = stack.and_then(|stack| self.entry(stack.item));
        pixel::slot(painter, rect, entry.map(|entry| &entry.icon), hovered);
        if let Some(entry) = entry.filter(|_| hovered) {
            self.tip.replace(Some((entry.label(), String::new())));
        }
        if let Some(Stack { amount: 2.., .. }) = stack {
            let amount = stack.map_or(0, |stack| stack.amount);
            pixel::amount(painter, rect.max - Vec2::splat(3.), amount);
        }
        entry
    }

    pub fn pick_block(&mut self, block: u16) {
        if block == 0 {
            return;
        }
        let matches = |slot: &Option<Stack>| slot.is_some_and(|s| s.item.places == Some(block));
        if matches(&self.hotbar.slots[self.hotbar.selected]) {
            self.hotbar.triggered = true;
            return;
        }
        if let Some(slot) = self.hotbar.slots.iter().position(matches) {
            self.hotbar.select(slot);
            return;
        }
        let selected = self.hotbar.selected;
        let slot = if self.hotbar.slots[selected].is_none() {
            selected
        } else {
            self.hotbar
                .slots
                .iter()
                .position(Option::is_none)
                .unwrap_or(selected)
        };
        if let Some(i) = self.pack.iter().position(matches) {
            self.asks.push(Ask::Move {
                from: SLOTS + i,
                to: slot,
                amount: None,
            });
        } else if !self.survival
            && let Some(entry) = self.items.iter().find(|e| e.item.places == Some(block))
        {
            self.take(entry.item, slot);
        } else {
            return;
        }
        self.hotbar.select(slot);
    }

    fn change_slot(&mut self, slot: usize, response: &Response) {
        if response.contains_pointer() {
            self.hovered_slot = Some(slot);
        }
        let right = response.secondary_clicked();
        if let Some(drag) = response.dnd_release_payload::<Drag>() {
            self.cursor = None;
            self.deposit(*drag, slot, false);
            return;
        }
        if let Some(held) = self.cursor {
            if right || response.clicked() {
                self.cursor = None;
                self.deposit(held, slot, right);
            }
            return;
        }
        let Some(mut stack) = self.stack(slot) else {
            return;
        };
        if right || response.drag_started_by(egui::PointerButton::Secondary) {
            stack.amount = stack.amount.div_ceil(2);
        }
        let drag = Drag::Slot(slot, stack);
        response.dnd_set_drag_payload(drag);
        if response.clicked() && response.ctx.input(|i| i.modifiers.shift) {
            // Shift-click a wearable from storage to equip it in a free slot.
            if slot < FIRST_GADGET && !stack.item.fits_the_hand() && !self.gadgets.wears(stack.item)
            {
                let i = self.gadgets.next();
                if self.gadgets.slots[i].is_none() {
                    self.deposit(drag, FIRST_GADGET + i, false);
                    return;
                }
            }
            let range = if slot < SLOTS {
                SLOTS..FIRST_GADGET
            } else {
                0..SLOTS
            };
            let limit = self.entry(stack.item).map_or(1, |entry| entry.limit);
            let merge = range.clone().find(|i| {
                self.stack(*i)
                    .is_some_and(|dest| dest.item == stack.item && dest.amount < limit)
            });
            if let Some(to) = merge.or_else(|| range.into_iter().find(|i| self.stack(*i).is_none()))
            {
                self.deposit(drag, to, false);
            }
        } else if right || response.clicked() {
            self.cursor = Some(drag);
        }
    }

    fn deposit(&mut self, drag: Drag, slot: usize, one: bool) {
        match drag {
            Drag::Item(mut held) => {
                if self.survival || (slot >= FIRST_GADGET && !held.item.fits_a_gadget_slot()) {
                    return;
                }
                let limit = self.entry(held.item).map_or(1, |entry| entry.limit);
                let used = self
                    .stack(slot)
                    .filter(|s| s.item == held.item)
                    .map_or(0, |s| s.amount);
                let moved = limit
                    .saturating_sub(used)
                    .min(if one { 1 } else { held.amount });
                if moved > 0 {
                    self.hotbar.triggered |= slot < SLOTS;
                    self.asks.push(Ask::Take {
                        item: Some(held.item.number),
                        slot,
                        amount: Some(moved),
                    });
                }
                held.amount -= moved;
                if held.amount > 0 {
                    self.cursor = Some(Drag::Item(held));
                }
            }
            Drag::Slot(from, mut held) => {
                let Some(source) = self.stack(from) else {
                    return;
                };
                if held.item != source.item || held.amount > source.amount {
                    return;
                }
                if from == slot {
                    if one && held.amount > 1 {
                        held.amount -= 1;
                        self.cursor = Some(Drag::Slot(from, held));
                    }
                    return;
                }
                let amount = if one { 1 } else { held.amount };
                let partial = amount < source.amount || one;
                let full = self.stack(slot).is_some_and(|there| {
                    there.item == held.item
                        && self
                            .entry(there.item)
                            .is_some_and(|entry| entry.limit == there.amount)
                });
                if full
                    || (slot >= FIRST_GADGET && !held.item.fits_a_gadget_slot())
                    || (partial && self.stack(slot).is_some_and(|s| s.item != held.item))
                {
                    self.cursor = Some(drag);
                    return;
                }
                self.asks.push(Ask::Move {
                    from,
                    to: slot,
                    amount: partial.then_some(amount),
                });
                if one && held.amount > 1 {
                    held.amount -= 1;
                    self.cursor = Some(Drag::Slot(from, held));
                }
            }
        }
    }

    fn take(&mut self, item: Item, slot: usize) {
        self.deposit(Drag::Item(item.into()), slot, false);
    }

    fn draw_dragged(&self, ui: &Ui) {
        let Some(drag) = self
            .cursor
            .or_else(|| egui::DragAndDrop::payload::<Drag>(ui.ctx()).map(|d| *d))
        else {
            return;
        };
        let Stack { item, amount } = match drag {
            Drag::Item(stack) | Drag::Slot(_, stack) => stack,
        };
        if let Some(entry) = self.entry(item)
            && let Some(at) = ui.ctx().pointer_latest_pos()
        {
            let layer = egui::LayerId::new(egui::Order::Tooltip, ui.scope_id().with("dragged"));
            let painter = ui.ctx().layer_painter(layer);
            pixel::icon(&painter, at, &entry.icon);
            if amount > 1 {
                pixel::amount(&painter, at + Vec2::splat(14.), amount);
            }
        }
    }

    fn draw_menu(&mut self, ui: &mut Ui) {
        pixel::panel(ui, "menu", "Wyram", MENU, |ui| {
            pixel::note(ui, "The world keeps running.", pixel::QUIET);
            ui.add_space(6.0);
            if pixel::button(ui, "Resume") {
                self.screen = Screen::Play;
            }
            let (label, next) = if self.survival {
                ("Mode: Survival", "creative")
            } else {
                ("Mode: Creative", "survival")
            };
            if pixel::button(ui, label) {
                self.wish = Some(Wish::PlayMode(next));
            }
            if pixel::button(ui, "Settings") {
                self.screen = Screen::Settings;
            }
            if pixel::button(ui, "Controls") {
                self.screen = Screen::Controls;
            }
            if let Some((hour, weather)) = &self.sky {
                ui.add_space(6.0);
                let minutes = (hour * 60.0) as u32;
                let label = format!("Time: {:02}:{:02}", minutes / 60 % 24, minutes % 60);
                if pixel::button(ui, &label) {
                    self.wish = Some(Wish::Hours(SKIP));
                }
                if pixel::button(ui, &format!("Weather: {weather}")) {
                    let now = WEATHER.iter().position(|name| name == weather);
                    let next = now.map_or(0, |now| (now + 1) % WEATHER.len());
                    self.wish = Some(Wish::Weather(WEATHER[next]));
                }
                ui.add_space(6.0);
            }
            #[cfg(not(target_arch = "wasm32"))]
            if pixel::button(ui, "Quit game") {
                self.quit = true;
            }
        });
    }

    fn draw_settings(&mut self, ui: &mut Ui) {
        pixel::panel(ui, "settings", "Settings", SETTINGS_WIDTH, |ui| {
            let s = &mut self.settings;
            ui.columns(2, |columns| {
                let label = format!("Loaded: {} blocks", s.near * 16);
                let (low, high) = settings::NEAR.into_inner();
                let near = pixel::slider(
                    &mut columns[0],
                    &label,
                    s.near as f32,
                    low as f32..=high as f32,
                    1.0,
                );
                s.near = near as i32;

                let detail = s.detail();
                let label = format!("Full detail: {} blocks", detail * 16);
                let range = s.near as f32..=rings::MAX_DETAIL as f32;
                let chosen =
                    pixel::slider(&mut columns[1], &label, detail as f32, range, 1.0) as i32;
                if chosen != detail {
                    #[cfg(diagnostics)]
                    {
                        s.detail_override = None;
                    }
                    s.detail = Some(chosen);
                }
            });
            let shown = s.shown_rings();
            let extra = s.reach() - s.detail() * 16;
            let label = format!("Far terrain rings: {shown} (+{extra} blocks)");
            let range =
                rings::least_rings(s.detail()).into()..=rings::most_rings(s.detail()).into();
            let rings = pixel::slider(ui, &label, shown.into(), range, 1.0) as u8;
            // A small near radius may show more rings than wanted. Only the player changes that.
            if rings != shown {
                s.rings = rings;
            }

            let reach = format!("You see up to {} blocks far.", s.reach());
            pixel::note(ui, &reach, pixel::QUIET);
            ui.add_space(4.0);

            let label = format!("Field of view: {:.0}°", s.field_of_view);
            let range = settings::FIELD_OF_VIEW;
            s.field_of_view = pixel::slider(ui, &label, s.field_of_view, range, 1.0);

            let label = format!("Mouse sensitivity: {:.2}×", s.sensitivity);
            let range = settings::SENSITIVITY;
            s.sensitivity = pixel::slider(ui, &label, s.sensitivity, range, 0.05);

            let (low, high) = settings::FPS_LIMIT.into_inner();
            let unlimited = high + settings::FPS_STEP;
            let label = match s.fps_limit {
                Some(limit) => format!("FPS limit: {limit}"),
                None if s.vsync => "FPS limit: screen".to_owned(),
                None => "FPS limit: unlimited".to_owned(),
            };
            let limit = f32::from(s.fps_limit.unwrap_or(unlimited));
            let range = low.into()..=unlimited.into();
            let limit = pixel::slider(ui, &label, limit, range, settings::FPS_STEP.into());
            s.fps_limit = Some(limit as u16).filter(|limit| *limit < unlimited);

            let toggle = |ui: &mut Ui, name: &str, on: &mut bool| {
                let label = format!("{name}: {}", if *on { "on" } else { "off" });
                *on ^= pixel::button(ui, &label);
            };
            ui.columns(2, |columns| {
                toggle(&mut columns[0], "Camera effects", &mut s.camera_effects);
                #[cfg(not(target_arch = "wasm32"))]
                toggle(&mut columns[1], "V-sync", &mut s.vsync);
            });
            ui.columns(3, |columns| {
                toggle(&mut columns[0], "F3 FPS", &mut s.show_fps);
                toggle(&mut columns[1], "F3 coordinates", &mut s.show_position);
                toggle(&mut columns[2], "Shortcuts", &mut s.shortcuts);
            });
            let hand = if s.left_handed { "left" } else { "right" };
            let visibility = |ui: &mut Ui, name: &str, choice: &mut settings::Visibility| {
                use settings::Visibility::*;
                if pixel::button(ui, &format!("{name}: {choice:?}")) {
                    *choice = match *choice {
                        Always => Dynamic,
                        Dynamic => Hidden,
                        Hidden => Always,
                    };
                }
            };
            ui.columns(3, |columns| {
                visibility(&mut columns[0], "Health", &mut s.health);
                visibility(&mut columns[1], "Thirst", &mut s.thirst);
                visibility(&mut columns[2], "Hunger", &mut s.hunger);
            });
            ui.columns(3, |columns| {
                visibility(&mut columns[0], "Breath", &mut s.breath);
                visibility(&mut columns[1], "Map", &mut s.minimap);
                visibility(&mut columns[2], "Bar", &mut s.carousel);
            });
            ui.columns(3, |columns| {
                visibility(&mut columns[0], "Gadgets", &mut s.gadget_bar);
                s.left_handed ^= pixel::button(&mut columns[1], &format!("Main hand: {hand}"));
                let scale = if s.hud_scale == 0 {
                    "Auto".to_owned()
                } else {
                    format!("{}×", s.hud_scale)
                };
                if pixel::button(&mut columns[2], &format!("HUD: {scale}")) {
                    s.hud_scale = (s.hud_scale + 1) % 5;
                }
            });
            ui.columns(2, |columns| {
                if pixel::button(&mut columns[0], "Reset to defaults") {
                    *s = Settings::default();
                }
                if pixel::button(&mut columns[1], "Back") {
                    self.screen = Screen::Menu;
                }
            });
        });
    }

    fn draw_controls(&mut self, ui: &mut Ui) {
        const COLUMN: f32 = 190.0;
        pixel::panel(ui, "controls", "Controls", 2.0 * COLUMN, |ui| {
            // Two columns, each read from top to bottom, fit the smallest window.
            let rows = CONTROLS.len().div_ceil(2);
            let size = vec2(2.0 * COLUMN, rows as f32 * pixel::LINE);
            let (list, _) = ui.allocate_exact_size(size, Sense::hover());
            for (i, (button, name)) in CONTROLS.iter().enumerate() {
                #[cfg(target_arch = "wasm32")]
                let button = &crate::browser::key_name(button);
                let cell = vec2((i / rows) as f32 * COLUMN, (i % rows) as f32 * pixel::LINE);
                let label = format!("{button}: {name}");
                pixel::text(
                    ui.painter(),
                    list.min + cell,
                    Align2::LEFT_TOP,
                    &label,
                    pixel::TEXT,
                );
            }
            ui.add_space(6.0);
            if pixel::button(ui, "Back") {
                self.screen = Screen::Menu;
            }
        });
    }

    fn entry(&self, item: Item) -> Option<&Entry> {
        self.items.iter().find(|entry| entry.item == item)
    }
}

/// How much of a bar shows, in layers around the slot that was used. `time` are the tenths of a second until
/// the last one disappears. Opening and closing have the same opacity at mirrored times. Retrigger from
/// there instead of restarting the fade or queuing another animation.
fn reveal(time: f32) -> f32 {
    time.min(40. - time).min(5.)
}

/// That time after a frame. A bar opens one layer per tenth of a second, then shows all for three seconds.
fn shown_for(time: f32, used: bool, seconds: f32) -> f32 {
    let time = if used { 40. - reveal(time) } else { time };
    (time - seconds * 10.).max(0.)
}

/// Frames per second, renewed twice a second so that it stays readable.
#[derive(Default)]
struct Fps {
    frames: u32,
    seconds: f32,
    shown: u32,
}

impl Fps {
    fn record(&mut self, seconds: f32) {
        self.frames += 1;
        self.seconds += seconds;
        if self.seconds >= 0.5 {
            self.shown = (self.frames as f32 / self.seconds).round() as u32;
            (self.frames, self.seconds) = (0, 0.0);
        }
    }
}

/// The shortest signed distance around the ring, also across the 9/1 seam.
fn cyclic_distance(distance: f32) -> f32 {
    let n = SLOTS as f32;
    (distance + n / 2.).rem_euclid(n) - n / 2.
}

#[cfg(test)]
#[path = "hud_tests.rs"]
mod tests;
