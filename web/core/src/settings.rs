//! Translate WorldGenerator.wire/2 exactly as the desktop NIF does. Only the
//! wire adapter is platform-specific. wyram_core validates and generates terrain.
use serde::Deserialize;
use wyram_core::worldgen::{
    Biome, Carver, Caverns, Cover, Feature, Field, Generator, Grove, Hall, Islands, Realm, Realms,
    Rooms, Sealed, Settings, Structure, StructurePart, Terrain,
};
type FieldWire = (f64, u32, u64);
type CarverWire = (u8, FieldWire, f64, i32, i32, i32);
type IslandsWire = (FieldWire, Vec<(i32, i32)>, i32, i32, f64);
#[derive(Deserialize)]
struct FeatureWire {
    kind: u8,
    block: u16,
    accent: u16,
    root: u16,
    branch: u16,
    spacing: i32,
    density: f64,
    radius: i32,
    height: i32,
    salt: u64,
    support_depth: i32,
    hangs: bool,
}
/// Spacing, height of a level, chance that a level is closed, salt.
type CavernsWire = (i32, i32, f64, u64);
#[derive(Deserialize)]
struct RoomsWire {
    density: f64,
    passages: f64,
    ramps: f64,
    entrances: f64,
    radius: (i32, i32),
    height: (i32, i32),
    sealed: Option<SealedWire>,
}
#[derive(Deserialize)]
struct SealedWire {
    distance: i32,
    trail: u16,
    reach: i32,
    salt: u64,
    features: Vec<FeatureWire>,
}
type CoverWire = (bool, u16, FieldWire, f64, i32);
/// Noise of the stands, noise of the magic, fringe, floor, beds, lantern.
type GroveWire = (FieldWire, FieldWire, Vec<u16>, Vec<u16>, Vec<u16>, u16);
type RealmsWire = (i32, i32, (i32, i32), (i32, i32));
type Point = (f64, f64, f64);
type PartWire = (Point, Point, (f64, f64), u16);
#[derive(Deserialize)]
struct HallWire {
    open: f64,
    partly: f64,
    margin: (i32, i32),
    headroom: (i32, i32),
}
#[derive(Deserialize)]
struct StructureWire {
    spacing: i32,
    density: f64,
    search: bool,
    follow_ground: bool,
    burial: Option<(f64, i32)>,
    water_depth: Option<(i32, i32)>,
    #[serde(default)]
    overgrowth: (f64, u16),
    hall: Option<HallWire>,
    salt: u64,
    offset: i32,
    scale: (f64, f64),
    max_slope: f64,
    wear: f64,
    choices: Vec<Vec<PartWire>>,
}
#[derive(Deserialize)]
struct BiomeWire {
    realm: usize,
    climate: Vec<f64>,
    surface: u16,
    soil: u16,
    rock: u16,
    water: u16,
    elevation_offset: i32,
    mesas: Option<(FieldWire, i32)>,
    bands: Vec<(i32, u16)>,
    features: Vec<FeatureWire>,
    structures: Vec<StructureWire>,
    rooms: Option<RoomsWire>,
    cover: Vec<CoverWire>,
    /// Missing from biomes without one, also in every world saved before groves.
    #[serde(default)]
    grove: Option<GroveWire>,
    #[serde(default)]
    grove_profile: Option<(u8, Vec<u16>)>,
}
#[derive(Deserialize)]
pub struct SettingsWire {
    min_y: i32,
    height: i32,
    sea_level: i32,
    realms: RealmsWire,
    relief: i32,
    #[serde(default)]
    rift_spread: i32,
    #[serde(default)]
    geology: Vec<u16>,
    #[serde(default)]
    surface_flows: Vec<Vec<u16>>,
    blend: f64,
    borders: Option<FieldWire>,
    terrain: (f64, f64, f64, i32, f64),
    fields: Vec<FieldWire>,
    carvers: Vec<CarverWire>,
    caverns: Option<CavernsWire>,
    islands: Option<IslandsWire>,
    biomes: Vec<BiomeWire>,
}
fn field((scale, octaves, salt): FieldWire) -> Field {
    Field {
        scale,
        octaves,
        salt,
    }
}
fn structure(wire: StructureWire) -> Structure {
    let point = |(x, y, z): Point| [x, y, z];
    let mut choices = wire.choices.into_iter().map(|parts| {
        parts
            .into_iter()
            .map(|(from, to, radius, block)| StructurePart {
                from: point(from),
                to: point(to),
                radius: radius.into(),
                block,
            })
            .collect()
    });
    Structure {
        spacing: wire.spacing,
        density: wire.density,
        search: wire.search,
        follow_ground: wire.follow_ground,
        burial: wire.burial,
        water_depth: wire.water_depth,
        overgrowth: wire.overgrowth,
        hall: wire.hall.map(|hall| Hall {
            open: hall.open,
            partly: hall.partly,
            margin: hall.margin.into(),
            headroom: hall.headroom.into(),
        }),
        salt: wire.salt,
        offset: wire.offset,
        scale: wire.scale.into(),
        max_slope: wire.max_slope,
        wear: wire.wear,
        parts: choices.next().unwrap_or_default(),
        alternatives: choices.collect(),
    }
}
fn cover((ceiling, block, f, threshold, depth): CoverWire) -> Cover {
    Cover {
        ceiling,
        block,
        field: field(f),
        threshold,
        depth,
    }
}
fn grove(
    wire: Option<GroveWire>,
    profile: Option<(u8, Vec<u16>)>,
) -> Result<Option<Grove>, &'static str> {
    let Some((stands, magic, fringe, floor, beds, lantern)) = wire else {
        return match profile {
            None => Ok(None),
            Some(_) => Err("a grove profile requires a grove"),
        };
    };
    // Woodland predates profiles and has no local palette on the wire.
    let (profile, local) = match profile {
        None => (0, [0; 6]),
        Some((0, _)) => return Err("woodland takes no local blocks"),
        Some((profile, blocks)) => (
            profile,
            blocks
                .try_into()
                .map_err(|_| "expected six local blocks of a grove")?,
        ),
    };
    Ok(Some(Grove {
        profile,
        local,
        stands: field(stands),
        magic: field(magic),
        fringe: fringe
            .try_into()
            .map_err(|_| "expected seven fringe blocks of a grove")?,
        floor: floor
            .try_into()
            .map_err(|_| "expected eleven floor blocks of a grove")?,
        beds: beds
            .try_into()
            .map_err(|_| "expected eleven beds of a grove")?,
        lantern,
    }))
}
fn feature(wire: FeatureWire) -> Feature {
    Feature {
        kind: wire.kind,
        block: wire.block,
        accent: wire.accent,
        root: wire.root,
        branch: wire.branch,
        spacing: wire.spacing,
        density: wire.density,
        radius: wire.radius,
        height: wire.height,
        salt: wire.salt,
        support_depth: wire.support_depth,
        hangs: wire.hangs,
    }
}
fn rooms(wire: RoomsWire) -> Rooms {
    Rooms {
        density: wire.density,
        passages: wire.passages,
        ramps: wire.ramps,
        entrances: wire.entrances,
        radius: wire.radius.into(),
        height: wire.height.into(),
        sealed: wire.sealed.map(|sealed| Sealed {
            distance: sealed.distance,
            trail: sealed.trail,
            reach: sealed.reach,
            salt: sealed.salt,
            features: sealed.features.into_iter().map(feature).collect(),
        }),
    }
}

