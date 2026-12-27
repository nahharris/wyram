use std::cell::Cell;
use std::collections::{HashMap, HashSet};
use std::sync::Arc;

use base64::Engine;
use bytemuck::{Pod, Zeroable};
use glam::Vec3;
#[cfg(test)]
use wyram_core::BYTE_COUNT;
use wyram_core::{BLOCK_COUNT, CHUNK_SIDE, ChunkData, ChunkError};

pub use crate::descriptors::{Descriptors, RenderDescriptor};
use crate::paint::Paint;
use crate::passages::{Gaps, Passages};
#[cfg(test)]
use wyram_core::shape::NEIGHBORS;
use wyram_core::shape::{Shapes, neighbors};
use wyram_core::span::Span;

#[repr(C)]
#[derive(Clone, Copy, Debug, PartialEq, Pod, Zeroable)]
#[cfg_attr(target_arch = "wasm32", derive(serde::Serialize, serde::Deserialize))]
pub struct Vertex {
    pub(crate) position: [f32; 3],
    pub(crate) paint: Paint,
}

impl Vertex {
    pub fn layout() -> wgpu::VertexBufferLayout<'static> {
        wgpu::VertexBufferLayout {
            array_stride: size_of::<Self>() as u64,
            step_mode: wgpu::VertexStepMode::Vertex,
            attributes: &[
                wgpu::VertexAttribute {
                    offset: 0,
                    shader_location: 0,
                    format: wgpu::VertexFormat::Float32x3,
                },
                wgpu::VertexAttribute {
                    offset: 12,
                    shader_location: 1,
                    format: wgpu::VertexFormat::Uint32,
                },
            ],
        }
    }
}

#[cfg_attr(target_arch = "wasm32", derive(serde::Serialize, serde::Deserialize))]
pub struct Chunk {
    revision: u64,
    /// A single block if `uniform`, so that open sky and deep ground take no space.
    data: Vec<u8>,
    /// The block that fills the whole chunk, if there is only one.
    pub uniform: Option<u16>,
}

impl Chunk {
    fn new(revision: u64, data: Vec<u8>) -> Result<Self, ChunkError> {
        let blocks = ChunkData::parse(&data)?;
        let first = blocks.get(0);
        // An edit can fill the last hole in a chunk that arrives as full data.
        let uniform = blocks.blocks().all(|id| id == first).then_some(first);
        let data = uniform.map_or(data, |id| id.to_le_bytes().to_vec());
        Ok(Self {
            revision,
            data,
            uniform,
        })
    }

    pub fn data(&self) -> ChunkData<'_> {
        ChunkData::parse(&self.data).expect("chunk data is checked when it arrives")
    }
}

pub struct Ray {
    /// Where the line ended.
    pub position: Vec3,
    pub hit: Option<wyram_core::Hit>,
}

/// Chunks to mesh now, and dirty chunks found to have no visible faces.
pub struct MeshWork {
    pub jobs: Vec<MeshJob>,
    pub empty: Vec<[i32; 3]>,
}

/// How far a player can change blocks.
const EDIT_REACH: f32 = 6.;

#[derive(Default)]
pub struct VoxelWorld {
    chunks: HashMap<[i32; 3], Arc<Chunk>>,
    descriptors: Arc<Descriptors>,
    noncolliding: Arc<Vec<u16>>,
    refusing_hooks: Vec<u16>,
    generations: HashMap<[i32; 3], u64>,
    dirty: HashSet<[i32; 3]>,
    /// Chunks that came, changed or went since the light last looked.
    changes: HashSet<[i32; 3]>,
    epoch: u64,
    /// No chunk lies above this layer.
    top: i32,
}

pub struct MeshJob {
    pub key: [i32; 3],
    pub generation: u64,
    snapshot: VoxelWorld,
}

impl MeshJob {
    #[cfg(diagnostics)]
    pub fn revision(&self) -> u64 {
        self.snapshot.chunks[&self.key].revision
    }

    #[cfg(target_arch = "wasm32")]
    pub fn dispatch(self, worker: &crate::browser::jobs::Worker) {
        worker.send(&(self.key, self.generation, self.snapshot.chunks));
    }

    #[cfg(target_arch = "wasm32")]
    pub fn received(bytes: &[u8], descriptors: Arc<Descriptors>) -> Self {
        let (key, generation, chunks) = bincode::deserialize(bytes).expect("mesh snapshot");
        Self {
            key,
            generation,
            snapshot: VoxelWorld {
                chunks,
                descriptors,
                ..Default::default()
            },
        }
    }

