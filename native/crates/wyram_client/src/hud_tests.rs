use super::inventory::{COLUMNS, Layout, Picker, Tab};
use super::*;
use egui::{Event, PointerButton, Pos2, RawInput, Shape};

struct Player {
    context: egui::Context,
    hud: Hud,
    time: f64,
    size: Vec2,
    /// What the engine has in the slots.
    slots: Vec<Option<(u16, u16)>>,
}

/// The items of these tests have made-up numbers, and those of other things come up again among them.
fn item(number: u16, name: &str) -> Item {
    let none = Item {
        number,
        ..Item::default()
    };
    match name {
        "short_sword" => Item {
            strikes: Some(1),
            ..none
        },
        "grappling_hook" => Item {
            worn: Some(0),
            ..none
        },
        "buckler" => Item {
            worn: Some(1),
            ..none
        },
        // A block that can be worn too, and something that only lies in a slot.
        "lantern" => Item {
            places: Some(4),
            worn: Some(2),
            ..none
        },
        "bone" => none,
        _ => Item {
            places: Some(number - 2),
            ..none
        },
    }
}
const HOOK: u16 = 1;
const BUCKLER: u16 = 2;

fn block(id: u16) -> Option<Stack> {
    Some(item(id + 2, "block").into())
}

fn gadget(number: u16) -> Option<Stack> {
    let item = Item {
        number,
        worn: Some(number - 1),
        ..Item::default()
    };
    Some(item.into())
}

/// As the engine makes a name of an ID.
fn title(id: &str) -> String {
    let word = |word: &str| word[..1].to_uppercase() + &word[1..];
    id.split('_').map(word).collect::<Vec<_>>().join(" ")
}

fn entry(number: u16, name: &str) -> Entry {
    Entry {
        item: item(number, name),
        name: title(name),
        limit: if number < 3 { 1 } else { 128 },
        icon: Icon::enlarged(&[[90, 80, 70]; 64]),
    }
}

fn tab(title: &str, shows: u16, items: Vec<u16>) -> Tab {
    let title = title.into();
    Tab {
        title,
        shows,
        items,
    }
}

impl Player {
    fn layout(&self) -> Layout {
        let screen = Rect::from_min_size(Pos2::ZERO, self.size);
        let tabs = self.hud.picker.tabs.len();
        Layout::new(screen, (!self.hud.survival).then_some(tabs))
    }

    /// The middle of a place in the item picker.
    fn place(&self, i: usize) -> Pos2 {
        Layout::cell(self.layout().picker, i).center()
    }

    /// Where the first tab has this item.
    fn pick(&mut self, label: &str) -> Pos2 {
        self.frame(vec![]);
        let found = self.hud.items.iter().position(|e| e.name == label);
        self.place(found.unwrap())
    }

    /// What the box beside the mouse says there.
    fn tip(&mut self, at: Pos2) -> Vec<String> {
        self.frame(vec![Event::PointerMoved(Pos2::ZERO)]);
        let before = self.texts();
        self.frame(vec![Event::PointerMoved(at)]);
        let after = self.texts();
        let mut lines: Vec<_> = after.into_iter().skip(before.len()).collect();
        // The shadow is a text too.
        lines.dedup();
        lines
    }

    /// How many squares the digits of all amounts have.
    fn digits(&mut self) -> usize {
        let shapes = self.draw(vec![]);
        let digit = |shape: &&Shape| {
            matches!(shape, Shape::Rect(r)
            if r.rect.size() == vec2(1., 1.) && r.fill == egui::Color32::WHITE)
        };
        shapes.iter().filter(digit).count()
    }

    fn new(settings: Settings) -> Self {
        let mut hud = Hud::new(settings);
        hud.set_items(vec![
            entry(0, "short_sword"),
            entry(HOOK, "grappling_hook"),
            entry(BUCKLER, "buckler"),
            entry(3, "stone"),
            entry(4, "dark_oak"),
            entry(5, "glass"),
        ]);
        hud.picker = Picker::new(vec![
            tab("All", 3, (0..8).collect()),
            tab("Gadgets", HOOK, vec![BUCKLER, HOOK]),
        ]);
        hud.navigation.names = [
            "open_sea",
            "high_meadows",
            "very_long_high_meadows_of_the_northern_mountains",
        ]
        .map(|id| (id.into(), title(id)))
        .into();
        let mut slots = vec![None; 39];
        for (slot, number) in slots.iter_mut().zip(3..6) {
            *slot = Some((number, 1));
        }
        hud.set_slots(&slots);
        Self {
            context: pixel::context(),
            hud,
            time: 0.0,
            size: vec2(640.0, 360.0),
            slots,
        }
    }

    /// Applies the requested changes to this fixture and delivers a new snapshot.
    fn answer(&mut self) {
        let asks = std::mem::take(&mut self.hud.asks);
        for ask in &asks {
            match *ask {
                Ask::Take { item, slot, amount } => {
                    self.slots[slot] = match (item, amount, self.slots[slot]) {
                        (Some(id), Some(n), Some((old, count))) if id == old => {
                            Some((id, count + n))
                        }
                        (Some(id), Some(n), _) => Some((id, n)),
                        (None, Some(n), Some((id, count))) => Some((id, count - n)),
                        (None, None, _) => None,
                        _ => panic!("unexpected picker operation"),
                    };
                }
                Ask::Move {
                    from,
                    to,
                    amount: None,
                } => self.slots.swap(from, to),
                Ask::Move {
                    from,
                    to,
                    amount: Some(n),
                } => {
                    let (id, count) = self.slots[from].unwrap();
                    self.slots[to] = Some((id, n + self.slots[to].map_or(0, |(_, c)| c)));
                    self.slots[from] = (count > n).then_some((id, count - n));
                }
            }
        }
        if !asks.is_empty() {
            self.hud.set_slots(&self.slots);
        }
    }

    fn draw(&mut self, events: Vec<Event>) -> Vec<Shape> {
        self.advance(events, 0.1)
    }

    fn advance(&mut self, events: Vec<Event>, dt: f32) -> Vec<Shape> {
        self.time += f64::from(dt);
        let input = RawInput {
            screen_rect: Some(Rect::from_min_size(Pos2::ZERO, self.size)),
            time: Some(self.time),
            events,
            ..RawInput::default()
        };
        let hud = &mut self.hud;
        let mut seconds = Some(dt);
        let mut output = self
            .context
            .run_ui(input, |ui| hud.draw(ui, seconds.take()));
        output.textures_delta.clear();
        self.answer();
        let mut shapes = Vec::new();
        for clipped in output.shapes {
            match clipped.shape {
                Shape::Vec(inner) => shapes.extend(inner),
                shape => shapes.push(shape),
            }
        }
        shapes
    }

    /// Draws one frame and returns every text with the middle of its place.
    fn frame(&mut self, events: Vec<Event>) -> Vec<(String, Pos2)> {
        let text = |shape| match shape {
            Shape::Text(text) => Some((
                text.galley.text().to_string(),
                text.pos + text.galley.rect.center().to_vec2(),
            )),
            _ => None,
        };
        self.draw(events).into_iter().filter_map(text).collect()
    }

    fn texts(&mut self) -> Vec<String> {
        // New areas are measured before they are shown.
        self.frame(vec![]);
        self.frame(vec![]).into_iter().map(|text| text.0).collect()
    }

    fn find(&mut self, label: &str) -> Pos2 {
        self.frame(vec![]);
        let texts = self.frame(vec![]);
        let found = texts.iter().find(|(text, _)| text == label);
        found.unwrap_or_else(|| panic!("no {label} in {texts:?}")).1
    }

    fn button(&mut self, pos: Pos2, button: PointerButton, pressed: bool) {
        self.frame(vec![
            Event::PointerMoved(pos),
            Event::PointerButton {
                pos,
                button,
                pressed,
                modifiers: Default::default(),
            },
        ]);
    }

    fn click(&mut self, pos: Pos2, button: PointerButton) {
        self.button(pos, button, true);
        self.button(pos, button, false);
    }

    fn drag(&mut self, from: Pos2, to: Pos2) {
        self.button(from, PointerButton::Primary, true);
        for part in [0.3, 0.7, 1.0] {
            self.frame(vec![Event::PointerMoved(from.lerp(to, part))]);
        }
        self.button(to, PointerButton::Primary, false);
    }
}

#[test]
fn keys_open_and_close_screens_one_level_at_a_time() {
    let mut hud = Hud::new(Settings::default());
    for (key, screen) in [
        (KeyCode::KeyB, Screen::Inventory),
        (KeyCode::KeyB, Screen::Play),
        (KeyCode::KeyB, Screen::Inventory),
        (KeyCode::Escape, Screen::Play),
        (KeyCode::Escape, Screen::Menu),
        (KeyCode::KeyB, Screen::Menu),
        (KeyCode::Escape, Screen::Play),
    ] {
        hud.press(key);
        assert_eq!(hud.screen, screen);
    }
    hud.press(KeyCode::Digit4);
    assert_eq!(hud.hotbar.selected, 3);
    hud.screen = Screen::Settings;
    hud.press(KeyCode::Digit1);
    assert_eq!(hud.hotbar.selected, 3);
    hud.press(KeyCode::Escape);
    assert_eq!(hud.screen, Screen::Menu);
}

#[test]
fn f1_hides_everything_over_the_world_until_it_is_pressed_again() {
    let mut player = Player::new(Settings::default());
    player.hud.position = Some([1, 2, 3]);
    player.hud.crosshair = true;
    // Where a hook would hold.
    player.hud.landing = Some([0.2, 0.1]);
    for captured in [false, true] {
        player.hud.captured = captured;
        assert!(!player.draw(vec![]).is_empty());
        player.hud.press(KeyCode::F1);
        assert!(player.draw(vec![]).is_empty());
        player.hud.press(KeyCode::F1);
        assert!(!player.draw(vec![]).is_empty());
    }
}

#[test]
fn a_notice_stays_until_the_player_had_time_to_read_it() {
    let notice = "World \"old\" cannot be opened: it is 512 blocks tall. You play in \"new\".";
    let mut player = Player::new(Settings::default());
    player.hud.notices = vec![notice.to_owned()];
    // It waits for a player who has not begun yet.
    for _ in 0..300 {
        player.frame(vec![]);
    }
    let place = player.find(notice);
    assert!((place.x - player.size.x / 2.0).abs() <= 1.0, "{place}");
    player.hud.captured = true;
    for _ in 0..100 {
        player.frame(vec![]);
    }
    player.find(notice);
    for _ in 0..100 {
        player.frame(vec![]);
    }
    assert!(!player.texts().iter().any(|text| text == notice));
}