pub fn compile(seed: u64, wire: SettingsWire) -> Result<Generator, &'static str> {
    let fields: Vec<_> = wire.fields.into_iter().map(field).collect();
    let fields: [Field; 10] = fields
        .try_into()
        .map_err(|_| "expected ten generation fields")?;
    if wire.biomes.len() > 128 || wire.carvers.len() > 4 {
        return Err("oversized generation configuration");
    }
    let biomes = wire
        .biomes
        .into_iter()
        .map(|b| {
            let realm = *Realm::ALL.get(b.realm).ok_or("unknown realm")?;
            let climate = b
                .climate
                .try_into()
                .map_err(|_| "expected six biome climate axes")?;
            let features = b.features.into_iter().map(feature).collect();
            Ok(Biome {
                realm,
                climate,
                surface: b.surface,
                soil: b.soil,
                rock: b.rock,
                water: b.water,
                elevation_offset: b.elevation_offset,
                mesas: b.mesas.map(|(f, height)| (field(f), height)),
                bands: b.bands,
                features,
                structures: b.structures.into_iter().map(structure).collect(),
                rooms: b.rooms.map(rooms),
                cover: b.cover.into_iter().map(cover).collect(),
                grove: grove(b.grove, b.grove_profile)?,
            })
        })
        .collect::<Result<Vec<_>, &'static str>>()?;
    let carvers = wire
        .carvers
        .into_iter()
        .map(
            |(kind, f, threshold, min_y, max_y, surface_buffer)| Carver {
                kind,
                field: field(f),
                threshold,
                min_y,
                max_y,
                surface_buffer,
            },
        )
        .collect();
    let islands = wire
        .islands
        .map(|(f, layers, thickness, relief, threshold)| Islands {
            field: field(f),
            layers: layers.into_iter().map(|(low, high)| [low, high]).collect(),
            thickness,
            relief,
            threshold,
        });
    let settings = Settings {
        min_y: wire.min_y,
        height: wire.height,
        sea_level: wire.sea_level,
        realms: Realms {
            highest_land: wire.realms.0,
            deepest_sea: wire.realms.1,
            underworld: wire.realms.2.into(),
            skies: wire.realms.3.into(),
        },
        relief: wire.relief,
        rift_spread: wire.rift_spread,
        geology: wire.geology,
        blend: wire.blend,
        borders: wire.borders.map(field),
        terrain: Terrain {
            roughness: wire.terrain.0,
            valley_depth: wire.terrain.1,
            plains_strength: wire.terrain.2,
            shelf_height: wire.terrain.3,
            shelf_strength: wire.terrain.4,
        },
        fields: std::array::from_fn(|i| fields[i]),
        underworld_fields: [fields[6], fields[7]],
        skies_fields: [fields[8], fields[9]],
        carvers,
        caverns: wire.caverns.map(|(spacing, level, closed, salt)| Caverns {
            spacing,
            level,
            closed,
            salt,
        }),
        islands,
        biomes,
    };
    Generator::new(seed, settings)?.with_surface_flows(wire.surface_flows)
}
