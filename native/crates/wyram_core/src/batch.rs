use crate::{BLOCK_COUNT, ChunkData, ChunkError, index, put};

/// Check the whole batch before copying, so stale or duplicate edits are atomic failures.
/// The changed chunk is always full data.
pub fn compare_write(
    data: &[u8],
    edits: &[(usize, usize, usize, u16, u16)],
) -> Result<Vec<u8>, ChunkError> {
    let data = ChunkData::parse(data)?;
    if edits.len() > BLOCK_COUNT {
        return Err(ChunkError::BadLength);
    }
    let mut visited = [false; BLOCK_COUNT];
    for &(x, y, z, expected, _) in edits {
        let at = index(x, y, z)?;
        if visited[at] || data.get(at) != expected {
            return Err(ChunkError::Precondition);
        }
        visited[at] = true;
    }
    let mut changed = data.to_vec();
    for &(x, y, z, _, id) in edits {
        put(&mut changed, index(x, y, z)?, id);
    }
    Ok(changed)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::{BYTE_COUNT, read_block};
    #[test]
    fn stale_or_duplicate_edits_cannot_partially_change_a_chunk() {
        let data = vec![0; BYTE_COUNT];
        let edits = [(0, 0, 0, 0, 10), (15, 15, 15, 0, 11)];
        let changed = compare_write(&data, &edits).unwrap();
        assert_eq!(read_block(&changed, 0, 0, 0), Ok(10));
        assert_eq!(read_block(&changed, 15, 15, 15), Ok(11));
        assert_eq!(
            compare_write(&changed, &edits),
            Err(ChunkError::Precondition)
        );
        assert_eq!(
            compare_write(&data, &[edits[0], edits[0]]),
            Err(ChunkError::Precondition)
        );
        assert_eq!(read_block(&data, 0, 0, 0), Ok(0));
    }
}
