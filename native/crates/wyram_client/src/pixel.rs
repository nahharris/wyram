//! The pixel art look of the interface: one font and a few square widgets.
//!
//! One egui point is one art pixel. Everything lies on whole points and the window shows
//! each point as a whole number of its own pixels, so every art pixel is a sharp square.
use std::sync::Arc;

use crate::icon::{self, Icon};
use egui::{
    Align2, Color32, FontDefinitions, FontFamily, FontId, Galley, Mesh, Painter, Pos2, Rect, Sense,
    Shape, Ui, Vec2, pos2, vec2,
};

pub const TEXT: Color32 = Color32::from_rgb(240, 240, 232);
pub const QUIET: Color32 = Color32::from_rgb(176, 178, 180);
/// For less important words in a tip.
pub const BLUE: Color32 = Color32::from_rgb(134, 170, 240);
pub const ACCENT: Color32 = Color32::from_rgb(255, 214, 102);
const SHADOW: Color32 = Color32::from_rgb(24, 25, 30);

/// Size at which one square of the font is one point: it has 1400 units to the em and
/// draws its squares 75 units wide.
const FONT_SIZE: f32 = 1400.0 / 75.0;

/// Colors of a raised box: its face, its lit edge and its shaded edge.
#[derive(Clone, Copy)]
struct Shades([Color32; 3]);

const PANEL: Shades = Shades([
    Color32::from_rgb(58, 61, 70),
    Color32::from_rgb(88, 92, 104),
    Color32::from_rgb(40, 42, 49),
]);
const BUTTON: Shades = Shades([
    Color32::from_rgb(98, 103, 115),
    Color32::from_rgb(142, 147, 160),
    Color32::from_rgb(66, 70, 80),
]);
const BUTTON_HOVERED: Shades = Shades([
    Color32::from_rgb(116, 122, 138),
    Color32::from_rgb(166, 172, 188),
    Color32::from_rgb(78, 83, 96),
]);
/// Lit from below, so it looks pushed in.
const HOLE: Shades = Shades([
    Color32::from_rgb(38, 40, 47),
    Color32::from_rgb(28, 29, 35),
    Color32::from_rgb(76, 80, 91),
]);
const HOLE_HOVERED: Shades = Shades([
    Color32::from_rgb(62, 66, 77),
    Color32::from_rgb(28, 29, 35),
    Color32::from_rgb(76, 80, 91),
]);

/// Behind the window.
const TAB: Shades = Shades([
    Color32::from_rgb(42, 44, 52),
    Color32::from_rgb(62, 65, 75),
    Color32::from_rgb(33, 35, 41),
]);
const TAB_HOVERED: Shades = Shades([
    Color32::from_rgb(52, 55, 64),
    Color32::from_rgb(82, 86, 98),
    Color32::from_rgb(40, 42, 49),
]);
const TIP: Shades = Shades([
    Color32::from_rgb(27, 27, 38),
    Color32::from_rgb(82, 84, 122),
    Color32::from_rgb(58, 58, 92),
]);

/// Height of one line of text, without room for more around it.
pub const LINE: f32 = 16.0;
pub const BUTTON_HEIGHT: f32 = 22.0;
/// Outer size of a square that holds a block.
pub const SLOT: f32 = 24.0;

/// An egui context with the pixel font and without smooth edges.
pub fn context() -> egui::Context {
    let context = egui::Context::default();
    let mut fonts = FontDefinitions::empty();
    let font = egui::FontData::from_static(include_bytes!("../fonts/Jersey10-Regular.ttf"));
    fonts.font_data.insert("pixel".into(), Arc::new(font));
    for family in [FontFamily::Proportional, FontFamily::Monospace] {
        fonts.families.insert(family, vec!["pixel".into()]);
    }
    context.set_fonts(fonts);
    context.set_theme(egui::Theme::Dark);
    context.tessellation_options_mut(|options| options.feathering = false);
    // The window size alone decides the scale.
    context.options_mut(|options| options.zoom_with_keyboard = false);
    context.all_styles_mut(|style| {
        style.spacing.item_spacing = Vec2::splat(2.0);
        style.spacing.scroll = egui::style::ScrollStyle::solid();
        style.spacing.scroll.bar_width = 6.0;
        let widgets = &mut style.visuals.widgets;
        for (widget, color) in [
            (&mut widgets.inactive, BUTTON.0[0]),
            (&mut widgets.hovered, BUTTON_HOVERED.0[0]),
            (&mut widgets.active, BUTTON_HOVERED.0[1]),
        ] {
            widget.corner_radius = 0.0.into();
            widget.bg_fill = color;
            widget.fg_stroke.color = color;
        }
        style.visuals.extreme_bg_color = HOLE.0[0];
    });
    context
}

