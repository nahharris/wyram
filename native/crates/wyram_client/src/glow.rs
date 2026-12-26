//! Light from blocks that glow, such as lava. Workers follow a straight line from every
//! open place around the player to the glowing faces nearby, so walls keep the light out and
//! water colors it.
//! The result is a small volume that `light.wgsl` looks up. No light spreads step by step,
//! and nothing but the picture depends on it.
use std::collections::{HashMap, HashSet};
use std::sync::Arc;
#[cfg(not(target_arch = "wasm32"))]
use std::sync::Mutex;
#[cfg(not(target_arch = "wasm32"))]
use std::sync::mpsc::{self, Receiver, SyncSender};
#[cfg(not(target_arch = "wasm32"))]
use std::thread::JoinHandle;

use glam::{IVec3, Vec3};
use wyram_core::{BLOCK_COUNT, CHUNK_SIDE};

use crate::chunk_mesh::FACES;
use crate::world::{Chunk, Descriptors, VoxelWorld};

/// Light ends at this distance. It is less than the side of a chunk, so the light in a
/// chunk only depends on that chunk and those around it.
const REACH: f32 = 15.0;
/// The volume is a cube with this many chunks along each side.
pub const CHUNKS: i32 = 8;
/// The brightest light that a brick can hold.
const MOST: f32 = 8.0;
/// Glowing faces of a cube with this side act as one source for each direction.
const CLUSTER: i32 = 4;
/// Share of the light that also leaves a face sideways. It stands for the light that the
/// air and the walls scatter.
const SCATTER: f32 = 0.5;
/// How much brighter blocks shine than they look. Light that walls give back is part of it.
const STRENGTH: f32 = 3.0;
/// How fast water colors light, and how fast it takes it away. Same as in `light.wgsl`.
pub const WATER_COLORS: f32 = 0.12;
pub const WATER_DIMS: f32 = 0.03;
const SIDE: i32 = CHUNK_SIDE as i32;
/// Side of a chunk together with those around it.
const AREA: i32 = SIDE * 3;
const MAX_JOBS: usize = 8;
#[cfg(not(target_arch = "wasm32"))]
const WORKERS: usize = 2;

type Key = [i32; 3];

#[derive(Clone, Copy)]
pub struct Liquid {
    /// Average color in linear light, with the brightest channel at 1.
    pub color: Vec3,
    pub emissive: bool,
    clear: bool,
    top: f32,
}

/// What matters about a kind of block.
#[derive(Clone, Copy, Default)]
struct Kind {
    solid: bool,
    /// Color of its light, or nothing.
    light: Option<Vec3>,
    liquid: Option<Liquid>,
}

/// Every kind of block by ID.
#[derive(Default)]
pub struct Kinds {
    by_id: Vec<Kind>,
    /// The blocks that fill only a part of their place.
    shapes: wyram_core::shape::Shapes,
}

impl Kinds {
    pub fn new(colors: &HashMap<u16, [u8; 3]>, descriptors: &Descriptors) -> Self {
        let last = colors.keys().copied().max().unwrap_or(0);
        let by_id = (0..=last).map(|id| {
            let block = descriptors.get(id);
            let liquid = colors.get(&id).filter(|_| block.liquid != 0);
            // In a clear liquid, the light meets the thin block that stands there.
            let (id, body) = if block.block != 0 && descriptors.is_clear_liquid(id) {
                (block.block, descriptors.get(block.block))
            } else {
                (id, block)
            };
            let color = colors.get(&id).filter(|_| body.emissive);
            Kind {
                // Light goes through the gaps of cutouts, but not through lava around one.
                solid: id != 0
                    && body.opacity == 255
                    && body.top() >= 1.0
                    && (body.block != 0 || !descriptors.shapes.is_cutout(id)),
                // Glowing blocks look paler than they are drawn, and so does their light.
                light: color
                    .map(|color| Vec3::from(color.map(crate::paint::light)).powf(0.6) * STRENGTH),
                liquid: liquid.map(|color| {
                    let color = Vec3::from(color.map(crate::paint::light));
                    Liquid {
                        color: color / color.max_element().max(0.001),
                        emissive: block.emissive,
                        clear: block.opacity < 255,
                        top: block.top(),
                    }
                }),
            }
        });
        Self {
            by_id: by_id.collect(),
            shapes: descriptors.shapes.clone(),
        }
    }