    pub fn build(&self) -> Vec<Vertex> {
        let chunk = |key| self.snapshot.chunks.get(&key).map(|c| c.data());
        crate::chunk_mesh::build(
            chunk(self.key).expect("mesh snapshot has its chunk"),
            self.key,
            &self.snapshot.descriptors,
            neighbors(self.key).map(chunk),
        )
    }

    /// Those between the very blocks that `build` draws.
    pub fn passages(&self) -> Passages {
        self.snapshot.passages(self.key)
    }
}

impl VoxelWorld {
    #[cfg(test)]
    pub fn set_descriptors(
        &mut self,
        descriptors: HashMap<String, RenderDescriptor>,
        noncolliding: Vec<u16>,
    ) {
        self.set_catalog(descriptors, noncolliding, Shapes::default());
    }

    pub fn set_catalog(
        &mut self,
        descriptors: HashMap<String, RenderDescriptor>,
        noncolliding: Vec<u16>,
        shapes: Shapes,
    ) {
        let mut table = Descriptors::new(
            descriptors
                .into_iter()
                .filter_map(|(key, value)| key.parse::<u16>().ok().map(|id| (id, value))),
        );
        table.shapes = shapes;
        self.descriptors = Arc::new(table);
        self.noncolliding = Arc::new(noncolliding);
        let keys: Vec<_> = self.chunks.keys().copied().collect();
        for key in keys {
            self.invalidate(key);
        }
    }

    /// Tells the highest layer of chunks in this world.
    pub fn set_top(&mut self, layer: i32) {
        self.top = layer;
    }

    /// The blocks that grappling hooks do not hold on to.
    pub fn set_refusing_hooks(&mut self, blocks: Vec<u16>) {
        self.refusing_hooks = blocks;
    }

    /// Follows a line to the first block that stops a body, as the engine does.
    pub fn ray(&self, from: Vec3, by: Vec3) -> Ray {
        self.trace(from, by, false)
    }

    // Editing also selects noncolliding blocks and the filled part of liquids. A line that is
    // in a liquid goes on through it, so one can build and dig under water. It gets in where
    // the eye is in the liquid, and beside a submerged block, whose liquid is never selected.
    fn trace(&self, from: Vec3, by: Vec3, edit: bool) -> Ray {
        let within = Cell::new(if edit { self.liquid_around(from) } else { 0 });
        let ray = wyram_core::collision::ray_with(
            from.as_dvec3().to_array(),
            by.as_dvec3().to_array(),
            |cell| {
                let id = self.loaded_block(cell)?;
                if id != 0 && edit {
                    let RenderDescriptor { liquid, block, .. } = self.descriptors.get(id);
                    if liquid != 0 && block == 0 && liquid == within.get() {
                        return Some((0, None));
                    }
                    within.set(if block == 0 { 0 } else { liquid });
                }
                if id == 0 || (!edit && self.noncolliding.contains(&id)) {
                    within.set(0);
                    return Some((0, None));
                }
                let bounds = if let Some(rule) = self.descriptors.shapes.get(id) {
                    Some(rule.at(cell, |at| self.loaded_block(at))?)
                } else if edit && self.descriptors.get(id).height < 1. {
                    let mut spans = cell.map(Span::from);
                    spans[1].high = spans[1].low + f64::from(self.descriptors.get(id).height);
                    Some(spans)
                } else {
                    None
                };
                Some((id, bounds))
            },
        );
        Ray {
            position: Vec3::from_array(ray.position.map(|v| v as f32)),
            hit: ray.hit,
        }
    }

    /// The source of the liquid that a place lies in, or 0.
    fn liquid_around(&self, place: Vec3) -> u16 {
        let cell = place.floor().as_ivec3().to_array();
        let block = self.descriptors.get(self.loaded_block(cell).unwrap_or(0));
        if place.y - place.y.floor() < block.top() {
            block.liquid
        } else {
            0
        }
    }

    /// Where a hook from these eyes would hold, for a hint. Only the engine decides it.
    pub fn hook_landing(&self, eye: Vec3, aim: Vec3, range: f32) -> Option<Vec3> {
        let ray = self.ray(eye, aim * range);
        let hit = ray.hit?;
        (!self.refusing_hooks.contains(&hit.block)).then_some(ray.position)
    }