/// Window pixels along one art pixel, so that every screen fits.
pub fn scale([width, height]: [u32; 2]) -> u32 {
    (width / 480).min(height / 360).max(1)
}

fn layout(painter: &Painter, text: &str, size: f32, width: f32, color: Color32) -> Arc<Galley> {
    let font = FontId::proportional(FONT_SIZE * size);
    painter.layout(text.to_owned(), font, color, width)
}

fn paint_text(painter: &Painter, place: Pos2, galley: Arc<Galley>, shadow: f32) {
    let place = place.round();
    painter.galley_with_override_text_color(place + Vec2::splat(shadow), galley.clone(), SHADOW);
    painter.galley(place, galley, TEXT);
}

/// One line with a shadow, readable on snow and in caves alike.
pub fn text(painter: &Painter, place: Pos2, align: Align2, text: &str, color: Color32) {
    let galley = layout(painter, text, 1.0, f32::INFINITY, color);
    let rect = align.anchor_size(place, galley.size());
    paint_text(painter, rect.min, galley, 1.0);
}

/// A centered, single-line caption with an ellipsis for long names.
pub fn caption(painter: &Painter, top: Pos2, text: &str, width: f32) {
    let mut job = egui::text::LayoutJob::simple(
        text.to_owned(),
        FontId::proportional(FONT_SIZE),
        TEXT,
        width,
    );
    job.wrap.max_rows = 1;
    job.wrap.break_anywhere = true;
    let galley = painter.layout_job(job);
    let rect = Align2::CENTER_TOP.anchor_size(top, galley.size());
    paint_text(painter, rect.min, galley, 1.);
}

/// Centered lines no wider than `width`, below `top`. Returns their height.
pub fn paragraph(painter: &Painter, top: Pos2, text: &str, width: f32, color: Color32) -> f32 {
    let mut job = egui::text::LayoutJob::simple(
        text.to_owned(),
        FontId::proportional(FONT_SIZE),
        color,
        width,
    );
    job.halign = egui::Align::Center;
    let galley = painter.layout_job(job);
    let height = galley.size().y;
    paint_text(painter, top, galley, 1.0);
    height
}

/// Text in the middle of a panel, in lines no wider than the panel.
pub fn note(ui: &mut Ui, text: &str, color: Color32) {
    centered(ui, text, 1.0, color);
}

fn centered(ui: &mut Ui, text: &str, size: f32, color: Color32) {
    let width = ui.available_width();
    let galley = layout(ui.painter(), text, size, width, color);
    let (rect, _) = ui.allocate_exact_size(vec2(width, galley.size().y.ceil()), Sense::hover());
    let place = Align2::CENTER_TOP.anchor_size(rect.center_top(), galley.size());
    paint_text(ui.painter(), place.min, galley, size);
}

fn square(rect: Rect, color: impl Into<Color32>) -> Shape {
    let rect = Rect::from_min_size(rect.min.round(), rect.size().round());
    Shape::rect_filled(rect, 0.0, color)
}

fn fill(painter: &Painter, rect: Rect, color: impl Into<Color32>) {
    painter.add(square(rect, color));
}

/// A box with a dark outline, a lit top left edge and a shaded bottom right edge.
fn raised(rect: Rect, Shades([face, light, shade]): Shades, outline: Color32) -> Shape {
    let inner = rect.shrink(1.0);
    let shaded = Rect::from_min_max(inner.min + Vec2::splat(1.0), inner.max);
    Shape::Vec(vec![
        square(rect, outline),
        square(inner, light),
        square(shaded, shade),
        square(inner.shrink(1.0), face),
    ])
}

/// A titled window in the middle of the screen, `width` wide inside.
pub fn panel(ui: &Ui, id: &str, title: &str, width: f32, contents: impl FnOnce(&mut Ui)) {
    const MARGIN: f32 = 10.0;
    egui::Area::new(ui.scope_id().with(id))
        .anchor(Align2::CENTER_CENTER, Vec2::ZERO)
        .show(ui.ctx(), |ui| {
            // The size of the box is only known after its contents.
            let background = ui.painter().add(Shape::Noop);
            let inside = egui::Frame::new().inner_margin(MARGIN).show(ui, |ui| {
                ui.set_width(width);
                centered(ui, title, 2.0, TEXT);
                ui.add_space(4.0);
                contents(ui);
            });
            let shape = raised(inside.response.rect, PANEL, SHADOW);
            ui.painter().set(background, shape);
        });
}