    fn get(&self, id: u16) -> Kind {
        self.by_id.get(usize::from(id)).copied().unwrap_or(Kind {
            solid: id != 0,
            ..Default::default()
        })
    }

    fn glows(&self, chunk: &Chunk) -> bool {
        match chunk.uniform {
            Some(id) => self.get(id).light.is_some(),
            None => chunk.data().blocks().any(|id| self.get(id).light.is_some()),
        }
    }
}

/// The light in one chunk, ready for the graphics card. Solid places have no light and an
/// alpha of 0, so that the shader can leave them out when it mixes neighbors.
#[cfg_attr(target_arch = "wasm32", derive(serde::Serialize, serde::Deserialize))]
pub struct Brick {
    /// Square root of the light as a share of `MOST`.
    pub light: Vec<[u8; 4]>,
    /// Where the light comes from. It is shorter the more directions there are.
    pub toward: Vec<[i8; 4]>,
}

impl Brick {
    fn dark() -> Self {
        Self {
            light: vec![[0; 4]; BLOCK_COUNT],
            toward: vec![[0; 4]; BLOCK_COUNT],
        }
    }
}

/// Glowing faces that lie close together and look in the same direction.
struct Source {
    at: Vec3,
    /// An open place in front of one of the faces.
    front: IVec3,
    normal: Vec3,
    /// Color times area.
    light: Vec3,
}

const AIR: u16 = 0;
const SOLID: u16 = 1;
const THIN: u16 = u16::MAX;

/// A chunk and those around it. Places count from the lowest corner of the area.
struct Area {
    /// `AIR`, `SOLID`, `THIN`, or 2 more than the index of a filter.
    cells: Vec<u16>,
    /// The bounds of each thin block, and what water around it lets through.
    thin: HashMap<usize, ([wyram_core::span::Span; 3], Vec3)>,
    /// The share of light that gets through one block of each kind of water.
    filters: Vec<Vec3>,
    sources: Vec<Source>,
}

fn index(at: IVec3) -> usize {
    ((at.y * AREA + at.z) * AREA + at.x) as usize
}

fn is_inside(at: IVec3) -> bool {
    at.cmpge(IVec3::ZERO).all() && at.cmplt(IVec3::splat(AREA)).all()
}

/// A chunk and those around it, in the order that `Area` expects.
fn around(key: Key) -> [Key; 27] {
    std::array::from_fn(|i| {
        let i = i as i32;
        [
            key[0] + i % 3 - 1,
            key[1] + i / 9 - 1,
            key[2] + i / 3 % 3 - 1,
        ]
    })
}

