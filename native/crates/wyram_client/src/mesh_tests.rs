use super::*;
use std::collections::{BTreeMap, BTreeSet};

fn job(data: Vec<u8>) -> MeshJob {
    let mut world = VoxelWorld::default();
    world.receive_chunk(
        [-2, 3, -4],
        0,
        &base64::engine::general_purpose::STANDARD.encode(data),
    );
    world.mesh_job([-2, 3, -4]).unwrap()
}

#[test]
fn liquid_mesh_keeps_solid_banks_visible_and_uses_flow_height_and_opacity() {
    let mut world = VoxelWorld::default();
    world.set_descriptors(
        HashMap::from([(
            "10".into(),
            RenderDescriptor {
                opacity: 160,
                height: 0.5,
                liquid: 10,
                block: 0,
                emissive: false,
            },
        )]),
        vec![10],
    );
    let data = bytes(|i| {
        if i == 0 {
            1
        } else if i == 1 {
            10
        } else {
            0
        }
    });
    world.receive_chunk(
        [0, 0, 0],
        0,
        &base64::engine::general_purpose::STANDARD.encode(data),
    );
    let vertices = world.mesh_job([0, 0, 0]).unwrap().build();
    assert_eq!(vertices.iter().filter(|v| !v.paint.is_clear()).count(), 36);
    let water: Vec<_> = vertices.iter().filter(|v| v.paint.is_clear()).collect();
    assert!(!water.is_empty());
    assert!(water.iter().all(|v| v.position[1] <= 0.5));
    assert!(water.iter().all(|v| v.paint.id() == 10));
    let before = world.camera_eye(Vec3::new(0.5, 0.3, 0.5), Vec3::X * 1.5);
    assert!(before.is_some());
}

#[test]
fn same_liquid_family_culls_shared_faces() {
    let mut world = VoxelWorld::default();
    world.set_descriptors(
        HashMap::from([
            (
                "10".into(),
                RenderDescriptor {
                    opacity: 255,
                    height: 1.0,
                    liquid: 10,
                    block: 0,
                    emissive: true,
                },
            ),
            (
                "11".into(),
                RenderDescriptor {
                    opacity: 255,
                    height: 0.5,
                    liquid: 10,
                    block: 0,
                    emissive: true,
                },
            ),
        ]),
        vec![10, 11],
    );
    world.receive_chunk(
        [0, 0, 0],
        0,
        &base64::engine::general_purpose::STANDARD.encode(bytes(|i| {
            if i == 0 {
                10
            } else if i == 1 {
                11
            } else {
                0
            }
        })),
    );
    let vertices = world.mesh_job([0, 0, 0]).unwrap().build();
    // The higher cell exposes only the strip above its lower neighbor, from both sides.
    let interface: Vec<_> = vertices
        .as_chunks::<6>()
        .0
        .iter()
        .filter(|q| q.iter().all(|v| v.position[0] == 1.0))
        .collect();
    assert_eq!(interface.len(), 2);
    assert!(
        interface
            .iter()
            .flat_map(|q| q.iter())
            .all(|v| v.position[1] >= 0.5)
    );
}

#[test]
fn liquid_prediction_crosses_a_noncolliding_cell_and_descriptor_changes_invalidate_jobs() {
    let mut world = VoxelWorld::default();
    world.receive_chunk(
        [0, 0, 0],
        0,
        &base64::engine::general_purpose::STANDARD.encode(bytes(|i| if i == 1 { 10 } else { 0 })),
    );
    let old_job = world.mesh_job([0, 0, 0]).unwrap();
    assert_eq!(
        world
            .predict_body([1.5, 0.0, 0.5], Vec3::X, 0.1, 0.5, 0.3)
            .unwrap()
            .x,
        1.5
    );
    world.set_descriptors(
        HashMap::from([(
            "10".into(),
            RenderDescriptor {
                opacity: 160,
                height: 1.0,
                liquid: 10,
                block: 0,
                emissive: false,
            },
        )]),
        vec![10],
    );
    assert!(!world.mesh_is_current(old_job.key, old_job.generation));
    assert_eq!(
        world
            .predict_body([1.5, 0.0, 0.5], Vec3::X, 0.1, 0.5, 0.3)
            .unwrap()
            .x,
        2.5
    );
    assert!(
        world
            .camera_eye(Vec3::new(1.5, 0.3, 0.5), Vec3::X)
            .unwrap()
            .x
            > 2.4
    );
}

#[test]
fn selection_rays_pass_through_the_empty_space_above_flowing_liquid() {
    let mut world = VoxelWorld::default();
    world.receive_chunk(
        [0, 0, 0],
        0,
        &base64::engine::general_purpose::STANDARD.encode(bytes(|i| if i == 1 { 10 } else { 0 })),
    );
    world.set_descriptors(
        HashMap::from([(
            "10".into(),
            RenderDescriptor {
                opacity: 160,
                height: 0.5,
                liquid: 10,
                block: 0,
                emissive: false,
            },
        )]),
        vec![10],
    );
    let upper = world.aim_point(Vec3::new(0.5, 0.75, 0.5), Vec3::X);
    let lower = world.aim_point(Vec3::new(0.5, 0.25, 0.5), Vec3::X);
    assert!(upper.x > 6.0);
    assert!(lower.x >= 1.0 && lower.x <= 1.1);
}

fn bytes(mut material: impl FnMut(usize) -> u16) -> Vec<u8> {
    (0..BLOCK_COUNT)
        .flat_map(|i| material(i).to_le_bytes())
        .collect()
}

type UnitFace = ([i32; 3], [i32; 3], Paint);

fn coverage(vertices: &[Vertex]) -> BTreeSet<UnitFace> {
    assert_eq!(vertices.len() % 6, 0);
    let mut faces = BTreeSet::new();
    for quad in vertices.as_chunks::<6>().0 {
        assert_eq!(quad[0].position, quad[3].position);
        assert_eq!(quad[2].position, quad[4].position);
        let a = Vec3::from_array(quad[1].position) - Vec3::from_array(quad[0].position);
        let b = Vec3::from_array(quad[2].position) - Vec3::from_array(quad[0].position);
        let cross = a.cross(b).to_array();
        let axis = cross.iter().position(|v| *v != 0.0).unwrap();
        let normal = std::array::from_fn(|i| {
            if i == axis {
                cross[i].signum() as i32
            } else {
                0
            }
        });
        let u = (axis + 1) % 3;
        let v = (axis + 2) % 3;
        let low: [i32; 3] =
            std::array::from_fn(|i| quad.iter().map(|p| p.position[i] as i32).min().unwrap());
        let high: [i32; 3] =
            std::array::from_fn(|i| quad.iter().map(|p| p.position[i] as i32).max().unwrap());
        let paint = quad[0].paint;
        assert!(quad.iter().all(|p| p.paint == paint));
        assert_eq!(crate::chunk_mesh::FACES[paint.face()].0, normal);
        for x in low[u]..high[u] {
            for y in low[v]..high[v] {
                let mut position = low;
                position[u] = x;
                position[v] = y;
                assert!(
                    faces.insert((position, normal, paint)),
                    "duplicate surface coverage"
                );
            }
        }
    }
    faces
}

#[test]
fn solid_chunk_merges_to_six_quads() {
    let job = job(bytes(|_| 1));
    assert_eq!(job.build().len(), 36);
}

#[test]
fn greedy_preserves_oriented_surface_and_paint_coverage() {
    let mut random = 42u64;
    let mut cases = vec![
        bytes(|_| 0),
        bytes(|_| 1),
        bytes(|i| if i % 16 < 8 { 1 } else { 2 }),
        bytes(|i| {
            if (i % 16 + i / 16 % 16 + i / 256).is_multiple_of(2) {
                1
            } else {
                0
            }
        }),
        bytes(|i| if i == 1234 { 0 } else { 1 }),
    ];
    for seed in 0..8 {
        cases.push(wyram_core::generate_chunk(seed, -2, 3, -4, [1, 2, 3]));
        cases.push(bytes(|_| {
            random = random.wrapping_mul(6364136223846793005).wrapping_add(1);
            (random >> 32) as u16 % 4
        }));
    }
    for data in cases {
        let job = job(data);
        assert_eq!(
            coverage(&job.build()),
            coverage(&job.snapshot.mesh_chunk(job.key))
        );
    }
}