    pub fn descriptors(&self) -> Arc<Descriptors> {
        Arc::clone(&self.descriptors)
    }

    pub fn receive_chunk(&mut self, key: [i32; 3], revision: u64, data: &str) -> bool {
        let Ok(bytes) = base64::engine::general_purpose::STANDARD.decode(data) else {
            return false;
        };
        self.receive_packed(key, revision, bytes)
    }

    pub fn receive_packed(&mut self, key: [i32; 3], revision: u64, bytes: Vec<u8>) -> bool {
        if self
            .chunks
            .get(&key)
            .is_some_and(|old| old.revision >= revision)
        {
            return false;
        }
        let Ok(chunk) = Chunk::new(revision, bytes) else {
            return false;
        };
        self.chunks.insert(key, Arc::new(chunk));
        self.changes.insert(key);
        self.invalidate_neighborhood(key);
        #[cfg(diagnostics)]
        crate::events::mesh("replica", key, revision, self.generations[&key], None);
        true
    }

    pub fn forget(&mut self, key: [i32; 3]) {
        self.chunks.remove(&key);
        self.changes.insert(key);
        self.generations.remove(&key);
        self.dirty.remove(&key);
        self.invalidate_neighborhood(key);
    }

    fn invalidate(&mut self, key: [i32; 3]) {
        if self.chunks.contains_key(&key) {
            self.epoch = self
                .epoch
                .checked_add(1)
                .expect("mesh generation exhausted");
            self.generations.insert(key, self.epoch);
            self.dirty.insert(key);
        }
    }

    fn invalidate_neighborhood(&mut self, key: [i32; 3]) {
        self.invalidate(key);
        for neighbor in neighbors(key) {
            self.invalidate(neighbor);
        }
    }

    #[cfg(diagnostics)]
    pub fn mesh_stamp(&self, key: [i32; 3]) -> Option<(u64, u64)> {
        Some((
            self.chunks.get(&key)?.revision,
            *self.generations.get(&key)?,
        ))
    }

    pub fn mesh_is_current(&self, key: [i32; 3], generation: u64) -> bool {
        self.generations.get(&key) == Some(&generation)
    }

    pub fn mesh_job(&mut self, key: [i32; 3]) -> Option<MeshJob> {
        let generation = *self.generations.get(&key)?;
        let mut chunks = HashMap::new();
        chunks.insert(key, Arc::clone(self.chunks.get(&key)?));
        for neighbor in neighbors(key) {
            if let Some(chunk) = self.chunks.get(&neighbor) {
                chunks.insert(neighbor, Arc::clone(chunk));
            }
        }
        self.dirty.remove(&key);
        Some(MeshJob {
            key,
            generation,
            snapshot: Self {
                chunks,
                descriptors: Arc::clone(&self.descriptors),
                noncolliding: Arc::clone(&self.noncolliding),
                ..Self::default()
            },
        })
    }

    /// The passages of a loaded chunk.
    pub fn passages(&self, key: [i32; 3]) -> Passages {
        let hides = |id| self.descriptors.hides(id);
        let chunk = &self.chunks[&key];
        match chunk.uniform {
            Some(id) if hides(id) => Passages::CLOSED,
            Some(_) => Passages::OPEN,
            None => {
                let data = chunk.data();
                Gaps::new(|place| data.get(place), hides).passages()
            }
        }
    }

    /// Whether the block in this place hides what lies behind it. A missing one does not.
    pub fn hides(&self, cell: [i32; 3]) -> bool {
        let block = self.loaded_block(cell);
        block.is_some_and(|id| self.descriptors.hides(id))
    }

    /// Whether a chunk changed and no job took it yet, so that its mesh shows older blocks.
    pub fn awaits_mesh(&self, key: [i32; 3]) -> bool {
        self.dirty.contains(&key) || self.awaits_surface(key)
    }

    /// Filled chunks with nothing visible are most of a full view: open sky and deep
    /// ground. Recognizing them needs one comparison per neighbor instead of a job.
    fn has_no_faces(&self, key: [i32; 3]) -> bool {
        let uniform = |key| self.chunks.get(&key).and_then(|chunk| chunk.uniform);
        match uniform(key) {
            None => false,
            Some(0) => true,
            Some(id) => {
                let around = neighbors(key).map(uniform);
                around.iter().all(Option::is_some)
                    && crate::chunk_mesh::hidden(
                        &self.descriptors,
                        id,
                        around.map(Option::unwrap_or_default),
                    )
            }
        }
    }