impl Area {
    fn new(chunks: &[Option<Arc<Chunk>>; 27], kinds: &Kinds) -> Self {
        // Missing chunks block the light until they arrive.
        let mut cells = vec![SOLID; (AREA * AREA * AREA) as usize];
        let mut lights = vec![None; cells.len()];
        let mut filters: Vec<Vec3> = Vec::new();
        let mut glowing = Vec::new();
        let mut thin = HashMap::new();
        let block = |cell: [i32; 3]| {
            let [x, y, z] = cell;
            if !is_inside(IVec3::from(cell)) {
                return None;
            }
            let chunk = chunks[((y / SIDE) * 9 + (z / SIDE) * 3 + x / SIDE) as usize].as_ref()?;
            Some(
                chunk
                    .data()
                    .get(((y % SIDE) * SIDE * SIDE + (z % SIDE) * SIDE + x % SIDE) as usize),
            )
        };
        for (i, chunk) in chunks.iter().enumerate() {
            let Some(chunk) = chunk else { continue };
            let i = i as i32;
            let corner = IVec3::new(i % 3, i / 9, i / 3 % 3) * SIDE;
            for (i, id) in chunk.data().blocks().enumerate() {
                let i = i as i32;
                let at = corner + IVec3::new(i % SIDE, i / (SIDE * SIDE), i / SIDE % SIDE);
                let kind = kinds.get(id);
                let filter = kind.liquid.filter(|liquid| liquid.clear).map(|water| {
                    let color = water.color.max(Vec3::splat(0.01)).powf(WATER_COLORS);
                    color * (-WATER_DIMS).exp()
                });
                cells[index(at)] = if kind.solid
                    && let Some(rule) = kinds.shapes.get(id)
                    // An opaque liquid around a block fills the whole place.
                    && (kind.liquid.is_none() || filter.is_some())
                {
                    if let Some(bounds) = rule.at(at.to_array(), block) {
                        thin.insert(index(at), (bounds, filter.unwrap_or(Vec3::ONE)));
                        THIN
                    } else {
                        SOLID
                    }
                } else if kind.solid {
                    SOLID
                } else if let Some(filter) = filter {
                    let known = filters.iter().position(|other| *other == filter);
                    let i = known.unwrap_or_else(|| {
                        filters.push(filter);
                        filters.len() - 1
                    });
                    u16::try_from(i + 2)
                        .ok()
                        .filter(|&v| v != THIN)
                        .unwrap_or(AIR)
                } else {
                    AIR
                };
                lights[index(at)] = kind.light;
                if let Some(light) = kind.light {
                    glowing.push((at, light));
                }
            }
        }
        let mut groups: HashMap<(IVec3, usize), Vec<(IVec3, Vec3)>> = HashMap::new();
        for (at, light) in glowing {
            for (face, (offset, _)) in FACES.iter().enumerate() {
                let front = at + IVec3::from(*offset);
                if is_inside(front)
                    && cells[index(front)] != SOLID
                    && lights[index(front)].is_none()
                {
                    let group = groups.entry((at / CLUSTER, face)).or_default();
                    group.push((front, light));
                }
            }
        }
        let sources = groups.into_iter().map(|((_, face), faces)| {
            let normal = IVec3::from(FACES[face].0).as_vec3();
            let middle = |at: IVec3| at.as_vec3() + 0.5 - normal * 0.5;
            let at = faces.iter().map(|face| middle(face.0)).sum::<Vec3>() / faces.len() as f32;
            // The order of a map is random, so equal distances need a rule.
            let nearest = faces.iter().map(|face| face.0).min_by(|a, b| {
                let far = |front: IVec3| middle(front).distance_squared(at);
                (far(*a).total_cmp(&far(*b))).then(a.to_array().cmp(&b.to_array()))
            });
            Source {
                at,
                front: nearest.expect("a group has a face"),
                normal,
                light: faces.iter().map(|face| face.1).sum(),
            }
        });
        Self {
            sources: sources.collect(),
            cells,
            thin,
            filters,
        }
    }

    /// The share of light that gets from the middle of one open place to another in a straight
    /// line, or nothing if something solid is in the way.
    fn passes(&self, from: IVec3, to: IVec3) -> Option<Vec3> {
        let line = to - from;
        let [x, y, z] = line.signum().to_array();
        let steps = [x, y * AREA * AREA, z * AREA];
        // Shares of the line between two borders, and up to the next one.
        let each = (1.0 / line.as_vec3().abs()).to_array();
        let mut next = each.map(|share| share * 0.5);
        let mut at = index(from) as i32;
        let mut share = Vec3::ONE;
        // Both ends are inside, so the line is too.
        for _ in 0..line.abs().element_sum() {
            let axis = if next[0] < next[1] && next[0] < next[2] {
                0
            } else if next[1] < next[2] {
                1
            } else {
                2
            };
            at += steps[axis];
            next[axis] += each[axis];
            match self.cells[at as usize] {
                AIR => {}
                SOLID => return None,
                THIN => {
                    let start = from.as_dvec3() + 0.5;
                    let (bounds, filter) = self.thin[&(at as usize)];
                    if wyram_core::collision::intersect(
                        start.to_array(),
                        line.as_dvec3().to_array(),
                        bounds,
                    )
                    .is_some()
                    {
                        return None;
                    }
                    share *= filter;
                }
                filter => share *= self.filters[usize::from(filter) - 2],
            }
        }
        Some(share)
    }