#[test]
fn distinct_blocks_do_not_merge() {
    let job = job(bytes(|i| match i {
        0 => 1,
        1 => 3,
        _ => 0,
    }));
    assert_eq!(job.build().len(), 60);
}

/// Faces with a free place in front of them, and those inside the ground.
fn seen_and_buried(world: &VoxelWorld, vertices: &[Vertex]) -> [BTreeSet<UnitFace>; 2] {
    let (seen, buried) = coverage(vertices)
        .into_iter()
        .partition(|(position, normal, _)| {
            let [x, y, z] = std::array::from_fn(|i| position[i] + normal[i].min(0));
            world.block(x, y, z) == 0
        });
    [seen, buried]
}

pub(super) fn seen(world: &VoxelWorld, vertices: &[Vertex]) -> BTreeSet<UnitFace> {
    let [seen, _] = seen_and_buried(world, vertices);
    seen
}

/// Until the next chunk is drawn, distant terrain with a slightly lower surface may be in
/// its place.
#[test]
fn ground_at_the_border_of_a_chunk_closes_cracks_below_its_surface() {
    let buried = |height: usize, above: usize| {
        let mut world = VoxelWorld::default();
        let filled = |rows: usize| bytes(move |i| u16::from(i / 256 < rows));
        world.receive_packed([0, 0, 0], 0, filled(height));
        for offset in NEIGHBORS {
            let rows = if offset[1] > 0 { above } else { 16 };
            world.receive_packed(offset, 0, filled(rows));
        }
        let vertices = world.mesh_job([0, 0, 0]).unwrap().build();
        let [_, buried] = seen_and_buried(&world, &vertices);
        let mut rows = BTreeMap::new();
        for (position, normal, _) in buried {
            *rows.entry((normal[1], position[1])).or_insert(0) += 1;
        }
        rows.into_iter().collect::<Vec<_>>()
    };
    // Four rows of walls on four sides, below a surface at 10.
    let walls = |rows: std::ops::Range<i32>| rows.map(|y| ((0, y), 4 * 16)).collect::<Vec<_>>();
    assert_eq!(buried(10, 0), walls(6..10));
    // The ground goes on in the chunk above, for so many blocks.
    let lid = [((1, 16), 256)];
    assert_eq!(buried(16, 1), [&walls(13..16)[..], &lid].concat());
    assert_eq!(buried(16, 3), [&walls(15..16)[..], &lid].concat());
    assert_eq!(buried(16, 4), lid);
    assert_eq!(buried(16, 5), []);
}

#[test]
fn seam_and_edit_coverage_matches_the_simple_mesher() {
    let key = [-2, 3, -4];
    let mut world = VoxelWorld::default();
    for neighbor in NEIGHBORS
        .into_iter()
        .map(|offset| std::array::from_fn(|i| key[i] + offset[i]))
        .chain([key])
    {
        let data =
            wyram_core::generate_chunk(2026, neighbor[0], neighbor[1], neighbor[2], [1, 2, 3]);
        world.receive_chunk(
            neighbor,
            0,
            &base64::engine::general_purpose::STANDARD.encode(data),
        );
    }
    let before = world.mesh_job(key).unwrap();
    assert_eq!(
        seen(&world, &before.build()),
        coverage(&before.snapshot.mesh_chunk(key))
    );
    let edited = wyram_core::write_block(&world.chunks[&key].data, 0, 12, 0, 0).unwrap();
    world.receive_chunk(
        key,
        1,
        &base64::engine::general_purpose::STANDARD.encode(edited),
    );
    let after = world.mesh_job(key).unwrap();
    assert_eq!(
        seen(&world, &after.build()),
        coverage(&after.snapshot.mesh_chunk(key))
    );
    assert!(!world.mesh_is_current(before.key, before.generation));
}

#[test]
#[ignore = "manual matched meshing benchmark"]
fn matched_mesh_benchmark() {
    use std::time::Instant;
    let cases = [
        ("empty", job(bytes(|_| 0))),
        ("solid", job(bytes(|_| 1))),
        (
            "terrain",
            job(wyram_core::generate_chunk(2026, -2, 3, -4, [1, 2, 3])),
        ),
        (
            "checkerboard",
            job(bytes(|i| {
                if (i % 16 + i / 16 % 16 + i / 256).is_multiple_of(2) {
                    1
                } else {
                    0
                }
            })),
        ),
    ];
    let mut results = Vec::new();
    for (name, job) in cases {
        let candidate_vertices = job.build().len();
        let simple_vertices = job.snapshot.mesh_chunk(job.key).len();
        assert_eq!(
            coverage(&job.build()),
            coverage(&job.snapshot.mesh_chunk(job.key))
        );
        for _ in 0..10 {
            std::hint::black_box(job.build());
            std::hint::black_box(job.snapshot.mesh_chunk(job.key));
        }
        let mut simple = Vec::new();
        let mut greedy = Vec::new();
        for round in 0..30 {
            let mut measure = |candidate: bool| {
                let start = Instant::now();
                for _ in 0..10 {
                    let result = if candidate {
                        job.build()
                    } else {
                        job.snapshot.mesh_chunk(job.key)
                    };
                    std::hint::black_box(result);
                }
                let elapsed = start.elapsed().as_secs_f64() * 100.0;
                if candidate {
                    greedy.push(elapsed);
                } else {
                    simple.push(elapsed);
                }
            };
            measure(round % 2 == 0);
            measure(round % 2 != 0);
        }
        results.push(serde_json::json!({"workload":name,"simple_vertices":simple_vertices,"greedy_vertices":candidate_vertices,"simple_ms":simple,"greedy_ms":greedy}));
    }
    let path = std::env::var("WYRAM_MESH_BENCH_OUTPUT").expect("set WYRAM_MESH_BENCH_OUTPUT");
    let report = serde_json::json!({
        "schema": 1, "profile": env!("WYRAM_NATIVE_PROFILE"), "opt_level": env!("WYRAM_OPT_LEVEL"),
        "rounds": 30, "iterations_per_round": 10, "workloads": results,
    });
    std::fs::write(path, serde_json::to_vec_pretty(&report).unwrap()).unwrap();
}

fn outward(triangle: &[Vertex], center: Vec3) -> bool {
    let [a, b, c] = [0, 1, 2].map(|i| Vec3::from_array(triangle[i].position));
    (b - a).cross(c - a).dot(a - center) > 0.0
}

fn single_block(descriptor: RenderDescriptor) -> Vec<Vertex> {
    let mut world = VoxelWorld::default();
    world.set_descriptors(HashMap::from([("1".into(), descriptor)]), vec![]);
    let data = bytes(|i| u16::from(i == 0));
    world.receive_packed([0, 0, 0], 0, data);
    for offset in NEIGHBORS {
        world.receive_packed(offset, 0, bytes(|_| 0));
    }
    world.mesh_job([0, 0, 0]).unwrap().build()
}

#[test]
fn every_block_triangle_winds_outward_for_back_face_culling() {
    let vertices = single_block(RenderDescriptor::default());
    assert_eq!(vertices.len(), 36);
    assert!(vertices.chunks(3).all(|t| outward(t, Vec3::splat(0.5))));
}

#[test]
fn chunk_faces_share_the_corners_of_the_diagonal_even_inside_lava() {
    let lava = RenderDescriptor {
        height: 0.8,
        liquid: 1,
        ..Default::default()
    };
    let mut mesh = single_block(lava);
    mesh.extend(built(&mut low_world(), |i| match i {
        0..256 => 1,
        256 => REED,
        _ => 0,
    }));
    mesh.extend(single_block(WATER));
    let batches = crate::quads::split(&mesh);
    assert_eq!(batches[1].len(), 2);
    for (cutout, quads) in [false, true].into_iter().zip(batches) {
        let expected = mesh
            .iter()
            .copied()
            .filter(|v| !v.paint.is_clear() && v.paint.is_cutout() == cutout);
        let drawn = quads.iter().flat_map(|q| [0, 1, 2, 0, 2, 3].map(|i| q[i]));
        assert!(drawn.eq(expected));
    }
}