#[test]
fn menus_and_the_inventory_show_while_the_interface_is_hidden() {
    let mut player = Player::new(Settings::default());
    player.hud.press(KeyCode::F1);
    player.hud.press(KeyCode::Digit2);
    assert_eq!(player.hud.hotbar.selected, 1);
    player.hud.press(KeyCode::Escape);
    player.find("Resume");
    // The key belongs to the world, so it does nothing in a menu.
    player.hud.press(KeyCode::F1);
    player.hud.press(KeyCode::Escape);
    assert!(player.draw(vec![]).is_empty());
    player.hud.press(KeyCode::KeyB);
    assert!(!player.texts().is_empty());
    player.hud.press(KeyCode::KeyB);
    assert!(player.draw(vec![]).is_empty());
}

#[test]
fn the_menu_requests_a_mode_change_without_replacing_the_selected_shortcut() {
    let mut player = Player::new(Settings::default());
    player.hud.press(KeyCode::Digit2);
    player.hud.press(KeyCode::Escape);
    let mode = player.find("Mode: Creative");
    player.click(mode, PointerButton::Primary);
    assert_eq!(player.hud.wish.take(), Some(Wish::PlayMode("survival")));
    player.find("Mode: Creative");
    player.hud.survival = true;
    let mode = player.find("Mode: Survival");
    player.click(mode, PointerButton::Primary);
    assert_eq!(player.hud.wish.take(), Some(Wish::PlayMode("creative")));
    player.hud.press(KeyCode::Escape);
    assert_eq!(player.hud.hotbar.block(), Some(2));
}

#[test]
fn the_menu_leads_to_settings_and_back_to_the_game() {
    let mut player = Player::new(Settings::default());
    player.hud.press(KeyCode::Escape);
    let settings = player.find("Settings");
    player.click(settings, PointerButton::Primary);
    assert_eq!(player.hud.screen, Screen::Settings);
    let back = player.find("Back");
    player.click(back, PointerButton::Primary);
    let quit = player.find("Quit game");
    player.click(quit, PointerButton::Primary);
    assert!(player.hud.quit);
    let resume = player.find("Resume");
    player.click(resume, PointerButton::Primary);
    assert_eq!(player.hud.screen, Screen::Play);
}

#[test]
fn the_menu_leads_to_the_controls_and_back() {
    let mut player = Player::new(Settings::default());
    player.hud.press(KeyCode::Escape);
    let controls = player.find("Controls");
    player.click(controls, PointerButton::Primary);
    assert_eq!(player.hud.screen, Screen::Controls);
    let back = player.find("Back");
    player.click(back, PointerButton::Primary);
    assert_eq!(player.hud.screen, Screen::Menu);

    let controls = player.find("Controls");
    player.click(controls, PointerButton::Primary);
    player.hud.press(KeyCode::Digit4);
    assert_eq!(player.hud.hotbar.selected, 0);
    player.hud.press(KeyCode::Escape);
    assert_eq!(player.hud.screen, Screen::Menu);
}

#[test]
fn a_hint_for_the_hook_shows_only_while_playing_and_leaves_the_crosshair_free() {
    let mut player = Player::new(Settings::default());
    (player.hud.captured, player.hud.crosshair) = (true, true);
    player.draw(vec![]);
    let marks = |player: &mut Player| -> Vec<Rect> {
        let shapes = player.draw(vec![]);
        let rects = shapes.iter().map(Shape::visual_bounding_rect);
        rects
            .filter(|rect| rect.width() <= 5. && rect.height() <= 5.)
            .collect()
    };
    let without = marks(&mut player).len();
    let middle = Rect::from_min_size(Pos2::ZERO, player.size).center();
    for (landing, center) in [([0., 0.], middle), ([0.5, -0.25], middle + vec2(90., -45.))] {
        player.hud.landing = Some(landing);
        let found = marks(&mut player);
        assert!(found.len() > without);
        let around = found.iter().filter(|rect| {
            let far = (rect.center() - center).abs();
            far.x.max(far.y) < 10.
        });
        let around: Vec<_> = around.collect();
        assert_eq!(around.len(), found.len() - without);
        // The crosshair has arms of 5.5 points with its edge.
        assert!(around.iter().all(|rect| {
            let far = (rect.center() - center).abs();
            far.x.min(far.y) > 5.5
        }));
    }
    player.hud.screen = Screen::Menu;
    player.draw(vec![]);
    let menu = player.draw(vec![]).len();
    player.hud.landing = None;
    assert_eq!(player.draw(vec![]).len(), menu);
}

/// The marks around the crosshair are as far from it on every side, wherever its middle rounds to.
#[test]
fn the_marks_of_a_draw_close_evenly_around_the_crosshair() {
    for size in [
        vec2(640., 360.),
        vec2(641., 361.),
        vec2(640.5, 359.7),
        vec2(853.3, 480.),
    ] {
        for part in [0.01, 0.3, 0.62, 1.] {
            let mut player = Player::new(Settings::default());
            player.size = size;
            (player.hud.captured, player.hud.crosshair) = (true, true);
            let mut rects = || -> Vec<Rect> {
                player.draw(vec![]);
                let shapes = player.draw(vec![]);
                shapes.iter().map(Shape::visual_bounding_rect).collect()
            };
            let cross = rects();
            player.hud.draw = Some(part);
            player.draw(vec![]);
            let marks = player.draw(vec![]);
            let mut marks: Vec<_> = marks.iter().map(Shape::visual_bounding_rect).collect();
            marks.retain(|rect| !cross.contains(rect));
            let around = |size: Vec2| cross.iter().find(|rect| rect.size() == size).unwrap();
            let (wide, high) = (around(vec2(11., 3.)), around(vec2(3., 11.)));
            let edges: Vec<_> = marks
                .iter()
                .filter(|rect| rect.width().max(rect.height()) == 7.)
                .collect();
            assert_eq!(edges.len(), 4, "{size:?} {part}");
            let gaps = [
                edges[0].left() - wide.right(),
                wide.left() - edges[1].right(),
                edges[2].top() - high.bottom(),
                high.top() - edges[3].bottom(),
            ];
            assert!(
                gaps.iter().all(|gap| *gap == gaps[0]),
                "{size:?} {part}: {gaps:?}"
            );
            assert!(gaps[0] >= 1., "{gaps:?}");
            assert!(
                edges[..2]
                    .iter()
                    .all(|rect| rect.y_range() == wide.y_range())
            );
            assert!(
                edges[2..]
                    .iter()
                    .all(|rect| rect.x_range() == high.x_range())
            );
        }
    }
}

#[test]
fn the_controls_name_every_key_and_mouse_button() {
    let mut player = Player::new(Settings::default());
    player.hud.screen = Screen::Controls;
    let texts = player.texts();
    for control in [
        "W A S D: Move",
        "Mouse: Look",
        "Space: Jump",
        "Left Ctrl or W W: Run",
        "Left Shift: Sneak",
        "E: Crawl",
        "Q: Roll",
        "V: Toggle flight",
        "Left Ctrl or W W: Fly fast",
        "Space: Fly up or rise",
        "Left Shift: Down or dive",
        "Z X C: Use gadget",
        "Tap its key: Shoot hook",
        "Tap on rope: Let go",
        "Hold on rope: Reel in",
        "W A S D on rope: Swing",
        "Space in swing: Kick off",
        "Left Shift: Let out rope",
        "Left click: Strike or break",
        "Right click: Use or place",
        "Hold right click: Heavy strike",
        "B: Inventory",
        "M: Map",
        "1 to 9: Hotbar slot",
        "Wheel: Scroll slots",
        "F1: Hide interface",
        "F3: Diagnostics",
        "F5: Camera",
        "Left Ctrl + Wheel: Zoom",
        "Escape: Menu",
    ] {
        assert!(texts.contains(&control.into()), "no {control} in {texts:?}");
    }
}

#[test]
fn movement_keys_on_the_controls_screen_send_the_named_intent() {
    let mut player = Player::new(Settings::default());
    player.hud.screen = Screen::Controls;
    let rows = player.texts();
    let press = |key, row: &str| {
        assert!(rows.iter().any(|text| text == row), "missing {row}");
        let mut game = crate::Game::new();
        game.press_key(key, false);
        game.update_input(true);
        game.last_intent.unwrap()
    };
    let movement = "W A S D: Move";
    assert_eq!(press(KeyCode::KeyW, movement).forward, 1.);
    assert_eq!(press(KeyCode::KeyS, movement).forward, -1.);
    assert_eq!(press(KeyCode::KeyA, movement).right, -1.);
    assert_eq!(press(KeyCode::KeyD, movement).right, 1.);
    assert!(press(KeyCode::ControlLeft, "Left Ctrl or W W: Run").running);
    assert!(press(KeyCode::ControlLeft, "Left Ctrl or W W: Fly fast").running);
    assert!(press(KeyCode::ShiftLeft, "Left Shift: Sneak").sneaking);
    assert!(press(KeyCode::KeyE, "E: Crawl").crawling);
    assert!(press(KeyCode::KeyQ, "Q: Roll").rolling);
    assert_eq!(press(KeyCode::KeyQ, "Q: Roll").roll_request, 1);
    assert_eq!(press(KeyCode::KeyV, "V: Toggle flight").flight_request, 1);
    assert_eq!(press(KeyCode::Space, "Space: Jump").jump_request, 1);
    assert!(press(KeyCode::Space, "Space in swing: Kick off").jump);
    assert!(press(KeyCode::ShiftLeft, "Left Shift: Let out rope").sneaking);
    // Each key belongs to one slot, and nothing else.
    let without = press(KeyCode::KeyG, movement);
    for (i, key) in [KeyCode::KeyZ, KeyCode::KeyX, KeyCode::KeyC]
        .into_iter()
        .enumerate()
    {
        let intent = press(key, "Z X C: Use gadget");
        for (slot, gadget) in intent.gadgets.0.iter().enumerate() {
            assert_eq!(
                (gadget.press.count, gadget.held),
                ((slot == i) as u64, slot == i)
            );
        }
        let gadgets = without.gadgets;
        assert!(crate::Intent { gadgets, ..intent } == without);
    }
    assert_eq!(without.gadgets, Default::default());
    // G is kept for dropping items, and F and R are free.
    let idle = press(KeyCode::F2, movement);
    for key in [KeyCode::KeyG, KeyCode::KeyF, KeyCode::KeyR] {
        assert!(press(key, movement) == idle);
    }
}

#[test]
fn the_controls_fit_the_smallest_window() {
    let mut player = Player::new(Settings::default());
    player.size = vec2(480.0, 360.0);
    player.hud.screen = Screen::Controls;
    player.hud.settings.show_fps = false;
    player.draw(vec![]);
    let window = Rect::from_min_size(Pos2::ZERO, player.size);
    let mut texts: Vec<(String, Rect)> = Vec::new();
    for shape in player.draw(vec![]) {
        let rect = shape.visual_bounding_rect();
        assert!(
            !rect.is_positive() || window.contains_rect(rect),
            "{shape:?}"
        );
        if let Shape::Text(text) = shape {
            texts.push((text.galley.text().to_owned(), rect));
        }
    }
    for (i, (text, rect)) in texts.iter().enumerate() {
        for (other, place) in &texts[i + 1..] {
            // Each text lies on its own shadow.
            assert!(
                text == other || !rect.intersects(*place),
                "{text} on {other}"
            );
        }
    }
}