fn outline(ui: &Ui, response: &egui::Response) -> Color32 {
    if response.hovered() || response.dragged() || ui.memory(|m| m.has_focus(response.id)) {
        ACCENT
    } else {
        SHADOW
    }
}

/// A button as wide as the panel.
pub fn button(ui: &mut Ui, label: &str) -> bool {
    let size = vec2(ui.available_width(), BUTTON_HEIGHT);
    let (rect, response) = ui.allocate_exact_size(size, Sense::click());
    let colors = if response.hovered() {
        BUTTON_HOVERED
    } else {
        BUTTON
    };
    ui.painter()
        .add(raised(rect, colors, outline(ui, &response)));
    let pushed = f32::from(u8::from(response.is_pointer_button_down_on()));
    let place = rect.center() + vec2(0.0, pushed);
    text(ui.painter(), place, Align2::CENTER_CENTER, label, TEXT);
    response.clicked()
}

/// A bar with its label inside and a handle that moves in steps.
pub fn slider(
    ui: &mut Ui,
    label: &str,
    value: f32,
    range: std::ops::RangeInclusive<f32>,
    step: f32,
) -> f32 {
    const HANDLE: f32 = 8.0;
    let size = vec2(ui.available_width(), BUTTON_HEIGHT);
    let (rect, response) = ui.allocate_exact_size(size, Sense::click_and_drag());
    let (low, high) = range.into_inner();
    let steps = ((high - low) / step).round();
    let before = ((value - low) / step).round();
    let mut at = before;
    let track = rect.shrink2(vec2(1.0 + HANDLE / 2.0, 0.0));
    if (response.is_pointer_button_down_on() || response.clicked())
        && let Some(pointer) = response.interact_pointer_pos()
    {
        at = ((pointer.x - track.left()) / track.width() * steps).round();
    }
    if response.has_focus() {
        let filter = egui::EventFilter {
            horizontal_arrows: true,
            ..Default::default()
        };
        ui.memory_mut(|memory| memory.set_focus_lock_filter(response.id, filter));
        let presses = |key| ui.input(|input| input.num_presses(key)) as f32;
        at += presses(egui::Key::ArrowRight) - presses(egui::Key::ArrowLeft);
    }
    let at = at.clamp(0.0, steps);

    ui.painter().add(raised(rect, HOLE, outline(ui, &response)));
    let middle = pos2(
        track.left() + track.width() * at / steps.max(1.0),
        rect.center().y,
    );
    let handle = Rect::from_center_size(middle, vec2(HANDLE, BUTTON_HEIGHT - 2.0));
    let colors = if response.hovered() {
        BUTTON_HOVERED
    } else {
        BUTTON
    };
    ui.painter().add(raised(handle, colors, SHADOW));
    text(
        ui.painter(),
        rect.center(),
        Align2::CENTER_CENTER,
        label,
        TEXT,
    );
    // A value between two steps stays until the player moves the handle.
    if at == before { value } else { low + at * step }
}

/// A window at a known place.
pub fn window(painter: &Painter, rect: Rect) {
    painter.add(raised(rect, PANEL, SHADOW));
}

/// A tab on the upper edge of a window, which it overlaps by two lines. An open one is part of the window.
pub fn tab(painter: &Painter, rect: Rect, open: bool, hovered: bool) {
    let colors = match (open, hovered) {
        (true, _) => PANEL,
        (_, true) => TAB_HOVERED,
        _ => TAB,
    };
    painter.add(raised(rect, colors, SHADOW));
    if open {
        let Shades([face, light, shade]) = PANEL;
        let seam = |left: f32, right: f32, color| {
            let from = pos2(rect.left() + left, rect.bottom() - 2.);
            let to = pos2(rect.right() - right, rect.bottom() + 1.);
            fill(painter, Rect::from_min_max(from, to), color);
        };
        seam(2., 2., face);
        seam(1., rect.width() - 2., light);
        seam(rect.width() - 2., 1., shade);
    }
}

/// A sunken field with what the player typed and a line where it goes on.
pub fn field(painter: &Painter, rect: Rect, typed: &str) {
    painter.add(raised(rect, HOLE, SHADOW));
    let galley = layout(painter, typed, 1., f32::INFINITY, TEXT);
    let room = rect.shrink2(vec2(4., 1.));
    // The end shows if not all of it fits.
    let left = room.left().min(room.right() - 2. - galley.size().x);
    let end = left + galley.size().x;
    let place = pos2(left, rect.center().y - galley.size().y / 2.);
    let inside = painter.with_clip_rect(room);
    paint_text(&inside, place, galley, 1.);
    let line = Rect::from_center_size(pos2(end + 1., rect.center().y), vec2(1., 10.));
    fill(painter, line, TEXT);
}