#[test]
fn opaque_liquids_stay_visible_from_inside_after_back_face_culling() {
    let lava = RenderDescriptor {
        height: 0.8,
        liquid: 1,
        ..Default::default()
    };
    let center = Vec3::new(0.5, 0.4, 0.5);
    let vertices = single_block(lava);
    let (outer, inner): (Vec<_>, Vec<_>) = vertices.chunks(3).partition(|t| outward(t, center));
    assert_eq!((outer.len(), inner.len()), (12, 12));
    // Blended liquids are drawn without culling and must not be doubled.
    let water = single_block(RenderDescriptor {
        opacity: 160,
        ..lava
    });
    assert_eq!(water.len(), 36);
}

#[test]
fn solids_keep_the_wall_a_camera_inside_an_opaque_liquid_can_see() {
    let mut world = VoxelWorld::default();
    let lava = RenderDescriptor {
        liquid: 2,
        ..Default::default()
    };
    world.set_descriptors(HashMap::from([("2".into(), lava)]), vec![2]);
    let data = bytes(|i| [1, 2].get(i).copied().unwrap_or(0));
    world.receive_packed([0, 0, 0], 0, data);
    let vertices = world.mesh_job([0, 0, 0]).unwrap().build();
    let wall = vertices
        .chunks(3)
        .filter(|t| t.iter().all(|v| v.position[0] == 1.0));
    // One quad facing the lava; the lava itself adds nothing against a solid.
    assert_eq!(wall.count(), 2);
}

const WATER: RenderDescriptor = RenderDescriptor {
    opacity: 160,
    emissive: false,
    height: 1.0,
    liquid: 10,
    block: 0,
};

/// Water source 10 with flow levels 11 and 12, lava 20, glass 4, and stone 1 and 2.
fn liquid_world() -> VoxelWorld {
    let mut world = VoxelWorld::default();
    let level = |height| RenderDescriptor { height, ..WATER };
    let lava = RenderDescriptor {
        opacity: 255,
        emissive: true,
        height: 1.0,
        liquid: 20,
        block: 0,
    };
    let glass = RenderDescriptor {
        opacity: 90,
        liquid: 0,
        ..WATER
    };
    world.set_descriptors(
        HashMap::from([
            ("4".into(), glass),
            ("10".into(), WATER),
            ("11".into(), level(0.75)),
            ("12".into(), level(0.5)),
            ("20".into(), lava),
        ]),
        vec![10, 11, 12, 20],
    );
    world
}

type LiquidFace = ([i32; 3], [i32; 3], [u32; 2], Paint);

/// Splits quads into single-block faces with their exact lower and upper heights.
fn liquid_faces(vertices: &[Vertex]) -> Vec<LiquidFace> {
    let mut faces = Vec::new();
    for quad in vertices.as_chunks::<6>().0 {
        let at = |i: usize| Vec3::from_array(quad[i].position);
        let normal = (at(1) - at(0))
            .cross(at(2) - at(0))
            .to_array()
            .map(|v| if v == 0.0 { 0 } else { v.signum() as i32 });
        let low: [f32; 3] =
            std::array::from_fn(|i| quad.iter().map(|p| p.position[i]).fold(f32::MAX, f32::min));
        let high: [f32; 3] =
            std::array::from_fn(|i| quad.iter().map(|p| p.position[i]).fold(f32::MIN, f32::max));
        let cells = |i: usize| {
            low[i].floor() as i32..(high[i].ceil() as i32).max(low[i].floor() as i32 + 1)
        };
        for x in cells(0) {
            for y in cells(1) {
                for z in cells(2) {
                    let heights = [low[1].max(y as f32), high[1].min(y as f32 + 1.0)];
                    faces.push(([x, y, z], normal, heights.map(f32::to_bits), quad[0].paint));
                }
            }
        }
    }
    faces.sort_unstable();
    faces
}

/// One quad per exposed liquid face: the reference for merged surfaces.
fn simple_liquids(world: &VoxelWorld, key: [i32; 3]) -> Vec<Vertex> {
    let mut vertices = Vec::new();
    for index in 0..BLOCK_COUNT {
        let local = [index % 16, index / 256, index / 16 % 16];
        let p: [i32; 3] = std::array::from_fn(|i| key[i] * 16 + local[i] as i32);
        let id = world.block(p[0], p[1], p[2]);
        let d = world.descriptors.get(id);
        if d.liquid == 0 {
            continue;
        }
        for (face, (offset, corners)) in crate::chunk_mesh::FACES.into_iter().enumerate() {
            let adjacent = world.block(p[0] + offset[0], p[1] + offset[1], p[2] + offset[2]);
            let other = world.descriptors.get(adjacent);
            let same = adjacent != 0 && d.liquid == other.liquid;
            let side = offset[1] == 0;
            let lower = if same && side {
                other.height.min(d.height)
            } else {
                0.0
            };
            if (same && side && lower >= d.height)
                || (same && offset[1] == 1 && d.height == 1.0)
                || (same && offset[1] == -1 && other.height == 1.0)
                || (!same && adjacent != 0 && other.opacity == 255 && other.height == 1.0)
            {
                continue;
            }
            let order: &[usize] = if d.opacity == 255 {
                &[0, 1, 2, 0, 2, 3, 0, 2, 1, 0, 3, 2]
            } else {
                &[0, 1, 2, 0, 2, 3]
            };
            vertices.extend(order.iter().map(|&corner| {
                let c: [f32; 3] = corners[corner];
                Vertex {
                    position: [
                        p[0] as f32 + c[0],
                        p[1] as f32 + lower + c[1] * (d.height - lower),
                        p[2] as f32 + c[2],
                    ],
                    paint: Paint::block(id, face, d.opacity < 255),
                }
            }));
        }
    }
    vertices
}

#[test]
fn an_ocean_surface_is_one_quad_per_chunk() {
    let mut world = liquid_world();
    for offset in NEIGHBORS.into_iter().chain([[0, 0, 0]]) {
        let data = bytes(|i| {
            if offset[1] < 0 || (offset[1] == 0 && i / 256 < 9) {
                10
            } else {
                0
            }
        });
        assert!(world.receive_packed(offset, 0, data));
    }
    let surface = world.mesh_job([0, 0, 0]).unwrap().build();
    assert_eq!(surface.len(), 6);
    assert!(surface.iter().all(|v| v.position[1] == 9.0));
}

#[test]
fn liquids_have_no_wall_towards_chunks_that_are_not_loaded() {
    let mut world = liquid_world();
    let sea = |i: usize| if i / 256 < 9 { 10 } else { 1 };
    world.receive_packed([0, 0, 0], 0, bytes(sea));
    let water = |world: &mut VoxelWorld| {
        let mut vertices = world.mesh_job([0, 0, 0]).unwrap().build();
        vertices.retain(|v| v.paint.is_clear());
        liquid_faces(&vertices)
            .into_iter()
            .filter(|(_, normal, ..)| normal[1] == 0)
            .count()
    };
    assert_eq!(water(&mut world), 0);
    // Nor is there a floor of water at the edge of what is loaded.
    let floor = |v: &Vertex| v.paint.is_clear() && v.position[1] == 0.0;
    assert!(!world.mesh_job([0, 0, 0]).unwrap().build().iter().any(floor));
    // A loaded neighbor without water does show the wall.
    world.receive_packed([1, 0, 0], 0, bytes(|_| 0));
    assert_eq!(water(&mut world), 9 * 16);
}

