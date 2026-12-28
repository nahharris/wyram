//! Preferences of this player, kept beside the worlds in the game data directory.
#[cfg(not(target_arch = "wasm32"))]
use std::path::{Path, PathBuf};

use serde::{Deserialize, Serialize};

use crate::rings;
#[cfg(not(target_arch = "wasm32"))]
use crate::rings::MOST_RINGS;

pub const NEAR: std::ops::RangeInclusive<i32> = 2..=16;
pub const FIELD_OF_VIEW: std::ops::RangeInclusive<f32> = 50.0..=110.0;
/// The step after the last one means no limit.
pub const FPS_LIMIT: std::ops::RangeInclusive<u16> = 30..=240;
pub const FPS_STEP: u16 = 10;
pub const SENSITIVITY: std::ops::RangeInclusive<f32> = 0.1..=3.0;
/// Files without a version are older than three rings of distant terrain.
const VERSION: u32 = 3;

#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub enum Visibility {
    #[default]
    Always,
    Dynamic,
    Hidden,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Settings {
    #[serde(default)]
    pub version: u32,
    /// Radius of loaded terrain in chunks.
    pub near: i32,
    /// Requested full detail in chunks. Until chosen, follow the loaded radius.
    #[serde(default)]
    pub detail: Option<i32>,
    #[cfg(diagnostics)]
    #[serde(skip)]
    pub detail_override: Option<i32>,
    /// Wanted rings of coarser terrain, each twice as far as the one before. A small near
    /// radius can need more, see `shown_rings`.
    pub rings: u8,
    /// Vertical field of view in degrees.
    pub field_of_view: f32,
    /// Factor on the normal turning speed.
    pub sensitivity: f32,
    /// Whether frames wait for the screen.
    pub vsync: bool,
    /// Most frames per second, or none for as many as possible.
    pub fps_limit: Option<u16>,
    /// Whether the view shows speed and impacts. Off keeps it still for people who get sick.
    pub camera_effects: bool,
    pub left_handed: bool,
    pub show_fps: bool,
    pub show_position: bool,
    pub carousel: Visibility,
    pub gadget_bar: Visibility,
    pub minimap: Visibility,
    pub health: Visibility,
    pub thirst: Visibility,
    pub breath: Visibility,
    pub hunger: Visibility,
    /// Requested window pixels per interface pixel, zero for automatic fit.
    pub hud_scale: u32,
    /// Block names in the hotbar. Empty until the player changes it.
    pub hotbar: Vec<Option<String>>,
    /// Names of the gadgets that the player wears.
    pub gadgets: Vec<Option<String>>,
}

impl Default for Settings {
    fn default() -> Self {
        Self {
            version: VERSION,
            #[cfg(not(target_arch = "wasm32"))]
            near: 11,
            #[cfg(target_arch = "wasm32")]
            near: 4,
            #[cfg(not(target_arch = "wasm32"))]
            detail: Some(rings::DESKTOP_DETAIL),
            #[cfg(target_arch = "wasm32")]
            detail: None,
            #[cfg(diagnostics)]
            detail_override: None,
            rings: 3,
            field_of_view: 70.0,
            sensitivity: 1.0,
            vsync: true,
            fps_limit: None,
            camera_effects: true,
            left_handed: false,
            show_fps: true,
            show_position: true,
            carousel: Visibility::Always,
            gadget_bar: Visibility::Always,
            minimap: Visibility::Always,
            health: Visibility::Always,
            thirst: Visibility::Always,
            breath: Visibility::Always,
            hunger: Visibility::Always,
            hud_scale: 0,
            hotbar: Vec::new(),
            gadgets: Vec::new(),
        }
    }
}

impl Settings {
    /// Reads saved settings. Missing, damaged or impossible values become normal ones.
    #[cfg(not(target_arch = "wasm32"))]
    pub fn load(path: Option<&Path>) -> Self {
        path.and_then(|path| std::fs::read(path).ok())
            .and_then(|bytes| serde_json::from_slice::<Self>(&bytes).ok())
            .unwrap_or_default()
            .updated()
            .checked()
    }

    #[cfg(not(target_arch = "wasm32"))]
    pub fn save(&self, path: &Path) -> std::io::Result<()> {
        let bytes = serde_json::to_vec_pretty(self).map_err(std::io::Error::other)?;
        if let Some(directory) = path.parent() {
            std::fs::create_dir_all(directory)?;
        }
        // A crash while writing must not damage the previous file.
        let temporary = path.with_extension("tmp");
        std::fs::write(&temporary, bytes)?;
        std::fs::rename(temporary, path)
    }

    /// Uses view distances from the environment, which development tools set.
    #[cfg(diagnostics)]
    pub fn with_environment(mut self, read: impl Fn(&str) -> Option<String>) -> Self {
        if let Some(near) = read("WYRAM_NEAR_VIEW_RADIUS").and_then(|v| v.parse().ok()) {
            self.near = near;
        }
        if let Some(rings) = read("WYRAM_DISTANT_RINGS").and_then(|v| v.parse().ok()) {
            self.rings = rings;
        }
        self.detail_override = read("WYRAM_FULL_DETAIL")
            .and_then(|v| v.parse().ok())
            .filter(|v| (2..=rings::MAX_DETAIL).contains(v));
        self.checked()
    }