pub fn scroll_bar(painter: &Painter, track: Rect, handle: Rect, hovered: bool) {
    painter.add(raised(track, HOLE, SHADOW));
    let colors = if hovered { BUTTON_HOVERED } else { BUTTON };
    painter.add(raised(handle, colors, SHADOW));
}

/// A glass with a handle, as large as an icon.
pub fn magnifier(painter: &Painter, center: Pos2) {
    const ROWS: [&str; 12] = [
        "...####.....",
        "..#oooo#....",
        ".#o++ooo#...",
        ".#o+oooo#...",
        ".#oooooo#...",
        ".#oooooo#...",
        "..#oooo#....",
        "...#####....",
        "......=##...",
        ".......=##..",
        "........=##.",
        ".........=#.",
    ];
    let corner = center.round() - Vec2::splat(6.);
    for (y, row) in ROWS.iter().enumerate() {
        for (x, letter) in row.chars().enumerate() {
            let color = match letter {
                '#' => Color32::from_rgb(214, 218, 226),
                'o' => Color32::from_rgb(96, 142, 176),
                '+' => Color32::from_rgb(196, 226, 240),
                '=' => Color32::from_rgb(140, 100, 62),
                _ => continue,
            };
            let place = corner + vec2(x as f32, y as f32);
            fill(painter, Rect::from_min_size(place, Vec2::splat(1.)), color);
        }
    }
}

/// A small box beside the mouse, inside of the screen. Empty lines are left out.
pub fn tip(painter: &Painter, at: Pos2, screen: Rect, lines: &[(String, Color32)]) {
    let lines = lines.iter().filter(|(line, _)| !line.is_empty());
    let galleys: Vec<_> = lines
        .map(|(line, color)| layout(painter, line, 1., f32::INFINITY, *color))
        .collect();
    let width = galleys.iter().map(|g| g.size().x).fold(0., f32::max).ceil();
    let size = vec2(width + 10., galleys.len() as f32 * LINE + 4.);
    let corner = at + vec2(10., -size.y / 2. - 8.);
    let corner = corner.min(screen.max - size).max(screen.min).round();
    let rect = Rect::from_min_size(corner, size);
    painter.add(raised(rect, TIP, SHADOW));
    for (i, galley) in galleys.into_iter().enumerate() {
        // A line is higher than what it needs.
        let place = corner + vec2(5., i as f32 * LINE);
        paint_text(painter, place, galley, 1.);
    }
}

/// A sunken square for one block.
pub fn slot(painter: &Painter, rect: Rect, block: Option<&Icon>, hovered: bool) {
    let colors = if hovered { HOLE_HOVERED } else { HOLE };
    painter.add(raised(rect, colors, SHADOW));
    if let Some(icon) = block {
        self::icon(painter, rect.center(), icon);
    }
}

/// A number in small digits with a dark edge, which leave most of an icon free. It ends at this corner.
pub fn amount(painter: &Painter, corner: Pos2, number: u16) {
    // Five rows of three squares for each digit.
    const DIGITS: [u16; 10] = [
        0b111_101_101_101_111,
        0b010_110_010_010_111,
        0b111_001_111_100_111,
        0b111_001_111_001_111,
        0b101_101_111_001_001,
        0b111_100_111_001_111,
        0b111_100_111_101_111,
        0b111_001_001_010_010,
        0b111_101_111_101_111,
        0b111_101_111_001_111,
    ];
    let text = number.to_string();
    let corner = corner.round() - vec2(4. * text.len() as f32 - 1., 5.);
    let squares: Vec<Pos2> = text
        .bytes()
        .enumerate()
        .flat_map(|(i, digit)| {
            let rows = DIGITS[usize::from(digit - b'0')];
            let set = (0..15).filter(move |at| rows >> (14 - at) & 1 == 1);
            set.map(move |at| corner + vec2((4 * i + at % 3) as f32, (at / 3) as f32))
        })
        .collect();
    for (grow, color) in [(1., SHADOW), (0., Color32::WHITE)] {
        for place in &squares {
            let rect = Rect::from_min_size(*place, Vec2::splat(1.)).expand(grow);
            fill(painter, rect, color);
        }
    }
}

/// A bright frame around the chosen slot. Draw it after the neighbours, which it overlaps.
pub fn frame(painter: &Painter, rect: Rect) {
    let rect = rect.expand(1.0);
    let across = vec2(rect.width(), 2.0);
    let down = vec2(2.0, rect.height());
    for (corner, size) in [
        (rect.min, across),
        (rect.min, down),
        (rect.left_bottom() - vec2(0.0, 2.0), across),
        (rect.right_top() - vec2(2.0, 0.0), down),
    ] {
        fill(painter, Rect::from_min_size(corner, size), ACCENT);
    }
}

