//! Version 1 data-driven generation. Elixir resolves policy and refs; native loops own packed operations.
mod boulders;
mod caverns;
mod distant;
mod edits;
mod features;
mod formations;
mod geology;
pub use geology::ClimateRecord;
mod groves;
pub use groves::Grove;
mod halls;
mod hydrology;
mod islands;
pub use hydrology::Water;
mod kelp;
mod layers;
mod noise;
mod plain;
/// Proofs about private parts of this module, see `verification/README.md`.
#[cfg(kani)]
#[path = "../../../../../verification/kani/plain.rs"]
mod proofs;
#[cfg(kani)]
#[path = "../../../../../verification/kani/realms.rs"]
mod realm_proofs;
mod realms;
mod regions;
mod rifts;
mod runs;
mod settings;
mod spillways;
mod structures;
mod terrain;
mod trails;
mod trees;
mod waterfalls;
use crate::{BYTE_COUNT, CHUNK_SIDE, SINGLE_BYTE_COUNT};
use caverns::Nearby;
pub use caverns::Room;
pub use distant::{TILE_CELLS, TileColumns};
pub use halls::Lying;
pub use islands::{Brook, Isle};
pub use layers::{Ground, Layers, solid_below};
pub use realms::Realms;
pub use runs::{Run, Runs, change, cover, thicken};
pub use settings::{
    Biome, Carver, Caverns, Cover, Feature, Field, Hall, Islands, Realm, Rooms, Sealed, Settings,
    Structure, StructurePart, Terrain,
};
/// The climate of elevation counts from this depth below the sea, over this many blocks. It
/// is the same in worlds of every height, so each biome keeps its place.
const SEA_DEPTH: f64 = 192.0;
const ELEVATION_SPAN: f64 = 512.0;
fn elevation(above_sea: f64) -> f64 {
    ((above_sea + SEA_DEPTH) / ELEVATION_SPAN).clamp(0.0, 1.0)
}
#[derive(Debug, Clone)]
pub struct Column {
    pub height: i32,
    /// A cliff between mesa ledges, where rock reaches the surface.
    pub exposed: bool,
    pub climate: [f64; 6],
    stand: Option<groves::Stand>,
    strata: Option<rifts::Strata>,
    profile: Option<geology::Profile>,
    water: Water,
    /// The biome of the ground, from the surface or the ocean. Biomes count in the order
    /// of `Generator::settings`.
    pub land: usize,
    /// The liquid above the ground of an ocean biome.
    pub sea: Option<u16>,
    /// The highest block of the underworld, and its biome.
    pub underworld: Option<(i32, usize)>,
    pub island: Option<(i32, i32)>,
    /// The biome of the island, if there is one.
    pub skies: Option<usize>,
    /// What rooms, passages and ramps open below the ground, each from its lowest to its
    /// highest place. `Generator::column` leaves it empty, see `Nearby::open`.
    pub openings: Vec<[i32; 2]>,
    /// The heights of sealed caverns with the rock around them. Nothing else opens them.
    pub sealed: Vec<[i32; 2]>,
    /// Heights where a trail to a sealed cavern replaces the rock of the underworld, and the
    /// block that does. `Nearby::trails` finds it.
    pub trail: Vec<(i32, u16)>,
}
impl Column {
    pub fn hydrology(&self) -> Water {
        self.water
    }
    pub fn water_level(&self, g: &Generator) -> i32 {
        self.hydrology().level.unwrap_or(g.settings.sea_level)
    }
    fn has(&self, biome: usize) -> bool {
        self.land == biome
            || self.skies == Some(biome)
            || self.underworld.is_some_and(|(_, deep)| deep == biome)
    }
    /// The opening that holds a height.
    fn opening(&self, y: i32) -> Option<[i32; 2]> {
        let mut openings = self.openings.iter();
        openings
            .find(|[low, high]| (*low..=*high).contains(&y))
            .copied()
    }
    fn tidal_water(&self, g: &Generator) -> Option<([i32; 2], u16)> {
        let water = g.settings.biomes[self.land].water;
        let h = self.profile.as_ref()?.hollow?;
        let [lo, hi] = h.interval;
        use geology::Origin;
        let level = match h.origin {
            Origin::Surf => g.settings.sea_level,
            Origin::Channel => self.hydrology().underground?,
            Origin::Solution | Origin::Spring | Origin::Melt if water != 0 => lo + 1,
            _ => return None,
        };
        (self.openings.contains(&h.interval) && lo <= level).then_some(([lo, hi.min(level)], water))
    }
    /// Whether a height carries the floor of an opening, which carvers must not take away.
    fn is_floor(&self, y: i32) -> bool {
        const THICK: i32 = 3;
        let mut openings = self.openings.iter();
        openings.any(|[low, _]| (low - THICK..*low).contains(&y))
    }
    /// Whether a height belongs to a sealed cavern or the rock around it.
    fn is_sealed(&self, y: i32) -> bool {
        let mut sealed = self.sealed.iter();
        sealed.any(|[low, high]| (*low..=*high).contains(&y))
    }
    fn trail_at(&self, y: i32) -> Option<u16> {
        let mut trail = self.trail.iter();
        trail.find(|(at, _)| *at == y).map(|(_, block)| *block)
    }
    /// Whether carvers must leave a height alone.
    fn is_kept(&self, y: i32) -> bool {
        self.is_floor(y) || self.is_sealed(y)
    }
    /// The top of the ground, below what is open to the sky.
    fn open_top(&self) -> i32 {
        let below = |y: i32| self.opening(y).map(|[low, _]| low);
        solid_below(self.height, i32::MIN + 2, below)
    }
}
/// The shape of the land at a place, before any biome is chosen.
struct Land {
    /// Fine relief inherited by the final ground after continental uplift.
    detail: f64,
    /// The noise of the six fields.
    fields: [f64; 6],
    climate: [f64; 6],
    /// Blocks above the sea.
    shaped: f64,
}
/// The highest block of the ground at a place, and the biome that it belongs to.
struct Top {
    border: Option<regions::Border>,
    beds: Option<rifts::Beds>,
    water: f64,
    rim: bool,
    land: usize,
    in_sea: bool,
    height: i32,
    /// Bare rock, see `Column.exposed`.
    exposed: bool,
}
/// Everything that the chunks above and below each other share.
struct Area<'a> {
    /// Rows along X, one after the other along Z.
    columns: Vec<Column>,
    features: Vec<features::Instance<'a>>,
    structures: Vec<structures::Instance>,
}
pub struct Generator {
    drainage: hydrology::Cache,
    seed: u64,
    settings: Settings,
    populations: Vec<structures::Population>,
    /// Which of the biomes belong to each realm.
    realms: [std::ops::Range<usize>; 4],
}
impl Generator {
    pub fn new(seed: u64, mut settings: Settings) -> Result<Self, &'static str> {
        if !settings.valid() {
            return Err("invalid world generation settings");
        }
        // The skies are nothing but islands, and those take their blocks from a biome.
        settings.biomes.sort_by_key(|b| b.realm);
        let end = |realm| settings.biomes.partition_point(|b| b.realm <= realm);
        let ends = Realm::ALL.map(end);
        let realms = std::array::from_fn(|i| if i == 0 { 0 } else { ends[i - 1] }..ends[i]);
        if ends[2] == ends[3] {
            settings.islands = None;
        }
        // Carvers may reach beyond the world, but never open its lowest layer.
        let (low, high) = (settings.min_y, settings.min_y + settings.height - 1);
        for carver in &mut settings.carvers {
            carver.min_y = carver.min_y.max(low + 1);
            carver.max_y = carver.max_y.min(high);
        }
        Ok(Self {
            seed,
            drainage: Default::default(),
            populations: structures::populations(&settings.biomes),
            settings,
            realms,
        })
    }
    pub fn bounds(&self) -> (i32, i32) {
        (
            self.settings.min_y,
            self.settings.min_y + self.settings.height - 1,
        )
    }
    /// The settings with their biomes ordered by realm.
    pub fn settings(&self) -> &Settings {
        &self.settings
    }
    fn land(&self, p: [f64; 3]) -> Land {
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
        let mut land = terrain::height(self, p, geology, inland, f[1]);
        if !self.settings.geology.is_empty() && self.has(Realm::Ocean) {
            land = geology::relief(self.seed, p, land, f);
        }
        let (land, detail) = land;
        let climate = [
            (f[3] - geology.max(0.0) * 0.0015).clamp(0.0, 1.0),
            (f[4] + (1.0 - inland) * 0.08).clamp(0.0, 1.0),
            f[0],
            f[1],
            elevation(land),
            f[2],
        ];
        Land {
            detail,
            fields: f,
            climate,
            shaped: self.settings.realms.shaped(land),
        }
    }
    pub fn column(&self, x: i32, z: i32) -> Column {
        let p = [f64::from(x), 0.0, f64::from(z)];
        let Land {
            detail,
            fields,
            climate,
            shaped,
        } = self.land(p);
        let mut ground = self.ground(climate, shaped, detail, p);
        let mut flow = self.shape_water(&mut ground, x, z);
        let land = ground.land;
        let roof = self.roof(shaped, fields[5]);
        let island = self
            .settings
            .islands
            .as_ref()
            .and_then(|i| i.at(self.seed, p));
        let own = |realm| move || self.own_climate(realm, p);
        let stand = self.stand(&ground, climate, p);
        let biome = &self.settings.biomes[land];
        let strata = ground.beds.and_then(|beds| {
            if !biome.bands.is_empty() {
                return None;
            }
            let rock = stand.as_ref().map_or(biome.rock, |s| s.ground.rock);
            beds.strata(self.settings.sea_level, rock, &biome.grove.as_ref()?.beds)
        });
        let mut column = Column {
            profile: None,
            water: Water::default(),
            strata,
            height: ground.height,
            stand,
            exposed: ground.exposed,
            climate,
            land,
            sea: ground.in_sea.then(|| self.settings.biomes[land].water),
            underworld: roof.map(|roof| {
                (
                    roof,
                    self.pick(Realm::Underworld, own(Realm::Underworld), p).0,
                )
            }),
            island,
            skies: island.map(|_| self.pick(Realm::Skies, own(Realm::Skies), p).0),
            openings: vec![],
            sealed: vec![],
            trail: vec![],
        };
        column.profile = geology::profile(self, &column, x, z, &mut flow);
        column.water = flow;
        column
    }
    /// The ground at a place, before anything opens it.
    fn ground(&self, climate: [f64; 6], shaped: f64, detail: f64, p: [f64; 3]) -> Top {
        let in_sea = shaped < 0.0 && self.has(Realm::Ocean);
        let realm = if in_sea { Realm::Ocean } else { Realm::Surface };
        if !in_sea
            && shaped >= 0.
            && let Some(r) = self.region(climate, p, shaped, detail)
        {
            let (low, high) = self.bounds();
            return Top {
                border: Some(r.border),
                beds: r.beds,
                land: r.land,
                height: (self.settings.sea_level + r.height).clamp(low + 4, high - 2),
                in_sea: false,
                water: r.water,
                rim: r.rim,
                exposed: r.exposed,
            };
        }
        let (land, offset, weight) = self.pick(realm, || climate, p);
        let ground = self.settings.realms.ground(shaped, offset);
        let (height, exposed) = self.settings.biomes[land]
            .mesas
            .map_or((ground, false), |(field, summit)| {
                terrain::mesas(self.seed, p, field, summit, ground, weight)
            });
        let height = self.settings.sea_level + height.min(self.settings.realms.highest_land);
        let (low, high) = self.bounds();
        Top {
            border: None,
            beds: None,
            water: 0.,
            rim: false,
            land,
            in_sea,
            height: height.clamp(low + 4, high - 2),
            exposed,
        }
    }
    fn shape_water(&self, ground: &mut Top, x: i32, z: i32) -> Water {
        let sea = self.settings.sea_level;
        if ground.in_sea
            || self.settings.geology.is_empty()
            || !self.has(Realm::Ocean)
            || self.settings.biomes[ground.land].water == 0
        {
            return Water::default();
        }
        let mut flow = self.drainage([x, z], ground.height - sea);
        if flow.influence > 0. {
            flow.level = flow.level.map(|h| h + sea);
            flow.trunk = flow.trunk.map(|interval| interval.map(|y| y + sea));
            // A deeply incised stream in soluble rock keeps its roof.
            // The wet floor continues at exactly the same grade to the spring.
            if self.settings.biomes[ground.land].bands.is_empty()
                && self.settings.biomes[ground.land]
                    .grove
                    .as_ref()
                    .is_some_and(|s| s.profile == 5)
                && !flow.lake
                && !flow.glacier
                && !flow.ancient
                && !flow.fall
                && ground.height - flow.bed - sea - flow.depth >= 18
            {
                flow.underground = flow.level.take();
                return flow;
            }
            ground.height = (flow.bed + sea).clamp(self.bounds().0 + 4, self.bounds().1 - 2);
            if flow.glacier {
                ground.height =
                    (flow.level.take().unwrap() + flow.depth.min(9)).min(self.bounds().1 - 2);
            }
            ground.water = ground.water.max(flow.influence);
            ground.rim |= flow.level.is_some();
        }
        flow
    }
    /// The same as `column(x, z).height`, for less work.
    fn ground_height(&self, x: i32, z: i32) -> i32 {
        let p = [f64::from(x), 0.0, f64::from(z)];
        let land = self.land(p);
        let mut ground = self.ground(land.climate, land.shaped, land.detail, p);
        self.shape_water(&mut ground, x, z);
        ground.height
    }
    fn has(&self, realm: Realm) -> bool {
        !self.realms[realm as usize].is_empty()
    }
    fn roof(&self, shaped: f64, uneven: f64) -> Option<i32> {
        let roof = self.settings.sea_level + self.settings.realms.roof(shaped, uneven);
        (self.has(Realm::Underworld) && roof >= self.bounds().0).then_some(roof)
    }
    /// The underworld and the skies have a temperature and a humidity of their own.
    fn own_climate(&self, realm: Realm, p: [f64; 3]) -> [f64; 6] {
        let mut climate = [0.5; 6];
        let fields = match realm {
            Realm::Underworld => self.settings.underworld_fields,
            _ => self.settings.skies_fields,
        };
        for (value, field) in climate.iter_mut().zip(fields) {
            *value = noise::sample(self.seed, field, p);
        }
        climate
    }
    /// The biome of a realm at a place, how far the biomes there lift the ground, and the
    /// biome's share of the climate. It depends on no other realm.
    fn pick(&self, realm: Realm, climate: impl Fn() -> [f64; 6], p: [f64; 3]) -> (usize, f64, f64) {
        let range = self.realms[realm as usize].clone();
        let (index, offset, weight) =
            self.choose(realm, &self.settings.biomes[range.clone()], climate, p);
        (range.start + index, offset, weight)
    }
    /// `pick` among the biomes of the realm, which are the only ones that it knows.
    fn choose(
        &self,
        realm: Realm,
        biomes: &[Biome],
        climate: impl Fn() -> [f64; 6],
        p: [f64; 3],
    ) -> (usize, f64, f64) {
        if let [only] = biomes {
            return (0, f64::from(only.elevation_offset), 1.0);
        }
        let weights = self.weights(biomes, climate());
        let offsets = biomes.iter().zip(&weights);
        let offset = offsets
            .map(|(b, w)| f64::from(b.elevation_offset) * w)
            .sum();
        let index = match self.settings.borders {
            Some(field) => {
                let salt = field.salt ^ realm.salt();
                self.coherent_biome(&weights, Field { salt, ..field }, p)
            }
            None => self.scattered_biome(&weights, realm, p),
        };
        (index, offset, weights[index])
    }
    /// How much each biome counts for the weather and the air at a place, in the order of
    /// `settings`. The weights add up to 1.
    pub fn air(&self, [x, y, z]: [i32; 3]) -> Vec<f64> {
        let p = [f64::from(x), 0.0, f64::from(z)];
        let land = self.land(p);
        let above = |y: i32| y - self.settings.sea_level;
        let roof = self.roof(land.shaped, land.fields[5]).map(above);
        let mut shares = self.settings.realms.air(above(y), land.shaped, roof);
        // The biomes of the surface stand in for a realm without any.
        for realm in [Realm::Ocean, Realm::Skies] {
            if !self.has(realm) {
                shares[0] += std::mem::take(&mut shares[realm as usize]);
            }
        }
        let mut air = Vec::with_capacity(self.settings.biomes.len());
        for realm in Realm::ALL {
            let share = shares[realm as usize];
            let biomes = &self.settings.biomes[self.realms[realm as usize].clone()];
            if share == 0.0 || biomes.len() == 1 {
                air.extend(biomes.iter().map(|_| share));
                continue;
            }
            if realm == Realm::Surface
                && let Some(weights) = self.region_air(land.climate, p, land.shaped)
            {
                air.extend(weights[..biomes.len()].iter().map(|w| w * share));
                continue;
            }
            let climate = match realm {
                Realm::Surface | Realm::Ocean => land.climate,
                _ => self.own_climate(realm, p),
            };
            air.extend(self.weights(biomes, climate).iter().map(|w| w * share));
        }
        air
    }
    fn weights(&self, biomes: &[Biome], climate: [f64; 6]) -> Vec<f64> {
        let distances: Vec<_> = biomes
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
    fn scattered_biome(&self, weights: &[f64], realm: Realm, p: [f64; 3]) -> usize {
        let seed = self.seed ^ 0x42494f4d45 ^ realm.salt();
        let pick = noise::unit(noise::hash(seed, p[0] as i32, 0, p[2] as i32));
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
        let mut carvers = self.settings.carvers.iter();
        carvers.find(|c| self.opens(c, p, surface))
    }
    fn opens(&self, c: &Carver, p: [i32; 3], surface: i32) -> bool {
        if !c.reaches(p[1], surface) {
            return false;
        }
        let point = p.map(f64::from);
        if c.kind == 0 {
            noise::sample(self.seed, c.field, point) > c.threshold
        } else {
            (noise::sample(self.seed, c.field, [point[0], 0.0, point[2]]) - 0.5).abs()
                < c.rift_width()
        }
    }
    /// Whether a place in the ground or an island is open, if the top there is `top`.
    fn opened(&self, p: [i32; 3], top: i32, column: &Column) -> bool {
        column.opening(p[1]).is_some()
            || (!column.is_kept(p[1]) && self.carved(p, top) && self.sheltered(p, column))
    }
    fn base(&self, p: [i32; 3], column: &Column) -> u16 {
        match self.layer(p[1], column) {
            Some((_, Some(top))) if self.opened(p, top, column) => column
                .tidal_water(self)
                .filter(|([a, b], _)| (*a..=*b).contains(&p[1]))
                .map_or(0, |(_, water)| water),
            Some((id, Some(_))) => self.covered(p, id, column),
            Some((id, None)) => id,
            None => 0,
        }
    }
    /// The block that covers the rock of the underworld next to a cave, or the rock.
    fn covered(&self, p: [i32; 3], rock: u16, column: &Column) -> u16 {
        let Some((roof, deep)) = column.underworld.filter(|(roof, _)| p[1] <= *roof) else {
            return rock;
        };
        // First of all, so that the last crystal of a trail shows the cavern behind it.
        if let Some(crystal) = column.trail_at(p[1]) {
            return crystal;
        }
        // Carvers may stay away from the ground even above the roof. Count it no higher than
        // it is with every biome, so that none of them changes the cover.
        let top = column.height.min(roof + realms::MOST_BUFFER);
        let covers = |c: &&Cover| {
            let way = if c.ceiling { -1 } else { 1 };
            let open = |step| self.opened([p[0], p[1] + way * step, p[2]], top, column);
            (1..=c.depth).any(open)
                && noise::sample(self.seed, c.field, p.map(f64::from)) > c.threshold
        };
        let mut all = self.settings.biomes[deep].cover.iter();
        all.find(covers).map_or(rock, |c| c.block)
    }
    /// How far from a cave rock may be covered.
    fn cover_depth(&self) -> i32 {
        let covers = self.settings.biomes.iter().flat_map(|b| &b.cover);
        covers.map(|c| c.depth).max().unwrap_or(0)
    }
    fn has_trails(&self) -> bool {
        let rooms = self.settings.biomes.iter().filter_map(|b| b.rooms.as_ref());
        let mut sealed = rooms.filter_map(|r| r.sealed.as_ref());
        sealed.any(|s| s.trail > 0)
    }
    /// The block before carving, and the top of the ground or island it belongs to.
    fn layer(&self, y: i32, column: &Column) -> Option<(u16, Option<i32>)> {
        self.layers(column).block(y)
    }
    fn layers<'a>(&'a self, column: &'a Column) -> Layers<'a> {
        let biome = |index: usize| &self.settings.biomes[index];
        let ground = |top: i32, b: &Biome| Ground {
            top,
            surface: b.surface,
            soil: b.soil,
            rock: b.rock,
        };
        let land = biome(column.land);
        let mut floor = column
            .stand
            .map_or_else(|| ground(column.height, land), |stand| stand.ground);
        if column.sea.is_none() && column.stand.is_none() && column.height < self.settings.sea_level
        {
            // Nothing that belongs on dry land grows below the sea.
            floor.surface = floor.soil;
        }
        let (roof, deep) = column
            .underworld
            .map_or((self.bounds().0 - 1, 0), |(roof, deep)| {
                (roof, biome(deep).rock)
            });
        let island = column.island.zip(column.skies);
        let mut bands = column
            .strata
            .as_ref()
            .map_or(&land.bands[..], rifts::Strata::bands);
        let mut island = island.map(|((low, top), skies)| (low, ground(top, biome(skies))));
        let mut roof = roof;
        if let Some(profile) = &column.profile {
            bands = &profile.bands;
            if column.underworld.is_some() {
                roof = self.bounds().0;
            }
            if let Some(soil) = profile.soil {
                floor.soil = soil;
            }
            if let Some(bed) = column.water.sediment {
                floor.surface = bed;
                floor.soil = bed;
            }
            if let Some((_, sky)) = &mut island {
                sky.rock = profile.lifted;
            }
        }
        Layers {
            bounds: self.bounds(),
            sea_level: column.water_level(self),
            roof,
            deep,
            ground: floor,
            bands,
            exposed: column.exposed,
            island,
            water: land.water,
        }
    }
    pub fn voxel(&self, p: [i32; 3]) -> u16 {
        if !valid_position(p) {
            return 0;
        }
        let instances = self.near_structures(p, p);
        if p[1] > self.bounds().0 && p[1] <= self.bounds().1 {
            let id = structures::block(&instances, p);
            if id > 0 {
                return id;
            }
            let id = structures::cover_at(self, &instances, p);
            if id > 0 {
                return id;
            }
        }
        let nearby = Nearby::new(self, p, p);
        let mut column = self.column(p[0], p[2]);
        nearby.open([p[0], p[2]], &mut column);
        nearby.trails(p, p, |_, block| column.trail.push((p[1], block)));
        let id = self.base(p, &column);
        if p[1] < self.bounds().0 || p[1] > self.bounds().1 || !features::may_grow(id, p, &column) {
            return id;
        }
        let id = features::grow(&features::instances(self, p, p, &nearby), id, p, &column);
        let id = if id == 0 && p[1] == column.height + 1 {
            self.herb(p, &column, &instances)
        } else {
            id
        };
        if id == 0
            && p[1] > column.height.max(column.water_level(self))
            && self.receives(&column)
            && let Some(sheet) = self.spillway([p[0], p[2]])
        {
            return sheet.block(p[1], id);
        }
        id
    }
    /// The data of one chunk: a single block if the chunk certainly holds nothing else,
    /// otherwise one block for every place. See `ChunkData`.
    pub fn chunk(&self, key: [i32; 3]) -> Result<Vec<u8>, &'static str> {
        Ok(self.chunks(&[key])?.remove(0))
    }

    /// Reuse horizontal fields and feature anchors within one native batch.
    /// That cache lives as long as the call. Between calls the generator only remembers which
    /// structures stand where, in a table of fixed size that never changes a result.
    pub fn chunks(&self, keys: &[[i32; 3]]) -> Result<Vec<Vec<u8>>, &'static str> {
        check_keys(keys)?;
        let mut areas = std::collections::HashMap::new();
        // The height that the chunks of each column span.
        let mut spans = std::collections::HashMap::new();
        for [x, y, z] in keys {
            let span = spans.entry([*x, *z]).or_insert((*y, *y));
            *span = (span.0.min(*y), span.1.max(*y));
        }
        let mut batch = spillways::Batch::default();
        let chunk = |key: &[i32; 3]| {
            let (min, max) = corners(*key);
            if self.is_outside(min, max) {
                return vec![0; SINGLE_BYTE_COUNT];
            }
            let area = areas
                .entry([key[0], key[2]])
                .or_insert_with(|| self.area([key[0], key[2]], spans[&[key[0], key[2]]]));
            let mut data = self.unsettled_chunk(min, max, area);
            self.settle(min, area, &mut data, &mut batch);
            data
        };
        Ok(keys.iter().map(chunk).collect())
    }

    fn unsettled_chunk(&self, min: [i32; 3], max: [i32; 3], area: &Area<'_>) -> Vec<u8> {
        match plain::block(self, min, max, area) {
            Some(id) => id.to_le_bytes().to_vec(),
            None => self.compute(min, max, area),
        }
    }

    /// Full data of one chunk, made block by block even if the chunk is plain. Tests
    /// compare it with `chunk`, which has to give the same blocks.
    pub fn computed_chunk(&self, key: [i32; 3]) -> Result<Vec<u8>, &'static str> {
        check_keys(&[key])?;
        let (min, max) = corners(key);
        if self.is_outside(min, max) {
            return Ok(vec![0; BYTE_COUNT]);
        }
        let area = self.area([key[0], key[2]], (key[1], key[1]));
        let mut data = self.compute(min, max, &area);
        self.settle(min, &area, &mut data, &mut spillways::Batch::default());
        Ok(data)
    }

    /// Whether a chunk lies above or below the world. Bounds never cut through a chunk.
    fn is_outside(&self, min: [i32; 3], max: [i32; 3]) -> bool {
        max[1] < self.bounds().0 || min[1] > self.bounds().1
    }

    // Include the wall beside a sheltered plant, also at a chunk seam.
    fn near_structures(&self, mut min: [i32; 3], mut max: [i32; 3]) -> Vec<structures::Instance> {
        if self.settings.biomes.iter().any(|b| b.grove.is_some()) {
            min[0] -= 1;
            min[2] -= 1;
            max[0] += 1;
            max[2] += 1;
            max[1] += 2;
        }
        structures::instances(self, min, max)
    }

    /// What the chunks of a column share that lie from the first to the last layer.
    fn area(&self, [x, z]: [i32; 2], layers: (i32, i32)) -> Area<'_> {
        let (min, max) = (corners([x, layers.0, z]).0, corners([x, layers.1, z]).1);
        let nearby = Nearby::new(self, min, max);
        let mut columns: Vec<_> = (min[2]..=max[2])
            .flat_map(|z| (min[0]..=max[0]).map(move |x| [x, z]))
            .map(|[x, z]| ([x, z], self.column(x, z)))
            .collect();
        // Nothing opens the air above the ground.
        if columns
            .iter()
            .any(|(_, c)| c.height + i32::from(c.stand.is_some()) >= min[1])
        {
            nearby.open_all(&mut columns);
            nearby.trails(min, max, |[x, y, z], block| {
                let index = (z - min[2]) as usize * CHUNK_SIDE + (x - min[0]) as usize;
                columns[index].1.trail.push((y, block));
            });
        }
        Area {
            columns: columns.into_iter().map(|(_, column)| column).collect(),
            features: features::instances(self, min, max, &nearby),
            structures: self.near_structures(min, max),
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
                    let mut id = self.natural_block(p, column, &features);
                    if id == 0 && p[1] == column.height + 1 {
                        id = self.herb(p, column, &area.structures);
                    }
                    let at = ((y * 16 + z) * 16 + x) * 2;
                    bytes[at..at + 2].copy_from_slice(&id.to_le_bytes());
                }
            }
        }
        self.add_structures(&mut bytes, &area.structures, min);
        bytes
    }

    /// The block at a place before structures, with the features that reach its chunk.
    fn natural_block(
        &self,
        p: [i32; 3],
        column: &Column,
        features: &[&features::Instance<'_>],
    ) -> u16 {
        let id = self.base(p, column);
        if !features::may_grow(id, p, column) {
            return id;
        }
        features::grow(features.iter().copied(), id, p, column)
    }

    /// Structures replace terrain, water and features, so buried parts can be dug out.
    /// The lowest layer always remains.
    fn add_structures(
        &self,
        bytes: &mut [u8],
        instances: &[structures::Instance],
        origin: [i32; 3],
    ) {
        let Some(mut blocks) = structures::chunk(instances, origin) else {
            return;
        };
        let (low, high) = self.bounds();
        structures::cover_chunk(self, instances, origin, &mut blocks);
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
                    let c = self.open_column(x, z);
                    if c.height > c.water_level(self) + 4
                        && c.open_top() == c.height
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
    /// A column with what rooms, passages and ramps open in it.
    fn open_column(&self, x: i32, z: i32) -> Column {
        let mut column = self.column(x, z);
        let height = column.height;
        Nearby::new(self, [x, height, z], [x, height, z]).open([x, z], &mut column);
        column
    }
    pub fn surface_spawn_height(&self, x: i32, z: i32) -> i32 {
        let c = self.open_column(x, z);
        let mut top = match c.open_top() {
            // A chasm is dry, however deep it is.
            top if top < c.height => top,
            top if self.receives(&c) => top
                .max(c.water_level(self))
                .max(self.spillway([x, z]).map_or(top, |s| s.top)),
            top => top.max(c.water_level(self)),
        };
        let (min, max) = ([x, top + 1, z], [x, top + 64, z]);
        for instance in features::instances(self, min, max, &Nearby::new(self, min, max)) {
            for y in (top + 1..=top + 64).rev() {
                if instance.grown(0, [x, y, z], &c, 1) > 0 {
                    top = top.max(y);
                    break;
                }
            }
        }
        if top == c.height && c.stand.is_some() {
            let p = [x, top + 1, z];
            if self.herb(p, &c, &self.near_structures(p, p)) != 0 {
                top += 1;
            }
        }
        top = self.top_structure_block(x, z, top).unwrap_or(top);
        (top + 1).min(self.bounds().1 - 2)
    }
    fn top_structure_block(&self, x: i32, z: i32, above: i32) -> Option<i32> {
        let high = self.bounds().1;
        let mut instances = structures::instances(self, [x, above + 1, z], [x, high, z]);
        instances.retain(|instance| instance.realm != Realm::Skies);
        if instances.is_empty() {
            return None;
        }
        let solid = (above + 1..=high)
            .rev()
            .find(|y| structures::block(&instances, [x, *y, z]) > 0);
        solid.max(structures::cover_top(self, &instances, [x, z]).filter(|y| *y > above))
    }
    /// Where structures stand within a horizontal area, for tools and tests.
    pub fn structure_anchors(&self, min: [i32; 2], max: [i32; 2]) -> Vec<[i32; 3]> {
        structures::anchors_in(self, min, max)
    }
    /// How the structures with a hall lie whose anchors are within a horizontal area, for
    /// tools and tests.
    pub fn structures_lying(&self, min: [i32; 2], max: [i32; 2]) -> Vec<([i32; 3], Lying)> {
        structures::lying_in(self, min, max)
    }
    /// The planned rooms whose middle lies within a horizontal area, for tools and tests.
    pub fn rooms(&self, min: [i32; 2], max: [i32; 2]) -> Vec<Room> {
        caverns::rooms_in(self, min, max)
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
