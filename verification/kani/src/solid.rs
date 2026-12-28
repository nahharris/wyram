//! A solid face of a loaded chunk comes out of its 16 bytes as the mesher put it in. These run the
//! client's own `chunk_faces.rs`, whose steps `chunk_faces.wgsl` repeats.
use crate::chunk_faces::{PAINT, chunk, corner, look, pack};
use crate::chunk_mesh::FACES;

/// Chunks from the middle of the world to its border, see `World` in the engine, and one more.
const BORDER: i32 = 1_000_000 / 16 + 1;

fn below(end: i32) -> i32 {
    let value = kani::any();
    kani::assume((0..end).contains(&value));
    value
}

/// Both ends of a box along X or Z in sixteenths of its chunk. No box is flat.
fn ends() -> [i32; 2] {
    let ends = [below(257), below(257)];
    kani::assume(ends[0] < ends[1]);
    ends
}

fn at_the_border() -> i32 {
    let at = kani::any();
    kani::assume((-BORDER..=BORDER).contains(&at));
    at
}

#[kani::proof]
#[kani::solver(cadical)]
fn a_solid_face_keeps_its_corners() {
    let key = [at_the_border(), kani::any(), at_the_border()];
    let beside = [ends(), ends()];
    // Heights are whatever the mesher rounded them to.
    let heights: [f32; 2] = kani::any();
    kani::assume(heights.iter().all(|height| height.is_finite()) && heights[0] < heights[1]);
    // As `boxed` in the mesher adds the origin of a chunk to an edge. Whole blocks are the same.
    let place = |at: i32, end: i32| (at * 16) as f32 + (f64::from(end) / 16.0) as f32;
    let ends = [
        beside[0].map(|end| place(key[0], end)),
        heights,
        beside[1].map(|end| place(key[2], end)),
    ];
    let direction = below(6) as usize;
    let mut corners = FACES[direction]
        .1
        .map(|corner| [0, 1, 2].map(|axis| ends[axis][usize::from(corner[axis] == 1.0)]));
    // An opaque liquid also has its inner faces, which go around the other way.
    let inner: bool = kani::any();
    if inner {
        corners.swap(1, 3);
    }
    let begin = chunk(key);
    let record = pack(begin, corners, (direction as u32) << 16);
    // Faces that point away from the eye are left out by the way that they look.
    let front = FACES[look(record) as usize].0;
    let side = if inner { -1 } else { 1 };
    assert!(
        front == FACES[direction].0.map(|v| v * side),
        "a face is seen from the wrong side"
    );
    let number = below(4) as usize;
    let found = corner(begin, record, number as u32);
    let expected = corners[number];
    assert!(
        found[0].to_bits() == expected[0].to_bits() && found[2].to_bits() == expected[2].to_bits(),
        "a corner moved sideways"
    );
    assert!(
        found[1].to_bits() == expected[1].to_bits(),
        "a corner moved up or down"
    );
    kani::cover!(inner && number == 1, "a face seen from inside");
    kani::cover!(
        beside[0] == [0, 256] && beside[1] == [0, 256] && key[0] == -BORDER,
        "a whole chunk at the border"
    );
    kani::cover!(beside[0] == [5, 11] && key[2] == BORDER, "a thin piece");
    kani::cover!(heights == [4094.0, 4094.0 + 5.0 / 7.0], "flowing lava");
}

#[kani::proof]
fn a_solid_face_keeps_its_paint() {
    // As `Paint::block`, `submerged` and `wet` make it. Clear faces and cutouts are not packed.
    let (id, submerged, wet, inner): (u16, bool, bool, bool) = kani::any();
    let direction = below(6);
    let paint = u32::from(id)
        | (direction as u32) << 16
        | u32::from(submerged) << 20
        | u32::from(wet) << 21;
    let beside = [ends(), ends()];
    let ends = [
        beside[0].map(|end| end as f32 / 16.0),
        [1.0, 2.0],
        beside[1].map(|end| end as f32 / 16.0),
    ];
    let mut corners = FACES[direction as usize]
        .1
        .map(|corner| [0, 1, 2].map(|axis| ends[axis][usize::from(corner[axis] == 1.0)]));
    if inner {
        corners.swap(1, 3);
    }
    let record = pack(chunk([0; 3]), corners, paint);
    assert!(record[0] & PAINT == paint, "another block, direction or water");
    assert!(
        (record[0] >> 16 & 7) as i32 == direction,
        "the shaders see another direction"
    );
    kani::cover!(
        inner && submerged && wet && id == u16::MAX && beside[0][0] == 255,
        "all bits in use"
    );
}
