//! Coarse terrain around and beyond the loaded chunks. The engine sends columns of blocks
//! for square tiles in rings of growing cell size; this module meshes them and draws them
//! wherever no loaded chunk is drawn.
#[cfg(target_arch = "wasm32")]
#[rustfmt::skip]
#[path = "../../../../../web/client/tiles.rs"]
mod tiles;
#[cfg(target_arch = "wasm32")]
pub use tiles::build;
mod coverage;
mod draw;
mod ground;
mod grounds;
#[cfg(any(test, diagnostics))]
pub mod loose;
mod mesh;
#[cfg(test)]
mod mesh_tests;
mod packed;
mod place;
mod top;
mod wet;

use std::collections::HashSet;
use std::sync::Arc;
#[cfg(not(target_arch = "wasm32"))]
use std::sync::mpsc::{self, Receiver, Sender};
#[cfg(not(target_arch = "wasm32"))]
use std::time::{Duration, Instant};
#[cfg(target_arch = "wasm32")]
use web_time::{Duration, Instant};

use glam::{Mat4, Vec3};
use serde::Deserialize;
use wyram_core::worldgen::TileColumns;

use crate::frustum::Frustum;
use crate::light::Reach;
use crate::rings::{MOST_RINGS, most_rings};
#[cfg(diagnostics)]
use crate::telemetry::FrameSample;
use crate::world::Descriptors;
use coverage::Coverage;
#[cfg(diagnostics)]
use coverage::{Unfinished, View};
pub use draw::{Shared, records};
use mesh::TileMesh;
use place::TileKey;

pub const MAGIC: &[u8] = b"WYD1";
/// Every shader that draws distant terrain starts with this.
pub const COVERAGE: &str = concat!(
    include_str!("coverage.wgsl"),
    include_str!("../faces.wgsl"),
    include_str!("packed.wgsl"),
);
/// And development builds add this to compare, see `loose.rs`.
#[cfg(diagnostics)]
pub const LOOSE: &str = loose::SHADER;
#[cfg(not(diagnostics))]
pub const LOOSE: &str = "";
const MAX_BATCH: u16 = 16;
/// Time that uploads may take from one frame.
const UPLOAD_TIME: Duration = Duration::from_micros(1_500);
/// Fog covers this part of the view, up to its edge.
const FOG_DEPTH: f32 = 0.25;
/// Seconds in which fog covers most of the way to newly loaded terrain.
const FOG_DELAY: f32 = 0.4;

/// Which chunks are loaded within the near radius.
#[derive(Clone, Copy, Debug, Default, PartialEq, Deserialize)]
#[serde(rename_all = "lowercase")]
enum Shape {
    Ball,
    /// All layers of each column, where there is no distant terrain above and below.
    #[default]
    Columns,
}

/// Distant terrain as announced by the engine. Distances are in chunks.
#[derive(Clone, Copy, Debug, Default, PartialEq, Deserialize)]
pub struct Config {
    /// Radius of the loaded chunks.
    near: i32,
    detail: Option<i32>,
    shape: Shape,
    /// Number of rings, each twice as far as the one before.
    rings: u8,
    /// Lowest and highest chunk of a column.
    layers: [i32; 2],
}

impl Config {
    fn detail(&self) -> i32 {
        self.detail.unwrap_or(self.near)
    }

    fn valid(&self) -> bool {
        (1..=*crate::settings::NEAR.end()).contains(&self.near)
            && (self.near..=44).contains(&self.detail())
            && self.rings <= most_rings(self.detail())
            && (1..=place::LAYERS).contains(&self.height())
    }

    /// Chunks in a full column.
    fn height(&self) -> i32 {
        self.layers[1]
            .saturating_sub(self.layers[0])
            .saturating_add(1)
    }

    /// How far the player sees, in chunks.
    fn reach(&self) -> i32 {
        self.detail() << self.rings
    }

    /// How far chunks, heights of the ground and all land reach, in blocks. Darkness is
    /// complete at the first distance, so that it hides the uneven end of the chunks. Heights
    /// end with the finest ring, or with the window that their texture holds if that is
    /// nearer. Full columns already hold all that covers a place, and no tile tells their
    /// heights.
    fn depths(&self) -> [f32; 3] {
        if self.shape == Shape::Columns {
            return [0.0; 3];
        }
        let heights = (self.detail() * ground::CELL * 16).min(ground::REACH);
        [
            self.near as f32 * 16.0 - 8.0,
            heights as f32,
            self.reach() as f32 * 16.0,
        ]
    }