#[test]
fn water_waits_for_the_chunk_above_to_know_whether_it_ends() {
    let busy = HashSet::new();
    let mut world = liquid_world();
    world.set_top(1);
    let surface = |world: &mut VoxelWorld| {
        let mut work = world.next_mesh_jobs([0, 0, 0], &busy, 4);
        assert!(work.empty.is_empty());
        let job = work.jobs.pop()?;
        let above = |v: &Vertex| v.position[1] == (job.key[1] as f32 + 1.0) * 16.0;
        Some(job.build().iter().any(above))
    };
    // Water that ends below the border does not depend on the chunk above.
    world.receive_packed([0, 0, 0], 0, bytes(|i| if i / 256 < 15 { 10 } else { 0 }));
    assert_eq!(surface(&mut world), Some(false));
    world.receive_packed([0, 0, 0], 1, bytes(|i| if i / 256 == 15 { 10 } else { 1 }));
    assert_eq!(surface(&mut world), None);
    assert_eq!(world.dirty_count(), 0);
    world.receive_packed([0, 1, 0], 0, bytes(|_| 0));
    let mut work = world.next_mesh_jobs([0, 0, 0], &busy, 4);
    assert_eq!(work.empty, [[0, 1, 0]]);
    let water = work.jobs.pop().unwrap().build();
    assert!(
        water
            .iter()
            .any(|v| v.paint.is_clear() && v.position[1] == 16.0)
    );
    // No chunk can lie above the highest one.
    world.receive_packed([5, 1, 5], 0, bytes(|_| 10));
    assert_eq!(surface(&mut world), Some(true));
}

#[test]
fn merged_liquids_cover_exactly_the_faces_of_single_blocks() {
    let mut random = 7u64;
    let mut next = || {
        random = random.wrapping_mul(6364136223846793005).wrapping_add(1);
        (random >> 33) as usize
    };
    // Weighted towards water, so that large surfaces form next to every other material.
    let mixed = [10, 10, 10, 10, 10, 11, 11, 12, 20, 20, 0, 0, 1, 2, 4];
    for round in 0..12 {
        let mut world = liquid_world();
        let key = [-2, 3, -4];
        for offset in NEIGHBORS.into_iter().chain([[0, 0, 0]]) {
            let coarse: Vec<u16> = (0..64).map(|_| mixed[next() % mixed.len()]).collect();
            let data = bytes(|i| {
                if round % 3 == 0 {
                    mixed[next() % mixed.len()]
                } else {
                    coarse[(i / 256 / 4) * 16 + (i / 16 % 16 / 4) * 4 + i % 16 / 4]
                }
            });
            world.receive_packed(std::array::from_fn(|i| key[i] + offset[i]), 0, data);
        }
        let reference = simple_liquids(&world, key);
        let is_liquid = |v: &Vertex| v.paint.id() >= 10;
        let merged: Vec<_> = world
            .mesh_job(key)
            .unwrap()
            .build()
            .into_iter()
            .filter(is_liquid)
            .collect();
        assert!(!reference.is_empty());
        assert_eq!(liquid_faces(&merged), liquid_faces(&reference));
        assert!(merged.len() < reference.len());
    }
}

#[test]
fn chunks_that_cannot_show_a_face_need_no_mesh_job() {
    let busy = HashSet::new();
    let mut world = liquid_world();
    let around = |world: &mut VoxelWorld, revision, id| {
        for offset in NEIGHBORS {
            world.receive_packed(offset, revision, bytes(|_| id));
        }
    };
    let pick = |world: &mut VoxelWorld| {
        let work = world.next_mesh_jobs([0, 0, 0], &busy, 1);
        (
            work.empty.contains(&[0, 0, 0]),
            work.jobs.first().map(|job| job.key),
        )
    };
    // Air never has faces, even before its neighbors arrive.
    world.receive_packed([0, 0, 0], 0, bytes(|_| 0));
    assert_eq!(pick(&mut world), (true, None));
    assert_eq!(world.dirty_count(), 0);
    // Stone does until every neighbor hides it.
    world.receive_packed([0, 0, 0], 1, bytes(|_| 1));
    assert_eq!(pick(&mut world), (false, Some([0, 0, 0])));
    around(&mut world, 0, 2);
    assert!(pick(&mut world).0);
    // Water inside water is hidden; stone behind water is not.
    around(&mut world, 1, 10);
    assert_eq!(pick(&mut world), (false, Some([0, 0, 0])));
    world.receive_packed([0, 0, 0], 2, bytes(|_| 10));
    assert!(pick(&mut world).0);
    // One different block anywhere needs a mesh again.
    world.receive_packed([0, 1, 0], 2, bytes(|i| if i == 5 { 0 } else { 10 }));
    assert_eq!(pick(&mut world), (false, Some([0, 0, 0])));
}

#[test]
fn skipped_chunks_would_have_had_empty_meshes() {
    let ids = [0, 1, 2, 4, 10, 11, 12, 20];
    for center in ids {
        for outside in ids {
            let mut world = liquid_world();
            world.receive_packed([0, 0, 0], 0, bytes(|_| center));
            for offset in NEIGHBORS {
                world.receive_packed(offset, 0, bytes(|_| outside));
            }
            let empty = world.mesh_job([0, 0, 0]).unwrap().build().is_empty();
            world.receive_packed([0, 0, 0], 1, bytes(|_| center));
            let work = world.next_mesh_jobs([0, 0, 0], &HashSet::new(), 1);
            assert_eq!(
                work.empty.contains(&[0, 0, 0]),
                empty,
                "{center} in {outside}"
            );
        }
    }
}

#[test]
fn an_edit_in_plain_rock_or_air_opens_exactly_its_six_faces_across_chunk_borders() {
    let single = |id: u16| id.to_le_bytes().to_vec();
    let keys = || NEIGHBORS.into_iter().chain([[0, 0, 0]]);
    // Everything that would be drawn, as the client schedules it.
    let faces = |world: &mut VoxelWorld| -> usize {
        let work = world.next_mesh_jobs([0, 0, 0], &HashSet::new(), 7);
        assert_eq!(work.jobs.len() + work.empty.len(), 7);
        let faces = work.jobs.iter().map(|job| {
            let faces = seen(world, &job.build());
            assert_eq!(faces, coverage(&job.snapshot.mesh_chunk(job.key)));
            faces.len()
        });
        faces.sum()
    };
    for (filling, placed) in [(1, 0), (0, 1)] {
        for [x, y, z] in [[0, 0, 0], [15, 15, 15], [15, 7, 0], [8, 0, 3], [6, 9, 15]] {
            let mut world = VoxelWorld::default();
            for key in keys() {
                assert!(world.receive_packed(key, 0, single(filling)));
            }
            let before = faces(&mut world);
            let edited = wyram_core::write_block(&single(filling), x, y, z, placed).unwrap();
            assert!(world.receive_packed([0, 0, 0], 1, edited));
            assert_eq!(world.block(x as i32, y as i32, z as i32), placed);
            assert_eq!(faces(&mut world), before + 6, "{filling} at {x} {y} {z}");
        }
    }
}

#[test]
fn a_chunk_filled_by_an_edit_is_kept_as_a_single_block() {
    let mut world = VoxelWorld::default();
    world.receive_packed([0, 0, 0], 0, bytes(|i| u16::from(i != 5)));
    assert_eq!(world.chunks[&[0, 0, 0]].uniform, None);
    world.receive_packed([0, 0, 0], 1, bytes(|_| 1));
    assert!(matches!(
        world.chunks[&[0, 0, 0]].data(),
        wyram_core::ChunkData::Single(1)
    ));
    assert!(!world.receive_packed([0, 0, 0], 2, vec![1; 3]));
}

