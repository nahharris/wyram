//! The inventory: the pack in one panel, and in Creative the item picker with its tabs in another above it.
use egui::{Align2, Color32, Event, Key, MouseWheelUnit, Rect, Response, Sense, Ui, Vec2, vec2};

use super::{Ask, Drag, EDGE, Hud, PACK};
use crate::hotbar::{SLOTS, Wheel, last_row};
use crate::pixel;

pub const COLUMNS: usize = 9;
/// Neighbours share their outline.
const STEP: f32 = pixel::SLOT - 1.;
const GRID: f32 = COLUMNS as f32 * STEP + 1.;
/// Room at both sides of a grid. The scroll bar is in the right one.
const SIDE: f32 = 12.;
pub const WIDTH: f32 = GRID + 2. * SIDE;
const HEAD: f32 = 24.;
const FOOT: f32 = 10.;
const GAP: f32 = 6.;
const TABS_IN_A_ROW: usize = 10;
const MOST_ROWS: usize = 8;
const LONGEST_QUERY: usize = 24;

/// A tab of the item picker. The items are numbers, as the engine tells them.
#[derive(Clone, Debug, serde::Deserialize)]
pub struct Tab {
    pub title: String,
    pub shows: u16,
    pub items: Vec<u16>,
}

/// What the item picker shows. After the tabs of the engine comes one to search all items.
#[derive(Default)]
pub struct Picker {
    pub tabs: Vec<Tab>,
    pub open: usize,
    query: String,
    /// The first row that shows.
    row: usize,
    wheel: Wheel,
    /// The key that opened the inventory must not be the first letter of the search.
    fresh: bool,
}

impl Picker {
    pub fn new(tabs: Vec<Tab>) -> Self {
        Self {
            tabs,
            ..Self::default()
        }
    }

    pub fn searches(&self) -> bool {
        // Without a single tab nothing was told yet.
        self.open >= self.tabs.len() && !self.tabs.is_empty()
    }

    /// The inventory opens with the tab that it had.
    pub fn show(&mut self) {
        (self.query, self.row, self.fresh) = (String::new(), 0, true);
    }

    fn select(&mut self, tab: usize) {
        self.open = tab;
        (self.query, self.row) = (String::new(), 0);
    }

    fn type_text(&mut self, ui: &Ui) {
        if std::mem::take(&mut self.fresh) || !self.searches() {
            return;
        }
        let before = self.query.clone();
        for event in ui.input(|input| input.events.clone()) {
            match event {
                Event::Text(text) | Event::Ime(egui::ImeEvent::Commit(text)) => {
                    self.query.extend(text.chars().filter(|c| !c.is_control()));
                }
                Event::Key {
                    key: Key::Backspace,
                    pressed: true,
                    ..
                } => {
                    self.query.pop();
                }
                _ => {}
            }
        }
        if let Some((end, _)) = self.query.char_indices().nth(LONGEST_QUERY) {
            self.query.truncate(end);
        }
        if self.query != before {
            self.row = 0;
        }
    }
}

/// Where everything is on a screen of this size.
pub struct Layout {
    pub pack: Rect,
    pub picker: Rect,
    pub rows: usize,
    tabs: usize,
}

impl Layout {
    /// `tabs` is nothing if there is no picker, else how many there are without the search.
    pub fn new(screen: Rect, tabs: Option<usize>) -> Self {
        let height = |rows: usize| HEAD + rows as f32 * STEP + 1. + FOOT;
        let pack = height(PACK / COLUMNS);
        let left = (screen.center().x - WIDTH / 2.).round();
        let at = |top: f32, height| {
            Rect::from_min_size(egui::pos2(left, top.round()), vec2(WIDTH, height))
        };
        let Some(tabs) = tabs else {
            let top = screen.center().y - pack / 2.;
            return Self {
                pack: at(top, pack),
                picker: Rect::NOTHING,
                rows: 0,
                tabs: 0,
            };
        };
        let above = (tabs + 1).div_ceil(TABS_IN_A_ROW) as f32 * STEP;
        let free = screen.height() - 2. * EDGE - above - height(0) - GAP - pack;
        let rows = ((free / STEP).max(1.) as usize).min(MOST_ROWS);
        let all = above + height(rows) + GAP + pack;
        let top = (screen.center().y - all / 2.).max(0.) + above;
        Self {
            pack: at(top + height(rows) + GAP, pack),
            picker: at(top, height(rows)),
            rows,
            tabs,
        }
    }

    /// The place with this number in the grid of a panel.
    pub fn cell(panel: Rect, i: usize) -> Rect {
        let step = vec2((i % COLUMNS) as f32, (i / COLUMNS) as f32) * STEP;
        Rect::from_min_size(
            panel.min + vec2(SIDE, HEAD) + step,
            Vec2::splat(pixel::SLOT),
        )
    }