    /// Whether clear water reaches the top of a chunk while the one above is still missing.
    /// Its surface may be there or not, so nothing can be drawn yet.
    pub fn awaits_surface(&self, key: [i32; 3]) -> bool {
        let above = [key[0], key[1] + 1, key[2]];
        let clear = |id: u16| self.descriptors.is_clear_liquid(id);
        key[1] < self.top
            && !self.chunks.contains_key(&above)
            && self.chunks.get(&key).is_some_and(|chunk| {
                let layer = BLOCK_COUNT - BLOCK_COUNT / CHUNK_SIDE..BLOCK_COUNT;
                layer
                    .into_iter()
                    .any(|place| clear(chunk.data().get(place)))
            })
    }

    /// Takes dirty chunks nearest first, up to `limit` that need a mesh job. Those that
    /// await the chunk above become dirty again when it arrives.
    pub fn next_mesh_jobs(
        &mut self,
        center: [i32; 3],
        busy: &HashSet<[i32; 3]>,
        limit: usize,
    ) -> MeshWork {
        let mut work = MeshWork {
            jobs: Vec::new(),
            empty: Vec::new(),
        };
        if limit == 0 {
            return work;
        }
        let mut keys: Vec<_> = self
            .dirty
            .iter()
            .filter(|key| !busy.contains(*key))
            .copied()
            .collect();
        keys.sort_unstable_by_key(|key| {
            let distance: i64 = (0..3)
                .map(|i| (i64::from(key[i]) - i64::from(center[i])).pow(2))
                .sum();
            (distance, *key)
        });
        for key in keys {
            if self.has_no_faces(key) {
                self.dirty.remove(&key);
                work.empty.push(key);
            } else if self.awaits_surface(key) {
                self.dirty.remove(&key);
            } else if work.jobs.len() < limit {
                work.jobs.extend(self.mesh_job(key));
            } else {
                break;
            }
        }
        work
    }

    pub fn take_changes(&mut self) -> HashSet<[i32; 3]> {
        std::mem::take(&mut self.changes)
    }

    pub fn chunk(&self, key: [i32; 3]) -> Option<&Arc<Chunk>> {
        self.chunks.get(&key)
    }

    #[cfg(any(test, diagnostics, target_arch = "wasm32"))]
    pub fn chunk_count(&self) -> usize {
        self.chunks.len()
    }
    #[cfg(any(test, diagnostics))]
    pub fn dirty_count(&self) -> usize {
        self.dirty.len()
    }

    pub fn block(&self, x: i32, y: i32, z: i32) -> u16 {
        self.loaded_block([x, y, z]).unwrap_or(0)
    }

    fn loaded_block(&self, cell: [i32; 3]) -> Option<u16> {
        let key = cell.map(|v| v.div_euclid(CHUNK_SIDE as i32));
        let chunk = self.chunks.get(&key)?;
        let [x, y, z] = cell.map(|v| v.rem_euclid(CHUNK_SIDE as i32) as usize);
        Some(chunk.data().get((y * CHUNK_SIDE + z) * CHUNK_SIDE + x))
    }

    /// The shoulder view and edits use the same six-block segment.
    pub fn aim_point(&self, eye: Vec3, aim: Vec3) -> Vec3 {
        self.trace(eye, aim * EDIT_REACH, true).position
    }

    /// The place that an edit is about, which puts a block there or takes one out with 0. A
    /// block goes in front of the one that is aimed at. Thin ones go into still liquid.
    pub fn edit_target(&self, eye: Vec3, aim: Vec3, block: u16) -> Option<[i32; 3]> {
        use wyram_core::Side;
        let hit = self.trace(eye, aim * 6., true).hit?;
        let mut target = hit.cell;
        let source = self.descriptors.get(hit.block).liquid == hit.block;
        let goes_in = source && self.descriptors.shapes.get(block).is_some();
        if block != 0 && !goes_in {
            match hit.side? {
                Side::East => target[0] += 1,
                Side::West => target[0] -= 1,
                Side::Top => target[1] += 1,
                Side::Bottom => target[1] -= 1,
                Side::South => target[2] += 1,
                Side::North => target[2] -= 1,
            }
        }
        Some(target)
    }