#[test]
fn drawing_prediction_and_aim_agree_on_all_27_pieces_for_all_64_connections() {
    let mut world = VoxelWorld::default();
    world.set_catalog(
        HashMap::from([(
            "2".into(),
            RenderDescriptor {
                opacity: 160,
                ..Default::default()
            },
        )]),
        vec![],
        Shapes::new(vec![(1, 4, vec![2])]).unwrap(),
    );
    let center = [15, 15, 15];
    for mask in 0u8..64 {
        let mut chunks = HashMap::from([([0; 3], vec![0; BYTE_COUNT])]);
        let mut put = |at: [i32; 3], id| {
            let key = at.map(|n| n.div_euclid(16));
            let [x, y, z] = at.map(|n| n.rem_euclid(16) as usize);
            let chunk = chunks.entry(key).or_insert_with(|| vec![0; BYTE_COUNT]);
            chunk[wyram_core::index(x, y, z).unwrap() * 2] = id;
        };
        put(center, 1);
        for (i, at) in neighbors(center).into_iter().enumerate() {
            put(at, if mask & (1 << i) != 0 { 2 } else { 0 });
        }
        for (key, data) in chunks {
            world.receive_packed(key, u64::from(mask), data);
        }
        let vertices = world.mesh_job([0; 3]).unwrap().build();
        let rail: Vec<_> = vertices.iter().filter(|v| v.paint.id() == 1).collect();
        let mut low = [f32::INFINITY; 3];
        let mut high = [f32::NEG_INFINITY; 3];
        let mut counts = [0; 6];
        for v in rail {
            let face = v.paint.face();
            counts[face] += 1;
            let plane = match (face % 2, mask & (1 << face) != 0) {
                (0, true) => 16.,
                (0, false) => 15.75,
                (_, true) => 15.,
                (_, false) => 15.25,
            };
            assert_eq!(v.position[face / 2], plane, "mask {mask}, face {face}");
            for i in 0..3 {
                low[i] = low[i].min(v.position[i]);
                high[i] = high[i].max(v.position[i]);
            }
        }
        assert_eq!(counts, [6; 6]);
        for x in 0..3 {
            for y in 0..3 {
                for z in 0..3 {
                    // Independent table of required neighbors for each slice.
                    let needed = [2, 0, 1][x] | [8, 0, 4][y] | [32, 0, 16][z];
                    let filled = mask & needed == needed;
                    let p = [x, y, z].map(|s| 15. + [0.125, 0.5, 0.875][s]);
                    let drawn = (0..3).all(|i| (low[i]..high[i]).contains(&p[i]));
                    let ray = world.ray(Vec3::from(p), Vec3::ZERO);
                    let feet = [p[0], p[1] - 0.05, p[2]];
                    let eye = world
                        .predict_body(feet, Vec3::X * 0.005, 0.1, 0.1, 0.05)
                        .unwrap();
                    assert_eq!(
                        [drawn, ray.hit.is_some(), eye.x == p[0]],
                        [filled; 3],
                        "mask {mask}, point {p:?}"
                    );
                }
            }
        }
    }
}

#[test]
fn edits_use_the_inset_face_and_a_missed_rail_leaves_the_next_block_selectable() {
    let mut world = VoxelWorld::default();
    world.set_catalog(
        HashMap::new(),
        vec![],
        Shapes::new(vec![(1, 3, vec![1])]).unwrap(),
    );
    world.receive_packed(
        [0; 3],
        1,
        bytes(|i| match i {
            273 => 1,
            274 => 2,
            _ => 0,
        }),
    );
    let from = Vec3::new(0.5, 1.5, 1.5);
    assert_eq!(world.aim_point(from, Vec3::X).x, 1.3125);
    assert_eq!(world.edit_target(from, Vec3::X, 0), Some([1, 1, 1]));
    assert_eq!(world.edit_target(from, Vec3::X, 2), Some([0, 1, 1]));
    let beside = Vec3::new(0.5, 1.25, 1.5);
    assert_eq!(world.edit_target(beside, Vec3::X, 0), Some([2, 1, 1]));
    assert_eq!(world.hook_landing(beside, Vec3::X, 6.).unwrap().x, 2.);
    let vertices = world.mesh_job([0; 3]).unwrap().build();
    assert_eq!(vertices.iter().filter(|v| v.paint.id() == 2).count(), 36);
}

const RAIL: u16 = 5;
const WET_RAIL: u16 = 6;
const HOT_RAIL: u16 = 7;

/// Water 10, lava 20 and glass 4 as in `liquid_world`, with a rail in air, water and lava.
fn submerged_world() -> VoxelWorld {
    let mut world = liquid_world();
    let descriptors = world.descriptors();
    let mut table: HashMap<String, RenderDescriptor> = [4, 10, 11, 12, 20]
        .map(|id| (id.to_string(), descriptors.get(id)))
        .into();
    for (id, liquid) in [(WET_RAIL, 10), (HOT_RAIL, 20)] {
        let block = RAIL;
        let around = RenderDescriptor {
            block,
            ..descriptors.get(liquid)
        };
        table.insert(id.to_string(), around);
    }
    let rails = [RAIL, WET_RAIL, HOT_RAIL];
    let shapes = rails.map(|id| (id, 4, rails.to_vec())).to_vec();
    world.set_catalog(table, vec![10, 11, 12, 20], Shapes::new(shapes).unwrap());
    world
}

fn quads(vertices: &[Vertex], keep: impl Fn(u16) -> bool) -> Vec<Vec<u32>> {
    let quads = vertices.as_chunks::<6>().0.iter();
    let mut quads: Vec<Vec<u32>> = quads
        .filter(|quad| keep(quad[0].paint.id()))
        .map(|quad| bytemuck::cast_slice(quad).to_vec())
        .collect();
    quads.sort_unstable();
    quads
}

#[test]
fn a_submerged_block_is_drawn_as_in_air_and_its_liquid_as_if_it_were_alone() {
    let ids = [
        0, 0, 1, 4, 10, 10, 11, 12, 20, RAIL, WET_RAIL, WET_RAIL, HOT_RAIL,
    ];
    let mut random = 7u64;
    let mut wet_rails = 0;
    for round in 0..40 {
        // Open water with a few rails, then every mix of neighbors, also in the next chunks.
        let mut data = || {
            bytes(|_| {
                random = random.wrapping_mul(6364136223846793005).wrapping_add(1);
                let pick = (random >> 33) as usize;
                match round {
                    0 => [10, WET_RAIL][usize::from(pick.is_multiple_of(9))],
                    1 => [20, HOT_RAIL][usize::from(pick.is_multiple_of(9))],
                    2 => WET_RAIL,
                    _ => ids[pick % ids.len()],
                }
            })
        };
        let chunks: Vec<_> = NEIGHBORS
            .into_iter()
            .chain([[0; 3]])
            .map(|key| (key, data()))
            .collect();
        // The same place with other blocks where the submerged ones are.
        let mesh = |wet: u16, hot: u16| {
            let mut world = submerged_world();
            for (key, data) in &chunks {
                let kinds = data.as_chunks::<2>().0.iter();
                let data = kinds.flat_map(|id| match u16::from_le_bytes(*id) {
                    WET_RAIL => wet.to_le_bytes(),
                    HOT_RAIL => hot.to_le_bytes(),
                    id => id.to_le_bytes(),
                });
                assert!(world.receive_packed(*key, 1, data.collect()));
            }
            let mesh = world.mesh_job([0; 3]).unwrap().build();
            world.invalidate([0; 3]);
            let work = world.next_mesh_jobs([0; 3], &HashSet::new(), 1);
            assert_eq!(work.empty.contains(&[0; 3]), mesh.is_empty());
            mesh
        };
        let (submerged, alone, dry) = (mesh(WET_RAIL, HOT_RAIL), mesh(10, 20), mesh(RAIL, RAIL));
        let is_rail = |id| id == RAIL;
        // No pocket of air, no face between equal liquids, and the usual surface.
        let around = quads(&submerged, |id| !is_rail(id));
        assert_eq!(around, quads(&alone, |id| !is_rail(id)), "round {round}");
        // Only the overhead map needs to distinguish wet and dry rails.
        let mut submerged = submerged;
        for v in submerged.iter_mut().filter(|v| is_rail(v.paint.id())) {
            let bare = Paint::block(RAIL, v.paint.face(), v.paint.is_clear());
            // Lava is not clear, so nothing in it counts as wet.
            match round {
                0 | 2 => assert_eq!(v.paint, bare.submerged().wet()),
                1 => assert_eq!(v.paint, bare.submerged()),
                _ => {}
            }
            v.paint = bare;
        }
        let rails = quads(&submerged, is_rail);
        assert_eq!(rails, quads(&dry, is_rail), "round {round}");
        wet_rails += rails.len();
    }
    assert!(wet_rails > 1000);
}

