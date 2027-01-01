pub use super::islands::Islands;
use super::{caverns, realms::Realms};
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
/// A part of the world with biomes of its own, in the order in which they are listed.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord)]
pub enum Realm {
    Surface,
    Ocean,
    Underworld,
    Skies,
}
impl Realm {
    pub const ALL: [Self; 4] = [Self::Surface, Self::Ocean, Self::Underworld, Self::Skies];
    /// Separates the random choices of the realms.
    pub(super) fn salt(self) -> u64 {
        (self as u64) << 34
    }
}
#[derive(Clone, Debug)]
pub struct Feature {
    pub kind: u8,
    pub block: u16,
    pub accent: u16,
    pub root: u16,
    pub branch: u16,
    pub spacing: i32,
    pub density: f64,
    pub radius: i32,
    pub height: i32,
    pub salt: u64,
    pub support_depth: i32,
    /// Hangs from the ceiling of a cave instead of standing on its floor.
    pub hangs: bool,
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
    pub offset: i32,
    pub scale: [f64; 2],
    /// Steepest ground, as rise over distance, that the structure leans to follow.
    pub max_slope: f64,
    pub wear: f64,
    pub parts: Vec<StructurePart>,
    pub alternatives: Vec<Vec<StructurePart>>,
    /// Search several sites per cell across biomes sharing a salt.
    pub search: bool,
    pub follow_ground: bool,
    /// Chance and cover in blocks, below the bed at the center or lower ground.
    pub burial: Option<(f64, i32)>,
    /// Inclusive depths at which the center can lie on the seabed.
    pub water_depth: Option<(i32, i32)>,
    /// Soil patch threshold and optional plant block on exposed tops.
    pub overgrowth: (f64, u16),
    /// How it lies in the underworld. Without it, it lies anywhere in the rock and its caves.
    pub hall: Option<Hall>,
}
/// The cave that opens around a structure of the underworld. The structure rests on its
/// floor. Where neither chance comes true, nothing ever opens the rock around the structure.
#[derive(Clone, Copy, Debug)]
pub struct Hall {
    /// The chance that the hall holds all of the structure.
    pub open: f64,
    /// The chance that it holds one end only, so that the rest sticks out of the rock.
    pub partly: f64,
    /// Blocks between the structure and the walls, the least and the most.
    pub margin: [i32; 2],
    /// Blocks between its highest part and the ceiling.
    pub headroom: [i32; 2],
}
impl Hall {
    /// The widest margin and the most headroom.
    pub const MOST: i32 = 48;
    fn valid(&self) -> bool {
        let within = |[least, most]: [i32; 2]| 4 <= least && least <= most && most <= Self::MOST;
        (0.0..=1.0).contains(&self.open)
            && (0.0..=1.0).contains(&self.partly)
            && self.open + self.partly <= 1.0
            && within(self.margin)
            && within(self.headroom)
    }
}
impl Structure {
    pub(super) fn choices(&self) -> impl Iterator<Item = &Vec<StructurePart>> {
        std::iter::once(&self.parts).chain(&self.alternatives)
    }
    /// Largest horizontal distance from the anchor at any scale and rotation.
    pub(super) fn reach(&self) -> f64 {
        let reach = |p: [f64; 3], r: f64| (p[0] * p[0] + p[2] * p[2]).sqrt() + r;
        self.choices()
            .flatten()
            .map(|part| reach(part.from, part.radius[0]).max(reach(part.to, part.radius[1])))
            .fold(0.0, f64::max)
            * self.scale[1]
    }
    /// Blocks from the anchor up to the highest part, at any scale.
    pub(super) fn rise(&self) -> i32 {
        let part = |p: &StructurePart| (p.from[1] + p.radius[0]).max(p.to[1] + p.radius[1]);
        let top = self.choices().flatten().map(part).fold(0.0, f64::max);
        (top * self.scale[1]).ceil() as i32 + self.offset
    }
    fn valid(&self) -> bool {
        self.alternatives.len() <= 15
            && self.choices().all(|parts| (1..=1024).contains(&parts.len()))
            && self.choices().flatten().all(|part| {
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
            && (64..=if self.search { 5734 } else { 4096 }).contains(&self.spacing)
            && (0.0..=1.0).contains(&self.density)
            && self.salt <= u32::MAX as u64
            && (-256..=256).contains(&self.offset)
            && (0.0..=1.0).contains(&self.max_slope)
            && (0.0..=1.0).contains(&self.wear)
            && self.burial.is_none_or(|(chance, cover)| {
                self.follow_ground && (0.0..=1.0).contains(&chance) && (1..=256).contains(&cover)
            })
            && self.water_depth.is_none_or(|(low, high)| 1 <= low && low <= high && high <= 4096)
            && (0.0..=1.0).contains(&self.overgrowth.0)
            && (self.overgrowth.0 > 0.0 || self.overgrowth.1 == 0)
            && self.hall.is_none_or(|hall| hall.valid())
    }
}
/// The rooms of an underworld biome. They lie on the grid of `Caverns`.
#[derive(Clone, Debug)]
pub struct Rooms {
    /// The chance that a cell of the grid holds a room on a level.
    pub density: f64,
    /// The least and the most, in blocks.
    pub radius: [i32; 2],
    pub height: [i32; 2],
    /// The chance that two rooms next to each other in a group are joined.
    pub passages: f64,
    /// The chance that a ramp leads from a room up to the one above it.
    pub ramps: f64,
    /// The chance that a way from the ground leads down to an uppermost cell.
    pub entrances: f64,
    /// Without it, only chance leaves a room closed, and nothing tells of it.
    pub sealed: Option<Sealed>,
}
impl Rooms {
    fn valid(&self, caverns: Option<&Caverns>) -> bool {
        let share = |v: &f64| (0.0..=1.0).contains(v);
        let within =
            |[least, most]: [i32; 2], low, high| low <= least && least <= most && most <= high;
        [&self.density, &self.passages, &self.ramps, &self.entrances]
            .into_iter()
            .all(share)
            && caverns.is_some_and(|c| {
                within(self.radius, 8, caverns::widest_room(c.spacing))
                    && within(self.height, 6, caverns::highest_room(c.level))
            })
            && self.sealed.as_ref().is_none_or(Sealed::valid)
    }
}
/// Rooms that nothing leads to, and the trail in the rock around them.
#[derive(Clone, Debug)]
pub struct Sealed {
    /// About how far one of them is from the next, in blocks.
    pub distance: i32,
    /// The block of the trail, or 0 for none.
    pub trail: u16,
    /// The trail begins at most this far from the cavern.
    pub reach: i32,
    pub salt: u64,
    /// What grows only in sealed caverns.
    pub features: Vec<Feature>,
}
/// How far a trail can reach, at least and at most.
pub const REACH: [i32; 2] = [24, 96];
impl Sealed {
    fn valid(&self) -> bool {
        (128..=1024).contains(&self.distance)
            && (REACH[0]..=REACH[1]).contains(&self.reach)
            && self.salt <= u32::MAX as u64
            && self.features.len() <= 4
            && valid_features(&self.features, Realm::Underworld)
            && self.features.iter().all(|f| f.support_depth == 0)
            && self
                .features
                .iter()
                .all(|f| super::waterfalls::valid(f, Realm::Underworld))
    }
}
/// The grid that rooms, passages and ramps of all underworld biomes lie on.
#[derive(Clone, Copy, Debug)]
pub struct Caverns {
    pub spacing: i32,
    /// How high the levels are that lie above each other.
    pub level: i32,
    /// The chance that nothing joins two levels of a group.
    pub closed: f64,
    pub salt: u64,
}
impl Caverns {
    fn valid(&self) -> bool {
        (160..=256).contains(&self.spacing)
            && (80..=128).contains(&self.level)
            && (0.0..=1.0).contains(&self.closed)
            && self.salt <= u32::MAX as u64
    }
}
/// Another block in place of the rock of the underworld, where it touches a cave.
#[derive(Clone, Debug)]
pub struct Cover {
    /// On the ceilings instead of the floors.
    pub ceiling: bool,
    pub block: u16,
    /// Rock is covered where this noise is above the threshold.
    pub field: Field,
    pub threshold: f64,
    /// How many blocks it reaches into the rock.
    pub depth: i32,
}
/// The deepest cover.
pub const MOST_COVER: i32 = 4;
impl Cover {
    pub(super) fn valid(&self) -> bool {
        self.block > 0
            && self.field.valid()
            && (0.0..=1.0).contains(&self.threshold)
            && (1..=MOST_COVER).contains(&self.depth)
    }
}
#[derive(Clone, Debug)]
pub struct Biome {
    pub realm: Realm,
    /// Biomes of the underworld and the skies use only the first two axes.
    pub climate: [f64; 6],
    pub surface: u16,
    pub soil: u16,
    pub rock: u16,
    pub water: u16,
    pub elevation_offset: i32,
    /// Footprint and summit height above sea level.
    pub mesas: Option<(Field, i32)>,
    /// The first world height and material of each new bed of rock.
    pub bands: Vec<(i32, u16)>,
    pub grove: Option<super::Grove>,
    pub features: Vec<Feature>,
    pub structures: Vec<Structure>,
    /// Only biomes of the underworld have rooms and cover.
    pub rooms: Option<Rooms>,
    pub cover: Vec<Cover>,
}
impl Biome {
    fn feature_count(&self) -> usize {
        let sealed = self.rooms.as_ref().and_then(|rooms| rooms.sealed.as_ref());
        // Count independent placement grids. The seven mandatory forms
        // compete for the same anchor, with a second draw in forests.
        let mut count = self.features.len() + sealed.map_or(0, |s| s.features.len());
        if let Some(grove) = &self.grove {
            count = count.saturating_sub(7) + 1 + usize::from(grove.infill());
        }
        count
    }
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
    pub realms: Realms,
    pub relief: i32,
    pub rift_spread: i32,
    pub geology: Vec<u16>,
    pub blend: f64,
    /// Shapes biome borders. Without it every column picks its biome independently.
    pub borders: Option<Field>,
    pub terrain: Terrain,
    pub fields: [Field; 6],
    /// Temperature and humidity of the underworld.
    pub underworld_fields: [Field; 2],
    /// Temperature and humidity of the skies.
    pub skies_fields: [Field; 2],
    pub carvers: Vec<Carver>,
    pub caverns: Option<Caverns>,
    pub islands: Option<Islands>,
    pub biomes: Vec<Biome>,
}
impl Default for Settings {
    fn default() -> Self {
        let plain = |realm| Biome {
            realm,
            climate: [0.5; 6],
            surface: if realm == Realm::Ocean { 2 } else { 1 },
            soil: 2,
            rock: 3,
            water: 4,
            elevation_offset: 0,
            mesas: None,
            bands: vec![],
            grove: None,
            features: vec![],
            structures: vec![],
            rooms: None,
            cover: vec![],
        };
        Self {
            min_y: -1024,
            height: 2048,
            sea_level: 0,
            realms: Realms::default(),
            relief: 140,
            rift_spread: 0,
            geology: vec![],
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
            underworld_fields: [Field::new(1024.0, 113), Field::new(768.0, 127)],
            skies_fields: [Field::new(1024.0, 131), Field::new(768.0, 139)],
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
            caverns: Some(Caverns {
                spacing: 192,
                level: 100,
                closed: 0.35,
                salt: 301,
            }),
            islands: Some(Islands {
                field: Field::new(384.0, 97),
                layers: vec![[500, 585], [615, 735], [765, 935], [965, 1000]],
                thickness: 40,
                relief: 8,
                threshold: 0.62,
            }),
            biomes: Realm::ALL.map(plain).into(),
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
            && self.realms.valid()
            && (0..=192).contains(&self.relief)
            && (0..=96).contains(&self.rift_spread)
            && (self.geology.is_empty()
                || (matches!(self.geology.len(), 145 | 148) && !self.geology.contains(&0)))
            && (0.01..=1.0).contains(&self.blend)
            && self.borders.is_none_or(Field::valid)
            && self.terrain.valid()
            && self.fields.iter().all(|f| f.valid())
            && self.underworld_fields.iter().all(|f| f.valid())
            && self.skies_fields.iter().all(|f| f.valid())
            && self.valid_carvers()
            && self.caverns.as_ref().is_none_or(Caverns::valid)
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
        let (low, high) = (self.min_y, self.min_y + self.height - 1);
        self.islands.as_ref().is_none_or(|i| i.valid(low, high))
    }
    fn valid_biomes(&self) -> bool {
        let of = |realm| self.biomes.iter().filter(move |b| b.realm == realm);
        of(Realm::Surface).count() > 0
            && Realm::ALL.into_iter().all(|realm| {
                of(realm).count() <= 32 && of(realm).map(Biome::feature_count).sum::<usize>() <= 64
            })
            && self.biomes.iter().all(|b| {
                b.climate.iter().all(|v| (0.0..=1.0).contains(v))
                    && b.surface > 0
                    && b.soil > 0
                    && b.rock > 0
                    && valid_content(b, self.caverns.as_ref())
            })
    }
}
fn valid_content(b: &Biome, caverns: Option<&Caverns>) -> bool {
    (-64..=64).contains(&b.elevation_offset)
        && (b.realm == Realm::Surface || (b.mesas.is_none() && b.bands.is_empty()))
        && b.mesas.is_none_or(|(f, h)| f.valid() && (1..=500).contains(&h))
        && b.bands.len() <= 32
        && b.bands.iter().all(|(y, id)| (LOWEST..=HIGHEST).contains(y) && *id > 0)
        && b.bands.windows(2).all(|pair| pair[0].0 < pair[1].0)
        && b.features.len() <= 8
        && super::groves::valid(b)
        && valid_features(&b.features, b.realm)
        // Roots need soil that nothing covers: neither the sea nor the roof of a cave.
        && (matches!(b.realm, Realm::Surface | Realm::Skies)
            || b.features.iter().all(|f| f.root == 0))
        // Nothing tells how far a cave goes on below a floor.
        && (b.realm != Realm::Underworld
            || b.features.iter().all(|f| f.support_depth == 0))
        && b.structures.len() <= 6
        && b.structures.iter().all(Structure::valid)
        && (matches!(b.realm, Realm::Surface | Realm::Ocean)
            || b.structures.iter().all(|s| s.burial.is_none()))
        && (b.realm == Realm::Ocean || b.structures.iter().all(|s| s.water_depth.is_none()))
        && (b.realm == Realm::Surface || b.structures.iter().all(|s| s.overgrowth.0 == 0.0))
        // Only the underworld has rock for a hall to open.
        && (b.realm == Realm::Underworld || b.structures.iter().all(|s| s.hall.is_none()))
        // Only islands have brooks.
        && b.features.iter().all(|f| super::waterfalls::valid(f, b.realm))
        && b.cover.len() <= 4
        && b.cover.iter().all(Cover::valid)
        && b.rooms
            .as_ref()
            .is_none_or(|rooms| rooms.valid(caverns))
        && (b.realm == Realm::Underworld
            || (b.rooms.is_none()
                && b.cover.is_empty()
                && b.features.iter().all(|f| !f.hangs)))
}
impl Feature {
    pub(super) fn valid_limbs(&self) -> bool {
        (self.root == 0 && self.branch == 0)
            || (matches!(self.kind, 0 | 7..=13)
                && self.root > 0
                && self.branch > 0
                && !self.hangs
                && self.radius >= 4
                && self.height >= if self.kind == 9 { 4 } else { 10 }
                && self.support_depth >= 2)
    }
}

fn valid_features(features: &[Feature], realm: Realm) -> bool {
    features.iter().enumerate().all(|(index, f)| {
        let kelp = f.kind == super::kelp::KIND;
        let spacing = if kelp { 4 } else { 16 };
        (f.kind <= super::kelp::KIND
            || ((7..=13).contains(&f.kind) && realm == Realm::Surface && f.root != 0))
            && (!kelp || super::kelp::valid(f, realm))
            && (0..=64).contains(&f.support_depth)
            && f.block > 0
            && f.accent > 0
            && f.valid_limbs()
            && (spacing..=128).contains(&f.spacing)
            && (0.0..=1.0).contains(&f.density)
            && (1..=16).contains(&f.radius)
            && (1..=64).contains(&f.height)
            && f.salt <= u32::MAX as u64
            && features[..index].iter().all(|other| other.salt != f.salt)
    })
}