    /// The way from the eye to the block that an edit would change, or as far as an edit reaches.
    pub fn edit_way(&self, eye: Vec3, aim: Vec3) -> Vec3 {
        let end = self.trace(eye, aim * EDIT_REACH, true).position;
        end - eye
    }

    /// Short straight camera sweep, sharing a single borrowed packed world for <=60 probes.
    /// Stop before first contact; never slide around a wall or treat missing chunks as air.
    pub fn camera_eye(&self, eye: Vec3, delta: Vec3) -> Option<Vec3> {
        if !eye.is_finite() || !delta.is_finite() || delta.length() > 6.001 {
            return None;
        }
        let center = eye.to_array().map(|v| (v.floor() as i32).div_euclid(16));
        let chunks = self
            .chunks
            .iter()
            .filter(|(key, _)| (0..3).all(|i| (key[i] - center[i]).abs() <= 1));
        let packed = wyram_core::PackedWorld::new(chunks.map(|(key, c)| (*key, c.data.as_slice())))
            .ok()?
            .with_noncolliding(&self.noncolliding)
            .with_shapes(&self.descriptors.shapes);
        let count = (delta.length() / 0.1).ceil().clamp(1., 60.) as usize;
        let mut position = eye - Vec3::Y * 0.12;
        for step in 1..=count {
            let target = eye - Vec3::Y * 0.12 + delta * (step as f32 / count as f32);
            let result = packed
                .sweep(
                    position.to_array().map(f64::from),
                    (target - position).to_array().map(f64::from),
                    0.12,
                    0.24,
                )
                .ok()?;
            if result.unavailable {
                return None;
            }
            if result.blocked.into_iter().any(|b| b) {
                break;
            }
            position = Vec3::from_array(result.position.map(|v| v as f32));
        }
        Some(position + Vec3::Y * 0.12)
    }

    pub fn predict_body(
        &self,
        feet: [f32; 3],
        delta: Vec3,
        radius: f32,
        height: f32,
        eye_height: f32,
    ) -> Option<Vec3> {
        let center = feet.map(|v| (v.floor() as i32).div_euclid(16));
        let chunks = self
            .chunks
            .iter()
            .filter(|(key, _)| (0..3).all(|i| (key[i] - center[i]).abs() <= 1));
        let world =
            wyram_core::PackedWorld::new(chunks.map(|(key, chunk)| (*key, chunk.data.as_slice())))
                .ok()?
                .with_noncolliding(&self.noncolliding)
                .with_shapes(&self.descriptors.shapes);
        let result = world
            .sweep(
                feet.map(f64::from),
                delta.to_array().map(f64::from),
                f64::from(radius),
                f64::from(height),
            )
            .ok()?;
        if result.unavailable {
            return None;
        }
        let [x, y, z] = result.position.map(|v| v as f32);
        Some(Vec3::new(x, y + eye_height, z))
    }
    #[cfg(test)]
    pub fn collides(&self, eye: Vec3) -> bool {
        for x in [eye.x - 0.28, eye.x + 0.28] {
            for z in [eye.z - 0.28, eye.z + 0.28] {
                for y in [eye.y - 1.62, eye.y - 0.08] {
                    if self.block(x.floor() as i32, y.floor() as i32, z.floor() as i32) != 0 {
                        return true;
                    }
                }
            }
        }
        false
    }

    #[cfg(test)]
    fn mesh_chunk(&self, key: [i32; 3]) -> Vec<Vertex> {
        use crate::chunk_mesh::FACES;
        let mut result = Vec::new();
        if let Some(chunk) = self.chunks.get(&key) {
            for index in 0..BLOCK_COUNT {
                let id = chunk.data().get(index);
                if id == 0 {
                    continue;
                }
                let x = (index % CHUNK_SIDE) as i32 + key[0] * CHUNK_SIDE as i32;
                let y = (index / (CHUNK_SIDE * CHUNK_SIDE)) as i32 + key[1] * CHUNK_SIDE as i32;
                let z = ((index / CHUNK_SIDE) % CHUNK_SIDE) as i32 + key[2] * CHUNK_SIDE as i32;
                for (face, (offset, corners)) in FACES.into_iter().enumerate() {
                    if self.block(x + offset[0], y + offset[1], z + offset[2]) != 0 {
                        continue;
                    }
                    for corner in [0, 1, 2, 0, 2, 3] {
                        result.push(Vertex {
                            position: [
                                x as f32 + corners[corner][0],
                                y as f32 + corners[corner][1],
                                z as f32 + corners[corner][2],
                            ],
                            paint: Paint::block(id, face, false),
                        });
                    }
                }
            }
        }
        result
    }
}

