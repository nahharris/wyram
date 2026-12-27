//! The rules for single places: which mark and which tiles belong to one, and when what
//! draws it may go. The proofs in `verification/kani` read this very file, so it depends on
//! nothing else.
use std::ops::Range;

/// Columns repeat after this many chunks. It exceeds the widest possible view.
pub const SIDE: i32 = 1024;
/// Layers of chunks repeat after this many. No world is higher.
pub const LAYERS: i32 = u128::BITS as i32;
/// Chunk columns without a distant tile. Rings are numbered from 1 outwards.
pub const NOBODY: u8 = 255;

/// Cell size in blocks, then position in tiles.
pub type TileKey = [i32; 3];

/// Ring number of a cell size.
pub fn ring(cell: i32) -> u8 {
    cell.trailing_zeros() as u8
}

/// Chunk columns along each side of a tile.
fn width(cell: i32) -> i32 {
    cell * 2
}

/// The tile of a ring that holds a column.
pub fn tile(ring: u8, column: [i32; 2]) -> TileKey {
    let cell = 1 << ring;
    let [x, z] = column.map(|v| v.div_euclid(width(cell)));
    [cell, x, z]
}

/// Chunk columns under a tile, along one axis.
pub fn span(cell: i32, at: i32) -> Range<i32> {
    at * width(cell)..(at + 1) * width(cell)
}

/// Where the state of a column is kept.
pub fn index(column: [i32; 2]) -> usize {
    (column[1].rem_euclid(SIDE) * SIDE + column[0].rem_euclid(SIDE)) as usize
}

/// The mark of a layer.
pub fn bit(layer: i32) -> u128 {
    1 << layer.rem_euclid(LAYERS)
}

/// Layers of a column that are loaded within `near` chunks of the player, out of all
/// `layers` of the world. `distance` is the square of the distance to the column.
#[cfg(any(test, kani, diagnostics))]
pub fn loaded(ball: bool, distance: i32, near: i32, center: i32, layers: [i32; 2]) -> Range<i32> {
    let [low, high] = [layers[0], layers[1] + 1];
    if distance > near * near {
        return low..low;
    }
    if !ball {
        return low..high;
    }
    let reach = (near * near - distance).isqrt();
    low.max(center - reach)..high.min(center + reach + 1)
}

/// Whether loaded chunks draw all layers of a column.
pub fn is_full(marks: u128, layers: u32) -> bool {
    marks.count_ones() == layers
}

/// Whether nothing of a tile is seen in a column, because loaded chunks draw every place
/// where it has a face. `faces` holds the marks of those places.
pub fn is_hidden(faces: u128, marks: u128) -> bool {
    faces & !marks == 0
}

/// The layers in which a column draws something else than before. `before` and `after` hold the
/// layers in which its tile had and has a face that no chunk hides. `same` tells whether both
/// are the same tile.
pub fn redrawn(same: bool, before: u128, after: u128) -> u128 {
    if same { before ^ after } else { before | after }
}

/// The lowest and the highest of some layers in a world that begins with `lowest`.
pub fn reach_of(layers: u128, lowest: i32) -> Option<[i32; 2]> {
    let ordered = layers.rotate_right(lowest.rem_euclid(LAYERS) as u32);
    (ordered != 0).then(|| {
        let last = LAYERS - 1 - ordered.leading_zeros() as i32;
        [lowest + ordered.trailing_zeros() as i32, lowest + last]
    })
}

/// Where the faces of a tile in a column are kept: in rows along X.
pub fn within([cell, x, z]: TileKey, column: [i32; 2]) -> usize {
    let wide = width(cell);
    ((column[1] - z * wide) * wide + column[0] - x * wide) as usize
}

/// The finest ring with a ready tile. It draws all places of a column without a mark.
pub fn finest(rings: u8, ready: impl Fn(u8) -> bool) -> u8 {
    (1..=rings).find(|ring| ready(*ring)).unwrap_or(NOBODY)
}

/// Whether a dropped chunk may go. Otherwise nothing would draw its place.
pub fn chunk_may_go(owner: u8, in_view: bool) -> bool {
    owner != NOBODY || !in_view
}

/// Whether a dropped tile may go as far as one of its columns is concerned. `next` is the
/// finest ring without this tile.
pub fn tile_may_go(next: u8, full: bool, in_view: bool) -> bool {
    next != NOBODY || full || !in_view
}
