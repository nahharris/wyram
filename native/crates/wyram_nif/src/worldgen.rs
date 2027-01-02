use super::binary_from_bytes;
use rustler::{Binary, Decoder, Env, NifMap, NifResult, ResourceArc, Term};
use wyram_core::worldgen::{
    Biome, Carver, Caverns, Cover, Feature, Field, Generator, Grove, Hall, Islands, Realm, Realms,
    Rooms, Sealed, Settings, Structure, StructurePart, Terrain,
};
type FieldWire = (f64, u32, u64);
type CarverWire = (u8, FieldWire, f64, i32, i32, i32);
type IslandsWire = (FieldWire, Vec<(i32, i32)>, i32, i32, f64);
#[derive(NifMap)]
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
#[derive(NifMap)]
struct RoomsWire {
    density: f64,
    passages: f64,
    ramps: f64,
    entrances: f64,
    radius: (i32, i32),
    height: (i32, i32),
    sealed: Option<SealedWire>,
}
#[derive(NifMap)]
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
#[derive(NifMap)]
struct HallWire {
    open: f64,
    partly: f64,
    margin: (i32, i32),
    headroom: (i32, i32),
}
#[derive(NifMap)]
struct StructureWire {
    spacing: i32,
    density: f64,
    search: bool,
    follow_ground: bool,
    burial: Option<(f64, i32)>,
    water_depth: Option<(i32, i32)>,
    overgrowth: (f64, u16),
    hall: Option<HallWire>,
    salt: u64,
    offset: i32,
    scale: (f64, f64),
    max_slope: f64,
    wear: f64,
    choices: Vec<Vec<PartWire>>,
}
#[derive(NifMap)]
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
}
mod atoms {
    rustler::atoms! { grove, grove_profile }
}
/// `NifMap` requires every key, but `grove` is missing from biomes without one, also in every
/// world saved before groves.
struct GroveBiomeWire {
    biome: BiomeWire,
    grove: Option<GroveWire>,
    grove_profile: Option<(u8, Vec<u16>)>,
}
impl<'a> Decoder<'a> for GroveBiomeWire {
    fn decode(term: Term<'a>) -> NifResult<Self> {
        let grove = match term.map_get(atoms::grove()) {
            Ok(grove) => grove.decode()?,
            Err(_) => None,
        };
        let grove_profile = match term.map_get(atoms::grove_profile()) {
            Ok(profile) => profile.decode()?,
            Err(_) => None,
        };
        let biome = term.decode()?;
        Ok(Self {
            biome,
            grove,
            grove_profile,
        })
    }
}
#[derive(NifMap)]
#[rustler(decode)]
struct SettingsWire {
    min_y: i32,
    height: i32,
    sea_level: i32,
    realms: RealmsWire,
    relief: i32,
    rift_spread: i32,
    geology: Vec<u16>,
    surface_flows: Vec<Vec<u16>>,
    blend: f64,
    borders: Option<FieldWire>,
    terrain: (f64, f64, f64, i32, f64),
    fields: Vec<FieldWire>,
    carvers: Vec<CarverWire>,
    caverns: Option<CavernsWire>,
    islands: Option<IslandsWire>,
    biomes: Vec<GroveBiomeWire>,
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
pub struct Generation(Generator);

#[rustler::resource_impl]
impl rustler::Resource for Generation {}
#[rustler::nif(schedule = "DirtyCpu")]
fn compile_generator(
    seed: u64,
    wire: SettingsWire,
) -> Result<ResourceArc<Generation>, &'static str> {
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
        .map(|wire| {
            let b = wire.biome;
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
                grove: grove(wire.grove, wire.grove_profile)?,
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
    Generator::new(seed, settings)?
        .with_surface_flows(wire.surface_flows)
        .map(|g| ResourceArc::new(Generation(g)))
}
type ChunkKey = (i32, i32, i32);
#[rustler::nif(schedule = "DirtyCpu")]
fn generate_world_chunks<'a>(
    env: Env<'a>,
    g: ResourceArc<Generation>,
    keys: Vec<ChunkKey>,
) -> Result<Vec<(ChunkKey, Binary<'a>)>, &'static str> {
    if keys.len() > 32 {
        return Err("oversized generation batch");
    }
    let coordinates: Vec<_> = keys.iter().map(|&(x, y, z)| [x, y, z]).collect();
    let chunks = g.0.chunks(&coordinates)?;
    Ok(keys
        .into_iter()
        .zip(chunks)
        .map(|(key, bytes)| (key, binary_from_bytes(env, &bytes)))
        .collect())
}
type TileKey = (i32, i32);
/// Generates distant tiles of one cell size without creating regions. `edits` holds the
/// chunks near the tiles that differ from generated ones, and `submerged` the blocks that
/// share their place with a liquid, each with that liquid.
#[rustler::nif(schedule = "DirtyCpu")]
fn distant_tiles<'a>(
    env: Env<'a>,
    g: ResourceArc<Generation>,
    cell: i32,
    keys: Vec<TileKey>,
    edits: Vec<(ChunkKey, Binary<'a>)>,
    submerged: Vec<(u16, u16)>,
) -> Result<Vec<(TileKey, Binary<'a>)>, &'static str> {
    if keys.len() > 8 {
        return Err("oversized distant tile batch");
    }
    let edits: Vec<_> = edits
        .iter()
        .map(|(key, data)| ((*key).into(), data.as_slice()))
        .collect();
    let submerged = submerged.into_iter().collect();
    keys.into_iter()
        .map(|key| {
            let bytes = g.0.distant_tile_in(cell, key.into(), &edits, &submerged)?;
            Ok((key, binary_from_bytes(env, &bytes)))
        })
        .collect()
}
#[derive(NifMap)]
struct DrainageWire {
    aquifer: Option<i32>,
    underground: Option<i32>,
    estuary: bool,
    delta: bool,
    trunk: Option<(i32, i32)>,
    glacier: bool,
    abandoned: bool,
    sediment: Option<u16>,
    depth: i32,
    level: Option<i32>,
    supply: u32,
    lake: bool,
    marsh: bool,
    fall: bool,
    glacial: bool,
    ancient: bool,
    closed: bool,
    influence: f64,
    downstream: Option<(i32, i32)>,
    ocean: bool,
}
#[derive(NifMap)]
struct ColumnWire {
    drainage: DrainageWire,
    height: i32,
    climate: Vec<f64>,
    /// The biomes of the ground, the underworld and the island, as the settings list them.
    land: usize,
    deep: Option<usize>,
    skies: Option<usize>,
    /// The highest block of the underworld.
    roof: Option<i32>,
    island: Option<(i32, i32)>,
}
#[rustler::nif(schedule = "DirtyCpu")]
fn sample_world(
    g: ResourceArc<Generation>,
    positions: Vec<(i32, i32)>,
) -> Result<Vec<ColumnWire>, &'static str> {
    if positions.len() > 4096
        || positions
            .iter()
            .any(|(x, z)| x.unsigned_abs() > 1_000_000 || z.unsigned_abs() > 1_000_000)
    {
        return Err("invalid field sample batch");
    }
    Ok(positions
        .into_iter()
        .map(|(x, z)| {
            let c = g.0.column(x, z);
            let h = c.hydrology();
            ColumnWire {
                drainage: DrainageWire {
                    aquifer: h.aquifer,
                    underground: h.underground,
                    estuary: h.estuary,
                    delta: h.delta,
                    trunk: h.trunk.map(Into::into),
                    glacier: h.glacier,
                    abandoned: h.abandoned,
                    sediment: h.sediment,
                    depth: if c.sea.is_some() {
                        (g.0.settings().sea_level - c.height).max(0)
                    } else {
                        h.depth
                    },
                    level: h.level.or_else(|| c.sea.map(|_| g.0.settings().sea_level)),
                    supply: h.supply,
                    lake: h.lake,
                    marsh: h.marsh,
                    fall: h.fall,
                    glacial: h.glacial,
                    ancient: h.ancient,
                    closed: h.closed,
                    influence: h.influence,
                    downstream: h.downstream.map(Into::into),
                    ocean: c.sea.is_some(),
                },
                height: c.height,
                climate: c.climate.to_vec(),
                land: c.land,
                deep: c.underworld.map(|(_, biome)| biome),
                skies: c.skies,
                roof: c.underworld.map(|(roof, _)| roof),
                island: c.island,
            }
        })
        .collect())
}
/// How much the weather and the air of each biome count at a place.
#[rustler::nif]
fn air_at(g: ResourceArc<Generation>, (x, y, z): (i64, i64, i64)) -> Vec<f64> {
    g.0.air([x, y, z].map(|v| v.clamp(-1_000_000, 1_000_000) as i32))
}

#[derive(NifMap)]
struct Age {
    basin: u64,
    origin: (i32, i32),
    elevation: i16,
    eastward: bool,
    temperature: f64,
    moisture: f64,
    ice: bool,
    island: bool,
}

#[rustler::nif(schedule = "DirtyCpu")]
fn climate_history(g: ResourceArc<Generation>, x: i32, z: i32) -> Vec<Age> {
    g.0.climate_history(
        x.clamp(-1_000_000, 1_000_000),
        z.clamp(-1_000_000, 1_000_000),
    )
    .into_iter()
    .map(|record| Age {
        basin: record.basin,
        origin: record.origin,
        elevation: record.elevation,
        eastward: record.eastward,
        temperature: f64::from(record.temperature) / 10.,
        moisture: f64::from(record.moisture) / 1000.,
        ice: record.ice,
        island: record.island,
    })
    .collect()
}
#[rustler::nif(schedule = "DirtyCpu")]
fn structure_anchors(
    g: ResourceArc<Generation>,
    min: (i32, i32),
    max: (i32, i32),
) -> Result<Vec<ChunkKey>, &'static str> {
    let corners = [min.0, min.1, max.0, max.1];
    if corners.iter().any(|v| v.unsigned_abs() > 1_000_000)
        || max.0 - min.0 > 16_384
        || max.1 - min.1 > 16_384
    {
        return Err("invalid structure area");
    }
    let anchors = g.0.structure_anchors([min.0, min.1], [max.0, max.1]);
    Ok(anchors.into_iter().map(|[x, y, z]| (x, y, z)).collect())
}
#[derive(NifMap)]
struct RoomWire {
    /// The lowest place in its middle.
    place: ChunkKey,
    radius: i32,
    height: i32,
    /// Only rooms of the same group are joined.
    group: (i32, i32),
    /// Where a way from the ground begins.
    entrance: Option<ChunkKey>,
    /// Rock lies on every side.
    sealed: bool,
}
#[rustler::nif(schedule = "DirtyCpu")]
fn cave_rooms(
    g: ResourceArc<Generation>,
    min: (i32, i32),
    max: (i32, i32),
) -> Result<Vec<RoomWire>, &'static str> {
    let corners = [min.0, min.1, max.0, max.1];
    if corners.iter().any(|v| v.unsigned_abs() > 1_000_000)
        || max.0 - min.0 > 8_192
        || max.1 - min.1 > 8_192
    {
        return Err("invalid area of rooms");
    }
    let rooms = g.0.rooms([min.0, min.1], [max.0, max.1]).into_iter();
    Ok(rooms
        .map(|room| RoomWire {
            place: room.place.into(),
            radius: room.radius,
            height: room.height,
            group: room.group.into(),
            entrance: room.entrance.map(Into::into),
            sealed: room.sealed,
        })
        .collect())
}
#[rustler::nif(schedule = "DirtyCpu")]
fn generator_spawn(g: ResourceArc<Generation>) -> (i32, i32, i32) {
    let [x, y, z] = g.0.spawn();
    (x, y, z)
}
#[rustler::nif(schedule = "DirtyCpu")]
fn surface_heights(
    g: ResourceArc<Generation>,
    positions: Vec<(i32, i32)>,
) -> Result<Vec<i32>, &'static str> {
    if positions.len() > 64
        || positions
            .iter()
            .any(|(x, z)| x.unsigned_abs() > 1_000_000 || z.unsigned_abs() > 1_000_000)
    {
        return Err("invalid spawn batch");
    }
    Ok(positions
        .into_iter()
        .map(|(x, z)| g.0.surface_spawn_height(x, z))
        .collect())
}
