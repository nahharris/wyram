use super::*;

const LOW: i32 = -200;
const WATER: u16 = 9;

fn solid(id: u16) -> bool {
    id != 0 && id != WATER
}

const OPEN: i16 = i16::MAX;

/// Floor of the cell, the lowest floor and cover around it, then the underside of the cover.
fn measured(column: impl Fn(i32, i32) -> Vec<(i32, u16)>) -> impl Fn(i32, i32) -> [i16; 4] {
    let mut bytes = (LOW as i16).to_le_bytes().to_vec();
    for z in -1..=TILE_CELLS {
        for x in -1..=TILE_CELLS {
            let runs = column(x, z);
            bytes.extend((runs.len() as u16).to_le_bytes());
            for (top, id) in runs {
                bytes.extend((top as i16).to_le_bytes());
                bytes.extend(id.to_le_bytes());
            }
        }
    }
    let heights = measure(&TileColumns::decode(&bytes).unwrap(), &solid);
    assert_eq!(heights.len(), (TILE_CELLS * TILE_CELLS) as usize);
    move |x, z| heights[(z * TILE_CELLS + x) as usize]
}

fn level(runs: &[(i32, u16)]) -> [i16; 4] {
    measured(|_, _| runs.to_vec())(5, 5)
}

#[test]
fn land_below_an_island_and_the_floor_of_the_sea_are_the_ground() {
    assert_eq!(level(&[(9, 1), (11, 2)]), [12, 12, 12, OPEN]);
    assert_eq!(level(&[(9, 1), (180, 0), (230, 2)]), [10, 10, 10, OPEN]);
    let sea = [(-60, 1), (0, WATER), (90, 0), (140, 1)];
    assert_eq!(level(&sea[..2]), [-59, -59, -59, OPEN]);
    assert_eq!(level(&sea), [-59, -59, -59, OPEN]);
    // A hole through the world.
    let low = LOW as i16;
    assert_eq!(level(&[]), [low, low, low, OPEN]);
}

#[test]
fn rock_covers_a_tunnel_but_a_bridge_does_not_cover_the_land() {
    let tunnel = [(-100, 1), (-96, 0), (20, 1)];
    assert_eq!(level(&tunnel), [-99, -99, 21, -95]);
    // Two tunnels with little rock between them.
    let two = [(-100, 1), (-96, 0), (-95, 1), (-90, 0), (20, 1)];
    assert_eq!(level(&two), [-99, -99, 21, -95]);
    let bridge = [(0, 1), (30, 0), (33, 1)];
    assert_eq!(level(&bridge), [1, 1, 1, OPEN]);
}

#[test]
fn trunks_do_not_raise_the_ground_and_cliffs_stay_open() {
    let forest = measured(|x, z| match (x, z) {
        (5, 5) => vec![(20, 1)],
        _ => vec![(3, 1)],
    });
    assert_eq!(forest(5, 5), [21, 4, 4, OPEN]);
    assert_eq!(forest(4, 5), [4, 4, 4, OPEN]);
    let cliff = measured(|x, _| vec![(if x < 0 { -90 } else { 40 }, 1)]);
    // Beside the next tile, too.
    assert_eq!(cliff(0, 7), [41, -89, -89, OPEN]);
    assert_eq!(cliff(1, 7), [41, 41, 41, OPEN]);
}

#[test]
fn a_tile_only_clears_heights_that_are_still_its_own() {
    let mut slots = Slots::default();
    let (here, there) = ([2, -3, 5], [2, 13, 5]);
    assert_eq!(slots.insert([4, 0, 0], &[]), None);
    assert_eq!(slots.remove(here), None);
    let place = slots.insert(here, &[]).unwrap();
    assert_eq!(place, [13 * 32, 5 * 32]);
    assert_eq!(slots.insert(there, &[]), Some(place));
    assert_eq!(slots.remove(here), None);
    assert_eq!(slots.remove([4, 13, 5]), None);
    assert_eq!(slots.remove(there), Some(place));
    assert_eq!(slots.remove(there), None);
}

/// Above the highest ground, the light need not look for a roof. So no height that it can
/// read may be higher: not the ground of a cell, not what covers it, and not the height
/// that stands for a missing tile.
#[test]
fn no_height_that_the_light_reads_is_above_the_highest_ground() {
    let mut slots = Slots::default();
    let missing = i32::from(UNKNOWN_GROUND);
    assert_eq!(slots.highest(), missing);
    let hill = [[5, 3, 3, i16::MAX], [9, 3, 12, 40]];
    slots.insert([2, 0, 0], &hill);
    assert_eq!(slots.highest(), 12);
    slots.insert(
        [2, 1, 0],
        &[[-50, -50, -50, i16::MAX], [70, -50, -50, i16::MAX]],
    );
    assert_eq!(slots.highest(), 70);
    // The tile comes again after someone took the peak away.
    slots.insert([2, 1, 0], &[[-50, -50, -50, i16::MAX]]);
    assert_eq!(slots.highest(), 12);
    // Another tile takes the place of the first one, 16 tiles away.
    slots.insert([2, 16, 0], &[[-90, -90, -90, i16::MAX]]);
    assert_eq!(slots.highest(), missing);
    slots.insert([2, 3, 3], &hill);
    slots.remove([2, 3, 3]);
    assert_eq!(slots.highest(), missing);
    // Coarser tiles tell no heights.
    slots.insert([4, 0, 0], &hill);
    assert_eq!(slots.highest(), missing);
}