    pub fn detail(&self) -> i32 {
        let wish = self.detail;
        #[cfg(diagnostics)]
        let wish = self.detail_override.or(wish);
        rings::detail(self.near, wish)
    }

    /// Distance to the end of visible terrain in blocks.
    pub fn reach(&self) -> i32 {
        (self.detail() * 16) << self.shown_rings()
    }

    /// Rings that are really shown.
    pub fn shown_rings(&self) -> u8 {
        rings::shown(self.detail(), self.rings)
    }

    #[cfg(not(target_arch = "wasm32"))]
    fn updated(mut self) -> Self {
        self.detail = rings::upgraded_detail(self.version, self.near, self.detail, self.rings);
        if self.version == 0 {
            self.rings = self.rings.max(Self::default().rings);
        }
        if self.version < VERSION {
            self.version = VERSION;
        }
        self
    }

    #[cfg(not(target_arch = "wasm32"))]
    fn checked(mut self) -> Self {
        let within = |value: f32, range: std::ops::RangeInclusive<f32>, normal: f32| {
            if value.is_finite() {
                value.clamp(*range.start(), *range.end())
            } else {
                normal
            }
        };
        self.near = self.near.clamp(*NEAR.start(), *NEAR.end());
        self.detail = self
            .detail
            .map(|v| v.clamp(*NEAR.start(), rings::MAX_DETAIL));
        self.rings = self.rings.clamp(1, MOST_RINGS);
        let (low, high) = FPS_LIMIT.into_inner();
        self.fps_limit = self.fps_limit.map(|limit| limit.clamp(low, high));
        self.field_of_view = within(self.field_of_view, FIELD_OF_VIEW, 70.0);
        self.sensitivity = within(self.sensitivity, SENSITIVITY, 1.0);
        if self.hud_scale > 4 {
            self.hud_scale = 0;
        }
        self
    }
}