    /// No chunk lies above this layer.
    pub fn top(&self) -> i32 {
        self.layers[1]
    }
}

#[derive(Debug)]
#[cfg_attr(target_arch = "wasm32", derive(serde::Serialize, serde::Deserialize))]
pub struct Tile {
    #[cfg(target_arch = "wasm32")]
    columns: Vec<u8>,
    key: TileKey,
    #[cfg(not(target_arch = "wasm32"))]
    columns: TileColumns,
}

pub fn decode(bytes: &[u8]) -> Option<Vec<Tile>> {
    let mut bytes = bytes.strip_prefix(MAGIC)?;
    let count = u16::from_be_bytes(take(&mut bytes)?);
    if count > MAX_BATCH {
        return None;
    }
    let mut tiles = Vec::with_capacity(usize::from(count));
    for _ in 0..count {
        let [cell] = take(&mut bytes)?;
        if ![1, 2, 4, 8, 16, 32].contains(&cell) {
            return None;
        }
        let key = [
            i32::from(cell),
            i32::from_be_bytes(take(&mut bytes)?),
            i32::from_be_bytes(take(&mut bytes)?),
        ];
        let size = u32::from_be_bytes(take(&mut bytes)?) as usize;
        #[cfg(target_arch = "wasm32")]
        let columns = bytes.get(..size)?.to_vec();
        #[cfg(not(target_arch = "wasm32"))]
        let columns = TileColumns::decode(bytes.get(..size)?)?;
        bytes = &bytes[size..];
        tiles.push(Tile { key, columns });
    }
    bytes.is_empty().then_some(tiles)
}

fn take<const N: usize>(bytes: &mut &[u8]) -> Option<[u8; N]> {
    let (value, rest) = bytes.split_first_chunk()?;
    *bytes = rest;
    Some(*value)
}

pub struct Distant {
    config: Config,
    coverage: Coverage,
    renderer: draw::Renderer,
    heights: grounds::Grounds,
    /// Surface changes since the previous interface frame. Empty means forgotten.
    pub surfaces: Vec<([i32; 2], Vec<u16>)>,
    /// What `Light::set_free` takes, as of the last frame.
    free: [f32; 2],
    /// Tiles that the engine wants shown, including those still being meshed.
    wanted: HashSet<TileKey>,
    #[cfg(target_arch = "wasm32")]
    meshes: tiles::Tiles,
    #[cfg(not(target_arch = "wasm32"))]
    jobs: Sender<Tile>,
    #[cfg(not(target_arch = "wasm32"))]
    meshes: Receiver<(TileKey, TileMesh)>,
    /// Where the fog ends now, in blocks.
    horizon: f32,
    frontier: Frontier,
    last_frame: Instant,
    #[cfg(diagnostics)]
    prepare_ms: f64,
}

/// The nearest missing terrain, measured again after something changed.
#[derive(Default)]
struct Frontier {
    center: Option<[i32; 2]>,
    blocks: f32,
    outdated: bool,
}

impl Distant {
    pub fn new(
        device: &crate::gpu::Device,
        format: wgpu::TextureFormat,
        shared: &Shared,
        [paint, light]: [&wgpu::BindGroupLayout; 2],
        config: Config,
        descriptors: Arc<Descriptors>,
    ) -> Option<Self> {
        if !config.valid() {
            return None;
        }
        #[cfg(target_arch = "wasm32")]
        let _ = descriptors;
        #[cfg(not(target_arch = "wasm32"))]
        let (jobs, meshes) = {
            let (jobs, tiles) = mpsc::channel::<Tile>();
            let (results, meshes) = mpsc::channel();
            // Ends when either channel closes together with this view.
            std::thread::spawn(move || {
                for tile in tiles {
                    let mesh = mesh::build(tile.key, &tile.columns, &descriptors);
                    if results.send((tile.key, mesh)).is_err() {
                        break;
                    }
                }
            });
            (jobs, meshes)
        };
        Some(Self {
            #[cfg(target_arch = "wasm32")]
            meshes: tiles::Tiles::new(),
            config,
            // More rings may follow, and a missing ring has no tiles.
            coverage: Coverage::new(config.height() as u32, MOST_RINGS),
            renderer: draw::Renderer::new(device, format, shared, paint, light),
            heights: grounds::Grounds::default(),
            surfaces: Vec::new(),
            free: [f32::MAX, 0.0],
            wanted: HashSet::new(),
            #[cfg(not(target_arch = "wasm32"))]
            jobs,
            #[cfg(not(target_arch = "wasm32"))]
            meshes,
            horizon: 0.0,
            frontier: Frontier::default(),
            last_frame: Instant::now(),
            #[cfg(diagnostics)]
            prepare_ms: 0.0,
        })
    }

