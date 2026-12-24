//! Shows changes made by players in distant terrain. Saved chunks are compared with
//! what the generator made, so untouched ground keeps its usual shape around them.
use super::Generator;
use crate::{CHUNK_SIDE, ChunkData, ChunkError};
use std::collections::HashMap;

/// A chunk that differs from the generated one: its key and data.
pub type Edit<'a> = ([i32; 3], &'a [u8]);

struct Change {
    y: i32,
    id: u16,
    /// Fills air as well, instead of only replacing blocks.
    fills: bool,
}

/// Changed layers of the cells that edits reach, by position in cells.
#[derive(Default)]
pub struct Changes(HashMap<[i32; 2], Vec<Change>>);

impl Changes {
    /// `edits` may lie anywhere; only those between the two cells are read.
    pub fn new(
        g: &Generator,
        cell: i32,
        [first, last]: [[i32; 2]; 2],
        edits: &[Edit<'_>],
    ) -> Result<Self, &'static str> {
        let side = CHUNK_SIDE as i32;
        let near = |key: &[i32; 3]| {
            [0, 1].into_iter().all(|i| {
                let start = key[i * 2] * (side / cell);
                start <= last[i] && start + side / cell > first[i]
            })
        };
        let edits: Vec<_> = edits
            .iter()
            .filter(|(key, _)| near(key))
            .map(|(key, data)| Ok((*key, ChunkData::parse(data)?)))
            .collect::<Result<_, ChunkError>>()
            .map_err(|_| "invalid edited chunk")?;
        let mut changes = Self::default();
        for batch in edits.chunks(32) {
            let keys: Vec<_> = batch.iter().map(|(key, _)| *key).collect();
            for ((key, data), generated) in batch.iter().zip(g.chunks(&keys)?) {
                let generated = ChunkData::parse(&generated).map_err(|_| "invalid chunk")?;
                changes.compare(cell, *key, &data.to_vec(), &generated.to_vec());
            }
        }
        Ok(changes)
    }

    fn compare(&mut self, cell: i32, key: [i32; 3], data: &[u8], generated: &[u8]) {
        let size = cell as usize;
        let layer = CHUNK_SIDE * CHUNK_SIDE * 2;
        let pairs = data.chunks_exact(layer).zip(generated.chunks_exact(layer));
        for (y, (now, before)) in pairs.enumerate().filter(|(_, (a, b))| a != b) {
            for z in (0..CHUNK_SIDE).step_by(size) {
                for x in (0..CHUNK_SIDE).step_by(size) {
                    let blocks = (0..size * size).map(|i| {
                        let at = ((z + i / size) * CHUNK_SIDE + x + i % size) * 2;
                        let read = |layer: &[u8]| u16::from_le_bytes([layer[at], layer[at + 1]]);
                        (read(before), read(now))
                    });
                    if let Some((id, fills)) = summarize(size, blocks) {
                        let place = [(key[0], x), (key[2], z)]
                            .map(|(chunk, at)| (chunk * CHUNK_SIDE as i32 + at as i32) / cell);
                        let y = key[1] * CHUNK_SIDE as i32 + y as i32;
                        self.0
                            .entry(place)
                            .or_default()
                            .push(Change { y, id, fills });
                    }
                }
            }
        }
    }

    /// Changes one column of blocks that starts at height `low`.
    pub fn apply(&self, place: [i32; 2], low: i32, ids: &mut [u16]) {
        for change in self.0.get(&place).into_iter().flatten() {
            let id = usize::try_from(change.y - low)
                .ok()
                .and_then(|y| ids.get_mut(y));
            if let Some(id) = id
                && (change.fills || *id > 0)
            {
                *id = change.id;
            }
        }
    }
}

/// What one layer of a cell shows, if it changed, and whether that also fills air.
/// Each block is given as it was generated and as it is now.
fn summarize(size: usize, blocks: impl Iterator<Item = (u16, u16)> + Clone) -> Option<(u16, bool)> {
    if blocks.clone().all(|(before, now)| before == now) {
        return None;
    }
    let built = blocks
        .clone()
        .filter(|(before, now)| *before == 0 && *now > 0);
    // Half the length of a wall one block thick is enough to show it.
    if built.clone().count() * 2 >= size {
        return Some((most_common(built.map(|(_, now)| now)), true));
    }
    let dug = blocks.clone().any(|(before, now)| before > 0 && now == 0);
    let air = blocks.clone().filter(|(_, now)| *now == 0).count();
    if dug && air * 2 >= size * size {
        return Some((0, false));
    }
    let id = most_common(blocks.map(|(_, now)| now).filter(|id| *id > 0));
    (id > 0).then_some((id, false))
}

fn most_common(ids: impl Iterator<Item = u16>) -> u16 {
    let mut counts: Vec<(u32, u16)> = Vec::new();
    for id in ids {
        match counts.iter_mut().find(|(_, other)| *other == id) {
            Some((count, _)) => *count += 1,
            None => counts.push((1, id)),
        }
    }
    counts.into_iter().max().map_or(0, |(_, id)| id)
}