#[test]
fn one_can_build_and_dig_in_a_liquid_and_never_selects_what_is_around_a_thin_block() {
    let mut world = submerged_world();
    // Ground at 0, water from 1 to 3 with a rail along x at [_, 2, 8], and air above.
    let water = |i: usize| match (i / 256, i / 16 % 16) {
        (0, _) => 1,
        (2, 8) => WET_RAIL,
        (1..=3, _) => 10,
        _ => 0,
    };
    world.receive_packed([0; 3], 1, bytes(water));
    let target = |world: &VoxelWorld, eye: [f32; 3], aim: Vec3, block| {
        world.edit_target(Vec3::from(eye), aim, block)
    };

    // From above, water is selected as always. A thin block goes into it, others on it.
    let bank = [8.5, 5.5, 4.5];
    let down = Vec3::NEG_Y;
    assert_eq!(target(&world, bank, down, 0), Some([8, 3, 4]));
    assert_eq!(target(&world, bank, down, 1), Some([8, 4, 4]));
    assert_eq!(target(&world, bank, down, 10), Some([8, 4, 4]));
    assert_eq!(target(&world, bank, down, RAIL), Some([8, 3, 4]));

    // Under water one looks through it, to the ground and to the rail.
    let diver = [8.5, 3.5, 4.5];
    assert_eq!(target(&world, diver, down, 0), Some([8, 0, 4]));
    assert_eq!(target(&world, diver, down, 1), Some([8, 1, 4]));
    let along = [8.5, 2.5, 4.5];
    assert_eq!(world.aim_point(Vec3::from(along), Vec3::Z).z, 8.25);
    assert_eq!(target(&world, along, Vec3::Z, 0), Some([8, 2, 8]));
    assert_eq!(target(&world, along, Vec3::Z, RAIL), Some([8, 2, 7]));
    // Past the rail the line goes on, and out of the water nothing is there.
    let past = [8.5, 2.9, 4.5];
    assert_eq!(target(&world, past, Vec3::Z, 0), None);
    assert_eq!(target(&world, diver, Vec3::Y, 0), None);

    // A rail in the uppermost water can be taken out from above. Beside it is only water,
    // which stays, and then the ground.
    let shallow = |i: usize| match i / 256 {
        0 => 1,
        1 if i % 16 == 8 && i / 16 % 16 == 8 => WET_RAIL,
        1 => 10,
        _ => 0,
    };
    world.receive_packed([0; 3], 2, bytes(shallow));
    assert_eq!(target(&world, [8.5, 3.5, 8.5], down, 0), Some([8, 1, 8]));
    assert_eq!(target(&world, [8.1, 3.5, 8.1], down, 0), Some([8, 0, 8]));

    // It stops a body and a hook as in air, and the water around it doesn't.
    let feet = |x| [x, 1.0, 7.5];
    let stopped = |x| {
        world
            .predict_body(feet(x), Vec3::Z * 2., 0.1, 0.5, 0.)
            .unwrap()
            .z
    };
    assert!((stopped(8.5) - 8.15).abs() < 1e-4 && (stopped(9.5) - 9.5).abs() < 1e-4);
    let hook = |x| world.hook_landing(Vec3::new(x, 1.5, 6.5), Vec3::Z, 4.);
    assert_eq!(hook(8.5), Some(Vec3::new(8.5, 1.5, 8.25)));
    assert_eq!(hook(9.5), None);
}

#[test]
fn a_line_that_leaves_a_liquid_stops_at_the_next_one() {
    let mut world = submerged_world();
    // Water, air, water, lava in a row.
    let row = |i: usize| match i {
        0..=1 => 10,
        3 => 10,
        5 => 20,
        6 => 1,
        _ => 0,
    };
    world.receive_packed([0; 3], 1, bytes(row));
    let from = |x| world.edit_target(Vec3::new(x, 0.5, 0.5), Vec3::X, 0);
    assert_eq!(from(0.5), Some([3, 0, 0]));
    assert_eq!(from(2.5), Some([3, 0, 0]));
    assert_eq!(from(3.5), Some([5, 0, 0]));
    assert_eq!(from(5.5), Some([6, 0, 0]));
}

#[test]
fn a_face_against_a_liquid_says_so_and_does_not_join_a_dry_one() {
    // A stone floor. Water one block deep stands on its western half, with a rail in it.
    // A pillar of stone rises out of the water.
    let mut world = submerged_world();
    for key in NEIGHBORS {
        assert!(world.receive_packed(key, 1, bytes(|_| 0)));
    }
    let data = bytes(|i| {
        let x = i % CHUNK_SIDE;
        let z = i / CHUNK_SIDE % CHUNK_SIDE;
        match (i / (CHUNK_SIDE * CHUNK_SIDE), x, z) {
            (0, ..) | (1..=2, 5, 5) => 1,
            (1, 3, 3) => WET_RAIL,
            (1, 0..8, _) => 10,
            _ => 0,
        }
    });
    assert!(world.receive_packed([0; 3], 1, data));
    let mesh = world.mesh_job([0; 3]).unwrap().build();
    let stone: Vec<_> = mesh.as_chunks::<6>().0.iter().collect();
    let stone = stone.into_iter().filter(|quad| quad[0].paint.id() == 1);
    let mut seen = [0; 4];
    for quad in stone {
        let low = |axis: usize| {
            quad.iter()
                .map(|v| v.position[axis])
                .fold(f32::MAX, f32::min)
        };
        let high = |axis: usize| {
            quad.iter()
                .map(|v| v.position[axis])
                .fold(f32::MIN, f32::max)
        };
        let wet = quad[0].paint.is_wet();
        assert!(quad.iter().all(|v| v.paint == quad[0].paint));
        match (quad[0].paint.face(), low(1), high(1)) {
            // The floor under the water, under the rail included, and the floor in the air.
            (2, 1.0, 1.0) => {
                assert_eq!(wet, high(0) <= 8.0, "{:?}", [low(0), high(0)]);
                assert!(low(0) >= 8.0 || high(0) <= 8.0);
                seen[usize::from(wet)] += 1;
            }
            // The pillar is wet up to the water line and dry above it.
            (0 | 1 | 4 | 5, bottom, top) if bottom >= 1.0 => {
                assert_eq!(
                    (wet, top),
                    if bottom == 1.0 {
                        (true, 2.0)
                    } else {
                        (false, 3.0)
                    }
                );
                seen[2 + usize::from(wet)] += 1;
            }
            // The sides and the underside of the floor and the top of the pillar touch air.
            _ => assert!(!wet),
        }
    }
    assert!(
        seen[0] >= 1 && seen[1] >= 1 && seen[2..] == [4, 4],
        "{seen:?}"
    );
    // The rail stands in the water. The water itself is not in any.
    let others = mesh.iter().filter(|v| v.paint.id() != 1);
    assert!(others.clone().any(|v| v.paint.id() == RAIL));
    assert!(
        others
            .clone()
            .all(|v| v.paint.is_wet() == (v.paint.id() == RAIL))
    );
}

#[test]
fn nothing_against_a_liquid_that_is_not_clear_counts_as_wet() {
    let mut world = submerged_world();
    for key in NEIGHBORS {
        assert!(world.receive_packed(key, 1, bytes(|_| 0)));
    }
    // A stone floor under lava, with a rail in the lava.
    let data = bytes(|i| match i / (CHUNK_SIDE * CHUNK_SIDE) {
        0 => 1,
        1 if i % 7 == 0 => HOT_RAIL,
        1 => 20,
        _ => 0,
    });
    assert!(world.receive_packed([0; 3], 1, data));
    let mesh = world.mesh_job([0; 3]).unwrap().build();
    assert!(mesh.iter().any(|v| v.paint.id() == RAIL));
    assert!(mesh.iter().all(|v| !v.paint.is_wet()));
}

const REED: u16 = 5;
const WET_REED: u16 = 6;
const HOT_REED: u16 = 7;
const TURF: u16 = 8;
const MUD: u16 = 9;
const WET_MUD: u16 = 13;
const LITTER: u16 = 14;
const WET_LITTER: u16 = 15;

