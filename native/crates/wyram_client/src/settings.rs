//! Preferences of this player, kept beside the worlds in the game data directory.
#[cfg(not(target_arch = "wasm32"))]
use std::path::{Path, PathBuf};

use serde::{Deserialize, Serialize};

#[cfg(not(target_arch = "wasm32"))]
use crate::rings::MOST_RINGS;
use crate::rings::least_rings;

pub const NEAR: std::ops::RangeInclusive<i32> = 2..=16;
pub const FIELD_OF_VIEW: std::ops::RangeInclusive<f32> = 50.0..=110.0;
/// The step after the last one means no limit.
pub const FPS_LIMIT: std::ops::RangeInclusive<u16> = 30..=240;
pub const FPS_STEP: u16 = 10;
pub const SENSITIVITY: std::ops::RangeInclusive<f32> = 0.1..=3.0;
/// Files without a version are older than three rings of distant terrain.
const VERSION: u32 = 1;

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
    #[cfg(diagnostics)]
    #[serde(skip)]
    pub detail: Option<i32>,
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
    pub minimap: Visibility,
    pub health: Visibility,
    pub thirst: Visibility,
    pub breath: Visibility,
    pub hunger: Visibility,
    /// Requested window pixels per interface pixel, zero for automatic fit.
    pub hud_scale: u32,
    /// Block names in the hotbar. Empty until the player changes it.
    pub hotbar: Vec<Option<String>>,
}

impl Default for Settings {
    fn default() -> Self {
        Self {
            version: VERSION,
            #[cfg(not(target_arch = "wasm32"))]
            near: 11,
            #[cfg(target_arch = "wasm32")]
            near: 4,
            #[cfg(diagnostics)]
            detail: None,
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
            minimap: Visibility::Always,
            health: Visibility::Always,
            thirst: Visibility::Always,
            breath: Visibility::Always,
            hunger: Visibility::Always,
            hud_scale: 0,
            hotbar: Vec::new(),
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
        self.detail = read("WYRAM_FULL_DETAIL")
            .and_then(|v| v.parse().ok())
            .filter(|v| (2..=44).contains(v));
        self.checked()
    }

    pub fn detail(&self) -> i32 {
        #[cfg(diagnostics)]
        if let Some(detail) = self.detail {
            return detail.max(self.near);
        }
        self.near
    }

    /// Distance to the end of visible terrain in blocks.
    pub fn reach(&self) -> i32 {
        (self.detail() * 16) << self.shown_rings()
    }

    /// Rings that are really shown.
    pub fn shown_rings(&self) -> u8 {
        self.rings.clamp(
            least_rings(self.detail()),
            crate::rings::most_rings(self.detail()),
        )
    }

    /// Gives older settings the new number of rings once, because they hold the old one even
    /// if the player never chose it. Who wanted to see further still does.
    #[cfg(not(target_arch = "wasm32"))]
    fn updated(mut self) -> Self {
        if self.version < VERSION {
            self.rings = self.rings.max(Self::default().rings);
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
        for (near, least, most) in serde_json::from_str::<Vec<(i32, u8, u8)>>(table).unwrap() {
            assert_eq!(least_rings(near), least);
            assert_eq!(crate::rings::most_rings(near), most);
            for rings in 0..=5 {
                let settings = Settings {
                    near,
                    rings,
                    ..Settings::default()
                };
                assert_eq!(settings.shown_rings(), rings.clamp(least, most));
                assert!(settings.reach() <= 5632);
            }
        }
        for near in NEAR {
            let mut settings = Settings {
                near,
                rings: 1,
                ..Settings::default()
            };
            assert!(settings.reach() >= 352);
            // The wish returns with a larger radius.
            settings.near = 11;
            assert_eq!(settings.shown_rings(), 1);
        }
    }

    #[cfg(diagnostics)]
    #[test]
    fn the_environment_overrides_view_distances() {
        let read = |name: &str| (name == "WYRAM_DISTANT_RINGS").then(|| "4".to_string());
        let settings = Settings::default().with_environment(read);
        assert_eq!((settings.near, settings.rings), (11, 4));
        assert_eq!(settings.reach(), 2816);
        let wide = Settings::default()
            .with_environment(|name| (name == "WYRAM_FULL_DETAIL").then(|| "22".into()));
        assert_eq!((wide.near, wide.detail(), wide.reach()), (11, 22, 2816));
        assert_eq!(
            serde_json::to_value(wide).unwrap(),
            serde_json::to_value(Settings::default()).unwrap()
        );
        let settings = Settings::default().with_environment(|_| Some("far".into()));
        assert_eq!(settings, Settings::default());
    }
}
