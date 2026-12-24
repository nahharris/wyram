//! The highest ground that the light is told of. Above it the shaders skip the search for
//! cover, so no height that they read may be higher. This checks the real file.
#[path = "../../../native/crates/wyram_client/src/distant/top.rs"]
mod rules;
use rules::*;

/// What `ground_at` in `underground.wgsl` makes of a cell: its own ground, the ground around
/// it and its cover. A cell below -30,000 stands for a missing tile.
fn read([own, floor, cover, _]: [i16; 4]) -> [i16; 3] {
    if own < -30000 {
        [UNKNOWN; 3]
    } else {
        [own, floor, cover]
    }
}

/// No height that the light reads in a tile is above the top of that tile.
#[kani::proof]
#[kani::unwind(5)]
fn no_height_of_a_tile_is_above_its_top() {
    let heights: [[i16; 4]; 3] = kani::any();
    let cell: usize = kani::any();
    kani::assume(cell < heights.len());
    let highest = top(&heights);
    assert!(highest >= UNKNOWN, "below a missing tile");
    assert!(top(&[]) == UNKNOWN, "an empty tile is not missing");
    for height in read(heights[cell]) {
        assert!(height <= highest, "ground above the top");
    }
}

/// Writing a tile changes only its own top, and the highest ground is no lower than any
/// tile, whatever the texture held before. Four tiles stand for all 256: the code treats
/// every tile alike, and all 256 at once are too much for the solver.
#[kani::proof]
#[kani::unwind(6)]
fn no_tile_is_above_the_highest_ground() {
    let mut tops = Tops::<4>(kani::any());
    let [written, other]: [usize; 2] = kani::any();
    kani::assume(written < 4 && other < 4);
    let heights: [[i16; 4]; 2] = kani::any();
    let before = tops.0[other];
    tops.write(written, &heights);
    assert!(tops.0[written] == top(&heights), "another top");
    assert!(
        written == other || tops.0[other] == before,
        "another tile changed"
    );
    assert!(
        tops.highest() >= tops.0[other],
        "a tile above the highest ground"
    );
    assert!(tops.highest() >= UNKNOWN, "below a missing tile");
}
