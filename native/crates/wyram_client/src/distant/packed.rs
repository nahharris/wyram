//! How the graphics card keeps the faces of a tile: 16 bytes for the tile, then 16 for each face.
//! `packed.wgsl` makes the corners from them in the same steps as `corner` here. The proofs in
//! `verification/kani` read this very file, so it depends on nothing else of the client.
//!
//! | Word | Bits | Of a face |
//! | --- | --- | --- |
//! | 0 | 0 to 19 | paint: block, direction and whether it is clear |
//! |   | 20 to 24, 25 to 29 | cells along X and along Z, less one |
//! | 1 | all | the liquid against it and the height of its surface, see `wet.rs` |
//! | 2 | 0 to 15 | height of the lower edge in blocks, signed |
//! |   | 16 to 20, 21 to 25 | first cell along X and along Z |
//! | 3 | all | height of the upper edge as a float |
//!
//! Heights are those of the world, as liquids can end at any part of a block. No step adds to them,
//! so nothing is rounded.

/// Cells along each side of a tile.
pub const CELLS: i32 = 32;
/// The bits of a paint that faces of tiles use. The others are free for their size.
pub const PAINT: u32 = 0xf_ffff;
/// The numbers of the first face and its corners come after the tile.
pub const FIRST: u32 = 1;

pub type Record = [u32; 4];

/// The corners of each direction in `chunk_mesh::FACES`, with three bits for each: whether it lies
/// at the far end along X, Y and Z. The shaders have the same numbers.
#[cfg(any(test, kani, diagnostics))]
pub const CORNERS: [u32; 6] = [0o5731, 0o0264, 0o3762, 0o5104, 0o4675, 0o1320];

/// A face in cells of its tile and in blocks of height.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Face {
    pub paint: u32,
    pub water: u32,
    /// First cell along X and Z.
    pub first: [i32; 2],
    /// Cells along X and Z. A face across an axis takes one there.
    pub cells: [i32; 2],
    pub low: i32,
    pub high: f32,
}

impl Face {
    pub fn pack(self) -> Record {
        let [x, z] = self.first;
        let [wide, deep] = self.cells;
        debug_assert!(self.paint & !PAINT == 0);
        debug_assert!(
            [x, z, wide - 1, deep - 1]
                .iter()
                .all(|v| (0..CELLS).contains(v))
        );
        debug_assert!(i16::try_from(self.low).is_ok());
        [
            self.paint | ((wide - 1) as u32) << 20 | ((deep - 1) as u32) << 25,
            self.water,
            u32::from(self.low as i16 as u16) | (x as u32) << 16 | (z as u32) << 21,
            self.high.to_bits(),
        ]
    }
}

/// One partial block. Word 2 bit 31 selects insets instead of a rectangle of cells.
/// Four three-bit insets in word 0 give the X and Z ends in sixteenths.
/// Word 2 bits 26..28 lift the bottom. The top stays an exact float.
pub fn partial(mut face: Record, [[x, right], [y, _], [z, back]]: [[u32; 2]; 3]) -> Record {
    face[0] |= x << 20 | (16 - right) << 23 | z << 26 | (16 - back) << 29;
    face[2] |= 1 << 31 | y << 26;
    face
}

/// Position, mask and length of the lowest group of set bits, which are cells in a row of a tile.
pub fn first_bits(bits: u32) -> (i32, u32, i32) {
    let first = bits.trailing_zeros();
    let width = (bits >> first).trailing_ones();
    let mask = (((1u64 << width) - 1) as u32) << first;
    (first as i32, mask, width as i32)
}

/// What all faces of a tile share: where it begins, the size of its cells and the number of its ring.
pub fn tile([cell, x, z]: [i32; 3], ring: u8) -> Record {
    let begin = |at: i32| (at * CELLS * cell) as u32;
    [begin(x), begin(z), cell as u32, u32::from(ring)]
}

/// One corner of a face as the shaders find it.
#[cfg(any(test, kani, diagnostics))]
pub fn corner(tile: Record, face: Record, corner: u32) -> [f32; 3] {
    let far = CORNERS[(face[0] >> 16 & 7) as usize] >> (corner * 3);
    if face[2] >> 31 != 0 {
        let axis = |i: usize, shift: u32, end: u32| {
            let start = tile[i] as i32 + ((face[2] >> (16 + 5 * i)) & 31) as i32;
            let inset = ((face[0] >> (shift + 3 * end)) & 7) as f32 / 16.0;
            start as f32 + if end == 0 { inset } else { 1.0 - inset }
        };
        let low = f32::from(face[2] as i16) + ((face[2] >> 26) & 7) as f32 / 16.0;
        return [
            axis(0, 20, far & 1),
            if far & 2 == 0 {
                low
            } else {
                f32::from_bits(face[3])
            },
            axis(1, 26, (far >> 2) & 1),
        ];
    }
    let along = |begin: u32, first: u32, cells: u32, far: u32| {
        let cell = (first & 31) + (far & 1) * ((cells & 31) + 1);
        (begin as i32 + (cell * tile[2]) as i32) as f32
    };
    let y = if far >> 1 & 1 == 0 {
        f32::from(face[2] as i16)
    } else {
        f32::from_bits(face[3])
    };
    [
        along(tile[0], face[2] >> 16, face[0] >> 20, far),
        y,
        along(tile[1], face[2] >> 21, face[0] >> 25, far >> 2),
    ]
}
