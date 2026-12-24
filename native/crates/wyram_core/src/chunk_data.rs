use crate::{BLOCK_COUNT, BYTE_COUNT, ChunkError};

/// Size of the data of a chunk that holds only one kind of block.
pub const SINGLE_BYTE_COUNT: usize = 2;

/// The blocks of a chunk. Their data is either one block for every place, or a single
/// block that fills the chunk. Data of any other size is an error.
#[derive(Clone, Copy, Debug)]
pub enum ChunkData<'a> {
    Single(u16),
    Full(&'a [[u8; 2]; BLOCK_COUNT]),
}

impl<'a> ChunkData<'a> {
    pub fn parse(data: &'a [u8]) -> Result<Self, ChunkError> {
        match data.len() {
            SINGLE_BYTE_COUNT => Ok(Self::Single(u16::from_le_bytes([data[0], data[1]]))),
            BYTE_COUNT => {
                let blocks = data.as_chunks().0;
                Ok(Self::Full(
                    blocks.try_into().map_err(|_| ChunkError::BadLength)?,
                ))
            }
            _ => Err(ChunkError::BadLength),
        }
    }

    /// The block at a place, counted as in full data.
    #[inline]
    pub fn get(self, index: usize) -> u16 {
        match self {
            Self::Single(id) => id,
            Self::Full(blocks) => u16::from_le_bytes(blocks[index]),
        }
    }

    pub fn blocks(self) -> impl Iterator<Item = u16> {
        (0..BLOCK_COUNT).map(move |index| self.get(index))
    }

    /// Full data, with one block for every place.
    pub fn to_vec(self) -> Vec<u8> {
        match self {
            Self::Single(id) => id.to_le_bytes().repeat(BLOCK_COUNT),
            Self::Full(blocks) => blocks.as_flattened().to_vec(),
        }
    }
}
