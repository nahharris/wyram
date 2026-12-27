use super::*;

/// All 32 cells and both extra columns used to meet neighboring tiles.
/// Even the sample's entire one-cell halo must be in the structure query.
#[kani::proof]
fn distant_tile_includes_the_corner_and_margin() {
    let [x, z]: [i32; 2] = kani::any();
    let i = kani::any::<i32>();
    kani::assume((0..SIDE).contains(&i));
    for cell in [1, 2, 4, 8, 16, 32] {
        let far = 1_000_000 / (TILE_CELLS * cell);
        if (-far..far).contains(&x) && (-far..far).contains(&z) {
            let first = |key| key * TILE_CELLS - 1;
            let at = |key, j| sample(first(key) + j, cell);
            let (min, max) = structure_area(
                [at(x, 0), -1, at(z, 0)],
                [at(x, SIDE - 1), 0, at(z, SIDE - 1)],
                cell,
            );
            let d = kani::any::<i32>();
            kani::assume((0..cell).contains(&d));
            for (key, axis) in [(x, 0), (z, 2)] {
                let middle = at(key, i);
                let column = (first(key) + i) * cell + d;
                assert!(
                    (column - middle).abs() <= cell / 2,
                    "sample misses far corner"
                );
                assert!(
                    min[axis] <= middle - cell && middle + cell <= max[axis],
                    "tile drops part of a widened structure"
                );
            }
            assert!(min[1] == -1 && max[1] == 0);
            kani::cover!(x < 0 && z > 0 && i == 0 && d == 0);
            kani::cover!(x > 0 && z < 0 && i == SIDE - 1 && d == cell - 1);
        }
    }
}

/// A plant that a tile leaves out reaches none of its samples.
#[kani::proof]
fn a_plant_left_out_reaches_no_sample() {
    let [at, reach, i]: [i32; 3] = kani::any();
    kani::assume((-2_000_000..=2_000_000).contains(&at));
    kani::assume((0..=64).contains(&reach));
    // One after the other, because dividing by a known number is much easier to check.
    for cell in [1, 2, 4, 8, 16, 32] {
        if (-2_000_000 / cell..=2_000_000 / cell).contains(&i) && misses(at, reach, cell) {
            assert!(
                (sample(i, cell) - at).abs() > reach,
                "a plant in view is left out"
            );
            kani::cover!(cell == 32 && at < 0 && reach == 15);
        }
    }
}