#[test]
fn sliders_change_the_view_distance() {
    let mut player = Player::new(Settings {
        detail: None,
        ..Settings::default()
    });
    player.hud.screen = Screen::Settings;
    let middle = player.find("Far terrain rings: 3 (+1232 blocks)");
    player.drag(middle, middle + vec2(SETTINGS_WIDTH / 2.0, 0.0));
    assert_eq!(player.hud.settings.rings, 5);
    player.find("You see up to 5632 blocks far.");
    assert_eq!(player.hud.settings.near, 11);
    // Tab reaches each slider, and the arrow keys move it.
    let key = |key| Event::Key {
        key,
        physical_key: None,
        pressed: true,
        repeat: false,
        modifiers: Default::default(),
    };
    player.click(middle, PointerButton::Primary);
    assert_eq!(player.hud.settings.rings, 3);
    for _ in 0..3 {
        player.frame(vec![key(egui::Key::Tab)]);
        player.frame(vec![]);
    }
    player.frame(vec![key(egui::Key::ArrowRight)]);
    assert_eq!(player.hud.settings.rings, 4);
}

#[test]
fn full_detail_and_rings_return_when_the_loaded_radius_allows_them() {
    let mut player = Player::new(Settings {
        detail: None,
        rings: 5,
        ..Settings::default()
    });
    player.hud.screen = Screen::Settings;
    let edge = vec2(SETTINGS_WIDTH / 2.0, 0.0);
    let detail = player.find("Full detail: 176 blocks");
    player.drag(detail, detail + edge);
    player.find("Full detail: 704 blocks");
    player.find("Far terrain rings: 3 (+4928 blocks)");
    player.find("You see up to 5632 blocks far.");
    player.drag(detail, detail - edge);
    player.find("Far terrain rings: 5 (+5456 blocks)");
    let loaded = player.find("Loaded: 176 blocks");
    player.drag(loaded, loaded + edge);
    player.find("Full detail: 256 blocks");
    player.find("Far terrain rings: 4 (+3840 blocks)");
    player.drag(loaded, loaded - edge);
    player.find("Loaded: 32 blocks");
    player.find("Full detail: 176 blocks");
    player.find("Far terrain rings: 5 (+5456 blocks)");
}

#[test]
fn a_small_near_radius_brings_the_rings_it_needs() {
    let mut player = Player::new(Settings {
        detail: None,
        ..Settings::default()
    });
    player.hud.screen = Screen::Settings;
    let near = player.find("Loaded: 176 blocks");
    let edge = vec2(SETTINGS_WIDTH / 2.0, 0.0);
    player.drag(near, near - edge);
    assert_eq!(player.hud.settings.near, 2);
    // Only four or five rings fit.
    let rings = player.find("Far terrain rings: 4 (+480 blocks)");
    // Start on the four-ring side. The midpoint now selects five.
    player.drag(rings - edge * 0.5, rings - edge);
    player.find("Far terrain rings: 4 (+480 blocks)");
    player.find("You see up to 512 blocks far.");
    player.drag(near, near + edge);
    player.find("Full detail: 256 blocks");
    player.find("Far terrain rings: 3 (+1792 blocks)");
}

#[test]
fn the_menu_passes_time_and_chooses_the_weather() {
    let mut player = Player::new(Settings::default());
    player.hud.screen = Screen::Menu;
    assert!(!player.texts().iter().any(|text| text.contains("Time")));
    player.hud.sky = Some((18.51, "changing".to_owned()));
    let time = player.find("Time: 18:30");
    player.click(time, PointerButton::Primary);
    assert_eq!(player.hud.wish.take(), Some(Wish::Hours(3.0)));
    let weather = player.find("Weather: changing");
    player.click(weather, PointerButton::Primary);
    assert_eq!(player.hud.wish.take(), Some(Wish::Weather("clear")));
    player.hud.sky = Some((0.0, "storm".to_owned()));
    let weather = player.find("Weather: storm");
    player.click(weather, PointerButton::Primary);
    assert_eq!(player.hud.wish.take(), Some(Wish::Weather("changing")));
}

#[test]
fn frames_can_be_limited_or_set_free() {
    let mut player = Player::new(Settings::default());
    player.hud.screen = Screen::Settings;
    let slider = player.find("FPS limit: screen");
    let edge = vec2(SETTINGS_WIDTH / 2.0, 0.0);
    player.drag(slider, slider - edge);
    assert_eq!(player.hud.settings.fps_limit, Some(30));
    player.find("FPS limit: 30");
    player.drag(slider, slider + edge);
    assert_eq!(player.hud.settings.fps_limit, None);

    let vsync = player.find("V-sync: on");
    player.click(vsync, PointerButton::Primary);
    assert!(!player.hud.settings.vsync);
    player.find("FPS limit: unlimited");
}

#[test]
fn camera_effects_can_be_turned_off() {
    let mut player = Player::new(Settings::default());
    player.hud.screen = Screen::Settings;
    let effects = player.find("Camera effects: on");
    player.click(effects, PointerButton::Primary);
    assert!(!player.hud.settings.camera_effects);
    player.find("Camera effects: off");
}

#[test]
fn main_hand_switches_from_right_to_left() {
    let mut player = Player::new(Settings::default());
    player.hud.screen = Screen::Settings;
    let right = player.find("Main hand: right");
    player.click(right, PointerButton::Primary);
    player.find("Main hand: left");
}

#[test]
fn settings_can_be_reset() {
    let mut player = Player::new(Settings {
        near: 6,
        detail: None,
        rings: 2,
        ..Settings::default()
    });
    player.hud.screen = Screen::Settings;
    let texts = player.texts();
    assert!(
        texts.contains(&"You see up to 384 blocks far.".into()),
        "{texts:?}"
    );
    let reset = player.find("Reset to defaults");
    player.click(reset, PointerButton::Primary);
    assert_eq!(
        (player.hud.settings.near, player.hud.settings.rings),
        (11, 3)
    );
    player.find("Full detail: 352 blocks");
    player.find("You see up to 2816 blocks far.");
}

#[test]
fn blocks_are_clicked_dragged_and_removed_in_the_hotbar() {
    let mut player = Player::new(Settings::default());
    assert_eq!(
        player.hud.hotbar.slots[..4],
        [block(1), block(2), block(3), None]
    );
    player.hud.press(KeyCode::KeyB);
    player.hud.press(KeyCode::Digit5);
    let glass = player.pick("Glass");
    player.click(glass, PointerButton::Primary);
    assert_eq!(player.hud.hotbar.slots[4], None);
    let fifth = player.find("5") - vec2(15., 0.);
    player.click(fifth, PointerButton::Primary);
    assert_eq!(player.hud.hotbar.slots[4], block(3));

    let oak = player.pick("Dark Oak");
    let eighth = player.find("8") - vec2(15., 0.);
    player.drag(oak, eighth);
    assert_eq!(player.hud.hotbar.slots[7], block(2));
    let first = player.find("1") - vec2(15., 0.);
    player.drag(first, eighth);
    assert_eq!(player.hud.hotbar.slots[0], block(2));
    assert_eq!(player.hud.hotbar.slots[7], block(1));
    player.drag(eighth, glass);
    assert_eq!(player.hud.hotbar.slots[7], None);
}

#[test]
fn a_weapon_goes_into_the_hotbar() {
    let mut player = Player::new(Settings::default());
    player.hud.press(KeyCode::KeyB);
    player.hud.press(KeyCode::Digit2);
    let sword = player.pick("Short Sword");
    let second = player.find("2") - vec2(15., 0.);
    player.drag(sword, second);
    let bar = &player.hud.hotbar;
    assert_eq!((bar.weapon(), bar.block()), (Some(1), None));
    assert_eq!(bar.slots[0], block(1));
}

#[test]
fn slots_show_what_the_engine_says_and_change_with_nothing_else() {
    let mut player = Player::new(Settings::default());
    let mut slots = vec![None; 39];
    (slots[0], slots[9], slots[38]) = (Some((3, 128)), Some((4, 17)), Some((HOOK, 1)));
    // An item that this client doesn't know.
    slots[1] = Some((99, 1));
    player.hud.set_slots(&slots);
    let stack = |number, name, amount| {
        let item = item(number, name);
        Some(Stack { item, amount })
    };
    assert_eq!(player.hud.hotbar.slots[..2], [stack(3, "stone", 128), None]);
    assert_eq!(player.hud.pack[0], stack(4, "dark_oak", 17));
    assert_eq!(player.hud.gadgets.slots, [None, None, gadget(HOOK)]);
    // The digits of 128 have 8, 11 and 13 squares, and those of 17 have 8 and 7.
    assert_eq!(player.digits(), 32);

    // What the player does is only a question.
    player.hud.press(KeyCode::KeyB);
    player.frame(vec![]);
    assert_eq!(player.digits(), 32 + 15);
    player.hud.take(item(5, "glass"), 0);
    assert_eq!(player.hud.hotbar.slots[0], stack(3, "stone", 128));
    let ask = Ask::Take {
        item: Some(5),
        slot: 0,
        amount: Some(1),
    };
    assert_eq!(player.hud.asks, [ask]);
}

#[test]
fn survival_moves_stacks_but_takes_and_throws_away_none() {
    let mut player = Player::new(Settings::default());
    player.hud.survival = true;
    player.hud.press(KeyCode::KeyB);
    let texts = player.texts();
    assert!(!texts.contains(&"All".into()), "{texts:?}");
    let first = player.find("1") - vec2(15., 0.);
    let eighth = player.find("8") - vec2(15., 0.);
    player.click(first, PointerButton::Secondary);
    assert_eq!(player.hud.hotbar.slots[0], block(1));
    player.click(eighth, PointerButton::Primary);
    assert_eq!(player.hud.hotbar.slots[7], block(1));
    assert_eq!(player.hud.hotbar.slots[0], None);
    let pack = Layout::cell(player.layout().pack, 0).center();
    player.drag(eighth, pack);
    assert_eq!(player.hud.pack[0], block(1));
    assert_eq!(player.hud.hotbar.slots[7], None);
}

#[test]
fn tabs_sort_the_items_and_a_box_beside_the_mouse_names_them() {
    let mut player = Player::new(Settings::default());
    player.hud.press(KeyCode::KeyB);
    let glass = player.pick("Glass");
    assert_eq!(player.tip(glass), ["Glass"]);
    let stack = Layout::cell(player.layout().pack, 0).center();
    assert!(player.tip(stack).is_empty());
    let gadgets = player.layout().tab(1).center();
    assert_eq!(player.tip(gadgets), ["Gadgets"]);
    player.click(gadgets, PointerButton::Primary);
    // In the order of the tab.
    for (i, name) in ["Buckler", "Grappling Hook"].into_iter().enumerate() {
        let place = player.place(i);
        assert_eq!(player.tip(place), [name]);
    }
    let after = player.place(2);
    assert!(player.tip(after).is_empty());
    // It is still open the next time.
    player.hud.press(KeyCode::KeyB);
    player.hud.press(KeyCode::KeyB);
    assert!(player.texts().contains(&"Gadgets".into()));
}

