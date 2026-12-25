mod worlds;
use std::collections::HashSet;
use worlds::{BRANCH, ROOT, forest};
use wyram_core::{ChunkData, worldgen::Generator};

#[test]
fn a_buried_tip_breaks_an_otherwise_plain_chunk_of_rock() {
    let mut settings = forest();
    settings.carvers.clear();
    settings.islands = None;
    let g = Generator::new(2026, settings.clone()).unwrap();
    settings.biomes[0].features.clear();
    let bare = Generator::new(2026, settings).unwrap();
    let key = [1, 1, 60];
    assert_eq!(bare.chunk(key).unwrap(), [3, 0]);
    assert_eq!(g.voxel([25, 31, 960]), ROOT);
    let data = g.chunk(key).unwrap();
    assert_eq!(ChunkData::parse(&data).unwrap().get(15 * 256 + 9), ROOT);
    assert!(data == g.computed_chunk(key).unwrap());
}

#[test]
fn roots_stop_on_the_dry_side_of_a_shore_cliff_or_opening() {
    let shore = Generator::new(2026, forest()).unwrap();
    assert_eq!(shore.voxel([890, 3, 549]), 5);
    assert_eq!(shore.column(885, 549).height, 0);
    assert_eq!(shore.voxel([886, 1, 549]), ROOT);
    assert_eq!(shore.voxel([885, 0, 549]), 1);
    assert_eq!(shore.voxel([885, 1, 549]), 0);

    let mut cliff = forest();
    cliff.biomes[0].mesas = worlds::mesas().biomes[0].mesas;
    let g = Generator::new(2026, cliff).unwrap();
    assert_eq!(g.voxel([504, 41, 957]), 5);
    assert_eq!(g.column(503, 957).height, 37);
    for y in 37..=44 {
        assert_ne!(g.voxel([503, y, 957]), ROOT);
    }

    let mut rift = forest();
    let cut = &mut rift.carvers[0];
    cut.kind = 1;
    cut.surface_buffer = 0;
    cut.threshold = 0.5;
    let g = Generator::new(2026, rift).unwrap();
    assert_eq!(g.voxel([414, 5, 855]), 5);
    assert_eq!(g.column(415, 855).height, 4);
    for y in 0..=8 {
        assert_eq!(g.voxel([415, y, 855]), 0);
    }
}

#[test]
fn only_trees_with_deep_enough_roots_can_have_limbs() {
    for (kind, root, branch, depth) in [
        (1, ROOT, BRANCH, 8),
        (0, ROOT, 0, 8),
        (0, 0, BRANCH, 8),
        (0, ROOT, BRANCH, 1),
    ] {
        let mut s = forest();
        let f = &mut s.biomes[0].features[0];
        (f.kind, f.root, f.branch, f.support_depth) = (kind, root, branch, depth);
        assert!(Generator::new(1, s).is_err());
    }
}

#[test]
fn roots_and_branches_cross_borders_in_either_order() {
    let g = Generator::new(2026, forest()).unwrap();
    let mut counts = [0; 3];
    let mut crossing = [false; 2];
    let mut wood = HashSet::new();
    for cx in 38..44 {
        for cz in 38..44 {
            let y = g.column(cx * 16 + 8, cz * 16 + 8).height.div_euclid(16);
            let keys = [
                [cx, y - 1, cz],
                [cx, y, cz],
                [cx, y + 1, cz],
                [cx, y + 2, cz],
            ];
            let batch = g.chunks(&keys).unwrap();
            let mut reverse = keys;
            reverse.reverse();
            assert!(g.chunks(&reverse).unwrap().iter().rev().eq(&batch));
            for ([x, y, z], data) in keys.into_iter().zip(batch) {
                let chunk = ChunkData::parse(&data).unwrap();
                assert!(data == g.chunk([x, y, z]).unwrap());
                assert!(chunk.to_vec() == g.computed_chunk([x, y, z]).unwrap());
                for (i, id) in chunk.blocks().enumerate() {
                    if id != ROOT && id != BRANCH {
                        continue;
                    }
                    let i = i as i32;
                    let p = [x * 16 + i % 16, y * 16 + i / 256, z * 16 + i / 16 % 16];
                    assert_eq!(g.voxel(p), id, "{p:?}");
                    wood.insert(p);
                    for axis in [0, 2] {
                        if p[axis].rem_euclid(64) == 0 {
                            let mut next = p;
                            next[axis] -= 1;
                            if g.voxel(next) == id {
                                crossing[usize::from(id == BRANCH)] = true;
                            }
                        }
                    }
                    let ground = g.column(p[0], p[2]).height;
                    counts[if id == BRANCH {
                        2
                    } else {
                        usize::from(p[1] <= ground)
                    }] += 1;
                }
            }
        }
    }
    assert_eq!(
        crossing,
        [true, true],
        "roots and branches across region boundaries"
    );
    assert!(
        counts.iter().all(|&n| n > 0),
        "above, buried, branches: {counts:?}"
    );
    // Every connected limb has a log and reaches the material at its other end.
    let mut visited = HashSet::<[i32; 3]>::new();
    for &start in &wood {
        if visited.contains(&start) {
            continue;
        }
        if !(615..697).contains(&start[0]) || !(615..697).contains(&start[2]) {
            continue;
        }
        let id = g.voxel(start);
        let mut seen = HashSet::new();
        let mut todo = vec![start];
        let (mut log, mut end) = (false, false);
        while let Some(p) = todo.pop() {
            if !seen.insert(p) {
                continue;
            }
            for delta in [
                [1, 0, 0],
                [-1, 0, 0],
                [0, 1, 0],
                [0, -1, 0],
                [0, 0, 1],
                [0, 0, -1],
            ] {
                let next = std::array::from_fn(|i| p[i] + delta[i]);
                let block = g.voxel(next);
                log |= block == 5;
                end |= if id == ROOT {
                    matches!(block, 1..=3) && p[1] <= g.column(p[0], p[2]).height
                } else {
                    block == 6
                };
                if block == id {
                    todo.push(next);
                }
            }
        }
        visited.extend(seen);
        assert!(log && end, "{id} at {start:?} log {log} end {end}");
    }
}
