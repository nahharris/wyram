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

#[test]
fn a_block_that_the_body_has_left_is_not_the_one_touched() {
    let mut data = chunks();
    let chunk = data.iter_mut().find(|(key, _)| *key == [0, 0, 0]).unwrap();
    chunk.1 = crate::write_block(&chunk.1, 1, 0, 2, 11).unwrap();
    chunk.1 = crate::write_block(&chunk.1, 2, 0, 2, 21).unwrap();
    let world = PackedWorld::new(data.iter().map(|(key, bytes)| (*key, bytes.as_slice()))).unwrap();
    // It walks along the edge of two blocks from the first to the second, and only a hair of it is
    // over them. It ends up on the second one alone.
    let edge = world
        .sweep([1.9, 1.2, 3.28 - 1e-7], [0.4, -1.0, 0.0], 0.28, 1.8)
        .unwrap();
    assert!((edge.position[1] - 1.0).abs() < 1e-8);
    let ground = edge.touched[1].unwrap();
    assert_eq!((ground.block, ground.side), (21, Side::Top));
    assert!(ground.area > 0.0);
}

#[test]
fn a_ray_stops_at_the_side_it_meets_first() {
    let mut data = chunks();
    let chunk = data.iter_mut().find(|(key, _)| *key == [0, 0, 0]).unwrap();
    for (x, y, z, block) in [(4, 1, 1, 7), (5, 1, 1, 8), (2, 1, 1, 10)] {
        chunk.1 = crate::write_block(&chunk.1, x, y, z, block).unwrap();
    }
    let world = PackedWorld::new(data.iter().map(|(key, bytes)| (*key, bytes.as_slice())))
        .unwrap()
        .with_noncolliding(&[10]);
    let ray = |from, by| world.ray(from, by).unwrap();
    let found = |ray: &Ray| ray.hit.map(|hit| (hit.block, hit.cell, hit.side.unwrap()));

    // It passes what bodies pass.
    let east = ray([0.5, 1.5, 1.5], [8.0, 0.0, 0.0]);
    assert_eq!(east.position, [4.0, 1.5, 1.5]);
    assert_eq!(found(&east), Some((7, [4, 1, 1], Side::West)));
    let west = ray([7.5, 1.5, 1.5], [-8.0, 0.0, 0.0]);
    assert_eq!(west.position, [6.0, 1.5, 1.5]);
    assert_eq!(found(&west), Some((8, [5, 1, 1], Side::East)));
    let down = ray([4.25, 4.0, 1.5], [0.25, -4.0, 0.0]);
    assert_eq!(down.position, [4.375, 2.0, 1.5]);
    assert_eq!(found(&down), Some((7, [4, 1, 1], Side::Top)));
    let up = ray([4.5, -2.0, 1.5], [0.0, 3.5, 0.0]);
    assert_eq!(found(&up), Some((7, [4, 1, 1], Side::Bottom)));
    let north = ray([4.5, 1.5, 3.5], [0.0, 0.0, -3.0]);
    assert_eq!(found(&north), Some((7, [4, 1, 1], Side::South)));
    let south = ray([4.5, 1.5, -1.5], [0.0, 0.0, 3.0]);
    assert_eq!(found(&south), Some((7, [4, 1, 1], Side::North)));

    // The end of the ray counts, and what is past it doesn't.
    assert!(ray([0.5, 1.5, 1.5], [3.5, 0.0, 0.0]).hit.is_some());
    let short = ray([0.5, 1.5, 1.5], [3.4, 0.0, 0.0]);
    assert_eq!(found(&short), None);
    assert!((short.position[0] - 3.9).abs() < 1e-9);
    // A ray that starts on a side goes in or away, and one inside of a block has no way.
    assert!(ray([4.0, 1.5, 1.5], [1.0, 0.0, 0.0]).hit.is_some());
    assert!(ray([4.0, 1.5, 1.5], [-1.0, 0.0, 0.0]).hit.is_none());
    let inside = ray([4.5, 1.5, 1.5], [0.0; 3]);
    assert_eq!(inside.position, [4.5, 1.5, 1.5]);
    let hit = inside.hit.unwrap();
    assert_eq!((hit.cell, hit.side), ([4, 1, 1], None));
}

