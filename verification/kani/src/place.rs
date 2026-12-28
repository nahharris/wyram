//! Which of the loaded chunks and distant tiles draws a place. This checks the rules that
//! the client uses, for every input.
#[path = "../../../native/crates/wyram_client/src/distant/place.rs"]
mod rules;
use rules::*;

/// Chunk positions of all blocks with 32-bit coordinates.
const FARTHEST: i32 = 1 << 27;

fn position() -> i32 {
    let at = kani::any();
    kani::assume((-FARTHEST..FARTHEST).contains(&at));
    at
}

/// Two places share a mark only if they are at least 1024 columns or 128 layers apart.
#[kani::proof]
fn marks_belong_to_one_place() {
    let [a, b] = [(); 2].map(|_| [position(), kani::any(), position()]);
    let slot = |[x, y, z]: [i32; 3]| (index([x, z]), bit(y));
    let [(column, mark), (other_column, other_mark)] = [a, b].map(slot);
    assert!(column < 1024 * 1024, "outside the texture");
    assert!(mark.is_power_of_two(), "not one mark");
    let apart = |i: usize, size: u32| a[i].abs_diff(b[i]) >= size;
    let same = a[0] == b[0] && a[1] == b[1] && a[2] == b[2];
    if !same && !apart(0, 1024) && !apart(1, 128) && !apart(2, 1024) {
        assert!(column != other_column || mark != other_mark, "shared mark");
    }
}

/// The columns that change with a tile are those that look for it.
#[kani::proof]
fn tiles_cover_the_columns_that_find_them() {
    let column = [position(), position()];
    // One after the other, because dividing by a known number is much easier to check.
    for number in 0..=5 {
        let at: [i32; 2] = kani::any();
        let key = tile(number, column);
        assert!(ring(key[0]) == number, "wrong ring");
        for axis in 0..2 {
            let farthest = tile(number, [FARTHEST; 2])[1];
            kani::assume((-farthest..farthest).contains(&at[axis]));
            let covers = span(key[0], at[axis]).contains(&column[axis]);
            assert!(
                covers == (key[axis + 1] == at[axis]),
                "tile and columns differ"
            );
        }
    }
}

/// A column with any marks, ready tiles, layers and view.
struct Column {
    marks: u128,
    ready: [bool; 6],
    layers: u32,
    lowest: i32,
    in_view: bool,
}

impl Column {
    fn any() -> Self {
        let column = Self {
            marks: kani::any(),
            ready: kani::any(),
            layers: kani::any(),
            lowest: kani::any(),
            in_view: kani::any(),
        };
        kani::assume((1..=128).contains(&column.layers));
        kani::assume((-FARTHEST..FARTHEST).contains(&column.lowest));
        // Only layers of the world have chunks.
        let world = u128::MAX >> (128 - column.layers);
        let world = world.rotate_left(column.lowest.rem_euclid(128) as u32);
        kani::assume(column.marks & !world == 0);
        column
    }

    fn layer(&self) -> i32 {
        let up: u32 = kani::any();
        kani::assume(up < self.layers);
        self.lowest + up as i32
    }

    fn owner(&self) -> u8 {
        finest(5, |ring| self.ready[usize::from(ring)])
    }

    fn draws(&self, layer: i32) -> bool {
        self.marks & bit(layer) != 0 || self.owner() != NOBODY
    }
}

/// The finest ready ring owns a column, and only a column without tiles has no owner.
#[kani::proof]
fn the_finest_ready_ring_owns_a_column() {
    let column = Column::any();
    let owner = column.owner();
    kani::cover!(owner == 0 && column.ready[1]);
    if owner == NOBODY {
        let any: usize = kani::any();
        kani::assume(any < 6);
        assert!(!column.ready[any], "a ready tile is ignored");
    } else {
        let ring = usize::from(owner);
        assert!(column.ready[ring], "the owner is not ready");
        let finer: usize = kani::any();
        kani::assume(finer < ring || ring == 0);
        assert!(ring == 0 || !column.ready[finer], "a finer one is ready");
    }
}

/// Letting go of a chunk leaves every place in view drawn that was drawn before.
#[kani::proof]
fn a_released_chunk_leaves_no_hole() {
    let mut column = Column::any();
    let [released, other] = [column.layer(), column.layer()];
    let before = column.draws(other);
    let may_go = chunk_may_go(column.owner(), column.in_view);
    kani::cover!(may_go && column.in_view && column.marks & bit(released) != 0);
    if may_go {
        column.marks &= !bit(released);
    }
    assert!(!before || !column.in_view || column.draws(other), "hole");
}

