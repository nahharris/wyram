//! Preferences of this player, kept beside the worlds in the game data directory.
use std::path::{Path, PathBuf};

use serde::{Deserialize, Serialize};

pub const NEAR: std::ops::RangeInclusive<i32> = 2..=11;
pub const RINGS: std::ops::RangeInclusive<u8> = 0..=4;
pub const FIELD_OF_VIEW: std::ops::RangeInclusive<f32> = 50.0..=110.0;
/// The step after the last one means no limit.
pub const FPS_LIMIT: std::ops::RangeInclusive<u16> = 30..=240;
pub const FPS_STEP: u16 = 10;
pub const SENSITIVITY: std::ops::RangeInclusive<f32> = 0.1..=3.0;

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Settings {
    /// Radius of fully detailed terrain in chunks.
    pub near: i32,
    /// Rings of coarser terrain, each twice as far as the one before.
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
    pub show_fps: bool,
    pub show_position: bool,
    /// Block names in the hotbar. Empty until the player changes it.
    pub hotbar: Vec<Option<String>>,
}

impl Default for Settings {
    fn default() -> Self {
        Self {
            near: 11,
            rings: 1,
            field_of_view: 70.0,
            sensitivity: 1.0,
            vsync: true,
            fps_limit: None,
            camera_effects: true,
            show_fps: true,
            show_position: true,
            hotbar: Vec::new(),
        }
    }
}

impl Settings {
    /// Reads saved settings. Missing, damaged or impossible values become normal ones.
    pub fn load(path: Option<&Path>) -> Self {
        path.and_then(|path| std::fs::read(path).ok())
            .and_then(|bytes| serde_json::from_slice::<Self>(&bytes).ok())
            .unwrap_or_default()
            .checked()
    }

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
        self.checked()
    }

    /// Distance to the end of visible terrain in blocks.
    pub fn reach(&self) -> i32 {
        (self.near * 16) << self.rings
    }

    fn checked(mut self) -> Self {
        let within = |value: f32, range: std::ops::RangeInclusive<f32>, normal: f32| {
            if value.is_finite() {
                value.clamp(*range.start(), *range.end())
            } else {
                normal
            }
        };
        self.near = self.near.clamp(*NEAR.start(), *NEAR.end());
        self.rings = self.rings.min(*RINGS.end());
        let (low, high) = FPS_LIMIT.into_inner();
        self.fps_limit = self.fps_limit.map(|limit| limit.clamp(low, high));
        self.field_of_view = within(self.field_of_view, FIELD_OF_VIEW, 70.0);
        self.sensitivity = within(self.sensitivity, SENSITIVITY, 1.0);
        self
    }
}

/// The same directory that the engine uses.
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
            near: 6,
            rings: 3,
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
        assert_eq!((repaired.near, repaired.rings), (11, 4));
        assert_eq!(repaired.field_of_view, 50.0);
        assert_eq!((repaired.vsync, repaired.fps_limit), (true, Some(30)));
        assert_eq!(repaired.sensitivity, 1.0);
        // Settings from before there were effects have them on.
        assert!(repaired.camera_effects);
        std::fs::write(&path, "{").unwrap();
        assert_eq!(Settings::load(Some(&path)), Settings::default());
        std::fs::remove_dir_all(directory).unwrap();
    }

    #[cfg(diagnostics)]
    #[test]
    fn the_environment_overrides_view_distances() {
        let read = |name: &str| (name == "WYRAM_DISTANT_RINGS").then(|| "4".to_string());
        let settings = Settings::default().with_environment(read);
        assert_eq!((settings.near, settings.rings), (11, 4));
        assert_eq!(settings.reach(), 2816);
        let settings = Settings::default().with_environment(|_| Some("far".into()));
        assert_eq!(settings, Settings::default());
    }
}
