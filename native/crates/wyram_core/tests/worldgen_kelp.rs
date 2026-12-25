mod worlds;
use std::collections::HashSet;
use worlds::{BLADE, KELP, WATER, kelp_forest};
use wyram_core::{ChunkData, worldgen::Generator};

#[test]
fn kelp_reaches_from_the_floor_into_plain_water_in_either_order() {
    let g = Generator::new(2026, kelp_forest()).unwrap();
    let bare = Generator::new(2026, worlds::low()).unwrap();
    let mut heights = HashSet::new();
    let mut counts = Vec::new();
    let mut through_water = false;
    let mut across = false;
    for cx in -2..3 {
        for cz in -2..3 {
            let mut keys: Vec<_> = (-7..=0).map(|cy| [cx, cy, cz]).collect();
            let batch = g.chunks(&keys).unwrap();
            keys.reverse();
            assert!(g.chunks(&keys).unwrap().iter().rev().eq(&batch));
            let mut plants = 0;
            for (key, data) in keys.into_iter().rev().zip(batch) {
                let chunk = ChunkData::parse(&data).unwrap();
                assert!(chunk.to_vec() == g.computed_chunk(key).unwrap());
                let mut changed = false;
                for (i, id) in chunk.blocks().enumerate() {
                    if !matches!(id, KELP | BLADE) {
                        continue;
                    }
                    let i = i as i32;
                    let [x, y, z] = [
                        cx * 16 + i % 16,
                        key[1] * 16 + i / 256,
                        cz * 16 + i / 16 % 16,
                    ];
                    assert_eq!(bare.voxel([x, y, z]), WATER);
                    assert_eq!(g.voxel([x, y, z]), id);
                    changed = true;
                    if id == BLADE {
                        let next = [[x + 1, z], [x - 1, z], [x, z + 1], [x, z - 1]];
                        let stalk = next
                            .into_iter()
                            .find(|&[a, b]| g.voxel([a, y, b]) == KELP)
                            .unwrap();
                        across |= stalk.map(|v| v.div_euclid(16)) != [cx, cz];
                    } else {
                        let floor = g.column(x, z).height;
                        if y == floor + 1 {
                            plants += 1;
                        } else {
                            assert_eq!(g.voxel([x, y - 1, z]), KELP);
                        }
                        if g.voxel([x, y + 1, z]) != KELP {
                            heights.insert(y - floor);
                        }
                    }
                }
                through_water |= changed && bare.chunk(key).unwrap() == WATER.to_le_bytes();
            }
            counts.push(plants);
        }
    }
    assert!(through_water && across);
    assert!(
        heights.len() >= 8 && heights.iter().any(|&h| h >= 20),
        "{heights:?}"
    );
    assert!(
        counts.contains(&0) && counts.iter().any(|&n| n >= 7),
        "{counts:?}"
    );
    for cell in [2, 4, 8, 16] {
        assert_eq!(
            g.distant_tile(cell, [0, 0], &[]),
            bare.distant_tile(cell, [0, 0], &[])
        );
    }
}
