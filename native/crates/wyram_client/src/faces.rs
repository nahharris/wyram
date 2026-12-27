//! What the packed faces of chunks and of distant tiles share. `faces.wgsl` has the same for the
//! shaders. The proofs in `verification/kani` read this very file, so it depends on nothing else.

/// Each buffer holds one record for its chunk or tile, then one for each face.
pub type Record = [u32; 4];

/// The numbers of the first face and its corners come after the chunk or tile.
pub const FIRST: u32 = 1;

/// The corners of each direction in `chunk_mesh::FACES`, with three bits for each: whether it lies
/// at the far end along X, Y and Z. The shaders have the same numbers.
#[cfg(any(test, kani, diagnostics))]
pub const CORNERS: [u32; 6] = [0o5731, 0o0264, 0o3762, 0o5104, 0o4675, 0o1320];

/// Whether a corner lies at the far end of its face along X, Y and Z. The paint tells the direction.
#[cfg(any(test, kani, diagnostics))]
pub fn far_ends(paint: u32, corner: u32) -> [bool; 3] {
    let ends = CORNERS[(paint >> 16 & 7) as usize] >> (corner * 3);
    [ends & 1 != 0, ends & 2 != 0, ends & 4 != 0]
}
