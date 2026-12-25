//! Browser counterpart of wyram_nif. Elixir still owns the world and each edit.
mod motion;
mod settings;
mod worldgen;

use erltf::OwnedTerm as Term;
use serde::{Deserialize, Serialize};
use std::collections::HashSet;
use wasm_bindgen::prelude::*;
use wyram_core::{CHUNK_SIDE, ChunkData};

type Reply = Result<Term, JsValue>;
type Position = (usize, usize, usize);
type Chunks<'a> = Vec<([i32; 3], &'a [u8])>;
const BLOCK_ERROR: &str = "invalid chunk or block position";

fn arg<'a, T: Deserialize<'a>>(term: &'a Term) -> Result<T, JsValue> {
    erltf_serde::from_term(term).map_err(|e| JsValue::from_str(&e.to_string()))
}

fn value<T: Serialize>(result: T) -> Reply {
    erltf_serde::to_term(&result).map_err(|e| JsValue::from_str(&e.to_string()))
}

fn error(reason: &str) -> Term {
    Term::error_tuple(Term::Binary(reason.as_bytes().to_vec()))
}

fn reply<T: Serialize>(result: Result<T, &'static str>) -> Reply {
    match result {
        Ok(v) => Ok(Term::ok_tuple(value(v)?)),
        Err(reason) => Ok(error(reason)),
    }
}

fn binary(bytes: Vec<u8>) -> Term {
    Term::ok_tuple(Term::Binary(bytes))
}

// OTP uses SMALL_BIG_EXT even for a signed 64-bit coordinate or a 32-bit salt.
// erltf_serde only accepts BigInt for u64, not i64 or an untagged placement.
// Leave seeds above i64::MAX as BigInt so their high bit is preserved.
fn normalize_integers(term: &mut Term) {
    match term {
        Term::BigInt(n) if n.digits.len() <= 8 => {
            let mut bytes = [0; 8];
            bytes[..n.digits.len()].copy_from_slice(&n.digits);
            let magnitude = i128::from(u64::from_le_bytes(bytes));
            let signed = if n.sign.is_negative() {
                -magnitude
            } else {
                magnitude
            };
            if let Ok(value) = i64::try_from(signed) {
                *term = Term::Integer(value);
            }
        }
        Term::List(items) | Term::Tuple(items) => items.iter_mut().for_each(normalize_integers),
        Term::Map(map) => map.values_mut().for_each(normalize_integers),
        _ => {}
    }
}

/// Uncompressed ETF in both directions. Invalid calls throw. Gameplay errors are Elixir terms.
#[wasm_bindgen]
pub fn invoke(op: &str, args: &[u8]) -> Result<Vec<u8>, JsValue> {
    let Term::List(mut args) =
        erltf::decode(args).map_err(|e| JsValue::from_str(&e.to_string()))?
    else {
        return Err(JsValue::from_str("expected a list of native arguments"));
    };
    if matches!(op, "air_at" | "compile_generator") {
        args.iter_mut().for_each(normalize_integers);
    }
    let result = dispatch(op, &args)?;
    erltf::encode(&result).map_err(|e| JsValue::from_str(&e.to_string()))
}

fn dispatch(op: &str, args: &[Term]) -> Reply {
    match (op, args) {
        ("generate_chunk", [seed, x, y, z, surface, soil, rock]) => {
            Ok(Term::Binary(wyram_core::generate_chunk(
                arg(seed)?,
                arg(x)?,
                arg(y)?,
                arg(z)?,
                [arg(surface)?, arg(soil)?, arg(rock)?],
            )))
        }
        ("read_block", [data, x, y, z]) => reply(
            wyram_core::read_block(arg(data)?, arg(x)?, arg(y)?, arg(z)?).map_err(|_| BLOCK_ERROR),
        ),
        ("write_block", [data, x, y, z, id]) => {
            Ok(
                wyram_core::write_block(arg(data)?, arg(x)?, arg(y)?, arg(z)?, arg(id)?)
                    .map_or_else(|_| error(BLOCK_ERROR), binary),
            )
        }
        ("read_blocks", [data, positions]) => {
            let data = arg(data)?;
            let positions: Vec<Position> = arg(positions)?;
            if positions.len() > 4096 {
                return Ok(error("oversized voxel batch"));
            }
            reply(
                positions
                    .into_iter()
                    .map(|(x, y, z)| {
                        wyram_core::read_block(data, x, y, z).map_err(|_| "invalid voxel batch")
                    })
                    .collect::<Result<Vec<_>, _>>(),
            )
        }
        ("compare_write_blocks", [data, edits]) => {
            let edits: Vec<_> = arg(edits)?;
            Ok(wyram_core::batch::compare_write(arg(data)?, &edits)
                .map_or_else(|_| error("stale or invalid voxel batch"), binary))
        }
        ("liquid_positions", [data, ids]) => {
            let Ok(chunk) = ChunkData::parse(arg(data)?) else {
                return Ok(error("invalid chunk"));
            };
            let ids: HashSet<u16> = arg(ids)?;
            let positions = chunk.blocks().enumerate().filter_map(|(i, id)| {
                ids.contains(&id).then_some((
                    i % CHUNK_SIDE,
                    i / (CHUNK_SIDE * CHUNK_SIDE),
                    i / CHUNK_SIDE % CHUNK_SIDE,
                ))
            });
            reply(Ok(positions.collect::<Vec<_>>()))
        }
        ("immerse_bodies", [chunks, bodies, fills]) => {
            reply(motion::immerse(arg(chunks)?, arg(bodies)?, arg(fills)?))
        }
        ("sweep_packed", [chunks, queries, noncolliding, connecting]) => reply(motion::sweep(
            arg(chunks)?,
            arg(queries)?,
            arg(noncolliding)?,
            arg(connecting)?,
        )),
        ("compile_generator", [seed, settings]) => {
            reply(worldgen::compile(arg(seed)?, arg(settings)?))
        }
        _ => worldgen::dispatch(op, args),
    }
}
