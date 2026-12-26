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
    // As much rock as air is just enough.
    assert_eq!(level(&[(0, 1), (10, 0), (20, 1)]), [1, 1, 21, 11]);
    assert_eq!(level(&[(0, 1), (11, 0), (21, 1)]), [1, 1, 1, OPEN]);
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

fn cleared(slots: &mut Slots) -> Vec<[i32; 2]> {
    let mut places = Vec::new();
    slots.clear(|place| places.push(place));
    places
}

#[test]
fn the_first_frame_clears_the_heights_of_an_earlier_world() {
    let mut places = cleared(&mut Slots::default());
    places.sort();
    let all = (0..16).flat_map(|x| (0..16).map(move |z| [x * 32, z * 32]));
    assert_eq!(places, all.collect::<Vec<_>>());
}

#[test]
fn a_tile_only_clears_heights_that_are_still_its_own() {
    let mut slots = Slots::default();
    cleared(&mut slots);
    // Both share a place, and the window holds the first.
    let (here, there) = ([2, -3, 5], [2, 13, 5]);
    assert_eq!(slots.insert([4, 0, 0]), None);
    assert_eq!(slots.insert(there), None);
    slots.remove(here);
    let place = slots.insert(here).unwrap();
    assert_eq!(place, [13 * 32, 5 * 32]);
    slots.remove(there);
    slots.remove([4, -3, 5]);
    assert!(cleared(&mut slots).is_empty());
    slots.remove(here);
    slots.remove(here);
    assert_eq!(cleared(&mut slots), [place]);
    assert!(cleared(&mut slots).is_empty());
}

#[test]
fn heights_written_again_between_two_frames_are_not_cleared() {
    let mut slots = Slots::default();
    cleared(&mut slots);
    let (here, there) = ([2, -3, 5], [2, 13, 5]);
    for next in [here, there] {
        slots.move_to(Slots::first([0, 0]));
        slots.insert(here).unwrap();
        slots.remove(here);
        // The eye may have gone to the other tile meanwhile.
        slots.move_to(Slots::first([next[1] * 64, 0]));
        slots.insert(next).unwrap();
        assert!(cleared(&mut slots).is_empty());
        slots.remove(next);
        assert_eq!(cleared(&mut slots).len(), 1);
    }
}

/// Eyes on both sides of zero, at the borders of tiles and at the ends of the world.
fn eyes() -> impl Iterator<Item = [i32; 2]> {
    let along = [
        0,
        -1,
        31,
        32,
        63,
        64,
        -64,
        -65,
        479,
        480,
        -1_000_033,
        i32::MAX,
        i32::MIN,
    ];
    along
        .into_iter()
        .flat_map(move |x| along.into_iter().map(move |z| [x, z]))
}

#[test]
fn the_window_holds_every_place_that_the_light_reads_wherever_the_eye_is() {
    assert_eq!(REACH, 448);
    for eye in eyes() {
        let slots = Slots {
            first: Slots::first(eye),
            ..Slots::default()
        };
        let tile = |block: i64| block.div_euclid(64) as i32;
        let reach = |eye: i32, by: i64| i64::from(eye) + by;
        // The four corners of what the light reads, with the room left for rounding.
        for (x, z) in [(-480, -480), (-480, 480), (480, -480), (480, 480)] {
            let [x, z] = [reach(eye[0], x), reach(eye[1], z)];
            if [x, z].iter().all(|v| i32::try_from(*v).is_ok()) {
                assert!(slots.holds([2, tile(x), tile(z)]), "{eye:?}");
            }
        }
        assert!(!slots.holds([4, tile(eye[0].into()), tile(eye[1].into())]));
    }
}

#[test]
fn each_part_of_the_texture_belongs_to_one_tile_of_the_window() {
    for eye in eyes() {
        let slots = Slots {
            first: Slots::first(eye),
            ..Slots::default()
        };
        let mut tiles: Vec<_> = (0..PARTS).map(|index| slots.due(index)).collect();
        for (index, key) in tiles.iter().enumerate() {
            assert!(slots.holds(*key), "{eye:?} {key:?}");
            assert_eq!(Slots::index(*key), index, "{eye:?} {key:?}");
            // The same place 1,024 blocks further lies outside.
            for [x, z] in [[16, 0], [-16, 0], [0, 16], [0, -16]] {
                let far = [2, key[1].wrapping_add(x), key[2].wrapping_add(z)];
                assert!(!slots.holds(far), "{eye:?} {far:?}");
            }
        }
        tiles.sort();
        tiles.dedup();
        assert_eq!(tiles.len(), PARTS);
    }
}

#[test]
fn a_window_that_moves_drops_what_it_leaves_and_names_what_it_reaches() {
    let mut slots = Slots::default();
    cleared(&mut slots);
    let (left, stays, reached) = ([2, -8, 0], [2, 7, 0], [2, 8, 0]);
    assert_eq!(slots.insert(reached), None);
    let place = slots.insert(left).unwrap();
    slots.insert(stays).unwrap();
    assert!(!slots.move_to(Slots::first([31, 0])));
    assert!(slots.move_to(Slots::first([32, 0])));
    // The tile that the window has reached belongs where the one that it left was.
    assert_eq!(slots.missing(Slots::index(left)), Some(reached));
    assert_eq!(slots.missing(Slots::index(stays)), None);
    assert_eq!(slots.insert(left), None);
    assert_eq!(cleared(&mut slots), [place]);
    assert_eq!(slots.insert(reached), Some(place));
    assert_eq!(slots.missing(Slots::index(left)), None);
    assert!(cleared(&mut slots).is_empty());
}