#[test]
fn a_ray_finds_the_same_as_many_small_steps() {
    let mut data = chunks();
    let mut seed = 7_u32;
    let mut luck = |sides: u32| {
        seed = seed.wrapping_mul(1_664_525).wrapping_add(1_013_904_223);
        (seed >> 16) % sides
    };
    for (_, bytes) in &mut data {
        for block in bytes.as_chunks_mut::<2>().0 {
            *block = u16::from(luck(40) == 0).to_le_bytes();
        }
    }
    let world = PackedWorld::new(data.iter().map(|(key, bytes)| (*key, bytes.as_slice()))).unwrap();
    let full = |cell: [i32; 3]| {
        let key = cell.map(|v| v.div_euclid(16));
        let [x, y, z] = cell.map(|v| v.rem_euclid(16) as usize);
        let (_, bytes) = data.iter().find(|(at, _)| *at == key).unwrap();
        crate::read_block(bytes, x, y, z).unwrap() != 0
    };
    for _ in 0..100 {
        let mut some = |size: f64| [0; 3].map(|_| (f64::from(luck(1000)) / 500.0 - 1.0) * size);
        let (from, by) = (some(7.0), some(8.0));
        let ray = world.ray(from, by).unwrap();
        let first = (0..=20_000).find_map(|step| {
            let point: [f64; 3] =
                std::array::from_fn(|i| from[i] + by[i] * f64::from(step) / 20_000.0);
            let cell = point.map(|v| v.floor() as i32);
            full(cell).then_some((point, cell))
        });
        match (first, ray.hit) {
            // Small steps can miss a corner that the ray cuts.
            (None, hit) => assert!(hit.is_none_or(|_| corner(ray.position))),
            (Some((point, cell)), Some(hit)) => {
                let off = (0..3).map(|i| (point[i] - ray.position[i]).abs());
                assert!(cell == hit.cell && off.fold(0.0, f64::max) < 1e-3 || corner(ray.position));
            }
            (Some((point, _)), None) => panic!("missed a block at {point:?}"),
        }
    }
}

/// Whether a point is right at an edge between cells.
fn corner(point: [f64; 3]) -> bool {
    let near = point.iter().filter(|v| (**v - v.round()).abs() < 2e-3);
    near.count() > 1
}

#[test]
fn a_ray_says_when_terrain_on_its_way_is_missing() {
    let mut data = chunks();
    let chunk = data.iter_mut().find(|(key, _)| *key == [0, 0, 0]).unwrap();
    chunk.1 = crate::write_block(&chunk.1, 14, 1, 1, 1).unwrap();
    let world = PackedWorld::new(data.iter().map(|(key, bytes)| (*key, bytes.as_slice()))).unwrap();
    // A block in front of the missing terrain is still a hit.
    let hit = world.ray([12.5, 1.5, 1.5], [8.0, 0.0, 0.0]).unwrap();
    assert!(!hit.unavailable && hit.hit.is_some());
    let missing = world.ray([12.5, 2.5, 1.5], [8.0, 0.0, 0.0]).unwrap();
    assert!(missing.unavailable && missing.hit.is_none());
    assert_eq!(missing.position, [16.0, 2.5, 1.5]);
    assert!(world.ray([0.5; 3], [8.1, 0.0, 0.0]).is_err());
    assert!(world.ray([f64::NAN, 0.0, 0.0], [1.0; 3]).is_err());

    let air = vec![0; crate::BYTE_COUNT];
    let keys = [[62_499, 0, 0], [62_500, 0, 0]];
    let world = PackedWorld::new(keys.iter().map(|key| (*key, air.as_slice()))).unwrap();
    let end = world.ray([999_999.5, 2.5, 0.5], [2.0, 0.0, 0.0]).unwrap();
    assert!(end.unavailable && end.hit.is_none());
    assert_eq!(end.position[0], 1_000_000.0);
}