    /// The light at an open place, and where it comes from.
    fn light(&self, at: IVec3, sources: &[&Source]) -> (Vec3, Vec3) {
        let place = at.as_vec3() + 0.5;
        let mut light = Vec3::ZERO;
        let mut toward = Vec3::ZERO;
        let mut total = 0.0;
        for source in sources {
            let line = source.at - place;
            let square = line.length_squared();
            if square >= REACH * REACH {
                continue;
            }
            let direction = line.normalize_or_zero();
            let facing = (-direction.dot(source.normal)).max(0.0);
            let leaving = SCATTER + (1.0 - SCATTER) * facing;
            let end = 1.0 - square / (REACH * REACH);
            let strength = leaving * end * end / (std::f32::consts::PI * (square + 2.0));
            if let Some(share) = self.passes(at, source.front) {
                let part = source.light * share * strength;
                light += part;
                toward += direction * part.element_sum();
                total += part.element_sum();
            }
        }
        (light, toward / total.max(f32::MIN_POSITIVE))
    }

    /// The light in the chunk in the middle, or nothing if it is dark.
    fn brick(&self) -> Option<Brick> {
        let (low, high) = (SIDE as f32, 2.0 * SIDE as f32);
        let sources: Vec<_> = self
            .sources
            .iter()
            .filter(|source| {
                let nearest = source.at.clamp(Vec3::splat(low), Vec3::splat(high));
                nearest.distance_squared(source.at) < REACH * REACH
            })
            .collect();
        if sources.is_empty() {
            return None;
        }
        let mut brick = Brick::dark();
        let mut lit = false;
        for i in 0..BLOCK_COUNT as i32 {
            let at = IVec3::new(i % SIDE, i / (SIDE * SIDE), i / SIDE % SIDE) + SIDE;
            if self.cells[index(at)] == SOLID {
                continue;
            }
            let (light, toward) = self.light(at, &sources);
            let [r, g, b] = (light / MOST)
                .to_array()
                .map(|v| (v.sqrt().min(1.0) * 255.0).round() as u8);
            let [x, y, z] = toward.to_array().map(|v| (v * 127.0).round() as i8);
            brick.light[i as usize] = [r, g, b, 255];
            brick.toward[i as usize] = [x, y, z, 0];
            lit |= r.max(g).max(b) > 0;
        }
        lit.then_some(brick)
    }
}

#[cfg_attr(target_arch = "wasm32", derive(serde::Serialize, serde::Deserialize))]
struct Job {
    key: Key,
    turn: u64,
    chunks: [Option<Arc<Chunk>>; 27],
    #[cfg(not(target_arch = "wasm32"))]
    kinds: Arc<Kinds>,
}

#[cfg_attr(target_arch = "wasm32", derive(serde::Serialize, serde::Deserialize))]
struct Done {
    key: Key,
    turn: u64,
    brick: Option<Brick>,
}

/// One chunk of the volume. A chunk always uses the same slot, so moving the volume only
/// replaces those that enter it.
#[derive(Clone, Default)]
struct Slot {
    key: Option<Key>,
    lit: bool,
    stale: bool,
    /// The job whose result it shows.
    turn: u64,
}

pub fn slot(key: Key) -> [u32; 3] {
    key.map(|v| v.rem_euclid(CHUNKS) as u32)
}

fn number(key: Key) -> usize {
    let [x, y, z] = slot(key).map(|v| v as usize);
    (y * CHUNKS as usize + z) * CHUNKS as usize + x
}

pub struct Glow {
    #[cfg(target_arch = "wasm32")]
    results: crate::browser::jobs::Worker,
    kinds: Arc<Kinds>,
    /// All loaded chunks with a glowing block.
    glowing: HashSet<Key>,
    slots: Vec<Slot>,
    corner: Option<Key>,
    turn: u64,
    busy: usize,
    #[cfg(not(target_arch = "wasm32"))]
    jobs: Option<SyncSender<Job>>,
    #[cfg(not(target_arch = "wasm32"))]
    results: Receiver<Done>,
    #[cfg(not(target_arch = "wasm32"))]
    workers: Vec<JoinHandle<()>>,
}