/// The same for a tile, whatever the other tiles and the chunks of the column are.
#[kani::proof]
fn a_released_tile_leaves_no_hole() {
    let mut column = Column::any();
    let layer = column.layer();
    let before = column.draws(layer);
    let ring: usize = kani::any();
    kani::assume(ring < 6);
    let mut without = column.ready;
    without[ring] = false;
    let next = finest(5, |ring| without[usize::from(ring)]);
    kani::cover!(ring == 0 && column.ready[0] && next == 1 && column.in_view);
    let full = is_full(column.marks, column.layers);
    let may_go = tile_may_go(next, full, column.in_view);
    kani::cover!(may_go && column.in_view && next == NOBODY);
    kani::cover!(may_go && column.in_view && !full);
    if may_go {
        column.ready = without;
    }
    assert!(!before || !column.in_view || column.draws(layer), "hole");
}

/// A tile that counts as hidden in a column has no face that would be drawn there. Such a
/// tile is not drawn at all, so one more face would be a hole. And a tile that is not
/// hidden has such a face, so nothing is drawn in vain.
#[kani::proof]
fn a_hidden_tile_has_no_face_that_would_be_drawn() {
    let [faces, marks]: [u128; 2] = kani::any();
    let layer: i32 = kani::any();
    let drawn = faces & bit(layer) != 0 && marks & bit(layer) == 0;
    kani::cover!(is_hidden(faces, marks) && faces != 0);
    if is_hidden(faces, marks) {
        assert!(!drawn, "a face in an open place is skipped");
    } else {
        let open = (faces & !marks).trailing_zeros() as i32;
        assert!(faces & bit(open) != 0 && marks & bit(open) == 0, "no face");
    }
}

/// Each column under a tile keeps its faces in a place of its own, in rows along X.
#[kani::proof]
fn each_column_of_a_tile_keeps_its_own_faces() {
    let [a, b] = [(); 2].map(|_| [position(), position()]);
    // One after the other, because dividing by a known number is much easier to check.
    for number in 0..=5 {
        let key = tile(number, a);
        let wide = span(key[0], 0).len();
        let here = within(key, a);
        assert!(here < wide * wide, "outside the tile");
        if tile(number, b) == key {
            let there = within(key, b);
            assert!((here == there) == (a == b), "shared place");
            if b[0] == a[0] + 1 && b[1] == a[1] {
                assert!(there == here + 1, "not along X");
            }
        }
    }
}

/// What a column draws in one layer: a face of some tile, or none.
#[derive(Clone, Copy)]
struct Shown {
    tile: u8,
    layers: u128,
}

impl Shown {
    fn at(&self, layer: i32) -> Option<u8> {
        (self.layers & bit(layer) != 0).then_some(self.tile)
    }
}

/// The shadows of a column are drawn again in exactly the layers in which it shows another tile
/// than before, or a face where there was none, or none where there was one.
#[kani::proof]
fn a_column_reports_the_layers_in_which_it_draws_something_else() {
    let [before, after] = [(); 2].map(|_| Shown {
        tile: kani::any(),
        layers: kani::any(),
    });
    let layer = kani::any();
    let reported = redrawn(before.tile == after.tile, before.layers, after.layers);
    let same = before.at(layer) == after.at(layer);
    assert!((reported & bit(layer) != 0) == !same, "another layer");
    kani::cover!(same && before.at(layer).is_some());
}

/// The box around reported layers holds each of them, in a world of up to 128 layers, and ends
/// with one of them on both sides.
#[kani::proof]
fn the_reach_of_layers_holds_each_of_them() {
    let layers = kani::any();
    let lowest = position();
    let layer: i32 = kani::any();
    kani::assume((lowest..lowest + LAYERS).contains(&layer));
    match reach_of(layers, lowest) {
        None => assert!(layers == 0),
        Some([low, high]) => {
            assert!(lowest <= low && low <= high && high < lowest + LAYERS);
            assert!(layers & bit(low) != 0 && layers & bit(high) != 0);
            if layers & bit(layer) != 0 {
                assert!((low..=high).contains(&layer), "a layer is left out");
            }
        }
    }
}
