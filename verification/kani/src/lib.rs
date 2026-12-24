#[cfg(kani)]
mod columns;

#[cfg(kani)]
mod heights;

#[cfg(kani)]
mod near;

#[cfg(kani)]
mod place;

#[cfg(kani)]
#[kani::proof]
fn packed_address() {
    use wyram_core::{ChunkError, index};

    let (x, y, z): (usize, usize, usize) = kani::any();
    let result = index(x, y, z);
    if x < 16 && y < 16 && z < 16 {
        let i = result.expect("valid coordinate rejected");
        assert!(i < 4096, "outside the chunk");
        // Same inverse as Packed.decode, independent of the production formula.
        assert!((i % 16, i / 256, (i / 16) % 16) == (x, y, z), "wrong voxel");
    } else {
        assert!(
            matches!(result, Err(ChunkError::OutOfBounds)),
            "invalid coordinate accepted"
        );
    }
}
