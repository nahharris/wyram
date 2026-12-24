use super::*;

/// Both axes, all 32 cells and both extra columns used to meet neighboring tiles.
/// Even the sample's entire one-cell halo must be in the structure query.
#[kani::proof]
fn distant_tile_includes_the_corner_and_margin() {
    let key = kani::any::<i32>();
    let i = kani::any::<i32>();
    kani::assume((0..SIDE).contains(&i));
    for cell in [2, 4, 8, 16] {
        let far = 1_000_000 / (TILE_CELLS * cell);
        if (-far..far).contains(&key) {
            let place = key * TILE_CELLS - 1;
            let first = sample(place, cell);
            let last = sample(place + SIDE - 1, cell);
            let (min, max) = structure_area([first, -1, first], [last, 0, last], cell);
            let middle = sample(place + i, cell);
            let d = kani::any::<i32>();
            kani::assume((0..cell).contains(&d));
            let at = (place + i) * cell + d;
            assert!((at - middle).abs() <= cell / 2, "sample misses far corner");
            for axis in [0, 2] {
                assert!(
                    min[axis] <= middle - cell && middle + cell <= max[axis],
                    "tile drops part of a widened structure"
                );
            }
            assert!(min[1] == -1 && max[1] == 0);
            kani::cover!(key < 0 && i == 0 && d == 0);
            kani::cover!(key > 0 && i == SIDE - 1 && d == cell - 1);
        }
    }
}
