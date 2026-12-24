/// No world reaches further than this.
const LOWEST: i32 = -4096;
const HIGHEST: i32 = 4095;
#[derive(Clone, Copy, Debug)]
pub struct Field {
    pub scale: f64,
    pub octaves: u32,
    pub salt: u64,
}
impl Field {
    pub fn new(scale: f64, salt: u64) -> Self {
        Self {
            scale,
            octaves: 3,
            salt,
        }
    }
    pub fn valid(self) -> bool {
        (16.0..=8192.0).contains(&self.scale)
            && (1..=5).contains(&self.octaves)
            && self.salt <= u32::MAX as u64
    }
}
#[derive(Clone, Debug)]
pub struct Feature {
    pub kind: u8,
    pub block: u16,
    pub accent: u16,
    pub spacing: i32,
    pub density: f64,
    pub radius: i32,
    pub height: i32,
    pub salt: u64,
    pub domain: u8,
    pub support_depth: i32,
}
/// A tapered capsule relative to the structure's origin. Block 0 removes earlier parts.
#[derive(Clone, Debug)]
pub struct StructurePart {
    pub from: [f64; 3],
    pub to: [f64; 3],
    pub radius: [f64; 2],
    pub block: u16,
}
/// A seeded placement of connected parts, up to 512 blocks across.
#[derive(Clone, Debug)]
pub struct Structure {
    pub spacing: i32,
    pub density: f64,
    pub salt: u64,
    /// 0 on land, 1 on floating islands, 2 on the sea floor.
    pub domain: u8,
    pub offset: i32,
    pub scale: [f64; 2],
    /// Steepest ground, as rise over distance, that the structure leans to follow.
    pub max_slope: f64,
    pub parts: Vec<StructurePart>,
}
impl Structure {
    /// Largest horizontal distance from the anchor at any scale and rotation.
    pub(super) fn reach(&self) -> f64 {
        let reach = |p: [f64; 3], r: f64| (p[0] * p[0] + p[2] * p[2]).sqrt() + r;
        self.parts
            .iter()
            .map(|part| reach(part.from, part.radius[0]).max(reach(part.to, part.radius[1])))
            .fold(0.0, f64::max)
            * self.scale[1]
    }
    fn valid(&self) -> bool {
        (1..=1024).contains(&self.parts.len())
            && self.parts.iter().all(|part| {
                part.from
                    .iter()
                    .chain(&part.to)
                    .all(|v| (-256.0..=256.0).contains(v))
                    && part.radius.iter().all(|r| (0.0..=64.0).contains(r))
            })
            && self.scale.iter().all(|s| (0.25..=2.0).contains(s))
            && self.scale[0] <= self.scale[1]
            && self.reach() <= 256.0
            // Bounds how many anchors one chunk has to consider.
            && self.reach() <= f64::from(self.spacing)
            && (64..=4096).contains(&self.spacing)
            && (0.0..=1.0).contains(&self.density)
            && self.salt <= u32::MAX as u64
            && self.domain <= 2
            && (-256..=256).contains(&self.offset)
            && (0.0..=1.0).contains(&self.max_slope)
    }
}
#[derive(Clone, Debug)]
pub struct Biome {
    pub climate: [f64; 6],
    pub surface: u16,
    pub soil: u16,
    pub rock: u16,
    pub water: u16,
    pub elevation_offset: i32,
    pub features: Vec<Feature>,
    pub structures: Vec<Structure>,
}
#[derive(Clone, Debug)]
pub struct Carver {
    pub kind: u8,
    pub field: Field,
    pub threshold: f64,
    pub min_y: i32,
    pub max_y: i32,
    pub surface_buffer: i32,
}
impl Carver {
    /// Whether the carver may open a height, if the top of the ground there is `surface`.
    pub fn reaches(&self, y: i32, surface: i32) -> bool {
        y >= self.min_y && y <= self.max_y && y <= surface - self.surface_buffer
    }
    /// A rift opens where its noise is closer to one half than this.
    pub fn rift_width(&self) -> f64 {
        (1.0 - self.threshold) * 0.08
    }
    /// The lowest height that is open too where the carver opens `y`. Rifts are the
    /// same at every height.
    pub fn open_down_to(&self, y: i32) -> i32 {
        if self.kind == 0 { y } else { self.min_y }
    }
}
#[derive(Clone, Debug)]
pub struct Islands {
    pub field: Field,
    pub base_y: i32,
    pub thickness: i32,
    pub relief: i32,
    pub threshold: f64,
}
#[derive(Clone, Copy, Debug)]
pub struct Terrain {
    pub roughness: f64,
    pub valley_depth: f64,
    pub plains_strength: f64,
    pub shelf_height: i32,
    pub shelf_strength: f64,
}
impl Default for Terrain {
    fn default() -> Self {
        Self {
            roughness: 12.0,
            valley_depth: 20.0,
            plains_strength: 0.8,
            shelf_height: 8,
            shelf_strength: 0.65,
        }
    }
}
impl Terrain {
    fn valid(self) -> bool {
        (0.0..=32.0).contains(&self.roughness)
            && (0.0..=64.0).contains(&self.valley_depth)
            && (0.0..=1.0).contains(&self.plains_strength)
            && (2..=16).contains(&self.shelf_height)
            && (0.0..=1.0).contains(&self.shelf_strength)
    }
}
#[derive(Clone, Debug)]
pub struct Settings {
    pub min_y: i32,
    pub height: i32,
    pub sea_level: i32,
    pub relief: i32,
    pub blend: f64,
    /// Shapes biome borders. Without it every column picks its biome independently.
    pub borders: Option<Field>,
    pub terrain: Terrain,
    pub fields: [Field; 6],
    pub carvers: Vec<Carver>,
    pub islands: Option<Islands>,
    pub biomes: Vec<Biome>,
}
impl Default for Settings {
    fn default() -> Self {
        Self {
            min_y: -1024,
            height: 2048,
            sea_level: 0,
            relief: 140,
            blend: 0.2,
            borders: None,
            terrain: Terrain::default(),
            fields: [
                Field::new(1536.0, 11),
                Field::new(256.0, 23),
                Field::new(640.0, 31),
                Field::new(1024.0, 43),
                Field::new(768.0, 53),
                Field::new(64.0, 61),
            ],
            carvers: vec![Carver {
                kind: 0,
                field: Field {
                    scale: 48.0,
                    octaves: 2,
                    salt: 71,
                },
                threshold: 0.68,
                min_y: -1016,
                max_y: 176,
                surface_buffer: 8,
            }],
            islands: Some(Islands {
                field: Field::new(384.0, 97),
                base_y: 224,
                thickness: 40,
                relief: 32,
                threshold: 0.62,
            }),
            biomes: vec![Biome {
                climate: [0.5; 6],
                surface: 1,
                soil: 2,
                rock: 3,
                water: 4,
                elevation_offset: 0,
                features: vec![],
                structures: vec![],
            }],
        }
    }
}
impl Settings {
    pub fn valid(&self) -> bool {
        (LOWEST..=HIGHEST).contains(&self.min_y)
            && self.min_y % 16 == 0
            && (64..=2048).contains(&self.height)
            && self.height % 16 == 0
            && self.min_y + self.height <= HIGHEST + 1
            && (self.min_y + 8..=self.min_y + self.height - 8).contains(&self.sea_level)
            && (0..=192).contains(&self.relief)
            && (0.01..=1.0).contains(&self.blend)
            && self.borders.is_none_or(Field::valid)
            && self.terrain.valid()
            && self.fields.iter().all(|f| f.valid())
            && self.valid_carvers()
            && self.valid_islands()
            && self.valid_biomes()
    }
    fn valid_carvers(&self) -> bool {
        self.carvers.len() <= 4
            && self.carvers.iter().all(|c| {
                c.kind <= 1
                    && c.field.valid()
                    && (0.5..=0.95).contains(&c.threshold)
                    && c.min_y >= LOWEST
                    && (c.min_y..=HIGHEST).contains(&c.max_y)
                    && (0..=32).contains(&c.surface_buffer)
            })
    }
    fn valid_islands(&self) -> bool {
        self.islands.as_ref().is_none_or(|i| {
            i.field.valid()
                && (LOWEST..=HIGHEST).contains(&i.base_y)
                && (4..=96).contains(&i.thickness)
                && (0..=64).contains(&i.relief)
                && (0.5..=0.9).contains(&i.threshold)
                && i.base_y - i.thickness >= self.min_y
                && i.base_y + i.relief < self.min_y + self.height
        })
    }
    fn valid_biomes(&self) -> bool {
        (1..=32).contains(&self.biomes.len())
            && self.biomes.iter().map(|b| b.features.len()).sum::<usize>() <= 64
            && self.biomes.iter().all(|b| {
                b.climate.iter().all(|v| (0.0..=1.0).contains(v))
                    && b.surface > 0
                    && b.soil > 0
                    && b.rock > 0
                    && (-64..=64).contains(&b.elevation_offset)
                    && b.features.len() <= 8
                    && valid_features(&b.features)
                    && b.structures.len() <= 4
                    && b.structures.iter().all(Structure::valid)
            })
    }
}
fn valid_features(features: &[Feature]) -> bool {
    features.iter().enumerate().all(|(index, f)| {
        f.kind <= 2
            && (0..=64).contains(&f.support_depth)
            && f.domain <= 1
            && f.block > 0
            && f.accent > 0
            && (16..=128).contains(&f.spacing)
            && (0.0..=1.0).contains(&f.density)
            && (1..=16).contains(&f.radius)
            && (1..=64).contains(&f.height)
            && f.salt <= u32::MAX as u64
            && features[..index].iter().all(|other| other.salt != f.salt)
    })
}
