use super::*;

const LOW: i32 = -200;
const WATER: u16 = 9;

fn solid(id: u16) -> bool {
    id != 0 && id != WATER
}

/// Floor of the cell, then the lowest floor and cover around it.
fn measured(column: impl Fn(i32, i32) -> Vec<(i32, u16)>) -> impl Fn(i32, i32) -> [i16; 3] {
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
    assert!(heights.iter().all(|h| h[3] == 1));
    move |x, z| {
        let [own, floor, cover, _] = heights[(z * TILE_CELLS + x) as usize];
        [own, floor, cover]
    }
}

fn level(runs: &[(i32, u16)]) -> [i16; 3] {
    measured(|_, _| runs.to_vec())(5, 5)
}

#[test]
fn land_below_an_island_and_the_floor_of_the_sea_are_the_ground() {
    assert_eq!(level(&[(9, 1), (11, 2)]), [12, 12, 12]);
    assert_eq!(level(&[(9, 1), (180, 0), (230, 2)]), [10, 10, 10]);
    assert_eq!(level(&[(-60, 1), (0, WATER)]), [-59, -59, -59]);
    assert_eq!(level(&[(-60, 1), (0, WATER), (90, 0), (140, 1)])[2], -59);
    // A hole through the world.
    assert_eq!(level(&[]), [LOW as i16; 3]);
}

#[test]
fn rock_covers_a_tunnel_but_a_bridge_does_not_cover_the_land() {
    let tunnel = [(-100, 1), (-96, 0), (20, 1)];
    assert_eq!(level(&tunnel), [-99, -99, 21]);
    // Two tunnels with little rock between them.
    let two = [(-100, 1), (-96, 0), (-95, 1), (-90, 0), (20, 1)];
    assert_eq!(level(&two), [-99, -99, 21]);
    let bridge = [(0, 1), (30, 0), (33, 1)];
    assert_eq!(level(&bridge), [1, 1, 1]);
}

#[test]
fn trunks_do_not_raise_the_ground_and_cliffs_stay_open() {
    let forest = measured(|x, z| match (x, z) {
        (5, 5) => vec![(20, 1)],
        _ => vec![(3, 1)],
    });
    assert_eq!(forest(5, 5), [21, 4, 4]);
    assert_eq!(forest(4, 5), [4, 4, 4]);
    let cliff = measured(|x, _| vec![(if x < 0 { -90 } else { 40 }, 1)]);
    // Beside the next tile, too.
    assert_eq!(cliff(0, 7), [41, -89, -89]);
    assert_eq!(cliff(1, 7), [41, 41, 41]);
}

#[test]
fn a_tile_only_clears_heights_that_are_still_its_own() {
    let mut slots = Slots::default();
    let (here, there) = ([2, -3, 5], [2, 13, 5]);
    assert_eq!(slots.insert([4, 0, 0]), None);
    assert_eq!(slots.remove(here), None);
    let place = slots.insert(here).unwrap();
    assert_eq!(place, [13 * 32, 5 * 32]);
    assert_eq!(slots.insert(there), Some(place));
    assert_eq!(slots.remove(here), None);
    assert_eq!(slots.remove([4, 13, 5]), None);
    assert_eq!(slots.remove(there), Some(place));
    assert_eq!(slots.remove(there), None);
}
