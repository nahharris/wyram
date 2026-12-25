//! Coarse terrain beyond the loaded chunks. The engine sends columns of blocks for
//! square tiles in rings of growing cell size; this module meshes and draws them.
mod coverage;
mod draw;
mod mesh;
#[cfg(test)]
mod mesh_tests;

use std::collections::HashSet;
use std::sync::Arc;
use std::sync::mpsc::{self, Receiver, Sender};
use std::time::{Duration, Instant};

use glam::{Mat4, Vec3};
use serde::Deserialize;
use wyram_core::worldgen::TileColumns;

use crate::frustum::Frustum;
use crate::light::Reach;
#[cfg(diagnostics)]
use crate::telemetry::FrameSample;
use crate::world::Descriptors;
use coverage::{Coverage, TileKey};
pub use draw::layout;
use mesh::TileMesh;

pub const MAGIC: &[u8] = b"WYD1";
const MAX_BATCH: u16 = 16;
const MAX_RINGS: u8 = 4;
/// Time that uploads may take from one frame.
const UPLOAD_TIME: Duration = Duration::from_micros(1_500);
/// Fog covers this part of the view, up to its edge.
const FOG_DEPTH: f32 = 0.25;
/// Seconds in which fog covers most of the way to newly loaded terrain.
const FOG_DELAY: f32 = 0.4;

/// Distant terrain as announced by the engine. Distances are in chunks.
#[derive(Clone, Copy, Debug, Default, PartialEq, Deserialize)]
pub struct Config {
    /// Radius of the loaded chunks.
    near: i32,
    /// Number of rings, each twice as far as the one before.
    rings: u8,
    /// Chunks in a full column.
    layers: u32,
}

impl Config {
    fn valid(&self) -> bool {
        self.rings <= MAX_RINGS && (1..=11).contains(&self.near)
    }
}

#[derive(Debug)]
pub struct Tile {
    key: TileKey,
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
        if ![2, 4, 8, 16].contains(&cell) {
            return None;
        }
        let key = [
            i32::from(cell),
            i32::from_be_bytes(take(&mut bytes)?),
            i32::from_be_bytes(take(&mut bytes)?),
        ];
        let size = u32::from_be_bytes(take(&mut bytes)?) as usize;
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
    /// Tiles that the engine wants shown, including those still being meshed.
    wanted: HashSet<TileKey>,
    jobs: Sender<Tile>,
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
        device: &wgpu::Device,
        format: wgpu::TextureFormat,
        [layout, paint, light]: [&wgpu::BindGroupLayout; 3],
        config: Config,
        descriptors: Arc<Descriptors>,
    ) -> Option<Self> {
        if !config.valid() {
            return None;
        }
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
        Some(Self {
            config,
            // More rings may follow, and a missing ring has no tiles.
            coverage: Coverage::new(config.layers, MAX_RINGS),
            renderer: draw::Renderer::new(device, format, layout, paint, light),
            wanted: HashSet::new(),
            jobs,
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
        // The worker only stops with this view.
        let _ = self.jobs.send(tile);
    }

    pub fn forget(&mut self, key: TileKey) {
        if self.wanted.remove(&key) {
            self.renderer.remove(&key);
            self.coverage.set_tile(key, false);
            self.frontier.outdated = true;
        }
    }

    pub fn set_chunk(&mut self, key: [i32; 3], ready: bool) {
        self.coverage.set_chunk(key, ready);
        self.frontier.outdated = true;
    }

    pub fn shows_chunk(&self, key: [i32; 3]) -> bool {
        self.coverage.shows_chunk(key)
    }

    /// Uploads new tiles and the view. Returns whether columns changed owners.
    pub fn prepare(
        &mut self,
        device: &wgpu::Device,
        queue: &wgpu::Queue,
        matrix: Mat4,
        eye: Vec3,
    ) -> bool {
        let start = Instant::now();
        while start.elapsed() < UPLOAD_TIME {
            let Ok((key, mesh)) = self.meshes.try_recv() else {
                break;
            };
            if self.wanted.contains(&key) {
                self.renderer.insert(device, queue, key, &mesh);
                self.coverage.set_tile(key, true);
                self.frontier.outdated = true;
            }
        }
        let fog = self.fog(eye);
        let changed = self
            .renderer
            .prepare(queue, &mut self.coverage, matrix, eye, fog);
        #[cfg(diagnostics)]
        {
            self.prepare_ms = start.elapsed().as_secs_f64() * 1000.0;
        }
        changed
    }

    /// What the last preparation did.
    #[cfg(diagnostics)]
    pub fn report_prepared(&self, sample: &mut FrameSample) {
        sample.distant_tiles = self.renderer.len();
        sample.distant_bytes = self.renderer.bytes;
        sample.distant_cpu_ms = self.prepare_ms;
    }

    /// What the last picture drew.
    #[cfg(diagnostics)]
    pub fn report_drawn(&self, sample: &mut FrameSample) {
        [sample.distant_draws, sample.distant_quads] = self.renderer.drawn.get();
    }

    pub fn cast(&self, pass: &mut wgpu::RenderPass<'_>, reach: &Reach) {
        self.renderer.cast(pass, reach, &self.coverage);
    }

    pub fn draw(&self, pass: &mut wgpu::RenderPass<'_>, frustum: &Frustum) {
        self.renderer.draw(pass, frustum, &self.coverage);
    }

    /// Fog follows the nearest missing terrain and never covers loaded chunks.
    fn fog(&mut self, eye: Vec3) -> [f32; 2] {
        let center = [eye.x, eye.z].map(|v| (v.floor() as i32).div_euclid(16));
        if self.frontier.outdated || self.frontier.center != Some(center) {
            let last = self.config.near << self.config.rings;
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
    fn packets_decode_to_tiles_and_damaged_ones_are_refused() {
        let g = Generator::new(1, Settings::default()).unwrap();
        let columns = g.distant_tile(4, [-3, 4], &[]).unwrap();
        let good = packet(4, &columns);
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