    /// Changes the view distance. The engine lists tiles that are no longer needed.
    pub fn configure(&mut self, config: Config) {
        if config.valid() {
            self.config = config;
            self.frontier.outdated = true;
        }
    }

    pub fn receive(&mut self, tile: Tile) {
        self.wanted.insert(tile.key);
        #[cfg(target_arch = "wasm32")]
        self.meshes.receive(tile);
        // The worker only stops with this view.
        #[cfg(not(target_arch = "wasm32"))]
        let _ = self.jobs.send(tile);
    }

    /// Notes that the engine has dropped a tile. It is drawn until others draw its places.
    pub fn forget(&mut self, key: TileKey) {
        if self.wanted.remove(&key) {
            #[cfg(target_arch = "wasm32")]
            self.meshes.forget(key);
            self.coverage.leave_tile(key);
            // It is drawn for a while longer, but too far away to matter for the light.
            self.heights.forget(key);
            if let [ground::CELL, x, z] = key {
                self.surfaces.push(([x, z], Vec::new()));
            }
        }
    }

    /// Notes that a loaded chunk is drawn from now on, even if it is empty.
    pub fn mark(&mut self, key: [i32; 3]) {
        self.coverage.mark(key);
        self.frontier.outdated = true;
    }

    /// Notes that the engine has dropped a chunk. Keep drawing it until `prepare` names it.
    pub fn leave(&mut self, key: [i32; 3]) {
        self.coverage.leave(key);
    }

    /// Uploads new tiles and the view. Returns the boxes in which distant terrain casts other
    /// shadows than before, and dropped
    /// chunks that must not be drawn any longer.
    pub fn prepare(
        &mut self,
        device: &crate::gpu::Device,
        queue: &crate::gpu::Queue,
        shared: &Shared,
        (matrix, eye): (Mat4, Vec3),
    ) -> (Vec<[[f32; 3]; 2]>, Vec<[i32; 3]>) {
        let start = Instant::now();
        // The light reads heights around this very eye, see `main.rs`.
        let block = [eye.x, eye.z].map(|v| v.floor() as i32);
        self.heights.frame(block, |place, heights| match heights {
            Some(heights) => shared.write_heights(queue, place, heights),
            None => shared.clear_heights(queue, place),
        });
        #[cfg(target_arch = "wasm32")]
        self.meshes.dispatch();
        while start.elapsed() < UPLOAD_TIME {
            let Ok((key, mut mesh)) = self.meshes.try_recv() else {
                break;
            };
            if self.wanted.contains(&key) {
                self.renderer.insert(device, queue, key, &mesh);
                let heights = std::mem::take(&mut mesh.heights);
                self.heights.keep(key, heights, |place, heights| {
                    shared.write_heights(queue, place, heights)
                });
                self.coverage.add_tile(key, &mesh.faces);
                if !mesh.surface.is_empty() {
                    self.surfaces.push(([key[1], key[2]], mesh.surface));
                }
                self.frontier.outdated = true;
            }
        }
        let released = self.coverage.release(column(eye), self.config.reach());
        released
            .tiles
            .iter()
            .for_each(|key| self.renderer.remove(key));
        self.frontier.outdated |= !released.is_empty();
        let ball = self.config.shape == Shape::Ball;
        let drawn = if ball {
            drawn(&self.coverage, eye, self.config.near)
        } else {
            0.0
        };
        self.free = [f32::from(shared.highest_ground()), drawn];
        let fog = self.fog(eye);
        self.renderer
            .prepare(queue, shared, &mut self.coverage, matrix, eye, fog);
        // A face gives way by the place half a block behind it.
        let mut changed = self.renderer.take_changed();
        let lowest = self.config.layers[0];
        let columns = self.coverage.take_columns().into_iter();
        changed.extend(columns.filter_map(|([x, z], layers)| {
            let [low, high] = place::reach_of(layers, lowest)?;
            let start = [x, low, z].map(|v| v as f32 * 16.0 - 1.0);
            let end = [x, high, z].map(|v| (v + 1) as f32 * 16.0 + 1.0);
            Some([start, end])
        }));
        #[cfg(diagnostics)]
        {
            self.prepare_ms = start.elapsed().as_secs_f64() * 1000.0;
        }
        (changed, released.chunks)
    }