#[cfg(target_arch = "wasm32")]
pub fn build(bytes: &[u8], kinds: &Kinds) -> Vec<u8> {
    let job: Job = bincode::deserialize(bytes).expect("glow snapshot");
    bincode::serialize(&Done {
        key: job.key,
        turn: job.turn,
        brick: Area::new(&job.chunks, kinds).brick(),
    })
    .expect("light brick")
}

impl Glow {
    pub fn new() -> Self {
        #[cfg(not(target_arch = "wasm32"))]
        let (jobs, results, workers) = {
            let (jobs, queue) = mpsc::sync_channel::<Job>(MAX_JOBS);
            let queue = Arc::new(Mutex::new(queue));
            let (sender, results) = mpsc::sync_channel(MAX_JOBS);
            let workers = (0..WORKERS)
                .map(|_| {
                    let (queue, sender) = (Arc::clone(&queue), sender.clone());
                    std::thread::spawn(move || {
                        loop {
                            let job = queue.lock().expect("glow queue poisoned").recv();
                            let Ok(job) = job else { break };
                            let done = Done {
                                key: job.key,
                                turn: job.turn,
                                brick: Area::new(&job.chunks, &job.kinds).brick(),
                            };
                            if sender.send(done).is_err() {
                                break;
                            }
                        }
                    })
                })
                .collect();
            (jobs, results, workers)
        };
        Self {
            #[cfg(target_arch = "wasm32")]
            results: crate::browser::jobs::Worker::Glow,
            kinds: Arc::default(),
            glowing: HashSet::new(),
            slots: vec![Slot::default(); (CHUNKS * CHUNKS * CHUNKS) as usize],
            corner: None,
            turn: 0,
            busy: 0,
            #[cfg(not(target_arch = "wasm32"))]
            jobs: Some(jobs),
            #[cfg(not(target_arch = "wasm32"))]
            results,
            #[cfg(not(target_arch = "wasm32"))]
            workers,
        }
    }

    /// Call this before the first chunks arrive.
    pub fn set_kinds(&mut self, kinds: Kinds) {
        self.kinds = Arc::new(kinds);
    }

    /// Sample the drawn volume, including the lowered surface of a flowing block.
    pub fn liquid_at(&self, world: &VoxelWorld, place: Vec3) -> Option<Liquid> {
        let [x, y, z] = place.floor().as_ivec3().to_array();
        let liquid = self.kinds.get(world.block(x, y, z)).liquid?;
        (place.y - place.y.floor() < liquid.top).then_some(liquid)
    }

    /// Whether any place in the volume has light.
    pub fn is_lit(&self) -> bool {
        self.slots.iter().any(|slot| slot.lit)
    }

    /// Whether light is still being worked out.
    #[cfg(test)]
    pub fn is_busy(&self) -> bool {
        self.busy > 0
    }

    fn is_near_glow(&self, key: Key, chunks: i32) -> bool {
        self.glowing
            .iter()
            .any(|glow| (0..3).all(|i| (glow[i] - key[i]).abs() <= chunks))
    }

    /// Follows changes of the world and of the eye. `put` gets the chunks whose light is new.
    pub fn update(&mut self, world: &mut VoxelWorld, eye: Vec3, mut put: impl FnMut(Key, &Brick)) {
        self.follow(world);
        self.move_to(eye, &mut put);
        while let Ok(done) = self.results.try_recv() {
            #[cfg(target_arch = "wasm32")]
            let done: Done = done;
            self.busy -= 1;
            let slot = &mut self.slots[number(done.key)];
            // A worker can finish after an edit, even before a replacement
            // gets a place in the queue. Do not relight a dirty browser slot.
            #[cfg(target_arch = "wasm32")]
            if slot.stale {
                continue;
            }
            if slot.key != Some(done.key) || slot.turn > done.turn {
                continue;
            }
            slot.turn = done.turn;
            match done.brick {
                Some(brick) => {
                    slot.lit = true;
                    put(done.key, &brick);
                }
                None => darken(slot, &mut put),
            }
        }
        self.start_jobs(world, eye, &mut put);
    }