    /// The first tabs stand right on the panel. The search is at the right end of their row.
    pub fn tab(&self, i: usize) -> Rect {
        let beside = TABS_IN_A_ROW - 1;
        let (row, column) = match i {
            _ if i == self.tabs => (0, beside),
            _ if i < beside => (0, i),
            _ => (
                1 + (i - beside) / TABS_IN_A_ROW,
                (i - beside) % TABS_IN_A_ROW,
            ),
        };
        let corner =
            self.picker.min + vec2(1. + column as f32 * STEP, -((row + 1) as f32 * STEP) + 1.);
        Rect::from_min_size(corner, Vec2::splat(pixel::SLOT))
    }
}

impl Hud {
    /// `new` is whether this frame wasn't drawn before.
    pub(super) fn draw_inventory(&mut self, ui: &mut Ui, screen: Rect, new: bool) {
        let tabs = (!self.survival).then_some(self.picker.tabs.len());
        let layout = Layout::new(screen, tabs);
        if tabs.is_some() {
            if new {
                self.picker.type_text(ui);
            }
            self.draw_picker(ui, &layout, new);
        }
        pixel::window(ui.painter(), layout.pack);
        title(ui, layout.pack, "Inventory");
        for i in 0..PACK {
            let rect = Layout::cell(layout.pack, i);
            let id = ui.scope_id().with(("pack", i));
            let response = ui.interact(rect, id, Sense::click_and_drag());
            let hovered = response.contains_pointer();
            self.draw_slot(ui.painter(), rect, SLOTS + i, hovered);
            self.change_slot(SLOTS + i, &response);
        }
    }

    fn draw_picker(&mut self, ui: &mut Ui, layout: &Layout, new: bool) {
        let panel = layout.picker;
        // What is dropped on it goes back to where it came from.
        let all = ui.interact(panel, ui.scope_id().with("picker"), Sense::hover());
        let dropped = all.dnd_release_payload::<Drag>().map(|d| *d);
        let clicked = panel.contains(ui.ctx().pointer_latest_pos().unwrap_or_default())
            && ui.input(|i| i.pointer.primary_clicked() || i.pointer.secondary_clicked());
        let returned = dropped.or_else(|| if clicked { self.cursor.take() } else { None });
        if let Some(Drag::Slot(slot, stack)) = returned
            && let Some(source) = self.stack(slot)
            && source.item == stack.item
        {
            self.asks.push(Ask::Take {
                item: None,
                slot,
                amount: (stack.amount < source.amount).then_some(stack.amount),
            });
        }
        self.draw_tabs(ui, layout);

        let found = self.found();
        let hidden = last_row(found.len(), COLUMNS, layout.rows);
        if new && all.contains_pointer() {
            let turned = ui.input(|input| {
                let turns = input.events.iter().map(|event| match event {
                    Event::MouseWheel { unit, delta, .. } => match unit {
                        MouseWheelUnit::Point => delta.y / 40.,
                        MouseWheelUnit::Line => delta.y,
                        MouseWheelUnit::Page => delta.y * layout.rows as f32,
                    },
                    _ => 0.,
                });
                turns.sum::<f32>()
            });
            let rows = self.picker.wheel.turn(-turned) as isize;
            self.picker.row = self.picker.row.saturating_add_signed(rows);
        }
        self.draw_scroll_bar(ui, layout, hidden);
        self.picker.row = self.picker.row.min(hidden);

        let first = self.picker.row * COLUMNS;
        let mut chosen = None;
        for i in 0..layout.rows * COLUMNS {
            let rect = Layout::cell(panel, i);
            let Some(entry) = found.get(first + i).map(|i| &self.items[*i]) else {
                pixel::slot(ui.painter(), rect, None, false);
                continue;
            };
            let id = ui.scope_id().with(("pick", i));
            let response = ui.interact(rect, id, Sense::click_and_drag());
            let hovered = response.contains_pointer();
            pixel::slot(ui.painter(), rect, Some(&entry.icon), hovered);
            let amount = if ui.input(|i| i.modifiers.shift) {
                entry.limit
            } else {
                1
            };
            let drag = Drag::Item(super::Stack {
                item: entry.item,
                amount,
            });
            response.dnd_set_drag_payload(drag);
            if hovered {
                let number = entry.item.number;
                // The search says where else it is.
                let tab = self
                    .picker
                    .tabs
                    .iter()
                    .find(|tab| tab.items.contains(&number));
                let tab = tab.filter(|_| self.picker.searches());
                self.tip.replace(Some((
                    entry.label(),
                    tab.map_or(String::new(), |tab| tab.title.clone()),
                )));
            }
            if returned.is_none() && (response.clicked() || response.secondary_clicked()) {
                chosen = Some(drag);
            }
        }
        if let Some(drag) = chosen {
            self.cursor = Some(drag);
        }
    }