/// The liquids and the glass of `liquid_world` with a spray, a layer of two eighths and one of
/// seven. The spray also stands in water and in lava, and the high layer lies in water.
fn low_world() -> VoxelWorld {
    use wyram_core::shape::{GROUND_COVER, LAYER, SPRAY};
    let mut world = liquid_world();
    let descriptors = world.descriptors();
    let mut table: HashMap<String, RenderDescriptor> = [4, 10, 11, 12, 20]
        .map(|id| (id.to_string(), descriptors.get(id)))
        .into();
    for (id, liquid, block) in [
        (WET_REED, 10, REED),
        (HOT_REED, 20, REED),
        (WET_MUD, 10, MUD),
        (WET_LITTER, 10, LITTER),
    ] {
        let around = descriptors.get(liquid);
        table.insert(id.to_string(), RenderDescriptor { block, ..around });
    }
    let shapes = [
        (REED, SPRAY),
        (WET_REED, SPRAY),
        (HOT_REED, SPRAY),
        (TURF, LAYER + 2),
        (MUD, LAYER + 7),
        (WET_MUD, LAYER + 7),
        (LITTER, GROUND_COVER),
        (WET_LITTER, GROUND_COVER),
    ];
    let shapes = shapes.map(|(id, code)| (id, code, vec![])).to_vec();
    let passable = vec![10, 11, 12, 20, REED, WET_REED, HOT_REED, LITTER, WET_LITTER];
    world.set_catalog(table, passable, Shapes::new(shapes).unwrap());
    world
}

fn index(x: usize, y: usize, z: usize) -> usize {
    (y * CHUNK_SIDE + z) * CHUNK_SIDE + x
}

fn built(world: &mut VoxelWorld, block: impl FnMut(usize) -> u16) -> Vec<Vertex> {
    world.forget([0; 3]);
    assert!(world.receive_packed([0; 3], 1, bytes(block)));
    world.mesh_job([0; 3]).unwrap().build()
}

#[test]
fn ground_cover_adds_one_top_cutout_and_leaves_the_whole_floor_visible() {
    let mut world = low_world();
    let at = index(4, 1, 4);
    let ground = |i| u16::from(i < 256);
    let bare = built(&mut world, ground);
    let mesh = built(&mut world, |i| if i == at { LITTER } else { ground(i) });
    let [solid, sheets] = crate::quads::split(&mesh);
    assert_eq!(solid, crate::quads::split(&bare)[0]);
    let [sheet] = sheets.as_slice() else {
        panic!("expected a single cutout")
    };
    let y = 1. + 1. / 256.;
    assert_eq!(
        sheet.map(|v| v.position),
        [[4., y, 4.], [4., y, 5.], [5., y, 5.], [5., y, 4.],]
    );
    assert!(
        sheet
            .iter()
            .all(|v| v.paint.id() == LITTER && v.paint.face() == 2)
    );

    let from = Vec3::new(4.5, 3., 4.5);
    assert_eq!(world.aim_point(from, Vec3::NEG_Y).y, y);
    assert_eq!(world.edit_target(from, Vec3::NEG_Y, 0), Some([4, 1, 4]));
    assert_eq!(world.hook_landing(from, Vec3::NEG_Y, 6.).unwrap().y, 1.);
    let feet = world.predict_body([4.5, 2., 4.5], Vec3::NEG_Y * 2., 0.25, 1., 0.);
    assert_eq!(feet.unwrap().y, 1.);
}

#[test]
fn a_spray_is_two_crossed_sheets_that_hide_nothing() {
    let mut world = low_world();
    let at = index(3, 1, 5);
    let ground = |i| u16::from(i < 256);
    let bare = built(&mut world, ground);
    let mesh = built(&mut world, |i| if i == at { REED } else { ground(i) });
    let (sheets, rest): (Vec<_>, Vec<_>) = mesh.iter().partition(|v| v.paint.is_cutout());
    assert_eq!(rest, bare.iter().collect::<Vec<_>>());
    assert_eq!(sheets.len(), 12);
    for (sheet, axis) in sheets.as_chunks::<6>().0.iter().zip([0, 2]) {
        let place: [f32; 3] = [3., 1., 5.];
        for (i, start) in place.iter().enumerate() {
            let mut ends: Vec<f32> = sheet
                .iter()
                .map(|v: &&Vertex| v.position[i] - start)
                .collect();
            ends.sort_by(f32::total_cmp);
            ends.dedup();
            let expected: &[f32] = if i == axis { &[0.5] } else { &[0., 1.] };
            assert_eq!(ends, expected);
        }
        assert!(sheet.iter().all(|v| v.paint.id() == REED));
        assert_eq!(sheet[0].paint.face() / 2, axis);
    }
    // Neither does one against it, nor full blocks all around.
    let crowded = built(&mut world, |i| {
        if i == at {
            REED
        } else {
            1 + u16::from(i == at + 1)
        }
    });
    assert_eq!(crowded.iter().filter(|v| v.paint.is_cutout()).count(), 12);
}

#[test]
fn a_field_of_one_layer_is_a_few_large_faces_at_its_height() {
    let mut world = low_world();
    for (id, height) in [(TURF, 0.25), (MUD, 0.875)] {
        let mesh = built(&mut world, |i| match i / 256 {
            0 => 1,
            1 => id,
            _ => 0,
        });
        let layer: Vec<_> = mesh.iter().filter(|v| v.paint.id() == id).collect();
        // The top and four sides. The ground under it needs no top and the layer no bottom.
        assert_eq!(layer.len(), 5 * 6);
        assert!(layer.iter().all(|v| v.paint.face() != 3));
        let highest = layer.iter().map(|v| v.position[1]).fold(0., f32::max);
        assert_eq!(highest, 1. + height);
        assert!(
            !mesh
                .iter()
                .any(|v| v.paint.id() == 1 && v.paint.face() == 2)
        );
    }
}

/// Merged faces cover exactly what a look at each block and its neighbor calls for.
#[test]
fn layers_among_other_blocks_show_what_their_neighbors_leave_open() {
    let ids = [0, 0, 1, 1, 4, 10, TURF, TURF, MUD, MUD];
    let mut random = 11u64;
    for _ in 0..30 {
        let mut pick = || {
            random = random.wrapping_mul(6364136223846793005).wrapping_add(1);
            ids[(random >> 33) as usize % ids.len()]
        };
        let mut world = low_world();
        for key in NEIGHBORS {
            world.receive_packed(key, 1, bytes(|_| pick()));
        }
        let mesh = built(&mut world, |_| pick());
        let mut drawn = BTreeMap::new();
        for quad in mesh.as_chunks::<6>().0 {
            let [a, b, c] = [0, 1, 2].map(|i| Vec3::from_array(quad[i].position));
            let area = (b - a).cross(c - a).length() * 8.;
            let at = (quad[0].paint.id(), quad[0].paint.face());
            *drawn.entry(at).or_insert(0.) += area;
        }
        let height = |id| match id {
            TURF => 2.,
            MUD => 7.,
            _ => 8.,
        };
        for id in [TURF, MUD] {
            for (face, (offset, _)) in crate::chunk_mesh::FACES.into_iter().enumerate() {
                let mut open = 0.;
                for i in (0..BLOCK_COUNT).filter(|i| world.chunks[&[0; 3]].data().get(*i) == id) {
                    let cell = [i % 16, i / 256, i / 16 % 16].map(|v| v as i32);
                    let [x, y, z] = std::array::from_fn(|i| cell[i] + offset[i]);
                    let other = world.block(x, y, z);
                    let opaque = !matches!(other, 0 | 4 | 10);
                    open += match offset[1] {
                        1 => 8.,
                        -1 if other == 1 => 0.,
                        -1 => 8.,
                        _ if opaque => f32::max(height(id) - height(other), 0.),
                        _ => height(id),
                    };
                }
                let area = drawn.get(&(id, face)).copied().unwrap_or(0.);
                assert!((area - open).abs() < 0.01, "{id} {face}: {area} {open}");
            }
        }
    }
}