#[test]
fn connecting_rays_obey_the_cell_walk_at_both_faces() {
    use crate::collision::{Side, intersect};
    use crate::span::Span;
    let unit = [Span::from(0); 3];
    let mut rail = unit;
    rail[1] = Span {
        low: 0.3125,
        high: 0.6875,
    };
    for (from, by, face) in [
        ([0., 0.5, 0.5], [1., 0., 0.], Some(Side::West)),
        ([1., 0.5, 0.5], [-1., 0., 0.], Some(Side::East)),
        ([-1., 0.5, 0.5], [1., 0., 0.], Some(Side::West)),
        ([2., 0.5, 0.5], [-1., 0., 0.], Some(Side::East)),
        ([f64::from_bits(1), 0.5, 0.5], [-8., 0., 0.], None),
        ([f64::from_bits(1), 0.5, 0.5], [8., 0., 0.], None),
    ] {
        let walked = ray(from, by, |p| Some(u16::from(p == [0; 3])));
        assert_eq!(walked.hit.unwrap().side, face);
        assert_eq!(
            intersect(from, by, rail),
            Some((walked.position, face)),
            "{from:?} {by:?}"
        );
    }
    // A stationary coordinate owns the low side, never the high one.
    for y in [0.3125, 0.5, 0.6875] {
        for step in [0., -0.] {
            assert_eq!(
                intersect([0.5, y, 0.5], [0., step, 0.], rail).is_some(),
                y < 0.6875
            );
            assert_eq!(
                intersect([-1., y, 0.5], [1., step, 0.], rail).is_some(),
                y < 0.6875
            );
        }
    }
    assert!(intersect([0., 0.5, 0.5], [-1., 0., 0.], rail).is_none());
    assert!(intersect([1., 0.5, 0.5], [1., 0., 0.], rail).is_none());
    // Touching at one instant without entering the box is a miss.
    assert!(intersect([-1., 0.1875, 0.5], [2., 1., 0.], rail).is_none());
}

#[test]
fn connecting_sweeps_stop_at_each_live_face_in_x_z_y_order() {
    use crate::shape::Shapes;

    for width in 1..=7 {
        let shapes = Shapes::new(vec![(1, width, vec![2])]).unwrap();
        for mask in 0..64 {
            let mut data = vec![0; BYTE_COUNT];
            let mut put = |x, y, z, id| data[2 * index(x, y, z).unwrap()] = id;
            put(4, 4, 4, 1);
            let neighbors = [
                (5, 4, 4),
                (3, 4, 4),
                (4, 5, 4),
                (4, 3, 4),
                (4, 4, 5),
                (4, 4, 3),
            ];
            for (i, (x, y, z)) in neighbors.into_iter().enumerate() {
                if mask & (1 << i) != 0 {
                    put(x, y, z, 2);
                }
            }
            let world = PackedWorld::new([([0; 3], data.as_slice())].into_iter())
                .unwrap()
                .with_shapes(&shapes)
                .with_noncolliding(&[2]);
            for face in 0..6 {
                let axis = face / 2;
                let sign = if face % 2 == 0 { 1. } else { -1. };
                let half = if mask & (1 << face) != 0 {
                    0.5
                } else {
                    f64::from(width) / 16.
                };
                // Earlier axes have to arrive first for this one to be stopped.
                let mut at = [4.5, 4.375, 4.5];
                let mut by = [0.; 3];
                for i in [0, 2, 1] {
                    at[i] += sign * 2.;
                    by[i] = -sign * 2.;
                    if i == axis {
                        break;
                    }
                }
                by[axis] *= 2.;
                let hit = world.sweep(at, by, 0.125, 0.25).unwrap();
                let mut stop = [4.5, 4.375, 4.5];
                stop[axis] += sign * (half + 0.125);
                assert!(!hit.unavailable);
                assert_eq!(hit.position, stop, "width {width} mask {mask} face {face}");
                assert_eq!(hit.touched[axis].unwrap().block, 1);
            }
        }
    }
}

