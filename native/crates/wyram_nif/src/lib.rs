mod process_priority;
mod process_watch;
mod timer_resolution;
mod worldgen;

use rustler::{Atom, Binary, Env, NewBinary, NifUntaggedEnum};
use wyram_core::Side;

fn binary_from_bytes<'a>(env: Env<'a>, bytes: &[u8]) -> Binary<'a> {
    // Single blocks are small enough to live on the heap of the process.
    let mut result = NewBinary::new(env, bytes.len());
    result.as_mut_slice().copy_from_slice(bytes);
    result.into()
}

#[rustler::nif(schedule = "DirtyCpu")]
#[allow(clippy::too_many_arguments)] // Rustler's public NIF arity includes the terrain palette.
fn generate_chunk<'a>(
    env: Env<'a>,
    seed: u64,
    cx: i32,
    cy: i32,
    cz: i32,
    surface: u16,
    soil: u16,
    rock: u16,
) -> Binary<'a> {
    binary_from_bytes(
        env,
        &wyram_core::generate_chunk(seed, cx, cy, cz, [surface, soil, rock]),
    )
}

#[rustler::nif]
fn read_block(data: Binary<'_>, x: usize, y: usize, z: usize) -> Result<u16, &'static str> {
    wyram_core::read_block(data.as_slice(), x, y, z).map_err(|_| "invalid chunk or block position")
}

#[rustler::nif]
fn write_block<'a>(
    env: Env<'a>,
    data: Binary<'a>,
    x: usize,
    y: usize,
    z: usize,
    id: u16,
) -> Result<Binary<'a>, &'static str> {
    wyram_core::write_block(data.as_slice(), x, y, z, id)
        .map(|bytes| binary_from_bytes(env, &bytes))
        .map_err(|_| "invalid chunk or block position")
}

type Position = (f64, f64, f64);
type Touched = Option<(u16, Atom, f64)>;
/// Where a body ended up, which axes were blocked, whether terrain was missing, and what it touched on
/// each axis.
type Swept = (
    Position,
    (bool, bool, bool),
    bool,
    (Touched, Touched, Touched),
);
/// A block that a line met, with its side unless the line started inside of it, and its cell.
type Met = (u16, Option<Atom>, (i32, i32, i32));

/// A body to move, or a line to look along, which starts with the atom `ray`.
#[derive(NifUntaggedEnum)]
enum Query {
    Sweep((Position, Position, f64, f64)),
    Ray((Atom, Position, Position)),
}

#[derive(NifUntaggedEnum)]
enum QueryResult {
    Sweep(Swept),
    /// Where the line ended, what it met, and whether terrain was missing.
    Ray((Position, Option<Met>, bool)),
}

mod sides {
    rustler::atoms! { top, bottom, north, south, east, west }
}

fn side(side: Side) -> Atom {
    match side {
        Side::Top => sides::top(),
        Side::Bottom => sides::bottom(),
        Side::North => sides::north(),
        Side::South => sides::south(),
        Side::East => sides::east(),
        Side::West => sides::west(),
    }
}

fn touched(touch: wyram_core::Touch) -> (u16, Atom, f64) {
    (touch.block, side(touch.side), touch.area)
}

#[rustler::nif(schedule = "DirtyCpu")]
fn read_blocks(
    data: Binary<'_>,
    positions: Vec<(usize, usize, usize)>,
) -> Result<Vec<u16>, &'static str> {
    if positions.len() > 4096 {
        return Err("oversized voxel batch");
    }
    positions
        .into_iter()
        .map(|(x, y, z)| {
            wyram_core::read_block(data.as_slice(), x, y, z).map_err(|_| "invalid voxel batch")
        })
        .collect()
}

#[rustler::nif(schedule = "DirtyCpu")]
fn compare_write_blocks<'a>(
    env: Env<'a>,
    data: Binary<'a>,
    edits: Vec<(usize, usize, usize, u16, u16)>,
) -> Result<Binary<'a>, &'static str> {
    wyram_core::batch::compare_write(data.as_slice(), &edits)
        .map(|bytes| binary_from_bytes(env, &bytes))
        .map_err(|_| "stale or invalid voxel batch")
}

#[rustler::nif(schedule = "DirtyCpu")]
fn liquid_positions(
    data: Binary<'_>,
    ids: Vec<u16>,
) -> Result<Vec<(usize, usize, usize)>, &'static str> {
    let data = wyram_core::ChunkData::parse(data.as_slice()).map_err(|_| "invalid chunk")?;
    let ids: std::collections::HashSet<_> = ids.into_iter().collect();
    Ok(data
        .blocks()
        .enumerate()
        .filter_map(|(i, id)| {
            ids.contains(&id)
                .then_some((i % 16, i / 256, (i / 16) % 16))
        })
        .collect())
}

#[rustler::nif(schedule = "DirtyCpu")]
fn sweep_packed(
    chunks: Vec<((i32, i32, i32), Binary<'_>)>,
    queries: Vec<Query>,
    noncolliding: Vec<u16>,
    connecting: Vec<(u16, u8, Vec<u16>)>,
) -> Result<Vec<QueryResult>, &'static str> {
    if queries.len() > 256 {
        return Err("oversized character batch");
    }
    let world = wyram_core::PackedWorld::new(
        chunks
            .iter()
            .map(|(key, bytes)| ([key.0, key.1, key.2], bytes.as_slice())),
    )?
    .with_noncolliding(&noncolliding);
    let shapes = wyram_core::shape::Shapes::new(connecting)?;
    let world = world.with_shapes(&shapes);
    queries
        .into_iter()
        .map(|query| match query {
            Query::Sweep((p, d, r, h)) => {
                let result = world.sweep(p.into(), d.into(), r, h)?;
                let touched = result.touched.map(|touch| touch.map(touched));
                Ok(QueryResult::Sweep((
                    result.position.into(),
                    result.blocked.into(),
                    result.unavailable,
                    touched.into(),
                )))
            }
            Query::Ray((_, from, by)) => {
                let ray = world.ray(from.into(), by.into())?;
                let hit = ray
                    .hit
                    .map(|hit| (hit.block, hit.side.map(side), hit.cell.into()));
                Ok(QueryResult::Ray((
                    ray.position.into(),
                    hit,
                    ray.unavailable,
                )))
            }
        })
        .collect()
}

/// How deep bodies are in liquid. `fills` holds the handle of a block, of its liquid, and how much of
/// the cell it fills.
#[rustler::nif(schedule = "DirtyCpu")]
fn immerse_bodies(
    chunks: Vec<((i32, i32, i32), Binary<'_>)>,
    bodies: Vec<((f64, f64, f64), f64, f64)>,
    fills: Vec<(u16, u16, f64)>,
) -> Result<Vec<Option<(u16, f64)>>, &'static str> {
    if bodies.len() > 256 {
        return Err("oversized character batch");
    }
    let fills = wyram_core::immersion::Fills::new(fills.into_iter())?;
    let world = wyram_core::PackedWorld::new(
        chunks
            .iter()
            .map(|(key, bytes)| ([key.0, key.1, key.2], bytes.as_slice())),
    )?;
    bodies
        .into_iter()
        .map(|((x, y, z), radius, height)| world.immersion(&fills, [x, y, z], radius, height))
        .collect()
}
rustler::init!("Elixir.Wyram.Engine.Native");
