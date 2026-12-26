//! North is -Z. Yaw increases toward +X, just like the player look vector.
use crate::pixel;
use egui::{Align2, Color32, Rect, Ui, Vec2, pos2, vec2};
use std::collections::HashMap;
use std::f32::consts::{PI, TAU};
use wyram_core::worldgen::TILE_CELLS;

const MAP_SIDE: f32 = 96.;
const MAP_CENTER: f32 = MAP_SIDE / 2. + 8.;
const MAP_BORDER: f32 = 2.;
pub const MINIMAP_WIDTH: f32 = MAP_CENTER + MAP_SIDE / 2. + MAP_BORDER;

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
        // Reverse a closing transition from exactly its current size.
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
                    let pixels = ids
                        .iter()
                        .map(|id| {
                            let [r, g, b] = self.colors.get(id).copied().unwrap_or([48, 51, 58]);
                            Color32::from_rgb(r, g, b)
                        })
                        .collect();
                    let image = egui::ColorImage::new([TILE_CELLS as usize; 2], pixels);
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
                painter.rect_filled(
                    Rect::from_center_size(home, Vec2::splat(7.)),
                    0.,
                    Color32::BLACK,
                );
                painter.rect_filled(
                    Rect::from_center_size(home, Vec2::splat(5.)),
                    0.,
                    pixel::ACCENT,
                );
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
            let side = if large {
                (screen.height() - 96.).min(screen.width() - 24.).min(288.)
            } else {
                MAP_SIDE
            };
            let center = if large {
                screen.center() + vec2(0., 22.)
            } else {
                screen.right_bottom() - Vec2::splat(MAP_CENTER)
            };
            let mut painter = ui.painter().clone();
            painter.set_opacity((reveal * 10.).min(1.));
            let extent = (side * (0.2 + 4. * (reveal - 0.1).max(0.))).round();
            let map = Rect::from_center_size(center, Vec2::splat(extent));
            painter.rect_filled(map.expand(MAP_BORDER), 0., Color32::from_black_alpha(185));
            // The first ring extends twice the near radius in each direction.
            // Keep each two-block cell a whole number of art pixels, even during reveal.
            let zoom = (side / (settings.near as f32 * 32.)).ceil().max(1.);
            self.terrain(&painter, map, zoom);
            let facing = vec2(self.yaw.sin(), -self.yaw.cos());
            painter.add(egui::Shape::convex_polygon(
                vec![
                    center + facing * 6.,
                    center - facing * 3. + facing.rot90() * 4.,
                    center - facing * 3. - facing.rot90() * 4.,
                ],
                pixel::ACCENT,
                egui::Stroke::new(1., Color32::BLACK),
            ));
            if reveal >= 0.1 {
                let anchor = if large {
                    Align2::CENTER_BOTTOM
                } else {
                    Align2::RIGHT_BOTTOM
                };
                let pos = if large {
                    map.center_top()
                } else {
                    // Keep the label out of the hand as the map grows and shrinks.
                    center + vec2(side, -side) * 0.5
                };
                pixel::text(
                    &painter,
                    pos - vec2(0., 3.),
                    anchor,
                    &self.label,
                    pixel::TEXT,
                );
            }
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
        brush.set_opacity((phase * 10.).min(1.));
        let painter = &brush;
        let spread = 0.2 + 4. * (phase - 0.1).max(0.);
        let center = pos2(screen.center().x, screen.top() + 17.);
        let offset =
            |angle: f32| ((angle - self.yaw + PI).rem_euclid(TAU) - PI) * 76. / PI * spread;
        painter.rect_filled(
            Rect::from_center_size(center + vec2(0., 7.), vec2(36. + 152. * spread, 36.)),
            0.,
            Color32::from_black_alpha(164),
        );
        for (i, label) in ["N", "E", "S", "W"].iter().enumerate() {
            if spread < 0.5 && i != ((self.yaw * 2. / PI).round() as i32).rem_euclid(4) as usize {
                continue;
            }
            pixel::text(
                painter,
                center + vec2(offset(i as f32 * PI / 2.).round(), 0.),
                Align2::CENTER_CENTER,
                label,
                pixel::TEXT,
            );
        }
        painter.rect_filled(
            Rect::from_center_size(center - vec2(0., 10.), vec2(3., 2.)),
            0.,
            pixel::ACCENT,
        );
        let home = if self.here == [x, z] {
            0.
        } else {
            offset((x - self.here[0]).atan2(self.here[1] - z))
        };
        pixel::text(
            painter,
            center + vec2(home.round(), 15.),
            Align2::CENTER_CENTER,
            "Home",
            pixel::ACCENT,
        );
    }
}