#[test]
fn drawing_walking_aiming_and_hooks_agree_on_the_top_of_a_layer() {
    let mut world = low_world();
    for (id, top) in [(TURF, 1.25), (MUD, 1.875)] {
        let layer = move |i| match i {
            0..256 => 1,
            i if i == index(4, 1, 4) => id,
            _ => 0,
        };
        let mesh = built(&mut world, layer);
        for key in NEIGHBORS {
            world.receive_packed(key, 1, bytes(|_| 0));
        }
        let drawn = mesh.iter().filter(|v| v.paint.id() == id);
        assert_eq!(drawn.map(|v| v.position[1]).fold(0., f32::max), top);
        let above = Vec3::new(4.5, 3., 4.5);
        assert_eq!(world.aim_point(above, Vec3::NEG_Y).y, top);
        assert_eq!(world.hook_landing(above, Vec3::NEG_Y, 6.).unwrap().y, top);
        assert_eq!(world.edit_target(above, Vec3::NEG_Y, 0), Some([4, 1, 4]));
        assert_eq!(world.edit_target(above, Vec3::NEG_Y, 1), Some([4, 2, 4]));
        let feet = world.predict_body([4.5, 3., 4.5], Vec3::NEG_Y * 4., 0.25, 1., 0.);
        assert_eq!(feet.unwrap().y, top);
        // Right above it one looks and walks past.
        let over = Vec3::new(3., top + 0.01, 4.5);
        assert!(world.ray(over, Vec3::X * 3.).hit.is_none());
    }
}

#[test]
fn a_spray_is_aimed_at_by_its_middle_and_lets_everything_else_through() {
    let mut world = low_world();
    built(&mut world, |i| match i {
        0..256 => 1,
        i if i == index(4, 1, 4) => REED,
        i if i == index(6, 1, 4) => 2,
        _ => 0,
    });
    for key in NEIGHBORS {
        world.receive_packed(key, 1, bytes(|_| 0));
    }
    let from = Vec3::new(2.5, 1.5, 4.5);
    assert_eq!(world.aim_point(from, Vec3::X).x, 4.25);
    assert_eq!(world.edit_target(from, Vec3::X, 0), Some([4, 1, 4]));
    // Beside and over the clump one reaches what is behind it.
    for past in [Vec3::new(2.5, 1.5, 4.125), Vec3::new(2.5, 1.875, 4.5)] {
        assert_eq!(world.edit_target(past, Vec3::X, 0), Some([6, 1, 4]));
    }
    assert_eq!(world.hook_landing(from, Vec3::X, 6.).unwrap().x, 6.);
    let feet = world.predict_body([3., 1., 4.5], Vec3::X * 2., 0.25, 1., 0.);
    assert_eq!(feet.unwrap().x, 5.);
}

#[test]
fn sprays_and_layers_in_a_liquid_leave_it_whole() {
    let mut world = low_world();
    let dry = |i, id| {
        if i == index(4, 1, 4) || i == index(5, 1, 4) {
            id
        } else {
            0
        }
    };
    let pond = |i, id| match dry(i, id) {
        0 if i < 256 => 1,
        0 if i < 512 => 10,
        id => id,
    };
    let alone = built(&mut world, |i| pond(i, 10));
    for (wet, block, expected) in [
        (WET_REED, REED, 4),
        (WET_LITTER, LITTER, 2),
        (WET_MUD, MUD, 8),
    ] {
        let mesh = built(&mut world, |i| pond(i, wet));
        assert_eq!(quads(&mesh, |id| id != block), quads(&alone, |_| true));
        let standing: Vec<_> = mesh.iter().filter(|v| v.paint.id() == block).collect();
        assert!(standing.iter().all(|v| v.paint.is_wet()));
        assert_eq!(standing.len(), expected * 6);
    }
    // Cutouts go into still water, and one can still take them out.
    built(&mut world, |i| pond(i, 10));
    let from = Vec3::new(4.5, 4., 4.5);
    assert_eq!(world.edit_target(from, Vec3::NEG_Y, REED), Some([4, 1, 4]));
    built(&mut world, |i| pond(i, WET_REED));
    let hit = world.trace(from, Vec3::NEG_Y * 6., true).hit.unwrap();
    assert_eq!((hit.block, hit.cell), (WET_REED, [4, 1, 4]));
}

/// Every kind of solid face, at the borders of the world and in the highest one: whole blocks,
/// layers, connecting pieces, what stands in water, and lava that flows down in sevenths.
#[test]
fn a_solid_face_comes_out_of_its_record_as_the_mesher_made_it() {
    use crate::chunk_faces::{chunk, corner, pack};
    use wyram_core::shape::{LAYER, SPRAY};
    let liquid = |liquid, opacity, height, block| RenderDescriptor {
        opacity,
        height,
        liquid,
        block,
        emissive: false,
    };
    let descriptors = [
        (10, liquid(10, 160, 1.0, 0)),
        (20, liquid(20, 255, 1.0, 0)),
        (21, liquid(20, 255, 5.0 / 7.0, 0)),
        (22, liquid(20, 255, 2.0 / 7.0, 0)),
        (30, liquid(10, 160, 1.0, MUD)),
        (31, liquid(20, 255, 1.0, MUD)),
        (32, liquid(10, 160, 1.0, 40)),
    ];
    let shapes = [
        (TURF, LAYER + 2, vec![]),
        (MUD, LAYER + 7, vec![]),
        (30, LAYER + 7, vec![]),
        (31, LAYER + 7, vec![]),
        (40, 3, vec![40, 1]),
        (32, 3, vec![40, 1]),
        (REED, SPRAY, vec![]),
    ];
    let blocks = [
        0, 0, 0, 1, 1, 2, 10, 20, 21, 22, 30, 31, 32, 40, 40, TURF, MUD, REED,
    ];
    let mut random = 5_u32;
    let mut pick = move || {
        random = random.wrapping_mul(1_664_525).wrapping_add(1_013_904_223);
        blocks[(random >> 16) as usize % blocks.len()]
    };
    let (mut turned, mut sixteenths, mut sevenths, mut submerged, mut widest) = (0, 0, 0, 0, 0);
    for key in [[0, 0, 0], [-62_500, 255, 62_500], [62_500, -256, -62_501]] {
        for noisy in [true, false] {
            let mut world = VoxelWorld::default();
            let table = descriptors.map(|(id, block)| (id.to_string(), block));
            let shapes = Shapes::new(shapes.to_vec()).unwrap();
            world.set_catalog(table.into(), vec![], shapes);
            // Random blocks try all pairs, and even layers of them give the widest faces.
            let mut row = 0;
            let data = bytes(|i| {
                if noisy || i % 256 == 0 {
                    row = pick();
                }
                row
            });
            assert!(world.receive_packed(key, 1, data));
            let mesh = world.mesh_job(key).unwrap().build();
            let [solid, _] = crate::quads::split(&mesh);
            assert!(!solid.is_empty());
            let begin = chunk(key);
            for quad in solid {
                let corners = quad.map(|v| v.position);
                let paint: u32 = bytemuck::cast(quad[0].paint);
                let record = pack(begin, corners, paint);
                for (i, expected) in corners.iter().enumerate() {
                    let found = corner(begin, record, i as u32);
                    assert_eq!(found.map(f32::to_bits), expected.map(f32::to_bits));
                }
                assert_eq!(record[0] & crate::chunk_faces::PAINT, paint);
                turned += record[0] >> 22 & 1;
                sixteenths += u32::from(corners[0][0].fract() != 0.0);
                sevenths += u32::from((corners[2][1] * 16.0).fract() != 0.0);
                submerged += paint >> 20 & 1;
                widest += u32::from((corners[0][0] - corners[2][0]).abs() == 16.0);
            }
        }
    }
    let seen = [turned, sixteenths, sevenths, submerged, widest];
    assert!(seen.iter().all(|count| *count > 0), "{seen:?}");
}

/// `chunk_faces.rs` leaves room for exactly the paint of solid faces and of whether they are clear.
#[test]
fn paint_fits_beside_the_ends_of_a_solid_face() {
    let paint = |face| Paint::block(!0, face, true).submerged().wet();
    let all = (0..6).fold(0, |all, face| all | bytemuck::cast::<_, u32>(paint(face)));
    assert_eq!(all, crate::chunk_faces::PAINT);
}