/// A row of blocks along x at y = 4 and z = 4: a layer, a spray and a full block.
fn low_blocks(height: u8) -> (Vec<u8>, crate::shape::Shapes) {
    let mut data = vec![0; BYTE_COUNT];
    for (x, id) in [(4, 1), (6, 2), (8, 3)] {
        data[2 * index(x, 4, 4).unwrap()] = id;
    }
    let codes = vec![
        (1, crate::shape::LAYER + height, vec![]),
        (2, crate::shape::SPRAY, vec![]),
    ];
    (data, crate::shape::Shapes::new(codes).unwrap())
}

#[test]
fn bodies_and_lines_meet_a_layer_at_its_height() {
    for height in 1..=7 {
        let (data, shapes) = low_blocks(height);
        // Without the chunks around: a layer asks for no neighbors.
        let world = PackedWorld::new([([0; 3], data.as_slice())].into_iter())
            .unwrap()
            .with_shapes(&shapes)
            .with_noncolliding(&[2]);
        let top = 4.0 + f64::from(height) / 8.0;
        let fall = world
            .sweep([4.5, 6.0, 4.5], [0.0, -4.0, 0.0], 0.25, 1.0)
            .unwrap();
        assert_eq!(fall.position, [4.5, top, 4.5]);
        assert_eq!(fall.touched[1].unwrap().side, Side::Top);
        let hook = world.ray([4.5, 6.0, 4.5], [0.0, -4.0, 0.0]).unwrap();
        assert_eq!(hook.position, [4.5, top, 4.5]);
        assert_eq!(hook.hit.unwrap().side, Some(Side::Top));

        // Over it there is room, and below its edge there is a side.
        let over = world.sweep([3.0, top, 4.5], [2.0, 0.0, 0.0], 0.25, 1.0);
        assert_eq!(over.unwrap().blocked, [false; 3]);
        let into = world.sweep([3.0, top - 0.0625, 4.5], [2.0, 0.0, 0.0], 0.25, 1.0);
        assert_eq!(into.unwrap().position[0], 3.75);
        let above = world.ray([3.0, top + 0.01, 4.5], [2.0, 0.0, 0.0]).unwrap();
        assert!(above.hit.is_none());
        let below = world.ray([3.0, top - 0.01, 4.5], [2.0, 0.0, 0.0]).unwrap();
        assert_eq!(below.hit.unwrap().side, Some(Side::West));
    }
}

#[test]
fn bodies_and_lines_pass_a_spray_and_meet_what_is_behind_it() {
    let (data, shapes) = low_blocks(2);
    let world = PackedWorld::new([([0; 3], data.as_slice())].into_iter())
        .unwrap()
        .with_shapes(&shapes)
        .with_noncolliding(&[2]);
    let walk = world
        .sweep([5.5, 4.0, 4.5], [4.0, 0.0, 0.0], 0.25, 1.0)
        .unwrap();
    assert_eq!(walk.position, [7.75, 4.0, 4.5]);
    let hook = world.ray([5.5, 4.25, 4.5], [4.0, 0.0, 0.0]).unwrap();
    assert_eq!((hook.position[0], hook.hit.unwrap().block), (8.0, 3));
}

#[test]
fn only_known_codes_name_a_shape() {
    use crate::shape::Shapes;
    for code in 0..=u8::MAX {
        let known = matches!(code, 1..=9 | 17..=23);
        assert_eq!(Shapes::new(vec![(1, code, vec![])]).is_ok(), known);
        // Only a connecting block holds on to others.
        let holds = (1..=7).contains(&code);
        assert_eq!(Shapes::new(vec![(1, code, vec![2])]).is_ok(), holds);
    }
    let shapes = Shapes::new(vec![(1, 8, vec![]), (2, 23, vec![]), (3, 4, vec![])]).unwrap();
    assert!(shapes.is_cutout(1) && !shapes.is_cutout(2) && !shapes.is_cutout(9));
    assert_eq!(
        [0, 1, 2, 3, 9].map(|id| shapes.layer(id)),
        [None, None, Some(7), None, None]
    );
}