    /// How far chunks, heights of the ground and all land reach, in blocks.
    pub fn depths(&self) -> [f32; 3] {
        self.config.depths()
    }

    /// Radius of loaded chunks, including in worlds without distant terrain.
    pub fn near(&self) -> i32 {
        self.config.near
    }

    /// The highest ground that the light can read of, and how far all chunks around the eye
    /// are drawn, in blocks.
    pub fn free(&self) -> [f32; 2] {
        self.free
    }

    /// What is still missing around the player's chunk. `awaits` tells whether a loaded chunk
    /// can't be drawn before the one above. Only frame captures ask for this.
    #[cfg(diagnostics)]
    pub fn unfinished(
        &mut self,
        center: [i32; 3],
        awaits: impl Fn([i32; 3]) -> bool,
    ) -> Unfinished {
        let view = View {
            center,
            near: self.config.near,
            detail: self.config.detail(),
            ball: self.config.shape == Shape::Ball,
            rings: self.config.rings,
            layers: self.config.layers,
        };
        self.coverage.unfinished(view, awaits)
    }

    /// What the last preparation did.
    #[cfg(diagnostics)]
    pub fn report_prepared(&self, sample: &mut FrameSample) {
        sample.distant_tiles = self.renderer.len();
        sample.distant_bytes = self.renderer.bytes;
        sample.distant_cpu_ms = self.prepare_ms;
    }

    /// How many buffers hold faces, and their bytes.
    #[cfg(diagnostics)]
    pub fn held(&self) -> [usize; 2] {
        self.renderer.pages.held()
    }

    /// Gives each tile that arrives from now on a buffer of its own.
    #[cfg(all(test, diagnostics))]
    pub fn separate(&mut self) {
        self.renderer.pages.separate();
    }

    /// What the last picture drew.
    #[cfg(diagnostics)]
    pub fn report_drawn(&self, sample: &mut FrameSample) {
        [sample.distant_draws, sample.distant_quads] = self.renderer.drawn.get();
    }

    pub fn cast(&self, pass: &mut crate::gpu::RenderPass<'_>, reach: &Reach) {
        self.renderer.cast(pass, reach, &self.coverage);
    }

    /// Draws the whole corners of tiles that arrive from now on. `Light::loose` has to agree.
    #[cfg(all(test, diagnostics))]
    pub fn loosen(&mut self) {
        self.renderer.loose = true;
    }

    /// Draws faces that point away from the eye too.
    #[cfg(all(test, diagnostics))]
    pub fn draw_backs(&mut self) {
        self.renderer.facing = false;
    }

    /// Draws what is in sight of the eye.
    pub fn draw(&self, pass: &mut crate::gpu::RenderPass<'_>, sight: (&Frustum, Vec3)) {
        self.renderer.draw(pass, sight, &self.coverage);
    }

    /// Lets tiles enter the shadow maps in an order that other games can share.
    #[cfg(all(test, diagnostics))]
    pub fn reorder(&mut self, order: &std::hash::RandomState) {
        self.renderer.reorder(order);
    }

    /// Whether every tile that arrived is drawn. The next frame counts as a long one, so that its
    /// fog does not depend on how long loading took.
    #[cfg(test)]
    pub fn settle(&mut self) -> bool {
        self.last_frame = Instant::now() - Duration::from_secs(60);
        self.wanted.iter().all(|key| self.coverage.has(key))
    }

    /// Fog follows the nearest missing terrain and never covers loaded chunks.
    fn fog(&mut self, eye: Vec3) -> [f32; 2] {
        let center = column(eye);
        if self.frontier.outdated || self.frontier.center != Some(center) {
            let last = self.config.reach();
            // One chunk less allows for the position within the chunk.
            let chunks = (self.coverage.frontier(center, last) - 1.0).max(0.0);
            self.frontier = Frontier {
                center: Some(center),
                blocks: chunks * 16.0,
                outdated: false,
            };
        }
        let elapsed = self.last_frame.elapsed().as_secs_f32();
        self.last_frame = Instant::now();
        let near = (self.config.near * 16) as f32;
        let target = self.frontier.blocks.max(near);
        self.horizon += (target - self.horizon) * (1.0 - (-elapsed / FOG_DELAY).exp());
        let start = (self.horizon * (1.0 - FOG_DEPTH)).max(near);
        [start, self.horizon.max(start + 1.0)]
    }
}