/// The same directory that the engine uses.
#[cfg(not(target_arch = "wasm32"))]
pub fn path() -> Option<PathBuf> {
    let data = std::env::var_os("WYRAM_DATA_DIR").map(PathBuf::from);
    let local = || std::env::var_os("LOCALAPPDATA").map(|p| PathBuf::from(p).join("Wyram"));
    data.or_else(local).map(|path| path.join("client.json"))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn saved_settings_come_back_and_bad_ones_are_repaired() {
        let directory = std::env::temp_dir().join(format!("wyram-settings-{}", std::process::id()));
        let path = directory.join("client.json");
        let settings = Settings {
            left_handed: true,
            near: 6,
            rings: 2,
            vsync: false,
            fps_limit: Some(90),
            camera_effects: false,
            hotbar: vec![Some("wyram:stone".into()), None],
            ..Settings::default()
        };
        assert_eq!(Settings::load(Some(&path)), Settings::default());
        settings.save(&path).unwrap();
        settings.save(&path).unwrap();
        assert_eq!(Settings::load(Some(&path)), settings);

        std::fs::write(
            &path,
            r#"{"near": 900, "rings": 9, "field_of_view": 1, "fps_limit": 1}"#,
        )
        .unwrap();
        let repaired = Settings::load(Some(&path));
        assert_eq!((repaired.near, repaired.rings), (16, 5));
        assert_eq!(repaired.field_of_view, 50.0);
        assert_eq!((repaired.vsync, repaired.fps_limit), (true, Some(30)));
        assert_eq!(repaired.sensitivity, 1.0);
        // Settings from before there were effects have them on.
        assert!(repaired.camera_effects);
        assert!(!repaired.left_handed);
        std::fs::write(&path, "{").unwrap();
        assert_eq!(Settings::load(Some(&path)), Settings::default());
        std::fs::remove_dir_all(directory).unwrap();
    }

    #[test]
    fn settings_saved_before_get_the_new_number_of_rings_once() {
        let name = format!("wyram-old-settings-{}", std::process::id());
        let directory = std::env::temp_dir().join(name);
        let path = directory.join("client.json");
        std::fs::create_dir_all(&directory).unwrap();
        for (old, new) in [(0, 3), (1, 3), (4, 4)] {
            std::fs::write(&path, format!(r#"{{"near": 8, "rings": {old}}}"#)).unwrap();
            let settings = Settings::load(Some(&path));
            assert_eq!((settings.near, settings.rings), (8, new));
        }
        // A later choice stays.
        let mut settings = Settings::load(Some(&path));
        for rings in 1..=5 {
            settings.rings = rings;
            settings.save(&path).unwrap();
            assert_eq!(Settings::load(Some(&path)).rings, rings);
        }
        std::fs::remove_dir_all(directory).unwrap();
    }

    #[test]
    fn distant_terrain_always_reaches_at_least_352_blocks() {
        let table = include_str!("../../../../test/fixtures/rings.json");
        for (detail, least, most) in serde_json::from_str::<Vec<(i32, u8, u8)>>(table).unwrap() {
            // Older peers can still request radius one, below the slider minimum.
            assert_eq!(rings::least_rings(detail), least);
            assert_eq!(rings::most_rings(detail), most);
            for near in NEAR.filter(|&n| n <= detail) {
                for rings in 0..=5 {
                    let settings = Settings {
                        near,
                        detail: (near < detail).then_some(detail),
                        rings,
                        ..Settings::default()
                    };
                    assert_eq!(settings.detail(), detail);
                    assert_eq!(settings.shown_rings(), rings.clamp(least, most));
                    assert_eq!(settings.reach(), (detail * 16) << rings.clamp(least, most));
                    assert!((352..=5632).contains(&settings.reach()));
                }
            }
        }
        for near in NEAR {
            let mut settings = Settings {
                near,
                detail: None,
                rings: 1,
                ..Settings::default()
            };
            assert!(settings.reach() >= 352);
            // The wish returns with a larger radius.
            settings.near = 11;
            assert_eq!(settings.shown_rings(), 1);
        }
    }

    #[test]
    fn old_views_and_constrained_wishes_survive_restart() {
        let path = std::env::temp_dir().join(format!("view-{}.json", std::process::id()));
        for near in NEAR {
            for rings in 1..=5 {
                std::fs::write(
                    &path,
                    format!(r#"{{"version":1,"near":{near},"rings":{rings}}}"#),
                )
                .unwrap();
                let old = Settings::load(Some(&path));
                assert_eq!(
                    (old.version, old.near, old.detail(), old.rings),
                    (
                        3,
                        near,
                        if near == 11 && rings == 3 { 22 } else { near },
                        rings
                    )
                );
            }
        }
        let mut settings = Settings {
            near: 16,
            detail: Some(11),
            rings: 5,
            ..Settings::default()
        };
        settings.save(&path).unwrap();
        settings = Settings::load(Some(&path));
        assert_eq!((settings.detail(), settings.shown_rings()), (16, 4));
        settings.near = 8;
        assert_eq!((settings.detail(), settings.shown_rings()), (11, 5));
        for (bad, fixed) in [(-1, 2), (90, 44)] {
            settings.detail = Some(bad);
            settings.save(&path).unwrap();
            assert_eq!(Settings::load(Some(&path)).detail, Some(fixed));
        }
        std::fs::remove_file(path).unwrap();
    }

    #[test]
    fn only_the_old_desktop_default_moves_and_the_move_survives_a_restart() {
        let path = std::env::temp_dir().join(format!("new-view-{}.json", std::process::id()));
        let view = |s: &Settings| (s.near, s.detail, s.rings, s.reach());
        let new = (11, Some(22), 3, 2816);
        assert_eq!(view(&Settings::load(None)), new);
        for saved in [
            r#"{"near":11,"rings":3}"#,
            r#"{"version":1,"near":11,"rings":3}"#,
            r#"{"version":2,"near":11,"rings":3}"#,
            r#"{"version":2,"near":11,"detail":null,"rings":3}"#,
        ] {
            std::fs::write(&path, saved).unwrap();
            let mut s = Settings::load(Some(&path));
            assert_eq!(view(&s), new);
            s.near = 4;
            assert_eq!(s.detail(), 22);
            s.near = 11;
            for choice in [None, Some(11)] {
                s.detail = choice;
                s.save(&path).unwrap();
                assert_eq!(view(&Settings::load(Some(&path))), (11, choice, 3, 1408));
            }
        }
        for (saved, expected) in [
            (r#"{"version":2,"detail":11}"#, (11, Some(11), 3, 1408)),
            (r#"{"version":2,"detail":7}"#, (11, Some(7), 3, 1408)),
            (r#"{"version":2,"rings":4}"#, (11, None, 4, 2816)),
            (r#"{"near":11,"rings":2}"#, (11, None, 3, 1408)),
            (r#"{"version":2,"near":6}"#, (6, None, 3, 768)),
        ] {
            std::fs::write(&path, saved).unwrap();
            assert_eq!(view(&Settings::load(Some(&path))), expected);
        }
        std::fs::remove_file(path).unwrap();
    }

    #[cfg(diagnostics)]
    #[test]
    fn the_environment_overrides_view_distances() {
        let read = |name: &str| (name == "WYRAM_DISTANT_RINGS").then(|| "4".to_string());
        let settings = Settings::default().with_environment(read);
        assert_eq!((settings.near, settings.rings), (11, 4));
        assert_eq!(settings.reach(), 5632);
        let wide = Settings::default()
            .with_environment(|name| (name == "WYRAM_FULL_DETAIL").then(|| "11".into()));
        assert_eq!((wide.near, wide.detail(), wide.reach()), (11, 11, 1408));
        assert_eq!(
            serde_json::to_value(wide).unwrap(),
            serde_json::to_value(Settings::default()).unwrap()
        );
        let settings = Settings::default().with_environment(|_| Some("far".into()));
        assert_eq!(settings, Settings::default());
    }
}
