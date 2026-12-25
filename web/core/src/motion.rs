use crate::Chunks;
use erltf_serde::elixir::AtomValue;
use serde::{Deserialize, Serialize};
use wyram_core::{PackedWorld, Side, immersion::Fills, shape::Shapes};

type Vector = [f64; 3];
type Atom = AtomValue<'static>;
type Contact = Option<(u16, Atom, f64)>;
type Hit = Option<(u16, Option<Atom>, [i32; 3])>;

#[derive(Deserialize)]
#[serde(untagged)]
pub enum Query {
    Sweep(Vector, Vector, f64, f64),
    Ray(RayTag, Vector, Vector),
}

#[derive(Deserialize)]
pub enum RayTag {
    #[serde(rename = "ray")]
    Ray,
}

#[derive(Serialize)]
#[serde(untagged)]
pub enum ResultWire {
    Sweep(Vector, [bool; 3], bool, [Contact; 3]),
    Ray(Vector, Hit, bool),
}

fn side(side: Side) -> Atom {
    AtomValue(match side {
        Side::Top => "top",
        Side::Bottom => "bottom",
        Side::North => "north",
        Side::South => "south",
        Side::East => "east",
        Side::West => "west",
    })
}

pub fn sweep(
    chunks: Chunks<'_>,
    queries: Vec<Query>,
    noncolliding: Vec<u16>,
    connecting: Vec<(u16, u8, Vec<u16>)>,
) -> Result<Vec<ResultWire>, &'static str> {
    if queries.len() > 256 {
        return Err("oversized character batch");
    }
    let world = PackedWorld::new(chunks.into_iter())?.with_noncolliding(&noncolliding);
    let shapes = Shapes::new(connecting)?;
    let world = world.with_shapes(&shapes);
    queries
        .into_iter()
        .map(|query| match query {
            Query::Sweep(p, d, r, h) => {
                let result = world.sweep(p, d, r, h)?;
                let touched = result
                    .touched
                    .map(|contact| contact.map(|t| (t.block, side(t.side), t.area)));
                Ok(ResultWire::Sweep(
                    result.position,
                    result.blocked,
                    result.unavailable,
                    touched,
                ))
            }
            Query::Ray(_, from, by) => {
                let ray = world.ray(from, by)?;
                let hit = ray.hit.map(|hit| (hit.block, hit.side.map(side), hit.cell));
                Ok(ResultWire::Ray(ray.position, hit, ray.unavailable))
            }
        })
        .collect()
}

pub fn immerse(
    chunks: Chunks<'_>,
    bodies: Vec<(Vector, f64, f64)>,
    fills: Vec<(u16, u16, f64)>,
) -> Result<Vec<Option<(u16, f64)>>, &'static str> {
    if bodies.len() > 256 {
        return Err("oversized character batch");
    }
    let fills = Fills::new(fills.into_iter())?;
    let world = PackedWorld::new(chunks.into_iter())?;
    bodies
        .into_iter()
        .map(|(p, r, h)| world.immersion(&fills, p, r, h))
        .collect()
}
