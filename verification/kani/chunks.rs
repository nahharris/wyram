//! Chunk data, edits and the simple hills. Part of `wyram_core` for Kani only.
use super::*;

/// Columns of distant tiles.
#[path = "src/columns.rs"]
mod columns;
/// Heights of the ground, as the client keeps them.
#[path = "src/heights.rs"]
mod heights;
/// Near chunks and rings of the client.
#[path = "src/near.rs"]
mod near;
/// The rules of the client for places. They need nothing from this crate.
#[path = "src/place.rs"]
mod places;
/// Which shadow maps the client draws in a frame. They need nothing from this crate.
#[path = "src/shadows.rs"]
mod shadows;
/// Clouds and weather of the client. They need nothing from this crate.
#[path = "src/sky.rs"]
mod sky;
/// The highest ground that the client tells the light. It needs nothing from this crate.
#[path = "src/top.rs"]
mod top;

/// The place of an index in full data. Same inverse as `Packed.decode` in Lean,
/// independent of the production formula.
fn place(i: usize) -> [usize; 3] {
    [i % 16, i / 256, (i / 16) % 16]
}

fn any_index() -> usize {
    let i = kani::any();
    kani::assume(i < BLOCK_COUNT);
    i
}

#[kani::proof]
fn packed_address() {
    let (x, y, z): (usize, usize, usize) = kani::any();
    let result = index(x, y, z);
    if x < 16 && y < 16 && z < 16 {
        let i = result.expect("valid coordinate rejected");
        assert!(i < 4096, "outside the chunk");
        assert!(place(i) == [x, y, z], "wrong voxel");
    } else {
        assert!(
            matches!(result, Err(ChunkError::OutOfBounds)),
            "invalid coordinate accepted"
        );
    }
}

/// Data of any size that fits in the solver's address space, with any content.
fn any_data() -> &'static [u8] {
    let size: usize = kani::any();
    kani::assume(size > 0 && size < 1 << 40);
    let layout = std::alloc::Layout::array::<u8>(size).unwrap();
    // The solver treats fresh memory as arbitrary bytes.
    let start = unsafe { std::alloc::alloc(layout) };
    kani::assume(!start.is_null());
    unsafe { std::slice::from_raw_parts(start, size) }
}

#[kani::proof]
fn only_two_sizes_are_chunk_data() {
    let data = any_data();
    kani::cover!(data.len() > BYTE_COUNT, "larger data is considered");
    match ChunkData::parse(data) {
        Ok(ChunkData::Single(id)) => {
            assert!(data.len() == 2, "wrong size taken for a single block");
            assert!(id == u16::from(data[0]) + 256 * u16::from(data[1]));
        }
        Ok(ChunkData::Full(_)) => assert!(data.len() == 8192, "wrong size taken for full data"),
        Err(error) => {
            assert!(error == ChunkError::BadLength);
            assert!(data.len() != 2 && data.len() != 8192, "valid size refused");
        }
    }
    assert!(matches!(ChunkData::parse(&[]), Err(ChunkError::BadLength)));
}

#[kani::proof]
fn a_single_block_is_at_every_place() {
    let id: u16 = kani::any();
    let single = id.to_le_bytes();
    let (x, y, z) = kani::any();
    let read = read_block(&single, x, y, z);
    if x < 16 && y < 16 && z < 16 {
        assert!(read == Ok(id), "a place holds another block");
    } else {
        assert!(read == Err(ChunkError::OutOfBounds));
    }
}

/// `only_two_sizes_are_chunk_data` says which data gives `Single`, and
/// `full_data_holds_two_bytes_for_each_place` what the bytes mean.
#[kani::proof]
#[kani::unwind(4097)]
fn a_single_block_expands_to_every_place() {
    let id: u16 = kani::any();
    let full = ChunkData::Single(id).to_vec();
    assert!(full.len() == 8192, "expanded to a wrong size");
    let [low, high] = id.to_le_bytes();
    // Known indices, because an unknown one needs far too much memory here.
    for i in 0..BLOCK_COUNT {
        assert!(
            full[2 * i] == low && full[2 * i + 1] == high,
            "expanded wrongly"
        );
    }
}

#[kani::proof]
fn full_data_holds_two_bytes_for_each_place() {
    let bytes: [u8; BYTE_COUNT] = kani::any();
    let i = any_index();
    let [x, y, z] = place(i);
    let expected = u16::from(bytes[2 * i]) + 256 * u16::from(bytes[2 * i + 1]);
    assert!(read_block(&bytes, x, y, z) == Ok(expected), "wrong block");
    let copy = ChunkData::parse(&bytes).unwrap().to_vec();
    assert!(copy.len() == 8192 && copy[2 * i] == bytes[2 * i]);
    assert!(copy[2 * i + 1] == bytes[2 * i + 1], "changed by copying");
}

