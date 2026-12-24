pub mod batch;
mod chunk_data;
pub mod collision;
pub mod worldgen;
pub use chunk_data::{ChunkData, SINGLE_BYTE_COUNT};
pub use collision::PackedWorld;

pub const CHUNK_SIDE: usize = 16;
pub const BLOCK_COUNT: usize = CHUNK_SIDE * CHUNK_SIDE * CHUNK_SIDE;
pub const BYTE_COUNT: usize = BLOCK_COUNT * 2;

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum ChunkError {
    BadLength,
    OutOfBounds,
    Precondition,
}

#[inline]
pub fn index(x: usize, y: usize, z: usize) -> Result<usize, ChunkError> {
    if x >= CHUNK_SIDE || y >= CHUNK_SIDE || z >= CHUNK_SIDE {
        return Err(ChunkError::OutOfBounds);
    }
    Ok((y * CHUNK_SIDE + z) * CHUNK_SIDE + x)
}

pub fn read_block(data: &[u8], x: usize, y: usize, z: usize) -> Result<u16, ChunkError> {
    let data = ChunkData::parse(data)?;
    Ok(data.get(index(x, y, z)?))
}

/// The changed chunk, always as full data.
pub fn write_block(
    data: &[u8],
    x: usize,
    y: usize,
    z: usize,
    id: u16,
) -> Result<Vec<u8>, ChunkError> {
    let data = ChunkData::parse(data)?;
    let at = index(x, y, z)? * 2;
    let mut result = data.to_vec();
    result[at..at + 2].copy_from_slice(&id.to_le_bytes());
    Ok(result)
}

fn hash(seed: u64, x: i32, z: i32) -> u32 {
    let mut value = seed
        ^ (x as u32 as u64).wrapping_mul(0x9e37_79b9_7f4a_7c15)
        ^ (z as u32 as u64).wrapping_mul(0xbf58_476d_1ce4_e5b9);
    value ^= value >> 30;
    value = value.wrapping_mul(0xbf58_476d_1ce4_e5b9);
    value ^= value >> 27;
    value = value.wrapping_mul(0x94d0_49bb_1331_11eb);
    (value ^ (value >> 31)) as u32
}

pub fn terrain_height(seed: u64, x: i32, z: i32) -> i32 {
    let coarse = hash(seed, x.div_euclid(8), z.div_euclid(8)) % 7;
    let detail = hash(seed ^ 0x5941_472d, x, z) % 3;
    56 + coarse as i32 + detail as i32
}

/// Limits of `terrain_height`.
const HEIGHTS: [i32; 2] = [56, 64];

/// Data of one chunk, as described by `ChunkData`.
pub fn generate_chunk(seed: u64, cx: i32, cy: i32, cz: i32, palette: [u16; 3]) -> Vec<u8> {
    let low = cy * CHUNK_SIDE as i32;
    let high = low + CHUNK_SIDE as i32 - 1;
    if low > HEIGHTS[1] {
        return vec![0; SINGLE_BYTE_COUNT];
    }
    if high <= HEIGHTS[0] - 4 {
        return palette[2].to_le_bytes().to_vec();
    }
    let mut result = vec![0; BYTE_COUNT];
    for z in 0..CHUNK_SIDE {
        for x in 0..CHUNK_SIDE {
            let world_x = cx * CHUNK_SIDE as i32 + x as i32;
            let world_z = cz * CHUNK_SIDE as i32 + z as i32;
            let surface = terrain_height(seed, world_x, world_z);
            for y in 0..CHUNK_SIDE {
                let world_y = cy * CHUNK_SIDE as i32 + y as i32;
                let id = if world_y > surface {
                    0
                } else if world_y == surface {
                    palette[0]
                } else if world_y > surface - 4 {
                    palette[1]
                } else {
                    palette[2]
                };
                let at = index(x, y, z).expect("coordinates are in range") * 2;
                result[at..at + 2].copy_from_slice(&id.to_le_bytes());
            }
        }
    }
    result
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn generated_chunks_are_stable_and_are_correctly_addressed() {
        let palette = [17, 29, 43];
        let one = generate_chunk(7, -1, 3, 0, palette);
        assert_eq!(one, generate_chunk(7, -1, 3, 0, palette));
        assert_ne!(one, generate_chunk(7, 0, 3, 0, palette));
        assert_eq!(one.len(), BYTE_COUNT);
        assert_eq!(read_block(&one, 0, 0, 0), Ok(palette[2]));
    }

    #[test]
    fn layers_above_and_below_the_surface_are_single_blocks() {
        let palette = [17, 29, 43];
        for (cx, cz) in [(-1, 0), (7, -90), (300, 12)] {
            let layers = (-1..7).map(|cy| (cy, generate_chunk(7, cx, cy, cz, palette)));
            let mut singles = 0;
            for (cy, data) in layers {
                singles += usize::from(data.len() == SINGLE_BYTE_COUNT);
                for index in 0..BLOCK_COUNT {
                    let [x, y, z] = [index % 16, index / 256, index / 16 % 16];
                    let surface = terrain_height(7, cx * 16 + x as i32, cz * 16 + z as i32);
                    let depth = surface - (cy * 16 + y as i32);
                    let expected = match depth {
                        ..0 => 0,
                        0 => palette[0],
                        1..4 => palette[1],
                        _ => palette[2],
                    };
                    assert_eq!(read_block(&data, x, y, z), Ok(expected));
                }
            }
            assert_eq!(singles, 6);
        }
    }

    #[test]
    fn edit_changes_only_the_requested_block() {
        let original = generate_chunk(5, 0, 4, 0, [17, 29, 43]);
        let edited = write_block(&original, 2, 3, 4, 42).unwrap();
        assert_eq!(read_block(&edited, 2, 3, 4), Ok(42));
        assert_eq!(read_block(&original, 2, 3, 4), Ok(0));
        assert_eq!(read_block(&edited, 3, 3, 4), read_block(&original, 3, 3, 4));
        assert_eq!(
            write_block(&original, 16, 0, 0, 1),
            Err(ChunkError::OutOfBounds)
        );
    }
}

#[cfg(test)]
#[path = "collision_tests.rs"]
mod collision_tests;