#[cfg(test)]
#[path = "mesh_tests.rs"]
mod mesh_tests;

#[cfg(test)]
mod tests {
    use super::*;

    /// Faces of a chunk that lie open.
    fn faces(world: &mut VoxelWorld, key: [i32; 3]) -> usize {
        let vertices = world.mesh_job(key).unwrap().build();
        mesh_tests::seen(world, &vertices).len()
    }

    fn encoded_block(x: usize) -> String {
        let mut data = vec![0; BYTE_COUNT];
        data[x * 2] = 1;
        base64::engine::general_purpose::STANDARD.encode(data)
    }

    #[test]
    fn chunk_mesh_culls_and_restores_neighbor_faces() {
        let mut world = VoxelWorld::default();
        world.receive_chunk([0, 0, 0], 0, &encoded_block(15));
        assert_eq!(faces(&mut world, [0, 0, 0]), 6);
        world.receive_chunk([1, 0, 0], 0, &encoded_block(0));
        assert_eq!(faces(&mut world, [0, 0, 0]), 5);
        world.forget([1, 0, 0]);
        assert_eq!(faces(&mut world, [0, 0, 0]), 6);
    }

    #[test]
    fn every_chunk_face_uses_neighbor_data_at_negative_coordinates() {
        let key = [-2, -3, -4];
        for offset in NEIGHBORS {
            let local: [usize; 3] = std::array::from_fn(|i| if offset[i] > 0 { 15 } else { 0 });
            let neighbor_local: [usize; 3] =
                std::array::from_fn(|i| if offset[i] < 0 { 15 } else { 0 });
            let index = |p: [usize; 3]| (p[1] * CHUNK_SIDE + p[2]) * CHUNK_SIDE + p[0];
            let mut world = VoxelWorld::default();
            world.receive_chunk(key, 0, &encoded_block(index(local)));
            let neighbor = std::array::from_fn(|i| key[i] + offset[i]);
            world.receive_chunk(neighbor, 0, &encoded_block(index(neighbor_local)));
            assert_eq!(faces(&mut world, key), 5);
            assert_eq!(faces(&mut world, neighbor), 5);
            world.forget(neighbor);
            assert_eq!(faces(&mut world, key), 6);
        }
    }

    #[test]
    fn snapshots_are_immutable_and_neighbor_changes_invalidate_results() {
        let mut world = VoxelWorld::default();
        world.receive_chunk([0, 0, 0], 0, &encoded_block(15));
        let job = world.mesh_job([0, 0, 0]).unwrap();
        world.receive_chunk([1, 0, 0], 0, &encoded_block(0));
        assert!(!world.mesh_is_current(job.key, job.generation));
        assert_eq!(job.build().len(), 36);
        assert_eq!(faces(&mut world, [0, 0, 0]), 5);
    }

    #[test]
    fn unload_reload_and_descriptor_changes_reject_old_results() {
        let mut world = VoxelWorld::default();
        world.receive_chunk([0, 0, 0], 7, &encoded_block(0));
        let job = world.mesh_job([0, 0, 0]).unwrap();
        world.forget([0, 0, 0]);
        assert!(!world.mesh_is_current(job.key, job.generation));
        world.receive_chunk([0, 0, 0], 7, &encoded_block(0));
        assert!(!world.mesh_is_current(job.key, job.generation));
        let job = world.mesh_job([0, 0, 0]).unwrap();
        world.set_descriptors(HashMap::new(), vec![]);
        assert!(!world.mesh_is_current(job.key, job.generation));
        assert!(!world.receive_chunk([0, 0, 0], 6, &encoded_block(0)));
        assert!(!world.receive_chunk([0, 0, 0], 7, &encoded_block(0)));
    }

    #[test]
    fn collision_uses_negative_chunk_coordinates() {
        let mut world = VoxelWorld::default();
        let data = wyram_core::generate_chunk(3, -1, 3, -1, [1, 2, 3]);
        world
            .chunks
            .insert([-1, 3, -1], Arc::new(Chunk::new(0, data).unwrap()));
        assert_eq!(world.block(-1, 48, -1), 3);
        assert!(world.collides(Vec3::new(-0.5, 49.0, -0.5)));
    }
}