struct Watched(std::cell::Cell<usize>);
unsafe impl Sync for Watched {}
static WATCHED: Watched = Watched(std::cell::Cell::new(0));

/// `ChunkData::to_vec` as the two proofs above describe it, for the watched place. All
/// other bytes are arbitrary, so copying them costs the solver nothing.
fn known_copy<'a>(data: ChunkData<'a>) -> Vec<u8>
where
    'a: 'a,
{
    let i = WATCHED.0.get();
    let mut copy = Vec::with_capacity(BYTE_COUNT);
    // The solver treats fresh memory as arbitrary bytes.
    unsafe { copy.set_len(BYTE_COUNT) };
    kani::assume([copy[2 * i], copy[2 * i + 1]] == data.get(i).to_le_bytes());
    copy
}

/// Compares every block before and after with one arbitrary place `i`.
fn one_block_changes(data: &[u8]) {
    let (x, y, z, id) = kani::any();
    let i = any_index();
    WATCHED.0.set(i);
    let [a, b, c] = place(i);
    let before = read_block(data, a, b, c);
    match write_block(data, x, y, z, id) {
        Ok(edited) => {
            assert!(x < 16 && y < 16 && z < 16, "edited outside the chunk");
            assert!(edited.len() == 8192, "an edit gives full data");
            let changed = [a, b, c] == [x, y, z];
            kani::cover!(changed, "the edited place is considered");
            kani::cover!(!changed, "another place is considered");
            let expected = if changed { Ok(id) } else { before };
            assert!(read_block(&edited, a, b, c) == expected, "wrong edit");
        }
        Err(error) => {
            assert!(error == ChunkError::OutOfBounds);
            assert!(x >= 16 || y >= 16 || z >= 16, "valid edit refused");
        }
    }
}

#[kani::proof]
#[kani::stub(ChunkData::to_vec, known_copy)]
fn an_edit_of_a_plain_chunk_changes_one_block() {
    one_block_changes(&kani::any::<[u8; 2]>());
}

#[kani::proof]
#[kani::stub(ChunkData::to_vec, known_copy)]
fn an_edit_of_a_full_chunk_changes_one_block() {
    one_block_changes(&kani::any::<[u8; BYTE_COUNT]>());
}

/// Up to three edits at once, of a plain chunk.
#[kani::proof]
#[kani::unwind(5)]
#[kani::stub(ChunkData::to_vec, known_copy)]
fn a_batch_changes_exactly_its_blocks_or_nothing() {
    let id: u16 = kani::any();
    let all: [(usize, usize, usize, u16, u16); 3] = kani::any();
    let count: usize = kani::any();
    kani::assume(count <= 3);
    let edits = &all[..count];
    let inside = edits.iter().all(|e| e.0 < 16 && e.1 < 16 && e.2 < 16);
    let at = |i: usize| (all[i].0, all[i].1, all[i].2);
    let twice = (count > 1 && at(0) == at(1)) || (count > 2 && (at(0) == at(2) || at(1) == at(2)));
    let fresh = edits.iter().all(|e| e.3 == id);
    let i = any_index();
    WATCHED.0.set(i);
    let [x, y, z] = place(i);
    match batch::compare_write(&id.to_le_bytes(), edits) {
        Ok(changed) => {
            assert!(inside && fresh && !twice, "a bad batch was accepted");
            assert!(changed.len() == 8192);
            let edit = edits.iter().find(|e| (e.0, e.1, e.2) == (x, y, z));
            kani::cover!(edit.is_some() && count == 3, "three edits are considered");
            let expected = edit.map_or(id, |e| e.4);
            assert!(read_block(&changed, x, y, z) == Ok(expected), "wrong batch");
        }
        Err(_) => assert!(!inside || !fresh || twice, "a good batch was refused"),
    }
}

#[kani::proof]
fn a_plain_hill_holds_one_block() {
    let (seed, x, z) = kani::any();
    let surface = terrain_height(seed, x, z);
    let palette = kani::any();
    let low: i32 = kani::any();
    let y: i32 = kani::any();
    kani::assume(low < i32::MAX - 15 && y >= low && y <= low + 15);
    if let Some(id) = plain_hill(low, palette) {
        kani::cover!(id == 0, "air");
        kani::cover!(id > 0, "rock");
        assert!(hill_block(y, surface, palette) == id, "not plain");
    }
}
