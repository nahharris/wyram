//! A face of distant terrain comes out of its 16 bytes as the mesher put it in. These run the
//! client's own `distant/packed.rs`, whose steps `packed.wgsl` repeats.
#[path = "../../../native/crates/wyram_client/src/distant/packed.rs"]
mod packed;
use crate::chunk_mesh::FACES;
use packed::*;

/// Blocks from the middle of the world to its border, see `World` in the engine.
const BORDER: i32 = 1_000_000;

fn below(end: i32) -> i32 {
    let value = kani::any();
    kani::assume((0..end).contains(&value));
    value
}

/// Any face that `cells_are_taken_from_the_tile` and the heights of a packet allow.
fn face(direction: usize) -> Face {
    let first = [below(CELLS), below(CELLS)];
    let cells = [below(CELLS) + 1, below(CELLS) + 1];
    kani::assume(first[0] + cells[0] <= CELLS && first[1] + cells[1] <= CELLS);
    let (id, clear, low, high): (u16, bool, i16, f32) = kani::any();
    kani::assume(high.is_finite());
    Face {
        // As `Paint::block` makes it.
        paint: u32::from(id) | (direction as u32) << 16 | u32::from(clear) << 19,
        water: kani::any(),
        first,
        cells,
        low: low.into(),
        high,
    }
}

#[kani::proof]
#[kani::solver(cadical)]
fn a_packed_face_keeps_its_corners() {
    let ring = below(6);
    let cell = 1 << ring;
    let at: [i32; 2] = kani::any();
    let farthest = BORDER / (CELLS * cell) + 1;
    kani::assume(at.iter().all(|at| (-farthest..=farthest).contains(at)));
    let direction = below(6) as usize;
    let number = below(4) as usize;
    let one = face(direction);
    let found = corner(
        tile([cell, at[0], at[1]], ring as u8),
        one.pack(),
        number as u32,
    );
    // The table of the mesher tells at which end of the face each corner lies.
    let ends = FACES[direction].1[number];
    for (axis, side) in [(0, 0), (2, 1)] {
        let far = if ends[axis] == 1.0 {
            one.cells[side]
        } else {
            0
        };
        let exact = (at[side] * CELLS + one.first[side] + far) * cell;
        assert!(found[axis] as i32 == exact, "a corner moved sideways");
        assert!(found[axis] == exact as f32, "a corner lies between blocks");
    }
    let height = if ends[1] == 1.0 {
        one.high
    } else {
        one.low as f32
    };
    assert!(
        found[1].to_bits() == height.to_bits(),
        "a corner moved up or down"
    );
    kani::cover!(
        ring == 0 && one.cells[0] == CELLS,
        "a whole tile of single blocks"
    );
    kani::cover!(
        ring == 5 && at[0] == -farthest,
        "the widest cells at the border"
    );
    kani::cover!(one.low == -4096 && one.high == 4096.0, "the highest wall");
    kani::cover!(one.high == 63.0 + 5.0 / 7.0, "flowing water");
}

#[kani::proof]
fn a_packed_face_keeps_its_paint_and_water() {
    let direction = below(6);
    let one = face(direction as usize);
    let record = one.pack();
    assert!(
        record[0] & PAINT == one.paint,
        "another block, direction or opacity"
    );
    assert!(
        (record[0] >> 16 & 7) as i32 == direction,
        "the shaders see another direction"
    );
    assert!(record[1] == one.water, "another liquid or surface");
    kani::cover!(
        one.paint as u16 == u16::MAX && one.cells == [CELLS; 2],
        "all bits in use"
    );
    kani::cover!(
        one.low < 0 && one.first == [CELLS - 1; 2],
        "a low face in the last cell"
    );
}

/// A partial block occupies one cell. Its insets never spill into paint,
/// the neighboring axis, the signed height or the first cell.
#[kani::proof]
fn partial_blocks_keep_their_insets() {
    let direction = below(6) as usize;
    let mut one = face(direction);
    one.cells = [1, 1];
    let ends = [(); 3].map(|_| [below(8) as u32, 16 - below(8) as u32]);
    let record = partial(one.pack(), ends);
    assert!(record[0] & PAINT == one.paint && record[1] == one.water);
    let i = below(4) as usize;
    let at = corner(tile([1, 0, 0], 0), record, i as u32);
    let far = FACES[direction].1[i];
    for (axis, side) in [(0, 0), (2, 1)] {
        let edge = ends[axis][far[axis] as usize];
        assert!(at[axis] == one.first[side] as f32 + edge as f32 / 16.0);
    }
    if far[1] == 0.0 {
        assert!(at[1] == one.low as f32 + ends[1][0] as f32 / 16.0);
    } else {
        assert!(at[1].to_bits() == one.high.to_bits());
    }
    kani::cover!(ends[0] == [7, 9] && one.low < 0);
}

/// The mesher only takes cells from rows of bits, so no face leaves its tile.
#[kani::proof]
fn cells_are_taken_from_the_tile() {
    let bits: u32 = kani::any();
    kani::assume(bits != 0);
    let (first, mask, width) = first_bits(bits);
    assert!(
        first >= 0 && width >= 1 && first + width <= CELLS,
        "a face leaves the tile"
    );
    let cell = below(CELLS);
    let taken = (first..first + width).contains(&cell);
    assert!(
        (mask >> cell & 1 == 1) == taken,
        "the mask and the cells differ"
    );
    assert!(
        !taken || bits >> cell & 1 == 1,
        "a face covers an empty cell"
    );
    kani::cover!(width == CELLS, "a whole row");
    kani::cover!(first == CELLS - 1, "the last cell");
}