/// How far from the eye every place lies in a drawn chunk, in blocks. Chunks are loaded up
/// to `near` chunks from the eye.
fn drawn(coverage: &Coverage, eye: Vec3, near: i32) -> f32 {
    let center = eye.to_array().map(|v| (v.floor() as i32).div_euclid(16));
    // The eye and the place may lie anywhere in their chunks, which takes up to the diagonal
    // of a chunk from the distance between the two.
    (coverage.drawn_around(center, near) - 2.0).max(0.0) * 16.0
}

/// The chunk column that holds a point.
pub fn column(point: Vec3) -> [i32; 2] {
    [point.x, point.z].map(|v| (v.floor() as i32).div_euclid(16))
}

#[cfg(test)]
mod tests {
    use super::*;
    use wyram_core::worldgen::{Generator, Settings};

    fn packet(cell: u8, tile: &[u8]) -> Vec<u8> {
        let mut bytes = [MAGIC, &1u16.to_be_bytes(), &[cell]].concat();
        bytes.extend((-3i32).to_be_bytes());
        bytes.extend(4i32.to_be_bytes());
        bytes.extend((tile.len() as u32).to_be_bytes());
        bytes.extend(tile);
        bytes
    }

    #[test]
    fn heights_reach_to_the_end_of_the_finest_ring_at_every_view_of_today() {
        let depths = |near, shape| {
            let config = Config {
                detail: None,
                near,
                shape,
                rings: 3,
                layers: [-64, 63],
            };
            config.depths()
        };
        for near in 1..=11 {
            let blocks = [near * 16 - 8, near * 32, near * 128];
            assert_eq!(depths(near, Shape::Ball), blocks.map(|v| v as f32));
        }
        // A finest ring that is wider than the window of heights ends there for the light.
        assert_eq!(depths(14, Shape::Ball)[1], 448.0);
        assert_eq!(depths(16, Shape::Ball)[1], ground::REACH as f32);
        assert_eq!(depths(11, Shape::Columns), [0.0; 3]);
    }

    #[test]
    fn detail_is_optional_and_does_not_move_the_loaded_boundary() {
        let mut view: Config =
            serde_json::from_str(r#"{"near":11,"shape":"ball","rings":3,"layers":[-64,63]}"#)
                .unwrap();
        assert_eq!(view.detail(), 11);
        view.detail = Some(22);
        assert!(view.valid());
        assert_eq!(view.depths(), [168., ground::REACH as f32, 2816.]);
        view.rings = 5;
        assert!(!view.valid());
        view.rings = 3;
        for detail in [10, 45] {
            view.detail = Some(detail);
            assert!(!view.valid());
        }
    }

    #[test]
    fn view_packets_accept_five_rings_and_keep_the_old_limits() {
        let mut config = Config {
            detail: None,
            near: 11,
            rings: 5,
            shape: Shape::Ball,
            layers: [-64, 63],
        };
        assert!(config.valid());
        assert_eq!(config.depths()[2], 5632.0);
        config.rings = 6;
        assert!(!config.valid());
        config.rings = 4;
        assert!(config.valid());
        assert_eq!(config.depths()[2], 2816.0);
        config.near = 16;
        assert!(config.valid());
        assert_eq!(config.depths()[2], 4096.0);
        config.rings = 5;
        assert!(!config.valid());
        config.rings = 4;
        config.near = 17;
        assert!(!config.valid());
    }

    #[test]
    fn packets_decode_to_tiles_and_damaged_ones_are_refused() {
        let g = Generator::new(1, Settings::default()).unwrap();
        let columns = g.distant_tile(4, [-3, 4], &[]).unwrap();
        let good = packet(4, &columns);
        assert_eq!(decode(&packet(1, &columns)).unwrap()[0].key, [1, -3, 4]);
        let wide = g.distant_tile(32, [-3, 4], &[]).unwrap();
        assert_eq!(decode(&packet(32, &wide)).unwrap()[0].key, [32, -3, 4]);
        assert!(decode(&packet(64, &wide)).is_none());
        let tiles = decode(&good).unwrap();
        assert_eq!(tiles.len(), 1);
        assert_eq!(tiles[0].key, [4, -3, 4]);
        assert!(decode(&good[..good.len() - 1]).is_none());
        assert!(decode(&[&good[..], &[0]].concat()).is_none());
        assert!(decode(&packet(3, &columns)).is_none());
        assert!(decode(b"WYD1\x01\x00").is_none());
        assert!(decode(b"WYC1").is_none());
    }
}