    /// The places in `items` of what the open tab has.
    fn found(&self) -> Vec<usize> {
        let picker = &self.picker;
        if let Some(tab) = picker.tabs.get(picker.open) {
            let place = |number: &u16| self.items.iter().position(|e| e.item.number == *number);
            return tab.items.iter().filter_map(place).collect();
        }
        let query = picker.query.trim().to_lowercase();
        let fits = |i: &usize| self.items[*i].label().to_lowercase().contains(&query);
        (0..self.items.len()).filter(fits).collect()
    }

    fn draw_tabs(&mut self, ui: &mut Ui, layout: &Layout) {
        let search = self.picker.tabs.len();
        let draw = |hud: &Self, i: usize, hovered| {
            let rect = layout.tab(i);
            pixel::tab(ui.painter(), rect, i == hud.picker.open, hovered);
            let shown = hud.picker.tabs.get(i).map(|tab| tab.shows);
            if i == search {
                pixel::magnifier(ui.painter(), rect.center());
            } else if let Some(entry) = hud.items.iter().find(|e| Some(e.item.number) == shown) {
                pixel::icon(ui.painter(), rect.center(), &entry.icon);
            }
        };
        let responses: Vec<Response> = (0..=search)
            .map(|i| {
                ui.interact(
                    layout.tab(i),
                    ui.scope_id().with(("tab", i)),
                    Sense::click(),
                )
            })
            .collect();
        if let Some(i) = responses.iter().position(Response::clicked) {
            self.picker.select(i);
        }
        // The open one covers the edge of the panel, so it is drawn last.
        for (i, response) in responses.iter().enumerate() {
            if i != self.picker.open {
                draw(self, i, response.hovered());
            }
        }
        pixel::window(ui.painter(), layout.picker);
        draw(self, self.picker.open.min(search), false);
        if let Some(i) = responses.iter().position(Response::hovered) {
            let title = self.picker.tabs.get(i).map(|tab| tab.title.clone());
            let title = title.unwrap_or_else(|| "Search".into());
            self.tip.replace(Some((title, String::new())));
        }

        let Some(tab) = self.picker.tabs.get(self.picker.open) else {
            title(ui, layout.picker, "Search");
            let field = Rect::from_min_max(
                layout.picker.min + vec2(SIDE + 50., 4.),
                layout.picker.min + vec2(SIDE + GRID, HEAD - 3.),
            );
            pixel::field(ui.painter(), field, &self.picker.query);
            return;
        };
        title(ui, layout.picker, &tab.title);
    }

    /// The rows move one at a time, so that the slots stay where they are.
    fn draw_scroll_bar(&mut self, ui: &mut Ui, layout: &Layout, hidden: usize) {
        const BAR: f32 = 8.;
        let corner = layout.picker.min + vec2(SIDE + GRID + 1., HEAD);
        let track = Rect::from_min_size(corner, vec2(BAR, layout.rows as f32 * STEP + 1.));
        if hidden == 0 {
            return;
        }
        let part = layout.rows as f32 / (layout.rows + hidden) as f32;
        let length = (track.height() * part).round().max(12.);
        let way = track.height() - length;
        let id = ui.scope_id().with("scroll");
        let response = ui.interact(track, id, Sense::click_and_drag());
        if (response.is_pointer_button_down_on() || response.clicked())
            && let Some(pointer) = response.interact_pointer_pos()
        {
            let part = ((pointer.y - track.top() - length / 2.) / way).clamp(0., 1.);
            self.picker.row = (part * hidden as f32).round() as usize;
        }
        let row = self.picker.row.min(hidden);
        let top = track.top() + (way * row as f32 / hidden as f32).round();
        let handle = Rect::from_min_size(egui::pos2(track.left(), top), vec2(BAR, length));
        let hovered = response.hovered() || response.dragged();
        pixel::scroll_bar(ui.painter(), track, handle, hovered);
    }

    /// The name of what is under the mouse, beside it.
    pub(super) fn draw_tip(&mut self, ui: &Ui, screen: Rect) {
        let Some((name, more)) = self.tip.take() else {
            return;
        };
        if self.cursor.is_some() || egui::DragAndDrop::has_any_payload(ui.ctx()) {
            return;
        }
        if let Some(at) = ui.ctx().pointer_latest_pos() {
            let layer = egui::LayerId::new(egui::Order::Tooltip, ui.scope_id().with("tip"));
            let lines = [(name, pixel::TEXT), (more, pixel::BLUE)];
            pixel::tip(&ui.ctx().layer_painter(layer), at, screen, &lines);
        }
    }
}

fn title(ui: &Ui, panel: Rect, text: &str) {
    let place = panel.min + vec2(SIDE, HEAD / 2.);
    let color: Color32 = pixel::TEXT;
    pixel::text(ui.painter(), place, Align2::LEFT_CENTER, text, color);
}
