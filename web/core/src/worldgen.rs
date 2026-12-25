use crate::{Chunks, Reply, Term, arg, error, reply, settings, value};
use serde::Serialize;
use std::{cell::RefCell, rc::Rc};
use wasm_bindgen::JsValue;
use wyram_core::worldgen::Generator;

// A page owns its Wasm instance. Keep immutable generators for that session,
// never the chunks they return. Compiling a second seed must not rebind old handles.
thread_local! {
    static GENERATORS: RefCell<Vec<Rc<Generator>>> = const { RefCell::new(Vec::new()) };
}

pub fn compile(seed: u64, settings: settings::SettingsWire) -> Result<usize, &'static str> {
    let generator = settings::compile(seed, settings)?;
    Ok(GENERATORS.with_borrow_mut(|generators| {
        generators.push(Rc::new(generator));
        generators.len()
    }))
}

fn generator(handle: usize) -> Result<Rc<Generator>, JsValue> {
    GENERATORS.with_borrow(|generators| {
        handle
            .checked_sub(1)
            .and_then(|i| generators.get(i))
            .cloned()
            .ok_or_else(|| JsValue::from_str("invalid generator handle"))
    })
}

fn packed<K: Serialize>(entries: impl Iterator<Item = (K, Vec<u8>)>) -> Reply {
    let pairs = entries
        .map(|(key, bytes)| Ok(Term::Tuple(vec![value(key)?, Term::Binary(bytes)])))
        .collect::<Result<Vec<_>, JsValue>>()?;
    Ok(Term::ok_tuple(Term::List(pairs)))
}

#[derive(Serialize)]
struct Column {
    height: i32,
    climate: Vec<f64>,
    land: usize,
    deep: Option<usize>,
    skies: Option<usize>,
    roof: Option<i32>,
    island: Option<(i32, i32)>,
}

#[derive(Serialize)]
struct Room {
    place: [i32; 3],
    radius: i32,
    height: i32,
    group: [i32; 2],
    entrance: Option<[i32; 3]>,
    sealed: bool,
}

// Rustler's NifMap uses atom keys. Plain serde structs would use binaries.
fn records<T: Serialize>(items: impl Iterator<Item = T>) -> Reply {
    let maps = items
        .map(|item| {
            value(item)?
                .atomize_keys()
                .map_err(|e| JsValue::from_str(&e.to_string()))
        })
        .collect::<Result<Vec<_>, _>>()?;
    Ok(Term::ok_tuple(Term::List(maps)))
}

type Point = [i32; 2];

fn in_bounds(p: &Point) -> bool {
    p.iter().all(|v| v.unsigned_abs() <= 1_000_000)
}

fn valid_area(min: Point, max: Point, limit: i32) -> bool {
    in_bounds(&min) && in_bounds(&max) && max[0] - min[0] <= limit && max[1] - min[1] <= limit
}

pub fn dispatch(op: &str, args: &[Term]) -> Reply {
    match (op, args) {
        ("generator_spawn", [handle]) => value(generator(arg(handle)?)?.spawn()),
        ("distant_tiles", [handle, cell, keys, edits, submerged]) => {
            let g = generator(arg(handle)?)?;
            let keys: Vec<Point> = arg(keys)?;
            if keys.len() > 8 {
                return Ok(error("oversized distant tile batch"));
            }
            let cell = arg(cell)?;
            let edits: Chunks = arg(edits)?;
            let submerged: Vec<(u16, u16)> = arg(submerged)?;
            let submerged = submerged.into_iter().collect();
            let mut tiles = Vec::with_capacity(keys.len());
            for key in keys {
                match g.distant_tile_in(cell, key, &edits, &submerged) {
                    Ok(bytes) => tiles.push((key, bytes)),
                    Err(reason) => return Ok(error(reason)),
                }
            }
            packed(tiles.into_iter())
        }
        ("air_at", [handle, position]) => {
            let position: [i64; 3] = arg(position)?;
            value(
                generator(arg(handle)?)?
                    .air(position.map(|v| v.clamp(-1_000_000, 1_000_000) as i32)),
            )
        }
        ("surface_heights", [handle, positions]) => {
            let g = generator(arg(handle)?)?;
            let positions: Vec<Point> = arg(positions)?;
            if positions.len() > 64 || !positions.iter().all(in_bounds) {
                return Ok(error("invalid spawn batch"));
            }
            reply(Ok(positions
                .into_iter()
                .map(|[x, z]| g.surface_spawn_height(x, z))
                .collect::<Vec<_>>()))
        }
        ("sample_world", [handle, positions]) => {
            let g = generator(arg(handle)?)?;
            let positions: Vec<Point> = arg(positions)?;
            if positions.len() > 4096 || !positions.iter().all(in_bounds) {
                return Ok(error("invalid field sample batch"));
            }
            records(positions.into_iter().map(|[x, z]| {
                let c = g.column(x, z);
                Column {
                    height: c.height,
                    climate: c.climate.to_vec(),
                    land: c.land,
                    deep: c.underworld.map(|(_, biome)| biome),
                    skies: c.skies,
                    roof: c.underworld.map(|(roof, _)| roof),
                    island: c.island,
                }
            }))
        }
        ("structure_anchors", [handle, min, max]) => {
            let (min, max) = (arg(min)?, arg(max)?);
            if !valid_area(min, max, 16_384) {
                return Ok(error("invalid structure area"));
            }
            reply(Ok(generator(arg(handle)?)?.structure_anchors(min, max)))
        }
        ("cave_rooms", [handle, min, max]) => {
            let (min, max) = (arg(min)?, arg(max)?);
            if !valid_area(min, max, 8192) {
                return Ok(error("invalid area of rooms"));
            }
            records(
                generator(arg(handle)?)?
                    .rooms(min, max)
                    .into_iter()
                    .map(|room| Room {
                        place: room.place,
                        radius: room.radius,
                        height: room.height,
                        group: room.group,
                        entrance: room.entrance,
                        sealed: room.sealed,
                    }),
            )
        }
        ("generate_world_chunks", [handle, keys]) => {
            let g = generator(arg(handle)?)?;
            let keys: Vec<_> = arg(keys)?;
            if keys.len() > 32 {
                return Ok(error("oversized generation batch"));
            }
            match g.chunks(&keys) {
                Ok(chunks) => packed(keys.into_iter().zip(chunks)),
                Err(reason) => Ok(error(reason)),
            }
        }
        _ => Err(JsValue::from_str(&format!(
            "unknown native call {op}/{}",
            args.len()
        ))),
    }
}