#[test]
fn the_search_takes_every_key_but_escape() {
    let mut player = Player::new(Settings::default());
    player.hud.press(KeyCode::KeyB);
    player.frame(vec![]);
    let search = player.layout().tab(2).center();
    player.click(search, PointerButton::Primary);
    let write = |player: &mut Player, code, letter: &str| {
        player.hud.press(code);
        player.frame(vec![Event::Text(letter.into())]);
    };
    write(&mut player, KeyCode::KeyB, "B");
    write(&mut player, KeyCode::Digit5, "5");
    assert_eq!(
        (player.hud.screen, player.hud.hotbar.selected),
        (Screen::Inventory, 0)
    );
    assert!(player.texts().contains(&"B5".into()));
    let first = player.place(0);
    assert!(player.tip(first).is_empty());
    let backspace = Event::Key {
        key: egui::Key::Backspace,
        physical_key: None,
        pressed: true,
        repeat: false,
        modifiers: Default::default(),
    };
    player.frame(vec![backspace]);
    assert_eq!(player.tip(first), ["Buckler", "All"]);
    player.hud.press(KeyCode::Escape);
    assert_eq!(player.hud.screen, Screen::Play);
    // The key that opens it again writes nothing, and every item is there.
    write(&mut player, KeyCode::KeyB, "b");
    assert_eq!(player.tip(first), ["Short Sword", "All"]);
}

#[test]
fn many_items_scroll_by_whole_rows() {
    let mut player = Player::new(Settings::default());
    // The first numbers are those of weapons and gadgets here.
    let numbers = 3..303;
    let items = numbers
        .clone()
        .map(|i| entry(i, &format!("item_{}", i - 3)));
    player.hud.set_items(items.collect());
    player.hud.picker = Picker::new(vec![tab("All", 3, numbers.collect())]);
    player.hud.press(KeyCode::KeyB);
    player.frame(vec![]);
    let (first, rows) = (player.place(0), player.layout().rows);
    let wheel = |player: &mut Player, lines: f32| {
        player.frame(vec![
            Event::PointerMoved(first),
            Event::MouseWheel {
                unit: egui::MouseWheelUnit::Line,
                source: egui::MouseWheelSource::Wheel,
                delta: vec2(0., lines),
                phase: egui::TouchPhase::Move,
                modifiers: Default::default(),
            },
        ]);
        player.tip(first)
    };
    assert_eq!(wheel(&mut player, -2.), ["Item 18"]);
    assert_eq!(wheel(&mut player, 1.), ["Item 9"]);
    assert_eq!(wheel(&mut player, 50.), ["Item 0"]);
    assert_eq!(
        wheel(&mut player, -500.),
        [format!("Item {}", 9 * (34 - rows))]
    );
    // The last place of the last row.
    let last = player.place(rows * 9 - 7);
    assert_eq!(player.tip(last), ["Item 299"]);
    // The bar goes back to the top.
    let grid = Layout::cell(player.layout().picker, 8);
    player.click(grid.right_top() + vec2(5., 1.), PointerButton::Primary);
    assert_eq!(player.tip(first), ["Item 0"]);
}

#[test]
fn a_stack_that_is_dropped_on_the_item_picker_is_gone() {
    let mut player = Player::new(Settings::default());
    player.hud.press(KeyCode::KeyB);
    let first = player.find("1") - vec2(15., 0.);
    let picker = player.place(3);
    player.drag(first, picker);
    assert_eq!(player.hud.hotbar.slots[..2], [None, block(2)]);
}

#[test]
fn both_panels_fit_every_window_whatever_the_plugins_bring() {
    for size in [
        vec2(480., 360.),
        vec2(640., 360.),
        vec2(853., 480.),
        vec2(500., 700.),
    ] {
        let screen = Rect::from_min_size(Pos2::ZERO, size);
        for tabs in 0..=39 {
            let layout = Layout::new(screen, Some(tabs));
            assert!(layout.rows >= 1);
            let places: Vec<Rect> = (0..=tabs).map(|i| layout.tab(i)).collect();
            for (i, tab) in places.iter().enumerate() {
                assert!(screen.contains_rect(*tab), "{size} {tabs} {tab}");
                assert!(
                    places[..i]
                        .iter()
                        .all(|other| !other.shrink(1.5).intersects(*tab))
                );
            }
            assert!(screen.contains_rect(layout.picker) && screen.contains_rect(layout.pack));
            assert!(!layout.picker.intersects(layout.pack));
            // The pack stays where it is, whatever stands above it.
            assert_eq!(layout.pack, Layout::new(screen, None).pack);
            let last = Layout::cell(layout.picker, layout.rows * COLUMNS - 1);
            assert!(layout.picker.contains_rect(last));
        }
        let pack = Layout::new(screen, None).pack;
        assert!(screen.contains_rect(pack));
        assert!(screen.bottom() - pack.bottom() < EDGE + 1.);
    }
}

#[test]
fn f3_toggles_diagnostics_without_changing_play_or_selection() {
    let mut player = Player::new(Settings::default());
    player.hud.press(KeyCode::Digit2);
    player.hud.position = Some([800, 64, -3]);
    for _ in 0..6 {
        player.frame(vec![]);
    }
    let ordinary = player.texts();
    assert!(
        !ordinary
            .iter()
            .any(|s| s.ends_with(" FPS") || s.starts_with("XYZ "))
    );
    player.hud.press(KeyCode::F3);
    let texts = player.texts();
    assert!(texts.contains(&"10 FPS".into()), "{texts:?}");
    assert!(texts.contains(&"XYZ 800 64 -3".into()));
    assert!(texts.contains(&"Dark Oak".into()));
    assert!(texts.contains(&"Click to play".into()));
    player.hud.press(KeyCode::F3);
    assert_eq!(player.texts(), ordinary);
    assert_eq!(player.hud.hotbar.selected, 1);
    player.hud.captured = true;
    let texts = player.texts();
    assert!(
        !texts
            .iter()
            .any(|text| text.contains("FPS") || text.contains("Click"))
    );
}

#[test]
fn every_screen_is_drawn_in_whole_square_pixels() {
    let mut player = Player::new(Settings::default());
    // Most windows are not a whole number of interface pixels large.
    player.size = vec2(2240.0 / 3.0, 1261.0 / 3.0);
    player.hud.captured = true;
    for screen in [
        Screen::Play,
        Screen::Inventory,
        Screen::Menu,
        Screen::Settings,
        Screen::Controls,
    ] {
        player.hud.screen = screen;
        player.draw(vec![]);
        for shape in player.draw(vec![]) {
            let corners = match &shape {
                Shape::Noop => continue,
                // The shade behind the menus covers the whole window.
                Shape::Rect(rect) if (rect.rect.size() - player.size).length() < 0.1 => continue,
                Shape::Rect(rect) => {
                    assert!(rect.stroke.is_empty() && rect.corner_radius == 0.0.into());
                    vec![rect.rect.min, rect.rect.max]
                }
                Shape::Text(text) => vec![text.pos],
                Shape::Mesh(mesh) => mesh.vertices.iter().map(|v| v.pos).collect(),
                other => panic!("{screen:?} draws {other:?}"),
            };
            for corner in corners {
                assert_eq!(corner, corner.round(), "{screen:?} {shape:?}");
            }
        }
    }
}

#[test]
fn neighbours_do_not_cover_the_frame_of_the_selected_slot() {
    let mut player = Player::new(Settings::default());
    let shapes = player.draw(vec![]);
    let rect = |shape: &Shape| match shape {
        Shape::Rect(shape) => Some((shape.rect, shape.fill)),
        _ => None,
    };
    let frame = shapes
        .iter()
        .rposition(|shape| rect(shape).is_some_and(|(_, fill)| fill == pixel::ACCENT))
        .expect("a frame around the first slot");
    let (edge, _) = rect(&shapes[frame]).unwrap();
    for later in shapes[frame + 1..].iter().filter_map(rect) {
        assert!(!later.0.shrink(0.5).intersects(edge), "{later:?}");
    }
}

#[test]
fn coordinates_stand_below_the_speed_and_can_be_hidden() {
    let mut player = Player::new(Settings::default());
    player.hud.press(KeyCode::F3);
    player.hud.position = Some([800, 64, -3]);
    player.hud.biome("open_sea".into());
    let speed = player.find("0 FPS");
    assert!(speed.y > 110., "F3 must clear the map");
    let position = player.find("XYZ 800 64 -3");
    assert!(position.y > speed.y + 10.0 && position.y < speed.y + 30.0);
    // Without the speed, they take its place.
    player.hud.settings.show_fps = false;
    assert_eq!(player.find("XYZ 800 64 -3").y, speed.y);

    player.hud.screen = Screen::Settings;
    let shown = player.find("F3 coordinates: on");
    player.click(shown, PointerButton::Primary);
    assert!(!player.hud.settings.show_position);
    player.hud.press(KeyCode::Escape);
    player.hud.press(KeyCode::Escape);
    assert!(!player.texts().iter().any(|text| text.contains("XYZ")));
}

impl Player {
    fn shortcuts(&mut self) -> Vec<(u8, f32)> {
        // Each label casts a shadow one pixel below the foreground.
        let mut rows: Vec<_> = self
            .frame(vec![])
            .into_iter()
            .filter_map(|(label, pos)| Some((label.parse::<u8>().ok()?, pos.y)))
            .collect();
        rows.sort_by(|a, b| a.1.total_cmp(&b.1));
        rows.as_chunks::<2>().0.iter().map(|pair| pair[0]).collect()
    }
}

#[test]
fn carousel_centers_every_number_without_reassigning_blocks() {
    use KeyCode::*;
    let mut player = Player::new(Settings::default());
    let mut expected = [7, 8, 9, 1, 2, 3, 4, 5, 6];
    for key in [
        Digit2, Digit3, Digit4, Digit5, Digit6, Digit7, Digit8, Digit9, Digit1,
    ] {
        player.hud.press(key);
        for _ in 0..4 {
            player.draw(vec![]);
        }
        let rows = player.shortcuts();
        assert_eq!(rows.iter().map(|row| row.0).collect::<Vec<_>>(), expected);
        assert!((rows[4].1 - 180.).abs() <= 1.);
        assert_eq!(
            player.hud.hotbar.block(),
            match expected[4] {
                n @ 1..=3 => Some(n.into()),
                _ => None,
            }
        );
        expected.rotate_left(1);
    }
}

#[test]
fn carousel_scrolls_through_both_ends_but_placement_changes_immediately() {
    let mut player = Player::new(Settings::default());
    player.shortcuts();
    for (steps, number, block) in [(-1, 9, None), (1, 1, Some(1))] {
        player.hud.hotbar.scroll(steps);
        assert_eq!(player.hud.hotbar.block(), block);
        let rows = player.shortcuts();
        let (_, y) = rows.iter().find(|row| row.0 == number).unwrap();
        assert!(
            (1.0..22.0).contains(&((*y - 180.) * steps as f32)),
            "{rows:?}"
        );
        for _ in 0..3 {
            player.draw(vec![]);
        }
        assert_eq!(player.shortcuts()[4].0, number);
    }
}

