//! Translate WorldGenerator.wire/2 exactly as the desktop NIF does. Only the
//! wire adapter is platform-specific. wyram_core validates and generates terrain.
use serde::Deserialize;
use wyram_core::worldgen::{
    Biome, Carver, Caverns, Cover, Feature, Field, Generator, Hall, Islands, Realm, Realms, Rooms,
    Sealed, Settings, Structure, StructurePart, Terrain,
};
type FieldWire = (f64, u32, u64);
type CarverWire = (u8, FieldWire, f64, i32, i32, i32);
type IslandsWire = (FieldWire, Vec<(i32, i32)>, i32, i32, f64);
type FeatureWire = (u8, u16, u16, i32, f64, Placement);
#[derive(Deserialize)]
#[serde(untagged)]
enum Placement {
    Current((i32, i32, u64, i32, bool, u16, u16)),
    // Earlier density-4 worlds saved neither root nor branch.
    Earlier((i32, i32, u64, i32, bool)),
}
/// Spacing, height of a level, chance that a level is closed, salt.
type CavernsWire = (i32, i32, f64, u64);
/// Chances of a room, a passage, a ramp and an entrance. Then the radius and the height.
type RoomsWire = (
    (f64, f64, f64, f64),
    (i32, i32),
    (i32, i32),
    Option<SealedWire>,
);
/// Distance, block and reach of the trail, salt, what grows there.
type SealedWire = (i32, u16, i32, u64, Vec<FeatureWire>);
type CoverWire = (bool, u16, FieldWire, f64, i32);
type RealmsWire = (i32, i32, (i32, i32), (i32, i32));
type Point = (f64, f64, f64);
type PartWire = (Point, Point, (f64, f64), u16);
/// The chances that a hall holds all or one end of a structure, its margin and its headroom.
type HallWire = (f64, f64, (i32, i32), (i32, i32));
type StructureWire = (
    i32,
    f64,
    (bool, bool, Option<HallWire>),
    u64,
    i32,
    (f64, f64, f64, f64),
    Vec<Vec<PartWire>>,
);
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
}
#[derive(Deserialize)]
pub struct SettingsWire {
    min_y: i32,
    height: i32,
    sea_level: i32,
    realms: RealmsWire,
    relief: i32,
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
fn structure(
    (spacing, density, (search, follow_ground, hall), salt, offset, size, choices): StructureWire,
) -> Structure {
    let point = |(x, y, z): Point| [x, y, z];
    let mut choices = choices.into_iter().map(|parts| {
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
        spacing,
        density,
        search,
        follow_ground,
        hall: hall.map(|(open, partly, margin, headroom)| Hall {
            open,
            partly,
            margin: margin.into(),
            headroom: headroom.into(),
        }),
        salt,
        offset,
        scale: [size.0, size.1],
        max_slope: size.2,
        wear: size.3,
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
fn feature((kind, block, accent, spacing, density, more): FeatureWire) -> Feature {
    let (radius, height, salt, support_depth, hangs, root, branch) = match more {
        Placement::Current(values) => values,
        Placement::Earlier((r, h, s, d, hangs)) => (r, h, s, d, hangs, 0, 0),
    };
    Feature {
        kind,
        block,
        accent,
        root,
        branch,
        spacing,
        density,
        radius,
        height,
        salt,
        support_depth,
        hangs,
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
                rooms: b.rooms.map(|(chances, radius, height, sealed)| Rooms {
                    density: chances.0,
                    passages: chances.1,
                    ramps: chances.2,
                    entrances: chances.3,
                    radius: radius.into(),
                    height: height.into(),
                    sealed: sealed.map(|(distance, trail, reach, salt, features)| Sealed {
                        distance,
                        trail,
                        reach,
                        salt,
                        features: features.into_iter().map(feature).collect(),
                    }),
                }),
                cover: b.cover.into_iter().map(cover).collect(),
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
    Generator::new(seed, settings)
}
