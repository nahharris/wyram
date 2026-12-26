//! North is -Z. Yaw increases toward +X, just like the player look vector.
use crate::pixel;
use egui::{Align2, Color32, Rect, Ui, Vec2, pos2, vec2};
use std::collections::HashMap;
use std::f32::consts::{PI, TAU};
use wyram_core::worldgen::TILE_CELLS;

const MINI: Vec2 = vec2(128., 80.);
const MARGIN: f32 = 8.;
const MAP_BORDER: f32 = 2.;
pub const MINIMAP_WIDTH: f32 = MINI.x + MARGIN + MAP_BORDER;
const INK: Color32 = Color32::from_rgb(29, 38, 41);

// Work only on first upload. Average foliage and isolated stones into patches
// without blurring a one-cell dirt trail or moving a shoreline. Use the supplied
// surface colors so plugin materials need no hard-coded block IDs.
fn chart(ids: &[u16], colors: &HashMap<u16, [u8; 3]>) -> egui::ColorImage {
    const N: usize = TILE_CELLS as usize;
    let samples: Vec<_> = ids
        .iter()
        .map(|id| colors.get(id).copied().unwrap_or([48, 51, 58]))
        .collect();
    let mut pixels = Vec::with_capacity(samples.len());
    for (i, &[r, g, b]) in samples.iter().enumerate() {
        let color = if b > r && b > g {
            Color32::from_rgb(r.saturating_add(20), g.saturating_add(12), b)
        } else if r.saturating_sub(g) >= 20 && g > b {
            Color32::from_rgb(r.max(226), g.max(193), b.max(130))
        } else {
            let (x, y) = (i % N, i / N);
            let mut shade = 0;
            let mut count = 0;
            for row in y.saturating_sub(1)..=(y + 1).min(N - 1) {
                for &[red, green, blue] in
                    &samples[row * N + x.saturating_sub(1)..=row * N + (x + 1).min(N - 1)]
                {
                    if green > red && green > blue {
                        shade += u16::from(green);
                        count += 1;
                    }
                }
            }
            if count >= 3 {
                // Broad bands read as a canopy instead of individual leaves.
                match shade / count {
                    0..=108 => Color32::from_rgb(88, 130, 100),
                    109..=137 => Color32::from_rgb(106, 144, 106),
                    _ => Color32::from_rgb(126, 157, 111),
                }
            } else {
                Color32::from_rgb(r, g, b)
            }
        };
        pixels.push(color);
    }
    egui::ColorImage::new([N; 2], pixels)
}

enum Tile {
    Materials(Vec<u16>),
    Painted(egui::TextureHandle),
}

#[derive(Default)]
pub struct Navigation {
    pub colors: HashMap<u16, [u8; 3]>,
    tiles: HashMap<[i32; 2], Tile>,
    pub start: Option<[f32; 2]>,
    here: [f32; 2],
    yaw: f32,
    biome: String,
    label: String,
    remaining: f32,
}

impl Navigation {
    pub fn look(&mut self, here: [f32; 2], yaw: f32) {
        self.here = here;
        self.yaw = yaw;
    }

    pub fn biome(&mut self, name: String) {
        if self.biome == name {
            return;
        }
        self.label = name
            .split('_')
            .map(|word| {
                let mut chars = word.chars();
                chars
                    .next()
                    .map(|c| format!("{}{}", c.to_ascii_uppercase(), chars.as_str()))
                    .unwrap_or_default()
            })
            .collect::<Vec<_>>()
            .join(" ");
        self.biome = name;
        // Reverse a closing transition from exactly its current opacity.
        self.remaining = 3.6 - self.reveal();
    }

    pub fn advance(&mut self, seconds: f32) {
        self.remaining = (self.remaining - seconds).max(0.);
    }

    fn reveal(&self) -> f32 {
        self.remaining.min(3.6 - self.remaining).min(0.3)
    }

    pub fn update(&mut self, key: [i32; 2], surface: Vec<u16>) {
        if surface.is_empty() {
            self.tiles.remove(&key);
        } else {
            self.tiles.insert(key, Tile::Materials(surface));
        }
    }