#[test]
fn old_compass_preference_is_ignored_on_load_and_dropped_on_save() {
    let settings: Settings =
        serde_json::from_str(r#"{"compass":"Dynamic","minimap":"Hidden","left_handed":true}"#)
            .unwrap();
    assert!(settings.left_handed);
    assert_eq!(settings.minimap, settings::Visibility::Hidden);
    assert!(
        serde_json::to_value(settings)
            .unwrap()
            .get("compass")
            .is_none()
    );
}

#[test]
fn carousel_settings_survive_restart_and_fit_the_smallest_window() {
    let mut player = Player::new(Settings::default());
    player.size = vec2(480., 360.);
    player.hud.screen = Screen::Settings;
    for label in [
        "Main hand: right",
        "Bar: Always",
        "HUD: Auto",
        "Health: Always",
        "Thirst: Always",
        "Breath: Always",
        "Hunger: Always",
        "Map: Always",
    ] {
        let pos = player.find(label);
        player.click(pos, PointerButton::Primary);
    }
    let bytes = serde_json::to_vec(&player.hud.settings).unwrap();
    let mut next = Player::new(serde_json::from_slice(&bytes).unwrap());
    next.size = player.size;
    next.hud.screen = Screen::Settings;
    next.find("Main hand: left");
    next.find("Bar: Dynamic");
    next.find("Map: Dynamic");
    assert!(!next.texts().iter().any(|s| s.starts_with("Compass:")));
    next.find("Health: Dynamic");
    next.find("Thirst: Dynamic");
    next.find("Breath: Dynamic");
    next.find("Hunger: Dynamic");
    next.find("HUD: 1×");
    let window = Rect::from_min_size(Pos2::ZERO, next.size);
    for shape in next.draw(vec![]) {
        let rect = shape.visual_bounding_rect();
        assert!(
            !rect.is_positive() || window.contains_rect(rect),
            "{rect:?}"
        );
    }
}

#[test]
fn breath_tracks_the_dive_and_respects_visibility_and_creative() {
    use settings::Visibility::*;
    let mut player = Player::new(Settings {
        carousel: Hidden,
        health: Hidden,
        ..Settings::default()
    });
    let width = |player: &mut Player, dt| {
        player
            .advance(vec![], dt)
            .into_iter()
            .filter_map(|shape| match shape {
                Shape::Rect(r)
                    if r.fill.r() < 100
                        && r.fill.g() > 190
                        && r.fill.b() > 210
                        && r.rect.width() > 10. =>
                {
                    Some(r.rect.width())
                }
                _ => None,
            })
            .fold(0.0, f32::max)
    };
    player.hud.set_health(true, Some(1.), 0);
    let full = width(&mut player, 1.);
    assert!(full > 40.);
    player.hud.settings.breath = Dynamic;
    assert_eq!(width(&mut player, 5.), 0.);
    player.hud.breath = Some(0.75);
    assert_eq!(width(&mut player, 1.), full * 0.75);
    assert_eq!(width(&mut player, 30.), full * 0.75);
    player.hud.settings.breath = Hidden;
    assert_eq!(width(&mut player, 1.), 0.);
    player.hud.settings.breath = Dynamic;
    player.hud.breath = Some(1.);
    assert_eq!(width(&mut player, 4.), 0.);
    player.hud.settings.breath = Always;
    player.hud.set_health(false, Some(0.5), 0);
    assert_eq!(width(&mut player, 1.), 0.);
}

#[test]
fn health_warning_stays_open_until_recovery_and_respects_mode_and_visibility() {
    use settings::Visibility::*;
    let mut player = Player::new(Settings {
        carousel: Hidden,
        ..Settings::default()
    });
    let red_width = |player: &mut Player, dt| {
        player
            .advance(vec![], dt)
            .into_iter()
            .filter_map(|shape| match shape {
                Shape::Rect(r)
                    if r.rect.top() < 20.
                        && r.fill.r() > r.fill.g().saturating_mul(2)
                        && r.rect.width() > 10. =>
                {
                    Some(r.rect.width())
                }
                _ => None,
            })
            .fold(0.0, f32::max)
    };
    assert_eq!(red_width(&mut player, 1.), 0.);
    player.hud.set_health(true, Some(1.), 0);
    let full = red_width(&mut player, 1.);
    assert!(full > 40.);
    player.hud.settings.health = Dynamic;
    assert_eq!(red_width(&mut player, 5.), 0.);
    player.hud.set_health(true, Some(0.5), 1);
    assert_eq!(red_width(&mut player, 1.), full / 2.);
    assert_eq!(red_width(&mut player, 30.), full / 2.);
    player.hud.settings.health = Hidden;
    assert_eq!(red_width(&mut player, 1.), 0.);
    player.hud.settings.health = Dynamic;
    player.hud.set_health(true, Some(1.), 1);
    assert_eq!(red_width(&mut player, 1.), full);
    assert_eq!(red_width(&mut player, 4.), 0.);
    player.hud.set_health(true, Some(1.), 2);
    assert_eq!(red_width(&mut player, 1.), full);
    player.hud.set_health(false, Some(1.), 2);
    assert_eq!(red_width(&mut player, 0.1), 0.);
}

#[test]
#[ignore = "replays the packaged engine snapshots from test-flight.exs"]
fn packaged_survival_journey() {
    let path = std::path::PathBuf::from(std::env::var_os("WYRAM_DATA_DIR").unwrap())
        .join("journey/snapshots.json");
    let packets: [crate::ServerPacket; 4] =
        serde_json::from_slice(&std::fs::read(path).unwrap()).unwrap();
    let mut game = crate::Game::new();
    let mut player = Player::new(Settings::default());
    let mut injury = 0.;
    for (index, packet) in packets.into_iter().enumerate() {
        if index == 2 {
            game = crate::Game::new();
        }
        game.apply_server_packet(packet);
        let hud = &game.hud;
        assert_eq!(hud.survival, matches!(index, 0 | 3));
        let health = hud.health.unwrap();
        match index {
            0 => {
                assert!(health > 0. && health < 1.);
                injury = health;
            }
            1 | 2 => assert_eq!(health, injury),
            _ => assert!(health > injury && health < 1.),
        }
        assert!(hud.thirst.unwrap() < hud.hunger.unwrap());
        assert_eq!(hud.breath, Some(1.));
        std::mem::swap(&mut game.hud, &mut player.hud);
        let visible = player.advance(vec![], 1.).iter().any(|shape| matches!(shape,
            Shape::Rect(r) if r.rect.top() < 20. && r.fill.r() > r.fill.g().saturating_mul(2) && r.rect.width() > 10.));
        assert_eq!(visible, player.hud.survival);
        std::mem::swap(&mut game.hud, &mut player.hud);
    }
}

#[test]
fn a_change_during_collapse_places_glass_before_the_next_frame_in_either_hand() {
    let mut player = Player::new(Settings {
        carousel: settings::Visibility::Dynamic,
        ..Settings::default()
    });
    player.size = vec2(960., 540.);
    player.hud.press(KeyCode::Digit1);
    for _ in 0..35 {
        player.draw(vec![]);
    }
    assert_eq!(player.shortcuts().len(), 7);
    assert_eq!(player.shortcuts().len(), 5);

    let mut game = crate::Game::new();
    game.position = glam::Vec3::new(8.5, 3.5, 8.5);
    game.pitch = 0.;
    game.yaw = 0.;
    let mut bytes = vec![0; wyram_core::BYTE_COUNT];
    bytes[((3 * 16 + 4) * 16 + 8) * 2] = 1;
    game.world.receive_packed([0, 0, 0], 1, bytes);
    game.hud = player.hud;
    game.press_key(KeyCode::Digit9, false);
    game.press_key(KeyCode::Digit3, false);

    let place = |game: &mut crate::Game| {
        let (out, writer) = crate::outbound::Outbound::start(Vec::new(), |_| panic!("edit failed"));
        game.outbound = Some(out);
        game.edit(true);
        game.outbound = None;
        let data = writer.join().unwrap().unwrap();
        let edit: serde_json::Value = serde_json::from_slice(&data[4..]).unwrap();
        assert_eq!(edit["slot"], 2);
        assert_eq!(edit["z"], 5);
        edit
    };
    let right = place(&mut game);
    player.hud = game.hud;
    player.hud.press(KeyCode::Escape);
    for label in [
        "Settings",
        "Main hand: right",
        "HUD: Auto",
        "Back",
        "Resume",
    ] {
        let button = player.find(label);
        player.click(button, PointerButton::Primary);
    }
    game.hud = player.hud;
    let dir = std::env::temp_dir().join(format!("wyram-hands-{}", std::process::id()));
    let path = dir.join("client.json");
    game.settings_file = Some(path.clone());
    game.apply_settings();
    assert_eq!(place(&mut game), right);
    let saved = Settings::load(Some(&path));
    assert!(saved.left_handed);
    assert_eq!(saved.hud_scale, 1);
    assert_eq!(saved.carousel, settings::Visibility::Dynamic);
    std::fs::remove_file(path).unwrap();
    std::fs::remove_dir(dir).unwrap();
}

#[test]
fn a_weapon_changes_no_block_and_is_put_away_before_the_next_edit() {
    let mut game = crate::Game::new();
    game.position = glam::Vec3::new(8.5, 3.5, 8.5);
    (game.yaw, game.pitch) = (0., 0.);
    let mut bytes = vec![0; wyram_core::BYTE_COUNT];
    bytes[((3 * 16 + 4) * 16 + 8) * 2] = 1;
    game.world.receive_packed([0, 0, 0], 1, bytes);
    game.hud = Player::new(Settings::default()).hud;
    game.hud.survival = true;
    let weapon = Item {
        strikes: Some(0),
        ..Item::default()
    };
    game.hud.hotbar.slots[1] = Some(weapon.into());

    let mut sent = |act: &dyn Fn(&mut crate::Game)| -> Vec<serde_json::Value> {
        let (out, writer) = crate::outbound::Outbound::start(Vec::new(), |_| panic!("edit failed"));
        game.outbound = Some(out);
        act(&mut game);
        game.outbound = None;
        let data = writer.join().unwrap().unwrap();
        let (mut packets, mut rest) = (Vec::new(), &data[..]);
        while let Some((size, more)) = rest.split_first_chunk() {
            let (packet, more) = more.split_at(u32::from_be_bytes(*size) as usize);
            packets.push(serde_json::from_slice(packet).unwrap());
            rest = more;
        }
        packets
    };
    let armed = sent(&|game| {
        game.hud.hotbar.select(1);
        game.update_input(true);
        game.edit(false);
        game.edit(true);
    });
    assert_eq!(armed.len(), 1, "{armed:?}");
    assert_eq!(
        (&armed[0]["type"], &armed[0]["slot"]),
        (&"input".into(), &1.into())
    );

    let after = sent(&|game| {
        game.hud.hotbar.select(0);
        game.edit(false);
        game.edit(true);
    });
    let kinds: Vec<_> = after.iter().map(|packet| &packet["type"]).collect();
    assert_eq!(kinds, ["input", "edit", "edit"]);
    assert_eq!(after[0]["slot"], 0);
    // The left button names no slot, the right one the slot to place from.
    assert!(after[1]["slot"].is_null());
    assert_eq!(after[2]["slot"], 0);
}

#[test]
fn dynamic_carousel_opens_in_pairs_and_reverses_during_collapse() {
    let mut player = Player::new(Settings {
        carousel: settings::Visibility::Dynamic,
        ..Settings::default()
    });
    assert!(player.shortcuts().is_empty());
    player.hud.press(KeyCode::Digit1);
    for expected in [
        vec![1],
        vec![9, 1, 2],
        vec![8, 9, 1, 2, 3],
        vec![7, 8, 9, 1, 2, 3, 4],
        vec![6, 7, 8, 9, 1, 2, 3, 4, 5],
    ] {
        assert_eq!(
            player
                .shortcuts()
                .into_iter()
                .map(|row| row.0)
                .collect::<Vec<_>>(),
            expected
        );
    }
    for _ in 0..30 {
        assert_eq!(player.shortcuts().len(), 9);
    }
    for count in [7, 5, 3] {
        assert_eq!(player.shortcuts().len(), count);
    }
    player.hud.press(KeyCode::Digit9);
    player.hud.press(KeyCode::Digit3);
    assert_eq!(player.hud.hotbar.block(), Some(3));
    assert_eq!(player.shortcuts().len(), 5);
    for _ in 0..4 {
        player.draw(vec![]);
    }
    assert_eq!(player.shortcuts()[4].0, 3);
    for _ in 0..27 {
        player.draw(vec![]);
    }
    for count in [7, 5, 3, 1, 0] {
        assert_eq!(player.shortcuts().len(), count);
    }
}

#[test]
fn dynamic_carousel_fades_the_center_after_assignment_and_hidden_suppresses_it() {
    use settings::Visibility::*;
    let mut player = Player::new(Settings {
        carousel: Dynamic,
        ..Settings::default()
    });
    player.hud.press(KeyCode::KeyB);
    let glass = player.pick("Glass");
    let first = player.find("1") - vec2(15., 0.);
    player.drag(glass, first);
    player.hud.press(KeyCode::KeyB);
    assert_eq!(player.hud.hotbar.block(), Some(3));
    let frame_alpha = |player: &mut Player, dt| {
        player
            .advance(vec![], dt)
            .into_iter()
            .filter_map(|shape| match shape {
                Shape::Rect(r) if r.rect.center().x < 45. => Some(r.fill.a()),
                _ => None,
            })
            .max()
    };
    let fading = frame_alpha(&mut player, 0.05).unwrap();
    assert!((120..=135).contains(&fading), "{fading}");
    assert_eq!(frame_alpha(&mut player, 0.05), Some(255));
    assert_eq!(frame_alpha(&mut player, 3.85), Some(fading));
    assert_eq!(frame_alpha(&mut player, 0.06), None);
    player.hud.settings.carousel = Hidden;
    player.hud.hotbar.scroll(-1);
    assert!(player.shortcuts().is_empty());
    assert_eq!(frame_alpha(&mut player, 0.5), None);
    player.hud.press(KeyCode::KeyB);
    assert_eq!(player.shortcuts().len(), 9);
}

#[test]
fn f3_remembers_field_choices_but_starts_closed_after_restart() {
    let path = std::env::temp_dir().join(format!("wyram-f3-{}.json", std::process::id()));
    for (label, fps, xyz) in [
        ("F3 FPS: on", false, true),
        ("F3 coordinates: on", true, false),
    ] {
        let mut player = Player::new(Settings::default());
        player.hud.press(KeyCode::F3);
        player.hud.screen = Screen::Settings;
        let choice = player.find(label);
        player.click(choice, PointerButton::Primary);
        player.hud.settings.save(&path).unwrap();
        let mut next = Player::new(Settings::load(Some(&path)));
        next.hud.position = Some([1, 2, 3]);
        let fields = |player: &mut Player| {
            let texts = player.texts();
            (
                texts.iter().any(|s| s.ends_with(" FPS")),
                texts.contains(&"XYZ 1 2 3".into()),
            )
        };
        assert_eq!(fields(&mut next), (false, false));
        next.hud.press(KeyCode::F3);
        assert_eq!(fields(&mut next), (fps, xyz));
        next.hud.press(KeyCode::F1);
        assert_eq!(fields(&mut next), (false, false));
        next.hud.press(KeyCode::F1);
        assert_eq!(fields(&mut next), (fps, xyz));
    }
    std::fs::remove_file(path).unwrap();
}

#[test]
fn thirst_warns_at_half_and_respects_its_own_visibility() {
    use settings::Visibility::*;
    let mut player = Player::new(Settings {
        health: Hidden,
        carousel: Hidden,
        ..Settings::default()
    });
    let blue = |p: &mut Player, dt| {
        p.advance(vec![], dt)
            .into_iter()
            .filter_map(|shape| match shape {
                Shape::Rect(r) if r.rect.top() < 40. && r.fill.b() > 200 && r.fill.r() < 100 => {
                    Some(r.rect.width())
                }
                _ => None,
            })
            .fold(0., f32::max)
    };
    player.hud.set_health(true, Some(1.), 0);
    player.hud.thirst = Some(1.);
    let full = blue(&mut player, 1.);
    assert!(full > 40.);
    player.hud.settings.thirst = Dynamic;
    player.hud.thirst = Some(0.501);
    assert_eq!(blue(&mut player, 5.), 0.);
    player.hud.thirst = Some(0.5);
    assert_eq!(blue(&mut player, 1.), full / 2.);
    assert_eq!(blue(&mut player, 30.), full / 2.);
    player.hud.settings.thirst = Hidden;
    assert_eq!(blue(&mut player, 1.), 0.);
    player.hud.settings.thirst = Always;
    player.hud.set_health(false, Some(1.), 0);
    assert_eq!(blue(&mut player, 1.), 0.);
}

#[test]
fn hunger_warns_at_half_and_respects_its_own_visibility() {
    use settings::Visibility::*;
    let mut player = Player::new(Settings {
        health: Hidden,
        carousel: Hidden,
        ..Settings::default()
    });
    let amber = |p: &mut Player, dt| {
        p.advance(vec![], dt)
            .into_iter()
            .filter_map(|shape| match shape {
                Shape::Rect(r) if r.fill == egui::Color32::from_rgb(248, 175, 49) => {
                    Some(r.rect.width())
                }
                _ => None,
            })
            .fold(0., f32::max)
    };
    player.hud.set_health(true, Some(1.), 0);
    player.hud.hunger = Some(1.);
    let full = amber(&mut player, 1.);
    assert!(full > 40.);
    player.hud.settings.hunger = Dynamic;
    player.hud.hunger = Some(0.501);
    assert_eq!(amber(&mut player, 5.), 0.);
    player.hud.hunger = Some(0.5);
    assert_eq!(amber(&mut player, 1.), full / 2.);
    assert_eq!(amber(&mut player, 30.), full / 2.);
    player.hud.settings.hunger = Hidden;
    assert_eq!(amber(&mut player, 1.), 0.);
    player.hud.settings.hunger = Always;
    player.hud.set_health(false, Some(1.), 0);
    assert_eq!(amber(&mut player, 1.), 0.);
}

#[test]
fn dynamic_map_label_stays_between_map_and_f3_during_reveal() {
    let mut player = Player::new(Settings {
        minimap: settings::Visibility::Dynamic,
        ..Default::default()
    });
    player.size = vec2(480., 360.);
    player.hud.press(KeyCode::F3);
    player.hud.position = Some([1, 2, 3]);
    player.hud.settings.show_fps = false;
    player.hud.biome("open_sea".into());
    let coordinates = player.find("XYZ 1 2 3");
    player.hud.biome("high_meadows".into());
    let partial = player.find("High Meadows");
    let open = player.find("High Meadows");
    assert_eq!(partial, open);
    assert!((95.0..110.).contains(&open.y) && (open.x - 408.).abs() <= 2.);
    assert_eq!(coordinates.y, player.find("XYZ 1 2 3").y);
    assert!(coordinates.y > open.y + 16.);
    player
        .hud
        .biome("very_long_high_meadows_of_the_northern_mountains".into());
    let text = player
        .draw(vec![])
        .into_iter()
        .find_map(|shape| match shape {
            Shape::Text(text) if text.galley.text().starts_with("Very Long") => Some(text),
            _ => None,
        })
        .unwrap();
    assert!(text.galley.elided);
    assert!(text.galley.size().x <= 128.);
    assert_eq!(text.galley.rows.len(), 1);
}

#[test]
fn biome_change_reveals_the_dynamic_map_and_m_overrides_hidden() {
    use settings::Visibility::*;
    let mut player = Player::new(Settings {
        minimap: Dynamic,
        ..Default::default()
    });
    player.hud.navigation.start = Some([0., 0.]);
    player.hud.biome("open_sea".into());
    assert!(!player.texts().contains(&"Open Sea".into()));
    player.advance(vec![], 5.);
    player.hud.biome("open_sea".into());
    assert!(!player.texts().contains(&"Open Sea".into()));
    player.hud.biome("high_meadows".into());
    assert!(player.texts().contains(&"High Meadows".into()));
    player.hud.biome("open_sea".into());
    assert!(player.texts().contains(&"Open Sea".into()));
    player.hud.biome("high_meadows".into());
    player.hud.settings.minimap = Hidden;
    assert!(!player.texts().contains(&"High Meadows".into()));
    player.hud.press(KeyCode::KeyM);
    assert!(player.draw(vec![]).iter().any(|shape| matches!(shape,
        Shape::Rect(r) if r.rect.width() > 360. && r.rect.center() == egui::pos2(320., 180.)
    )));
    assert!(!player.texts().contains(&"High Meadows".into()));
    player.hud.press(KeyCode::Escape);
    assert_eq!(player.hud.screen, Screen::Play);
}

#[test]
fn a_short_view_distance_magnifies_terrain_and_drops_forgotten_tiles() {
    let mut player = Player::new(Settings {
        near: 2,
        ..Default::default()
    });
    player.hud.navigation.start = Some([0., 0.]);
    player.hud.navigation.look([-32., -32.], 0.);
    player.hud.navigation.update([-1, -1], vec![1; 1024]);
    let width = |player: &mut Player| {
        player
            .draw(vec![])
            .into_iter()
            .find_map(|shape| match shape {
                Shape::Mesh(mesh) if mesh.texture_id != egui::TextureId::default() => {
                    Some(mesh.calc_bounds().width())
                }
                _ => None,
            })
    };
    // The first ring only reaches 64 blocks here. The minimap must fit inside it.
    assert!(width(&mut player).unwrap() >= 48.);
    player.hud.press(KeyCode::KeyM);
    assert!(width(&mut player).unwrap() >= 132.);
    player.hud.navigation.update([-1, -1], vec![]);
    assert_eq!(width(&mut player), None);
}

#[test]
fn vital_icons_and_fills_leave_the_world_visible() {
    use settings::Visibility::Always;
    let mut player = Player::new(Settings {
        health: Always,
        thirst: Always,
        hunger: Always,
        breath: Always,
        ..Settings::default()
    });
    player.hud.set_health(true, Some(0.5), 0);
    player.hud.thirst = Some(0.5);
    player.hud.hunger = Some(0.5);
    player.hud.breath = Some(0.5);
    let shapes = player.draw(vec![]);
    for row in 0..4 {
        let origin = egui::pos2(EDGE, EDGE + 13. * row as f32);
        let bounds = Rect::from_min_size(origin, vec2(93., 11.));
        let fill = Rect::from_min_size(origin + vec2(11., 3.), vec2(40., 5.));
        let mut icon = false;
        let mut bar = false;
        for shape in &shapes {
            if let Shape::Rect(r) = shape
                && bounds.intersects(r.rect)
            {
                if r.rect == fill {
                    bar = true;
                } else {
                    assert!(r.rect.right() <= origin.x + 10., "unexpected paint {r:?}");
                    icon = true;
                }
            }
        }
        assert!(icon && bar, "missing icon or half fill in row {row}");
    }
}

#[test]
fn selected_name_only_flashes_on_a_change() {
    let mut player = Player::new(Settings::default());
    let label = |player: &mut Player, dt| {
        player
            .advance(vec![], dt)
            .into_iter()
            .find_map(|shape| match shape {
                Shape::Text(t) if matches!(t.galley.text(), "Stone" | "Dark Oak" | "Glass") => {
                    Some((
                        t.galley.text().to_owned(),
                        t.galley.rows[0].visuals.mesh.vertices[0].color.a(),
                    ))
                }
                _ => None,
            })
    };
    assert_eq!(label(&mut player, 0.1), None);
    player.hud.press(KeyCode::Digit1);
    assert_eq!(label(&mut player, 0.1), None);
    player.hud.press(KeyCode::Digit2);
    assert_eq!(label(&mut player, 0.2), Some(("Dark Oak".into(), 255)));
    player.hud.press(KeyCode::Digit2);
    let (name, alpha) = label(&mut player, 1.9).unwrap();
    assert_eq!(name, "Dark Oak");
    assert!(alpha > 0 && alpha < 255);
    player.hud.press(KeyCode::Digit3);
    assert_eq!(label(&mut player, 0.2), Some(("Glass".into(), 255)));
    assert_eq!(label(&mut player, 1.6), Some(("Glass".into(), 255)));
    assert_eq!(label(&mut player, 0.5), None);
    player.hud.press(KeyCode::Digit3);
    assert_eq!(label(&mut player, 0.1), None);
}

#[test]
fn hidden_and_settings_changes_do_not_replay_the_selected_name() {
    use settings::Visibility::*;
    let mut player = Player::new(Settings::default());
    player.hud.press(KeyCode::Digit2);
    assert!(player.texts().contains(&"Dark Oak".into()));
    player.hud.settings.carousel = Dynamic;
    assert!(!player.texts().contains(&"Dark Oak".into()));
    player.hud.settings.carousel = Hidden;
    player.hud.press(KeyCode::Digit3);
    assert!(!player.texts().contains(&"Glass".into()));
    player.hud.settings.carousel = Always;
    assert!(!player.texts().contains(&"Glass".into()));
    player.hud.press(KeyCode::F1);
    player.hud.press(KeyCode::Digit1);
    assert!(player.texts().is_empty());
    player.hud.press(KeyCode::F1);
    assert!(!player.texts().contains(&"Stone".into()));
    player.hud.press(KeyCode::Digit2);
    assert!(player.texts().contains(&"Dark Oak".into()));
    player.hud.screen = Screen::Settings;
    player.draw(vec![]);
    player.hud.screen = Screen::Play;
    assert!(!player.texts().contains(&"Dark Oak".into()));
    player.hud.press(KeyCode::Digit9);
    assert!(!player.texts().contains(&"Dark Oak".into()));
}

#[test]
fn inventory_only_reveals_a_changed_selected_item_on_return_to_play() {
    let mut player = Player::new(Settings {
        carousel: settings::Visibility::Dynamic,
        ..Settings::default()
    });
    for changed in [true, false] {
        player.hud.press(KeyCode::KeyB);
        let glass = player.pick("Glass");
        let first = player.find("1") - vec2(15., 0.);
        player.drag(glass, first);
        player.hud.press(KeyCode::KeyB);
        assert_eq!(player.texts().contains(&"Glass".into()), changed);
        player.advance(vec![], 2.1);
        let texts = player.texts();
        assert!(texts.contains(&"1".into()));
        assert!(!texts.contains(&"Glass".into()));
    }
}

#[test]
fn both_maps_crop_square_terrain_cells_to_a_landscape_window() {
    for size in [vec2(480., 360.), vec2(960., 540.)] {
        let mut player = Player::new(Settings::default());
        player.hud.navigation.colors.extend([
            (1, [96, 140, 62]),
            (2, [122, 88, 60]),
            (3, [30, 112, 152]),
        ]);
        let mut surface = vec![1; 1024];
        surface[17] = 2;
        surface[18] = 3;
        player.hud.navigation.update([0, 0], surface);
        for large in [false, true] {
            let screen = Rect::from_min_size(Pos2::ZERO, size);
            let mut output = player.context.run_ui(
                RawInput {
                    screen_rect: Some(screen),
                    ..Default::default()
                },
                |ui| {
                    player
                        .hud
                        .navigation
                        .draw(ui, screen, &player.hud.settings, large);
                },
            );
            let uploads = std::mem::take(&mut output.textures_delta.set);
            output.textures_delta.clear();
            let (map, tile, texture) = output
                .shapes
                .iter()
                .find_map(|shape| match &shape.shape {
                    Shape::Mesh(mesh) if mesh.texture_id != egui::TextureId::default() => {
                        Some((shape.clip_rect, mesh.calc_bounds(), mesh.texture_id))
                    }
                    _ => None,
                })
                .expect("visible terrain");
            let upload = uploads.get(&texture);
            if large {
                assert!(upload.is_none(), "reuse the minimap texture");
            } else {
                let egui::ImageData::Color(image) = &upload.unwrap()[0].image;
                let [land, path, water] = image.pixels()[16..19] else {
                    unreachable!()
                };
                assert!(land.g() > land.r());
                assert!(path.r() > path.g() && path.r() > land.r() + 40);
                assert!(water.b() > water.g());
            }
            assert_eq!(tile.width(), tile.height());
            assert!((map.aspect_ratio() - 1.6).abs() < 0.02, "{map:?}");
            assert!(screen.contains_rect(map));
            if large {
                assert!(map.width() > 360.);
                assert_eq!(map.center(), screen.center());
            } else {
                assert!(map.left() > screen.center().x + 8.);
                assert!(map.bottom() < screen.center().y - 8.);
                assert_eq!(screen.right() - map.right(), 8.);
            }
        }
    }
}

#[test]
fn biome_label_expires_even_on_the_large_map_and_hidden_forgets_changes() {
    use settings::Visibility::*;
    let mut player = Player::new(Settings::default());
    player.hud.biome("open_sea".into());
    assert!(!player.texts().contains(&"Open Sea".into()));
    player.hud.press(KeyCode::KeyM);
    assert!(!player.texts().contains(&"Open Sea".into()));
    player.hud.press(KeyCode::KeyM);
    player.hud.biome("high_meadows".into());
    assert!(player.texts().contains(&"High Meadows".into()));
    player.hud.press(KeyCode::KeyM);
    assert!(player.find("High Meadows").y > 314.);
    player.advance(vec![], 4.);
    assert!(!player.texts().contains(&"High Meadows".into()));
    player.hud.press(KeyCode::KeyM);
    player.hud.settings.minimap = Hidden;
    player.hud.biome("open_sea".into());
    player.hud.settings.minimap = Always;
    player.hud.biome("open_sea".into());
    assert!(!player.texts().contains(&"Open Sea".into()));
    player.hud.biome("high_meadows".into());
    assert!(player.texts().contains(&"High Meadows".into()));
    player.hud.settings.minimap = Hidden;
    player.frame(vec![]);
    player.hud.settings.minimap = Dynamic;
    assert!(!player.texts().contains(&"High Meadows".into()));
}

#[test]
fn the_label_of_a_hit_stays_on_the_screen() {
    let mut player = Player::new(Settings::default());
    let mut first = |y| {
        player.hud.hits = vec![crate::hits::Label {
            place: [0., y],
            lines: ["Body blunt".into(), "Harm".into(), "Push".into()],
        }];
        player.find("Body blunt").y
    };
    assert!(first(-1.2) >= EDGE);
    assert_eq!(first(-1.2), first(-0.9));
    assert!(first(0.) > 100.);
}

impl Player {
    /// The keys on the gadget bar with the middle of their places.
    fn gadget_keys(&mut self) -> Vec<(String, Pos2)> {
        let right = self.size.x - 60.;
        let mut keys = self.frame(vec![]);
        keys.retain(|(text, place)| ["Z", "X", "C"].contains(&&**text) && place.x > right);
        // Each text has a shadow.
        keys.dedup_by(|a, b| a.0 == b.0);
        keys
    }

    fn gadget_slot(&mut self, slot: usize) -> Pos2 {
        self.gadget_keys()[slot].1 + vec2(20., 0.)
    }
}

#[test]
fn gadgets_go_into_and_out_of_their_own_slots() {
    let mut player = Player::new(Settings::default());
    assert_eq!(player.hud.gadgets.slots, [None; 3]);
    let hotbar = player.hud.hotbar.slots;
    player.hud.press(KeyCode::KeyB);
    // Pickup does not choose a gadget slot.
    let hook = player.pick("Grappling Hook");
    player.click(hook, PointerButton::Primary);
    assert_eq!(player.hud.gadgets.slots, [None; 3]);
    let first = player.gadget_slot(0);
    player.click(first, PointerButton::Primary);
    assert_eq!(player.hud.gadgets.slots, [gadget(HOOK), None, None]);
    // Slots swap.
    let last = player.gadget_slot(2);
    let first = player.gadget_slot(0);
    player.drag(first, last);
    assert_eq!(player.hud.gadgets.slots, [None, None, gadget(HOOK)]);
    let buckler = player.pick("Buckler");
    player.drag(buckler, first);
    assert_eq!(player.hud.gadgets.slots[0], gadget(BUCKLER));
    player.drag(first, last);
    assert_eq!(
        player.hud.gadgets.slots,
        [gadget(HOOK), None, gadget(BUCKLER)]
    );

    // A weapon or a block doesn't fit into a gadget slot.
    for name in ["Short Sword", "Stone"] {
        let from = player.pick(name);
        player.drag(from, first);
    }
    assert_eq!(player.hud.hotbar.slots, hotbar);
    assert_eq!(
        player.hud.gadgets.slots,
        [gadget(HOOK), None, gadget(BUCKLER)]
    );

    player.drag(first, hook);
    assert_eq!(player.hud.gadgets.slots, [None, None, gadget(BUCKLER)]);
}

#[test]
fn an_item_goes_wherever_one_of_its_traits_is_used() {
    let mut player = Player::new(Settings::default());
    let mut items = std::mem::take(&mut player.hud.items);
    items.extend([entry(6, "lantern"), entry(7, "bone")]);
    player.hud.set_items(items);
    let [lantern, bone] = [item(6, "lantern"), item(7, "bone")];
    player.hud.press(KeyCode::KeyB);
    player.hud.press(KeyCode::Digit5);
    let from = player.pick("Lantern");
    let fifth = player.find("5") - vec2(15., 0.);
    player.drag(from, fifth);
    assert_eq!(player.hud.hotbar.slots[4], Some(lantern.into()));
    assert_eq!(player.hud.gadgets.slots, [None; 3]);
    // The same one can be worn.
    let slot = player.gadget_slot(1);
    player.drag(from, slot);
    assert_eq!(player.hud.gadgets.slots, [None, Some(lantern.into()), None]);
    // Without a trait it can still be carried, but not worn.
    let from = player.pick("Bone");
    player.drag(from, slot);
    let fifth = player.find("5") - vec2(15., 0.);
    player.drag(from, fifth);
    assert_eq!(player.hud.gadgets.slots, [None, Some(lantern.into()), None]);
    assert_eq!(player.hud.hotbar.slots[4], Some(bone.into()));
    let hand = &player.hud.hotbar;
    assert_eq!((hand.block(), hand.weapon()), (None, None));
}

#[test]
fn the_gadget_bar_opens_on_use_and_closes_like_the_hotbar() {
    use settings::Visibility::*;
    let mut player = Player::new(Settings {
        gadget_bar: Dynamic,
        ..Settings::default()
    });
    player.hud.gadgets.slots = [None, gadget(HOOK), None];
    let count = |player: &mut Player| player.gadget_keys().len();
    assert_eq!(count(&mut player), 0);
    // An empty slot has nothing to show.
    player.hud.use_gadget(0);
    assert_eq!(count(&mut player), 0);
    player.hud.use_gadget(1);
    // One more on each side per tenth of a second, then three seconds of all, and back.
    for expected in [1, 3, 3, 3, 3] {
        assert_eq!(count(&mut player), expected);
    }
    for _ in 0..30 {
        assert_eq!(count(&mut player), 3);
    }
    for expected in [3, 3, 3, 1, 0] {
        assert_eq!(count(&mut player), expected);
    }
    player.hud.settings.gadget_bar = Always;
    assert_eq!(count(&mut player), 3);
    player.hud.settings.gadget_bar = Hidden;
    player.hud.use_gadget(1);
    assert_eq!(count(&mut player), 0);
    player.hud.press(KeyCode::KeyB);
    player.frame(vec![]);
    assert_eq!(count(&mut player), 3);
}

#[test]
fn the_keys_stand_inside_of_both_bars_and_can_be_hidden() {
    let mut player = Player::new(Settings::default());
    player.hud.press(KeyCode::Digit2);
    let number = player.find("2").x;
    let key = player.gadget_keys()[0].1.x;
    let slot = EDGE + pixel::SLOT;
    assert!(number > slot && key < player.size.x - slot);
    // The name of the item leaves the number free, and takes its place without it.
    let name = player.find("Dark Oak").x;
    assert!(name > number + 5.);

    player.hud.screen = Screen::Settings;
    let shown = player.find("Shortcuts: on");
    player.click(shown, PointerButton::Primary);
    assert!(!player.hud.settings.shortcuts);
    for screen in [Screen::Play, Screen::Inventory] {
        player.hud.screen = screen;
        player.frame(vec![]);
        assert!(player.shortcuts().is_empty() && player.gadget_keys().is_empty());
    }
    player.hud.screen = Screen::Play;
    player.hud.press(KeyCode::Digit1);
    player.frame(vec![]);
    player.hud.press(KeyCode::Digit2);
    assert!(player.find("Dark Oak").x < name);
}

#[test]
fn the_gadget_bar_is_clear_of_the_map_in_the_smallest_window() {
    for size in [vec2(480., 360.), vec2(640., 360.)] {
        let mut player = Player::new(Settings::default());
        player.size = size;
        player.frame(vec![]);
        let keys = player.gadget_keys();
        assert_eq!(keys.len(), 3);
        let window = Rect::from_min_size(Pos2::ZERO, size);
        assert!(
            keys[0].1.y - 12. > crate::navigation::minimap_bottom(window),
            "{keys:?}"
        );
        assert!(window.contains(keys[2].1));
    }
}

#[test]
fn a_split_rounds_up_and_right_click_deposits_one_at_a_time() {
    let mut player = Player::new(Settings::default());
    player.slots[0] = Some((3, 5));
    player.hud.set_slots(&player.slots);
    player.hud.survival = true;
    player.hud.press(KeyCode::KeyB);
    let first = player.find("1") - vec2(15., 0.);
    let pack = Layout::cell(player.layout().pack, 0).center();
    player.click(first, PointerButton::Secondary);
    assert!(matches!(
        player.hud.cursor,
        Some(Drag::Slot(0, Stack { amount: 3, .. }))
    ));
    assert_eq!(player.slots[0], Some((3, 5)));
    player.click(pack, PointerButton::Secondary);
    assert_eq!(
        (player.slots[0], player.slots[9]),
        (Some((3, 4)), Some((3, 1)))
    );
    player.click(pack, PointerButton::Primary);
    assert_eq!(
        (player.slots[0], player.slots[9]),
        (Some((3, 2)), Some((3, 3)))
    );
    player.click(pack, PointerButton::Primary);
    assert!(matches!(
        player.hud.cursor,
        Some(Drag::Slot(9, Stack { amount: 3, .. }))
    ));
    player.hud.press(KeyCode::Escape);
    assert!(player.hud.cursor.is_none());
    assert_eq!(player.slots[9], Some((3, 3)));
}

#[test]
fn picking_a_block_uses_held_then_stored_items_and_only_creative_can_copy() {
    let mut p = Player::new(Settings::default());
    p.hud.survival = true;
    p.hud.pick_block(2);
    assert_eq!(p.hud.hotbar.selected, 1);
    p.slots[0] = None;
    p.hud.set_slots(&p.slots);
    for id in [0, 1, 77] {
        p.hud.pick_block(id);
    }
    assert_eq!(p.hud.hotbar.selected, 1);
    assert!(p.hud.asks.is_empty());
    p.slots[12] = Some((3, 14));
    p.hud.set_slots(&p.slots);
    p.hud.pick_block(1);
    assert_eq!(
        p.hud.asks,
        [Ask::Move {
            from: 12,
            to: 0,
            amount: None
        }]
    );
    p.answer();
    assert_eq!(p.hud.hotbar.selected, 0);
    assert_eq!(p.slots[0], Some((3, 14)));
    p.slots[0] = None;
    p.hud.set_slots(&p.slots);
    p.hud.survival = false;
    p.hud.pick_block(1);
    assert_eq!(
        p.hud.asks,
        [Ask::Take {
            item: Some(3),
            slot: 0,
            amount: Some(1)
        }]
    );
}

#[test]
fn number_keys_move_the_hovered_inventory_stack_to_the_chosen_slot() {
    let mut player = Player::new(Settings::default());
    player.hud.press(KeyCode::KeyB);
    player.frame(vec![]);
    let pack = Layout::cell(player.layout().pack, 0).center();
    player.frame(vec![Event::PointerMoved(pack)]);
    player.hud.press(KeyCode::Digit1);
    player.answer();
    assert_eq!(player.hud.pack[0], block(1));
    assert_eq!(player.hud.hotbar.slots[0], None);
    player.hud.press(KeyCode::Digit2);
    player.answer();
    assert_eq!(player.hud.hotbar.slots[1], block(1));
    assert_eq!(player.hud.pack[0], block(2));
}

#[test]
fn middle_click_uses_the_crosshair_only_in_play() {
    let mut game = crate::Game::new();
    game.position = glam::Vec3::new(8.5, 3.5, 8.5);
    (game.yaw, game.pitch) = (0., 0.);
    let mut bytes = vec![0; wyram_core::BYTE_COUNT];
    bytes[((3 * 16 + 4) * 16 + 8) * 2] = 2;
    game.world.receive_packed([0, 0, 0], 1, bytes);
    game.hud = Player::new(Settings::default()).hud;
    game.hud.survival = true;
    game.hud.press(KeyCode::KeyB);
    game.press_button(winit::event::MouseButton::Middle);
    assert_eq!(game.hud.hotbar.selected, 0);
    game.hud.press(KeyCode::KeyB);
    game.press_button(winit::event::MouseButton::Middle);
    assert_eq!(game.hud.hotbar.selected, 1);
    assert!(game.hud.asks.is_empty());
}

#[test]
fn dragging_with_the_right_button_splits_and_keeps_the_remainder() {
    let mut player = Player::new(Settings::default());
    player.slots[0] = Some((3, 7));
    player.hud.set_slots(&player.slots);
    player.hud.press(KeyCode::KeyB);
    let from = player.find("1") - vec2(15., 0.);
    let to = Layout::cell(player.layout().pack, 0).center();
    player.button(from, PointerButton::Secondary, true);
    player.frame(vec![Event::PointerMoved(from.lerp(to, 0.5))]);
    player.frame(vec![Event::PointerMoved(to)]);
    player.button(to, PointerButton::Secondary, false);
    assert_eq!(
        (player.slots[0], player.slots[9]),
        (Some((3, 3)), Some((3, 4)))
    );
}

#[test]
fn a_full_picker_stack_can_be_distributed_and_cancelled_without_a_write() {
    let mut player = Player::new(Settings::default());
    player.hud.press(KeyCode::KeyB);
    let glass = player.hud.items[5].item;
    let held = Drag::Item(Stack {
        item: glass,
        amount: 128,
    });
    player.hud.deposit(held, 9, true);
    player.answer();
    assert_eq!(player.slots[9], Some((5, 1)));
    let next = player.hud.cursor.take().unwrap();
    assert!(matches!(next, Drag::Item(Stack { amount: 127, .. })));
    player.hud.deposit(next, 10, false);
    player.answer();
    assert_eq!(player.slots[10], Some((5, 127)));
    player.hud.cursor = Some(held);
    player.hud.press(KeyCode::KeyB);
    assert!(player.hud.cursor.is_none());
    assert!(player.hud.asks.is_empty());
}
