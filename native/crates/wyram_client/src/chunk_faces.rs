//! How the graphics card keeps the solid faces of a loaded chunk: 16 bytes for the chunk, then 16
//! for each face. `chunk_faces.wgsl` makes the corners from them in the same steps as `corner` here.
//! The proofs in `verification/kani` read this very file, so it needs only `faces.rs`.
//!
//! | Word | Bits | Of a face |
//! | --- | --- | --- |
//! | 0 | 0 to 21 | paint: block, direction, and whether it is submerged or wet |
//! |   | 22 | whether its corners go around the other way |
//! |   | 23 to 31 | west end |
//! | 1 | 0 to 8, 9 to 17, 18 to 26 | east, north and south end |
//! | 2, 3 | all | heights of the lower and the upper edge as floats |
//!
//! Ends along X and Z are counted from the chunk in sixteenths of a block, the finest step of any
//! shape. Heights are those of the world as the mesher rounded them, because liquids can end at any
//! part of a block. No step rounds anything.
use crate::faces::far_ends;
pub use crate::faces::{FIRST, Record};

/// Sixteenths of a block along each side of a chunk.
const SIDE: i32 = 256;
/// The bits of a paint that solid faces use.
pub const PAINT: u32 = 0x3f_ffff;
const TURNED: u32 = 22;

/// What all faces of a chunk share: where it begins along X and Z.
pub fn chunk([x, _, z]: [i32; 3]) -> Record {
    [(x * SIDE) as u32, (z * SIDE) as u32, 0, 0]
}

/// The record of a face with these corners, in the order of the mesher.
pub fn pack(chunk: Record, corners: [[f32; 3]; 4], paint: u32) -> Record {
    debug_assert!(paint & !PAINT == 0);
    let [first, next, across, _] = corners;
    // The second corner of a side lies above the first one. That of a top or an underside lies
    // beside it along Z. The inner face of an opaque liquid has the other neighbor there.
    let along = if paint >> 17 & 3 == 1 { 2 } else { 1 };
    let turned = first[along] == next[along];
    let ends = |axis: usize, begin: u32| {
        let end = |corner: [f32; 3]| (corner[axis] * 16.0) as i32 - begin as i32;
        let (a, b) = (end(first), end(across));
        debug_assert!((0..=SIDE).contains(&a) && (0..=SIDE).contains(&b));
        [a.min(b) as u32, a.max(b) as u32]
    };
    let [west, east] = ends(0, chunk[0]);
    let [north, south] = ends(2, chunk[1]);
    // The first corner is always at the lower edge and the one across from it at the upper.
    [
        paint | u32::from(turned) << TURNED | west << 23,
        east | north << 9 | south << 18,
        first[1].to_bits(),
        across[1].to_bits(),
    ]
}

/// The direction in which a face is seen from the front, as an index in `chunk_mesh::FACES`. The inner
/// face of a liquid looks the other way than its paint tells.
pub fn look(face: Record) -> u32 {
    (face[0] >> 16 & 7) ^ (face[0] >> TURNED & 1)
}

/// One corner of a face as the shaders find it.
pub fn corner(chunk: Record, face: Record, corner: u32) -> [f32; 3] {
    let corner = (corner * (1 + 2 * (face[0] >> TURNED & 1))) & 3;
    let far = far_ends(face[0], corner);
    let place = |begin: u32, low: u32, high: u32, far: bool| {
        let end = if far { high } else { low } & 511;
        // Up to the border of the world, a float holds every sixteenth.
        (begin as i32 + end as i32) as f32 * 0.0625
    };
    [
        place(chunk[0], face[0] >> 23, face[1], far[0]),
        f32::from_bits(face[if far[1] { 3 } else { 2 }]),
        place(chunk[1], face[1] >> 9, face[1] >> 18, far[2]),
    ]
}