/// The picture of a block, one interface pixel for each of its own.
pub fn icon(painter: &Painter, center: Pos2, icon: &Icon) {
    let corner = center.round() - Vec2::splat(icon::SIDE as f32 / 2.0);
    let mut mesh = Mesh::default();
    for (x, y, length, [r, g, b]) in icon.runs() {
        let place = corner + vec2(x as f32, y as f32);
        let rect = Rect::from_min_size(place, vec2(length as f32, 1.0));
        mesh.add_colored_rect(rect, Color32::from_rgb(r, g, b));
    }
    painter.add(mesh);
}

/// White lines with a dark edge.
pub fn crosshair(painter: &Painter, center: Pos2) {
    for (grow, color) in [(2.0, Color32::from_black_alpha(130)), (0.0, Color32::WHITE)] {
        for size in [vec2(9.0, 1.0), vec2(1.0, 9.0)] {
            fill(
                painter,
                Rect::from_center_size(center, size + Vec2::splat(grow)),
                color,
            );
        }
    }
}

/// Four short lines that close around the crosshair with a draw. They turn golden at a full one.
pub fn drawn(painter: &Painter, center: Pos2, part: f32) {
    let full = part >= 0.999;
    // Odd lengths, like those of the crosshair, so that both have the same middle in every window.
    let far = (18.0 - 8.0 * part.clamp(0.0, 1.0)).round();
    let color = if full {
        Color32::from_rgb(255, 204, 84)
    } else {
        Color32::WHITE
    };
    for (grow, color) in [(2.0, Color32::from_black_alpha(130)), (0.0, color)] {
        for way in [
            vec2(1.0, 0.0),
            vec2(-1.0, 0.0),
            vec2(0.0, 1.0),
            vec2(0.0, -1.0),
        ] {
            let size = vec2(1.0 + 4.0 * way.x.abs(), 1.0 + 4.0 * way.y.abs());
            let rect = Rect::from_center_size(center + way * far, size + Vec2::splat(grow));
            fill(painter, rect, color);
        }
    }
}

/// Four small corners around the place where a grappling hook would hold. They stay out of the
/// crosshair, which is in the middle of them in first person.
pub fn corners(painter: &Painter, center: Pos2) {
    // Whole pixels of the interface, like everything else here.
    let center = Pos2::new(center.x.round(), center.y.round());
    let marks = [
        (2.0, Color32::from_black_alpha(90)),
        (0.0, Color32::from_white_alpha(200)),
    ];
    for (grow, color) in marks {
        for (x, y) in [(-1.0, -1.0), (1.0, -1.0), (-1.0, 1.0), (1.0, 1.0)] {
            for (size, inward) in [
                (vec2(3.0, 1.0), vec2(1.0, 0.0)),
                (vec2(1.0, 3.0), vec2(0.0, 1.0)),
            ] {
                let place = center + vec2(x * (8.0 - inward.x), y * (8.0 - inward.y));
                let rect = Rect::from_center_size(place, size + Vec2::splat(grow));
                fill(painter, rect, color);
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn art_pixels_cover_whole_window_pixels() {
        for (window, pixels) in [
            ([1280, 720], 2),
            ([1920, 1080], 3),
            ([2240, 1260], 3),
            ([3840, 2160], 6),
            // Narrow windows must still show the inventory.
            ([1000, 2000], 2),
            ([300, 200], 1),
        ] {
            assert_eq!(scale(window), pixels, "{window:?}");
        }
    }

    #[test]
    fn letters_fill_whole_art_pixels() {
        let context = context();
        for zoom in [1.0, 3.0] {
            let input = || egui::RawInput {
                viewports: [(
                    egui::ViewportId::ROOT,
                    egui::ViewportInfo {
                        native_pixels_per_point: Some(zoom),
                        ..Default::default()
                    },
                )]
                .into_iter()
                .collect(),
                ..Default::default()
            };
            context.run_ui(input(), |_| ()).textures_delta.clear();
            let mut output = context.run_ui(input(), |ui| {
                for letter in ('!'..='~').chain("°×éãç".chars()) {
                    let galley =
                        layout(ui.painter(), &letter.to_string(), 1.0, f32::INFINITY, TEXT);
                    let size = galley.size();
                    assert_eq!(size.y, 20.0, "{letter}");
                    assert!((size.x - size.x.round()).abs() < 0.01, "{letter} {size}");
                }
            });
            output.textures_delta.clear();
        }
    }
}
