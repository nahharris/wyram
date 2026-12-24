use super::*;

fn chunks() -> Vec<([i32; 3], Vec<u8>)> {
    let mut chunks = Vec::new();
    for x in -1..=0 {
        for y in -1..=0 {
            for z in -1..=0 {
                chunks.push(([x, y, z], vec![0; crate::BYTE_COUNT]));
            }
        }
    }
    chunks
}

#[test]
fn noncolliding_voxels_do_not_block_bodies_but_unknown_handles_remain_solid() {
    let mut data = chunks();
    let chunk = data.iter_mut().find(|(key, _)| *key == [0, 0, 0]).unwrap();
    chunk.1 = crate::write_block(&chunk.1, 2, 0, 0, 10).unwrap();
    chunk.1 = crate::write_block(&chunk.1, 4, 0, 0, 99).unwrap();
    let world = PackedWorld::new(data.iter().map(|(key, bytes)| (*key, bytes.as_slice())))
        .unwrap()
        .with_noncolliding(&[10]);
    let result = world
        .sweep([0.5, 0.0, 0.5], [5.0, 0.0, 0.0], 0.28, 0.8)
        .unwrap();
    assert!((result.position[0] - 3.72).abs() < 1e-8);
    assert!(result.blocked[0]);
}

#[test]
fn sweep_stops_at_wall_and_slides_along_it_without_tunneling() {
    let mut data = chunks();
    let chunk = data.iter_mut().find(|(key, _)| *key == [0, 0, 0]).unwrap();
    for y in 0..3 {
        chunk.1 = crate::write_block(&chunk.1, 2, y, 0, 1).unwrap();
    }
    let world = PackedWorld::new(data.iter().map(|(key, bytes)| (*key, bytes.as_slice()))).unwrap();
    let result = world
        .sweep([0.5, 0.0, 0.5], [5.0, 0.0, 0.2], 0.28, 1.8)
        .unwrap();
    assert!((result.position[0] - 1.72).abs() < 1e-8);
    assert!((result.position[2] - 0.7).abs() < 1e-8);
    assert!(result.blocked[0]);
}

#[test]
fn missing_chunks_are_unavailable_and_never_treated_as_air() {
    let world = PackedWorld::new(std::iter::empty()).unwrap();
    let result = world
        .sweep([0.5, 0.0, 0.5], [1.0, -1.0, 0.0], 0.28, 1.8)
        .unwrap();
    assert!(result.unavailable);
    assert_eq!(result.position, [0.5, 0.0, 0.5]);
}

#[test]
fn the_end_of_the_world_blocks_and_past_it_is_unavailable() {
    let air = vec![0; crate::BYTE_COUNT];
    let keys = [[62_499, 0, 0], [62_500, 0, 0]];
    let world = PackedWorld::new(keys.iter().map(|key| (*key, air.as_slice()))).unwrap();
    let sweep = |x, by| {
        world
            .sweep([x, 2.0, 0.5], [by, 0.0, 0.0], 0.28, 1.8)
            .unwrap()
    };

    let stopped = sweep(999_999.9, 8.0);
    assert_eq!(stopped.position, [1_000_000.0, 2.0, 0.5]);
    assert_eq!(stopped.blocked, [true, false, false]);
    assert_eq!(sweep(1_000_000.0, -1.0).position[0], 999_999.0);

    let past = sweep(1_000_000.5, -1.0);
    assert!(past.unavailable);
    assert_eq!(past.position[0], 1_000_000.5);
}

#[test]
fn all_body_cells_and_negative_coordinates_are_checked() {
    let mut data = chunks();
    let chunk = data
        .iter_mut()
        .find(|(key, _)| *key == [-1, 0, -1])
        .unwrap();
    chunk.1 = crate::write_block(&chunk.1, 15, 1, 15, 1).unwrap();
    let world = PackedWorld::new(data.iter().map(|(key, bytes)| (*key, bytes.as_slice()))).unwrap();
    let result = world.sweep([-0.5, 0.0, -0.5], [0.0; 3], 0.28, 3.0).unwrap();
    assert!(result.blocked.iter().all(|value| *value));
    assert!(
        world
            .sweep([f64::NAN, 0.0, 0.0], [0.0; 3], 0.28, 1.8)
            .is_err()
    );
}

#[test]
fn floor_and_ceiling_contacts_clamp_exactly_to_voxel_faces() {
    let mut data = chunks();
    let below = data.iter_mut().find(|(key, _)| *key == [0, -1, 0]).unwrap();
    below.1 = crate::write_block(&below.1, 0, 15, 0, 1).unwrap();
    let above = data.iter_mut().find(|(key, _)| *key == [0, 0, 0]).unwrap();
    above.1 = crate::write_block(&above.1, 0, 3, 0, 1).unwrap();
    let world = PackedWorld::new(data.iter().map(|(key, bytes)| (*key, bytes.as_slice()))).unwrap();
    let floor = world
        .sweep([0.5, 0.1, 0.5], [0.0, -2.0, 0.0], 0.28, 1.8)
        .unwrap();
    assert!(floor.position[1].abs() < 1e-8);
    assert!(floor.blocked[1]);
    let ceiling = world
        .sweep([0.5, 0.0, 0.5], [0.0, 5.0, 0.0], 0.28, 1.8)
        .unwrap();
    assert!((ceiling.position[1] - 1.2).abs() < 1e-8);
}

#[test]
fn the_block_covered_the_most_is_the_one_touched_and_the_lowest_of_equal_ones() {
    let mut data = chunks();
    let chunk = data.iter_mut().find(|(key, _)| *key == [0, 0, 0]).unwrap();
    // A floor of four different blocks, and a wall of two on top of each other.
    for (x, z, block) in [(1, 1, 11), (2, 1, 21), (1, 2, 12), (2, 2, 22)] {
        chunk.1 = crate::write_block(&chunk.1, x, 0, z, block).unwrap();
    }
    chunk.1 = crate::write_block(&chunk.1, 3, 1, 1, 31).unwrap();
    chunk.1 = crate::write_block(&chunk.1, 3, 2, 1, 32).unwrap();
    let world = PackedWorld::new(data.iter().map(|(key, bytes)| (*key, bytes.as_slice()))).unwrap();
    let floor = |x, z| {
        let sweep = world.sweep([x, 1.2, z], [0.0, -1.0, 0.0], 0.28, 1.8);
        sweep.unwrap().touched
    };

    let [none, Some(ground), None] = floor(1.9, 1.5) else {
        panic!("only the floor is touched");
    };
    assert_eq!(none, None);
    assert_eq!((ground.block, ground.side), (11, Side::Top));
    // 0.38 of the 0.56 wide body are over the block.
    assert!((ground.area - 0.38 * 0.56).abs() < 1e-8);
    assert_eq!(floor(2.1, 1.5)[1].unwrap().block, 21);
    assert_eq!(floor(2.1, 2.1)[1].unwrap().block, 22);
    assert_eq!(floor(2.0, 2.0)[1].unwrap().block, 11);
    assert_eq!(floor(2.1, 2.0)[1].unwrap().block, 21);

    // 0.7 of the body are beside the lower block of the wall and 1.0 beside the upper one.
    let wall = world
        .sweep([2.5, 1.3, 1.5], [1.0, 0.0, 0.0], 0.28, 1.8)
        .unwrap();
    let touch = wall.touched[0].unwrap();
    assert_eq!((touch.block, touch.side), (32, Side::West));
}
