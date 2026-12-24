//! Version 1 data-driven generation. Elixir resolves policy and refs; native loops own packed operations.
mod distant;
mod edits;
mod features;
mod noise;
mod plain;
mod runs;
mod settings;
mod structures;
mod terrain;
use crate::{BYTE_COUNT, CHUNK_SIDE, SINGLE_BYTE_COUNT};
pub use distant::{TILE_CELLS, TileColumns};
pub use settings::{
    Biome, Carver, Feature, Field, Islands, Settings, Structure, StructurePart, Terrain,
};
#[derive(Debug)]
pub struct Column {
    pub height: i32,
    pub climate: [f64; 6],
    pub weights: Vec<f64>,
    pub biome: usize,
    pub island: Option<(i32, i32)>,
}
/// How far the surface block and soil reach down from the top of the ground.
const SOIL_DEPTH: i32 = 4;
/// Everything that the chunks above and below each other share.
struct Area<'a> {
    /// Rows along X, one after the other along Z.
    columns: Vec<Column>,
    features: Vec<features::Instance<'a>>,
    structures: Vec<structures::Instance>,
}
pub struct Generator {
    seed: u64,
    settings: Settings,
}
impl Generator {
    pub fn new(seed: u64, settings: Settings) -> Result<Self, &'static str> {
        if !settings.valid() {
            return Err("invalid world generation settings");
        }
        Ok(Self { seed, settings })
    }
    pub fn bounds(&self) -> (i32, i32) {
        (
            self.settings.min_y,
            self.settings.min_y + self.settings.height - 1,
        )
    }
    pub fn column(&self, x: i32, z: i32) -> Column {
        let p = [f64::from(x), 0.0, f64::from(z)];
        let f = self
            .settings
            .fields
            .map(|field| noise::sample(self.seed, field, p));
        let continent = ((f[0] - 0.48) * 2.8).clamp(-1.0, 1.0);
        let inland = (continent * 3.0).clamp(0.0, 1.0);
        let ridge = (1.0 - (f[2] * 2.0 - 1.0).abs()).powi(3);
        let relief = f64::from(self.settings.relief);
        let geology = relief * (continent * 0.72 + inland * ridge * (1.0 - f[1]) * 0.95)
            + (f[5] - 0.5) * (12.0 + inland * 20.0);
        let h =
            f64::from(self.settings.sea_level) + terrain::height(self, p, geology, inland, f[1]);
        let climate = [
            (f[3] - geology.max(0.0) * 0.0015).clamp(0.0, 1.0),
            (f[4] + (1.0 - inland) * 0.08).clamp(0.0, 1.0),
            f[0],
            f[1],
            ((h - f64::from(self.settings.min_y)) / f64::from(self.settings.height))
                .clamp(0.0, 1.0),
            f[2],
        ];
        let weights = self.weights(climate);
        let offset = self
            .settings
            .biomes
            .iter()
            .zip(&weights)
            .map(|(b, w)| f64::from(b.elevation_offset) * w)
            .sum::<f64>();
        let height = (h + offset).floor().clamp(
            f64::from(self.settings.min_y + 4),
            f64::from(self.bounds().1 - 2),
        ) as i32;
        let biome = match self.settings.borders {
            Some(field) => self.coherent_biome(&weights, field, p),
            None => self.scattered_biome(&weights, x, z),
        };
        let island = self.settings.islands.as_ref().and_then(|i| {
            let n = noise::sample(self.seed, i.field, p);
            if n < i.threshold {
                return None;
            }
            let strength = (n - i.threshold) / (1.0 - i.threshold);
            let top = i.base_y + (strength * f64::from(i.relief)).floor() as i32;
            let depth = (strength.sqrt() * f64::from(i.thickness)).floor() as i32 + 1;
            Some((top - depth, top))
        });
        Column {
            height,
            climate,
            weights,
            biome,
            island,
        }
    }
    fn weights(&self, climate: [f64; 6]) -> Vec<f64> {
        let distances: Vec<_> = self
            .settings
            .biomes
            .iter()
            .map(|b| {
                b.climate
                    .iter()
                    .zip(climate)
                    .map(|(a, b)| (a - b).powi(2))
                    .sum::<f64>()
            })
            .collect();
        let nearest = distances.iter().copied().fold(f64::INFINITY, f64::min);
        // Subtract the nearest distance so even narrow blends cannot underflow every weight.
        let mut weights: Vec<_> = distances
            .iter()
            .map(|d| (-(d - nearest) / (2.0 * self.settings.blend.powi(2))).exp())
            .collect();
        let total = weights.iter().sum::<f64>();
        weights.iter_mut().for_each(|w| *w /= total);
        weights
    }
    fn scattered_biome(&self, weights: &[f64], x: i32, z: i32) -> usize {
        let pick = noise::unit(noise::hash(self.seed ^ 0x42494f4d45, x, 0, z));
        let mut sum = 0.0;
        weights
            .iter()
            .position(|w| {
                sum += w;
                pick < sum
            })
            .unwrap_or(weights.len() - 1)
    }
    /// The strongest biome after smooth noise has shifted each one's strength. Similar
    /// weights give winding borders and patches; clear differences give one biome.
    fn coherent_biome(&self, weights: &[f64], field: Field, p: [f64; 3]) -> usize {
        const SHIFT: f64 = 4.0;
        // Even the full shift cannot lift weaker biomes above the strongest one.
        let least = weights.iter().copied().fold(0.0, f64::max) * (-SHIFT).exp();
        let mut candidates = weights.iter().enumerate().filter(|(_, w)| **w > least);
        let first = candidates.next().map_or(0, |(i, _)| i);
        if candidates.next().is_none() {
            return first;
        }
        let score = |i: usize| {
            let field = Field {
                salt: field.salt ^ (i as u64 + 1).wrapping_mul(0x9e37_79b9),
                ..field
            };
            weights[i].ln() + noise::sample(self.seed, field, p) * SHIFT
        };
        (0..weights.len())
            .filter(|i| weights[*i] > least)
            .map(|i| (i, score(i)))
            .fold((first, f64::NEG_INFINITY), |best, next| {
                if next.1 > best.1 { next } else { best }
            })
            .0
    }
    fn carved(&self, p: [i32; 3], surface: i32) -> bool {
        self.carver(p, surface).is_some()
    }
    /// A carver that opens the block, if the top of the ground there is `surface`.
    fn carver(&self, p: [i32; 3], surface: i32) -> Option<&Carver> {
        if p[1] == self.settings.min_y {
            return None;
        }
        self.settings.carvers.iter().find(|c| {
            if p[1] < c.min_y || p[1] > c.max_y || p[1] > surface - c.surface_buffer {
                return false;
            }
            let point = p.map(f64::from);
            if c.kind == 0 {
                noise::sample(self.seed, c.field, point) > c.threshold
            } else {
                (noise::sample(self.seed, c.field, [point[0], 0.0, point[2]]) - 0.5).abs()
                    < (1.0 - c.threshold) * 0.08
            }
        })
    }
    /// The highest block that carvers leave between the top of the ground or of an
    /// island and its `bottom`, or the place below if they open everything.
    fn solid_below(&self, [x, z]: [i32; 2], top: i32, bottom: i32) -> i32 {
        let mut y = top;
        while y >= bottom {
            match self.carver([x, y, z], top) {
                None => return y,
                // Rifts are the same at every height.
                Some(c) if c.kind == 1 => y = c.min_y - 1,
                Some(_) => y -= 1,
            }
        }
        bottom - 1
    }
    fn base(&self, p: [i32; 3], column: &Column) -> u16 {
        match self.layer(p[1], column) {
            Some((_, Some(top))) if self.carved(p, top) => 0,
            Some((id, _)) => id,
            None => 0,
        }
    }
    /// The block before carving, and the top of the ground or island it belongs to.
    fn layer(&self, y: i32, column: &Column) -> Option<(u16, Option<i32>)> {
        let (low, high) = self.bounds();
        if y < low || y > high {
            return None;
        }
        let b = &self.settings.biomes[column.biome];
        let surface = if y <= column.height {
            Some(column.height)
        } else {
            column
                .island
                .filter(|(bottom, top)| y >= *bottom && y <= *top)
                .map(|(_, top)| top)
        };
        let id = match surface {
            Some(top) if y == top && top >= self.settings.sea_level => b.surface,
            Some(top) if y > top - SOIL_DEPTH => b.soil,
            Some(_) => b.rock,
            None if y <= self.settings.sea_level => b.water,
            None => return None,
        };
        Some((id, surface))
    }
    /// The last height of every run of equal blocks that `layer` gives, in any order.
    /// Distant tiles ask for no other heights, so each border in `layer` must be here.
    fn layer_tops(&self, column: &Column) -> [i32; 9] {
        let high = self.bounds().1;
        let ground = column.height;
        let (bottom, top) = column.island.unwrap_or((high, high));
        [
            ground - SOIL_DEPTH,
            ground - 1,
            ground,
            bottom - 1,
            top - SOIL_DEPTH,
            top - 1,
            top,
            self.settings.sea_level,
            high,
        ]
    }
    pub fn voxel(&self, p: [i32; 3]) -> u16 {
        if !valid_position(p) {
            return 0;
        }
        if p[1] > self.bounds().0 && p[1] <= self.bounds().1 {
            let id = structures::block(&structures::instances(self, p, p), p);
            if id > 0 {
                return id;
            }
        }
        let column = self.column(p[0], p[2]);
        let id = self.base(p, &column);
        if id > 0 || p[1] < self.bounds().0 || p[1] > self.bounds().1 {
            return id;
        }
        features::instances(self, p, p)
            .iter()
            .map(|i| i.block(p, &column))
            .find(|id| *id > 0)
            .unwrap_or(0)
    }
    /// The data of one chunk: a single block if the chunk certainly holds nothing else,
    /// otherwise one block for every place. See `ChunkData`.
    pub fn chunk(&self, key: [i32; 3]) -> Result<Vec<u8>, &'static str> {
        Ok(self.chunks(&[key])?.remove(0))
    }

    /// Reuse horizontal fields and feature anchors within one native batch.
    /// Cache lifetime is the call: no shared locks, mutable generator state or
    /// persistent memory growth across region requests.
    pub fn chunks(&self, keys: &[[i32; 3]]) -> Result<Vec<Vec<u8>>, &'static str> {
        check_keys(keys)?;
        let mut areas = std::collections::HashMap::new();
        let chunk = |key: &[i32; 3]| {
            let (min, max) = corners(*key);
            if self.is_outside(min, max) {
                return vec![0; SINGLE_BYTE_COUNT];
            }
            let area = areas
                .entry([key[0], key[2]])
                .or_insert_with(|| self.area(key[0], key[2]));
            match plain::block(self, min, max, area) {
                Some(id) => id.to_le_bytes().to_vec(),
                None => self.compute(min, max, area),
            }
        };
        Ok(keys.iter().map(chunk).collect())
    }

    /// Full data of one chunk, made block by block even if the chunk is plain. Tests
    /// compare it with `chunk`, which has to give the same blocks.
    pub fn computed_chunk(&self, key: [i32; 3]) -> Result<Vec<u8>, &'static str> {
        check_keys(&[key])?;
        let (min, max) = corners(key);
        if self.is_outside(min, max) {
            return Ok(vec![0; BYTE_COUNT]);
        }
        Ok(self.compute(min, max, &self.area(key[0], key[2])))
    }

    /// Whether a chunk lies above or below the world. Bounds never cut through a chunk.
    fn is_outside(&self, min: [i32; 3], max: [i32; 3]) -> bool {
        max[1] < self.bounds().0 || min[1] > self.bounds().1
    }

    fn area(&self, x: i32, z: i32) -> Area<'_> {
        let min = [x * 16, self.bounds().0, z * 16];
        let max = [x * 16 + 15, self.bounds().1, z * 16 + 15];
        Area {
            columns: (min[2]..=max[2])
                .flat_map(|z| (min[0]..=max[0]).map(move |x| (x, z)))
                .map(|(x, z)| self.column(x, z))
                .collect(),
            features: features::instances(self, min, max),
            structures: structures::instances(self, min, max),
        }
    }

    fn compute(&self, min: [i32; 3], max: [i32; 3], area: &Area<'_>) -> Vec<u8> {
        let mut bytes = vec![0; BYTE_COUNT];
        let features: Vec<_> = area
            .features
            .iter()
            .filter(|f| f.touches(min, max))
            .collect();
        for z in 0..CHUNK_SIDE {
            for x in 0..CHUNK_SIDE {
                let column = &area.columns[z * CHUNK_SIDE + x];
                for y in 0..CHUNK_SIDE {
                    let p = [min[0] + x as i32, min[1] + y as i32, min[2] + z as i32];
                    let mut id = self.base(p, column);
                    if id == 0 {
                        id = features
                            .iter()
                            .map(|f| f.block(p, column))
                            .find(|id| *id > 0)
                            .unwrap_or(0);
                    }
                    let at = ((y * 16 + z) * 16 + x) * 2;
                    bytes[at..at + 2].copy_from_slice(&id.to_le_bytes());
                }
            }
        }
        self.add_structures(&mut bytes, &area.structures, min);
        bytes
    }

    /// Structures replace terrain, water and features, so buried parts can be dug out.
    /// The lowest layer always remains.
    fn add_structures(
        &self,
        bytes: &mut [u8],
        instances: &[structures::Instance],
        origin: [i32; 3],
    ) {
        let Some(blocks) = structures::chunk(instances, origin) else {
            return;
        };
        let (low, high) = self.bounds();
        for (index, id) in blocks.into_iter().enumerate() {
            let y = origin[1] + (index / 256) as i32;
            if id > 0 && y > low && y <= high {
                bytes[index * 2..index * 2 + 2].copy_from_slice(&id.to_le_bytes());
            }
        }
    }
    pub fn spawn(&self) -> [i32; 3] {
        for radius in 0i32..=64 {
            for z in -radius..=radius {
                for x in -radius..=radius {
                    if x.abs() != radius && z.abs() != radius {
                        continue;
                    }
                    let x = x * 32;
                    let z = z * 32;
                    let c = self.column(x, z);
                    if c.height > self.settings.sea_level + 4
                        && c.height + 66 < self.bounds().1
                        && self.top_structure_block(x, z, c.height).is_none()
                    {
                        return [x, self.surface_spawn_height(x, z), z];
                    }
                }
            }
        }
        [0, self.surface_spawn_height(0, 0), 0]
    }
    pub fn surface_spawn_height(&self, x: i32, z: i32) -> i32 {
        let c = self.column(x, z);
        let mut top = c.height.max(self.settings.sea_level);
        for instance in features::instances(self, [x, top + 1, z], [x, top + 64, z]) {
            for y in (top + 1..=top + 64).rev() {
                if instance.block([x, y, z], &c) > 0 {
                    top = top.max(y);
                    break;
                }
            }
        }
        top = self.top_structure_block(x, z, top).unwrap_or(top);
        (top + 1).min(self.bounds().1 - 2)
    }
    fn top_structure_block(&self, x: i32, z: i32, above: i32) -> Option<i32> {
        let high = self.bounds().1;
        let instances = structures::instances(self, [x, above + 1, z], [x, high, z]);
        if instances.is_empty() {
            return None;
        }
        (above + 1..=high)
            .rev()
            .find(|y| structures::block(&instances, [x, *y, z]) > 0)
    }
    /// Where structures stand within a horizontal area, for tools and tests.
    pub fn structure_anchors(&self, min: [i32; 2], max: [i32; 2]) -> Vec<[i32; 3]> {
        structures::anchors_in(self, min, max)
    }
}
fn check_keys(keys: &[[i32; 3]]) -> Result<(), &'static str> {
    if keys.iter().flatten().any(|c| c.unsigned_abs() > 62_500) {
        return Err("world coordinate out of bounds");
    }
    Ok(())
}
/// The lowest and highest places of a chunk.
fn corners(key: [i32; 3]) -> ([i32; 3], [i32; 3]) {
    let min = key.map(|v| v * 16);
    (min, min.map(|v| v + 15))
}
fn valid_position(p: [i32; 3]) -> bool {
    p.iter().all(|v| v.unsigned_abs() <= 1_000_000)
}