    fn follow(&mut self, world: &mut VoxelWorld) {
        let changes = world.take_changes();
        let mut touched = Vec::new();
        for key in changes {
            let glows = world
                .chunk(key)
                .is_some_and(|chunk| self.kinds.glows(chunk));
            let glowed = if glows {
                !self.glowing.insert(key)
            } else {
                self.glowing.remove(&key)
            };
            touched.push((key, glows || glowed));
        }
        for (key, glow) in touched {
            // Without any light nearby, a wall more or less makes no difference.
            if glow || self.is_near_glow(key, 2) {
                for key in around(key) {
                    let slot = &mut self.slots[number(key)];
                    slot.stale |= slot.key == Some(key);
                }
            }
        }
    }

    fn move_to(&mut self, eye: Vec3, put: &mut impl FnMut(Key, &Brick)) {
        let corner = (eye / SIDE as f32 - CHUNKS as f32 / 2.0 + 0.5).floor();
        let corner = corner.as_ivec3().to_array();
        if self.corner == Some(corner) {
            return;
        }
        self.corner = Some(corner);
        for i in 0..self.slots.len() as i32 {
            let key = [
                corner[0] + i % CHUNKS,
                corner[1] + i / (CHUNKS * CHUNKS),
                corner[2] + i / CHUNKS % CHUNKS,
            ];
            let slot = &mut self.slots[number(key)];
            if slot.key != Some(key) {
                darken(slot, &mut |_, brick: &Brick| put(key, brick));
                slot.key = Some(key);
                slot.stale = true;
            }
        }
    }

    fn start_jobs(&mut self, world: &VoxelWorld, eye: Vec3, put: &mut impl FnMut(Key, &Brick)) {
        let mut waiting = Vec::new();
        for i in 0..self.slots.len() {
            let Slot { key, stale, .. } = self.slots[i];
            let Some(key) = key.filter(|_| stale) else {
                continue;
            };
            if self.is_near_glow(key, 1) {
                waiting.push(key);
            } else {
                let slot = &mut self.slots[i];
                slot.stale = false;
                self.turn += 1;
                // Results of older jobs come too late.
                slot.turn = self.turn;
                darken(slot, put);
            }
        }
        let distance = |key: &Key| {
            let middle = (IVec3::from(*key).as_vec3() + 0.5) * SIDE as f32;
            middle.distance_squared(eye)
        };
        waiting.sort_unstable_by(|a, b| distance(a).total_cmp(&distance(b)));
        for key in waiting.into_iter().take(MAX_JOBS - self.busy) {
            self.turn += 1;
            self.busy += 1;
            self.slots[number(key)].stale = false;
            #[cfg(target_arch = "wasm32")]
            {
                self.slots[number(key)].turn = self.turn;
            }
            let job = Job {
                key,
                turn: self.turn,
                chunks: around(key).map(|key| world.chunk(key).cloned()),
                #[cfg(not(target_arch = "wasm32"))]
                kinds: Arc::clone(&self.kinds),
            };
            #[cfg(target_arch = "wasm32")]
            self.results.send(&job);
            #[cfg(not(target_arch = "wasm32"))]
            let jobs = self.jobs.as_ref().expect("glow queue open");
            #[cfg(not(target_arch = "wasm32"))]
            jobs.try_send(job).expect("glow queue has room");
        }
    }
}

fn darken(slot: &mut Slot, put: &mut impl FnMut(Key, &Brick)) {
    if let Some(key) = slot.key.filter(|_| slot.lit) {
        slot.lit = false;
        put(key, &Brick::dark());
    }
}

#[cfg(not(target_arch = "wasm32"))]
impl Drop for Glow {
    fn drop(&mut self) {
        self.jobs.take();
        // Wake workers that wait to hand over a result.
        let (_, closed) = mpsc::channel();
        drop(std::mem::replace(&mut self.results, closed));
        for worker in self.workers.drain(..) {
            let _ = worker.join();
        }
    }
}

#[cfg(test)]
#[path = "glow_tests.rs"]
mod tests;