    // Only visit tiles inside the aperture.
    // Convert their palette IDs once, when they first become visible.
    fn terrain(&mut self, painter: &egui::Painter, map: Rect, zoom: f32) {
        let painter = painter.with_clip_rect(map);
        let side = TILE_CELLS as f32 * zoom;
        let pixels_per_block = zoom * 0.5;
        let origin = map.center() - vec2(self.here[0], self.here[1]) * pixels_per_block;
        let first = (map.min - origin) / side;
        let last = (map.max - origin) / side;
        for z in first.y.floor() as i32..last.y.ceil() as i32 {
            for x in first.x.floor() as i32..last.x.ceil() as i32 {
                let Some(tile) = self.tiles.get_mut(&[x, z]) else {
                    continue;
                };
                if let Tile::Materials(ids) = tile {
                    let image = chart(ids, &self.colors);
                    *tile = Tile::Painted(painter.ctx().load_texture(
                        "terrain",
                        image,
                        egui::TextureOptions::NEAREST,
                    ));
                }
                if let Tile::Painted(texture) = tile {
                    let corner = origin + vec2(x as f32, z as f32) * side;
                    let area = Rect::from_min_size(
                        pos2(corner.x.round(), corner.y.round()),
                        Vec2::splat(side),
                    );
                    painter.image(
                        texture.id(),
                        area,
                        Rect::from_min_max(egui::Pos2::ZERO, pos2(1., 1.)),
                        Color32::WHITE,
                    );
                }
            }
        }
        if let Some([x, z]) = self.start {
            let home = origin + vec2(x, z) * pixels_per_block;
            if map.contains(home) && home.distance(map.center()) > 7. {
                // The roof and doorway keep the camp distinct from the heading arrow.
                let at = pos2(home.x.round(), home.y.round());
                for (y, width, height, color) in [
                    (-5., 2., 1., INK),
                    (-4., 4., 1., INK),
                    (-3., 6., 1., INK),
                    (-2., 8., 1., INK),
                    (-1., 10., 2., INK),
                    (1., 8., 4., INK),
                    (-3., 2., 1., pixel::ACCENT),
                    (-2., 4., 1., pixel::ACCENT),
                    (-1., 6., 5., pixel::ACCENT),
                    (1., 2., 3., INK),
                ] {
                    painter.rect_filled(
                        Rect::from_min_size(at + vec2(-width / 2., y), vec2(width, height)),
                        0.,
                        color,
                    );
                }
            }
        }
    }

    pub fn draw(
        &mut self,
        ui: &Ui,
        screen: Rect,
        settings: &crate::settings::Settings,
        large: bool,
    ) {
        use crate::settings::Visibility::*;
        if self.start.is_none() && self.label.is_empty() && self.tiles.is_empty() && !large {
            return;
        }
        let reveal = if large {
            0.3
        } else {
            match settings.minimap {
                Always => 0.3,
                Dynamic => self.reveal(),
                Hidden => 0.,
            }
        };
        if reveal > 0. {
            let size = if large {
                let height = (screen.height() - 96.)
                    .min((screen.width() - 24.) / 1.6)
                    .min(280.);
                vec2((height * 1.6).round(), height)
            } else {
                MINI
            };
            let center = if large {
                screen.center() + vec2(0., 22.)
            } else {
                screen.right_bottom() - size * 0.5 - Vec2::splat(MARGIN)
            };
            let mut painter = ui.painter().clone();
            painter.set_opacity((reveal / 0.3).min(1.));
            let map = Rect::from_center_size(center, size);
            painter.rect_filled(map.expand(MAP_BORDER), 0., INK);
            painter.rect_filled(map.expand(1.), 0., Color32::from_rgb(204, 198, 158));
            painter.rect_filled(map, 0., Color32::from_rgb(51, 65, 68));
            // The first ring extends twice the near radius in each direction.
            // Keep each two-block cell a whole number of art pixels, even during reveal.
            let zoom = (size.x / (settings.near as f32 * 32.)).ceil().max(1.);
            self.terrain(&painter, map, zoom);
            let facing = vec2(self.yaw.sin(), -self.yaw.cos());
            painter.add(egui::Shape::convex_polygon(
                vec![
                    center + facing * 7.,
                    center - facing * 4. + facing.rot90() * 5.,
                    center - facing * 4. - facing.rot90() * 5.,
                ],
                Color32::WHITE,
                egui::Stroke::new(2., INK),
            ));
            pixel::text(
                &painter,
                map.center_top() - vec2(0., 5.),
                Align2::CENTER_BOTTOM,
                &self.label,
                pixel::TEXT,
            );
        }
        let phase = match settings.compass {
            Hidden => return,
            Always => 0.3,
            Dynamic => reveal,
        };
        if phase > 0. {
            self.compass(ui, screen, phase);
        }
    }

    fn compass(&self, ui: &Ui, screen: Rect, phase: f32) {
        let Some([x, z]) = self.start else { return };
        let mut brush = ui.painter().clone();
        brush.set_opacity((phase / 0.3).min(1.));
        let painter = &brush;
        // Fade in place. Compressing the scale during reveal makes bearings drift.
        let center = pos2(screen.center().x.round(), screen.top() + 13.);
        let offset =
            |angle: f32| (((angle - self.yaw + PI).rem_euclid(TAU) - PI) * 96. / PI).round();
        let bar = Rect::from_min_size(center + vec2(-100., 8.), vec2(200., 1.));
        painter.rect_filled(
            bar.translate(vec2(0., 1.)),
            0.,
            Color32::from_black_alpha(190),
        );
        painter.rect_filled(bar, 0., pixel::TEXT);
        for (i, label) in ["N", "E", "S", "W"].iter().enumerate() {
            pixel::text(
                painter,
                center + vec2(offset(i as f32 * PI / 2.), 0.),
                Align2::CENTER_CENTER,
                label,
                pixel::TEXT,
            );
        }
        let home = if self.here == [x, z] {
            0.
        } else {
            offset((x - self.here[0]).atan2(self.here[1] - z))
        };
        pixel::text(
            painter,
            center + vec2(home, 18.),
            Align2::CENTER_CENTER,
            "H",
            pixel::ACCENT,
        );
    }
}
