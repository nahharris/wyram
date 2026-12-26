use std::time::{Duration, Instant};

use super::*;
use crate::world::RenderDescriptor;
use wyram_core::BYTE_COUNT;

const STONE: u16 = 1;
const LAVA: u16 = 2;
const WATER: u16 = 3;
const HOME: Key = [0, 0, 0];

fn kinds() -> Kinds {
    let lava = RenderDescriptor {
        emissive: true,
        liquid: LAVA,
        ..Default::default()
    };
    let water = RenderDescriptor {
        opacity: 180,
        liquid: WATER,
        height: 0.5,
        ..Default::default()
    };
    let descriptors = Descriptors::new([(LAVA, lava), (WATER, water)].into_iter());
    let colors = HashMap::from([
        (STONE, [128; 3]),
        (LAVA, [255, 128, 0]),
        (WATER, [0, 100, 200]),
    ]);
    Kinds::new(&colors, &descriptors)
}

fn data(block: impl Fn(IVec3) -> u16) -> Vec<u8> {
    (0..BLOCK_COUNT as i32)
        .map(|i| IVec3::new(i % SIDE, i / (SIDE * SIDE), i / SIDE % SIDE))
        .flat_map(|at| block(at).to_le_bytes())
        .collect()
}

/// The light in the chunk at the origin, in a world given by coordinates.
fn brick(block: impl Fn(IVec3) -> u16) -> Option<Brick> {
    let mut world = VoxelWorld::default();
    for key in around(HOME) {
        let corner = IVec3::from(key) * SIDE;
        world.receive_packed(key, 1, data(|at| block(corner + at)));
    }
    let chunks = around(HOME).map(|key| world.chunk(key).cloned());
    Area::new(&chunks, &kinds()).brick()
}

fn at(x: i32, y: i32, z: i32) -> usize {
    ((y * SIDE + z) * SIDE + x) as usize
}

/// A pool of lava on top of solid ground.
fn pool(low: IVec3, at: IVec3) -> u16 {
    let inside = |v: i32, low: i32| (low..low + 2).contains(&v);
    if at.y > low.y {
        0
    } else if at.y == low.y && inside(at.x, low.x) && inside(at.z, low.z) {
        LAVA
    } else {
        STONE
    }
}

#[test]
fn lava_lights_what_is_near_in_its_own_color() {
    let brick = brick(|place| pool(IVec3::new(4, 2, 8), place)).unwrap();
    let light = |x, y, z| brick.light[at(x, y, z)];
    assert!(light(5, 4, 8)[0] > light(8, 4, 8)[0]);
    assert!(light(8, 4, 8)[0] > light(12, 4, 8)[0]);
    let [r, g, b, a] = light(6, 4, 8);
    assert!(r > g && g > 0 && b == 0 && a == 255);
    assert_eq!(light(5, 2, 12), [0; 4], "stone has no light of its own");
}

#[test]
fn light_knows_where_it_comes_from() {
    let brick = brick(|place| pool(IVec3::new(4, 2, 8), place)).unwrap();
    let [x, y, z, _] = brick.toward[at(12, 4, 8)];
    assert!(x < -100 && y < 0 && z.abs() < 20, "{:?}", [x, y, z]);
}

#[test]
fn walls_keep_the_light_out() {
    let room = |wall: bool| {
        brick(move |place| {
            if wall && place.x == 8 {
                STONE
            } else {
                pool(IVec3::new(4, 2, 8), place)
            }
        })
        .unwrap()
    };
    assert!(room(false).light[at(11, 4, 8)][0] > 0);
    assert_eq!(room(true).light[at(11, 4, 8)][..3], [0; 3]);
    assert_eq!(
        room(true).light[at(6, 4, 8)],
        room(false).light[at(6, 4, 8)]
    );
}

#[test]
fn water_takes_its_color_from_the_light_that_crosses_it() {
    let room = |between: u16| {
        let block = move |place: IVec3| match place.x {
            7..10 if place.y > 2 => between,
            _ => pool(IVec3::new(4, 2, 8), place),
        };
        brick(block).unwrap().light[at(11, 5, 8)]
    };
    let [clear, tinted] = [room(0), room(WATER)];
    assert!(tinted[0] > 0 && tinted[0] < clear[0]);
    // This water has much less red than green.
    let green = |light: [u8; 4]| f32::from(light[1]) / f32::from(light[0]);
    assert!(green(tinted) > green(clear) * 1.2, "{clear:?} {tinted:?}");
}

#[test]
fn the_eye_enters_glowing_liquid_at_its_flow_height() {
    let mut world = VoxelWorld::default();
    let flow = RenderDescriptor {
        liquid: LAVA,
        emissive: true,
        height: 0.25,
        ..Default::default()
    };
    let id = 4;
    world.receive_packed([0, -1, 0], 1, data(|_| id));
    let mut glow = Glow::new();
    glow.set_kinds(Kinds::new(
        &HashMap::from([(id, [255, 128, 0])]),
        &Descriptors::new([(id, flow)].into_iter()),
    ));
    let at = |y| glow.liquid_at(&world, Vec3::new(8.5, y, 8.5));
    assert!(at(-0.75).is_none());
    let liquid = at(-0.751).unwrap();
    assert!(liquid.emissive);
    assert!(liquid.color.x > liquid.color.y && liquid.color.y > liquid.color.z);
}

#[test]
fn external_cameras_can_cross_flowing_water_while_the_character_stays_dry() {
    use crate::camera::Camera;

    let mut world = VoxelWorld::default();
    let flow = RenderDescriptor {
        liquid: WATER,
        opacity: 180,
        height: 0.5,
        ..Default::default()
    };
    let id = 4;
    world.set_descriptors(HashMap::from([(id.to_string(), flow)]), vec![id]);
    world.receive_packed(HOME, 1, data(|at| if at.y == 3 { id } else { 0 }));
    let mut glow = Glow::new();
    glow.set_kinds(Kinds::new(
        &HashMap::from([(id, [30, 112, 152])]),
        &world.descriptors(),
    ));
    let eye = Vec3::new(8., 3.75, 8.);
    let wet = |camera: &Camera, pitch| {
        let view = camera.view(eye, Vec3::new(0., pitch, 1.).normalize(), &world, 0.28);
        glow.liquid_at(&world, view.position).is_some()
    };
    let mut camera = Camera::default();
    assert!(!wet(&camera, 0.2));
    camera.cycle();
    assert!(wet(&camera, 0.2));
    assert!(!wet(&camera, 0.0));
    camera.cycle();
    assert!(wet(&camera, -0.2));
    assert!(!wet(&camera, 0.0));
}

#[test]
fn the_eye_is_only_in_water_below_its_surface() {
    let mut world = VoxelWorld::default();
    world.receive_packed(HOME, 1, data(|at| if at.y < 4 { WATER } else { 0 }));
    let mut glow = Glow::new();
    glow.set_kinds(kinds());
    let color = |y: f32| {
        glow.liquid_at(&world, Vec3::new(8.5, y, 8.5))
            .map(|liquid| liquid.color)
    };
    let [r, g, b] = color(3.2).unwrap().to_array();
    assert!(r == 0.0 && g > 0.0 && g < 1.0 && b == 1.0);
    assert_eq!(color(3.7), None, "this block is only half full");
    assert_eq!(color(4.5), None);
}

#[test]
fn light_crosses_the_borders_of_chunks_and_ends_before_it_needs_more_of_them() {
    let near = |x: i32| brick(move |place| pool(IVec3::new(x, 2, 8), place));
    // The pool is in the next chunk, right behind the border.
    let brick = near(16).unwrap();
    assert!(brick.light[at(15, 4, 8)][0] > brick.light[at(8, 4, 8)][0]);
    assert!(brick.light[at(8, 4, 8)][0] > 0);
    assert_eq!(brick.light[at(0, 4, 8)][..3], [0; 3]);
    // Every place gets the same light wherever the borders are.
    let moved = near(12).unwrap();
    for x in 0..12 {
        let [a, b] = [&brick.light[at(x + 4, 4, 8)], &moved.light[at(x, 4, 8)]];
        assert!((0..3).all(|i| a[i].abs_diff(b[i]) <= 1), "{a:?} {b:?}");
    }
}

#[test]
fn worlds_without_lava_have_no_bricks() {
    assert!(brick(|place| if place.y < 3 { STONE } else { 0 }).is_none());
    // Buried lava does not shine through.
    assert!(
        brick(|place| if place == IVec3::splat(8) {
            LAVA
        } else {
            STONE
        })
        .is_none()
    );
}

/// Runs until no work is left and returns the last brick of every chunk that got one.
fn settle(glow: &mut Glow, world: &mut VoxelWorld, eye: Vec3) -> HashMap<Key, bool> {
    let mut shown = HashMap::new();
    let deadline = Instant::now() + Duration::from_secs(10);
    loop {
        glow.update(world, eye, |key, brick| {
            let lit = brick.light.iter().any(|light| light[0] > 0);
            shown.insert(key, lit);
        });
        if glow.busy == 0 && glow.slots.iter().all(|slot| !slot.stale) {
            return shown;
        }
        assert!(Instant::now() < deadline, "workers did not finish");
        std::thread::sleep(Duration::from_millis(1));
    }
}

fn lava_world() -> (Glow, VoxelWorld) {
    let mut world = VoxelWorld::default();
    for key in around(HOME) {
        world.receive_packed(key, 1, vec![0; BYTE_COUNT]);
    }
    let lava = data(|at| if at == IVec3::splat(8) { LAVA } else { 0 });
    world.receive_packed(HOME, 2, lava);
    let mut glow = Glow::new();
    glow.set_kinds(kinds());
    (glow, world)
}

#[test]
fn light_follows_placed_and_removed_blocks() {
    let (mut glow, mut world) = lava_world();
    let eye = Vec3::splat(8.0);
    let shown = settle(&mut glow, &mut world, eye);
    assert!(shown[&HOME] && shown[&[1, 0, 0]] && glow.is_lit());
    assert!(!shown.contains_key(&[2, 0, 0]));

    // Nothing changed, so nothing is worked out again.
    assert!(settle(&mut glow, &mut world, eye).is_empty());
    // Filling a chunk nearby takes its light away.
    world.receive_packed([1, 0, 0], 2, data(|_| STONE));
    assert!(!settle(&mut glow, &mut world, eye)[&[1, 0, 0]]);
    world.receive_packed(HOME, 3, vec![0; BYTE_COUNT]);
    assert!(!settle(&mut glow, &mut world, eye)[&HOME]);
    assert!(!glow.is_lit());
}

#[test]
fn light_is_cleared_when_its_place_in_the_volume_is_reused() {
    let (mut glow, mut world) = lava_world();
    settle(&mut glow, &mut world, Vec3::splat(8.0));
    // This far away, the same slots stand for other chunks.
    let far = Vec3::splat(8.0 + (CHUNKS * SIDE) as f32);
    let shown = settle(&mut glow, &mut world, far);
    assert!(!shown.is_empty() && shown.values().all(|lit| !lit));
    assert!(shown.contains_key(&[CHUNKS, CHUNKS, CHUNKS]));
    assert!(!glow.is_lit());
    // The light is there again on the way back.
    assert!(settle(&mut glow, &mut world, Vec3::splat(8.0))[&HOME]);
}

#[test]
fn chunks_that_leave_take_their_light_along() {
    let (mut glow, mut world) = lava_world();
    settle(&mut glow, &mut world, Vec3::splat(8.0));
    world.forget(HOME);
    assert!(!settle(&mut glow, &mut world, Vec3::splat(8.0))[&HOME]);
    assert!(!glow.is_lit());
}

/// Prints how long a worker needs for the chunk above a lake of lava.
#[test]
#[ignore = "measures time"]
fn benchmark_a_lake_of_lava() {
    let mut world = VoxelWorld::default();
    for key in around(HOME) {
        let corner = IVec3::from(key) * SIDE;
        let lake = data(|at| if (corner + at).y < 2 { LAVA } else { 0 });
        world.receive_packed(key, 1, lake);
    }
    let chunks = around(HOME).map(|key| world.chunk(key).cloned());
    let kinds = kinds();
    let start = Instant::now();
    for _ in 0..10 {
        assert!(Area::new(&chunks, &kinds).brick().is_some());
    }
    println!("{:.1} ms", start.elapsed().as_secs_f64() * 100.0);
}

#[test]
fn glow_passes_beside_thin_rails() {
    let mut descriptors = Descriptors::new(
        [(
            LAVA,
            RenderDescriptor {
                emissive: true,
                ..Default::default()
            },
        )]
        .into_iter(),
    );
    descriptors.shapes = wyram_core::shape::Shapes::new(vec![(4, 4, vec![])]).unwrap();
    let kinds = Kinds::new(
        &HashMap::from([(LAVA, [255, 128, 0]), (4, [128; 3])]),
        &descriptors,
    );
    let mut world = VoxelWorld::default();
    world.receive_packed(
        HOME,
        1,
        data(|p| {
            if p.x == 8 {
                4
            } else {
                pool(IVec3::new(4, 2, 8), p)
            }
        }),
    );
    let chunks = around(HOME).map(|key| world.chunk(key).cloned());
    let area = Area::new(&chunks, &kinds);
    let cell = |x, y| IVec3::new(x, y, 8) + SIDE;
    assert!(area.passes(cell(7, 3), cell(9, 3)).is_none());
    assert!(area.passes(cell(7, 3), cell(9, 4)).is_some());
    let light = area.brick().unwrap().light;
    assert!(light[at(11, 4, 8)][0] > 0);
}

#[test]
fn a_submerged_block_leaves_the_color_of_the_water_around_it() {
    const RAIL: u16 = 4;
    const WET: u16 = 5;
    const HOT: u16 = 6;
    let water = RenderDescriptor {
        opacity: 160,
        liquid: WATER,
        ..Default::default()
    };
    let lava = RenderDescriptor {
        emissive: true,
        liquid: LAVA,
        ..Default::default()
    };
    // The rail glows by itself, as corals do.
    let rail = RenderDescriptor {
        emissive: true,
        ..Default::default()
    };
    let inside = |around| RenderDescriptor {
        block: RAIL,
        ..around
    };
    let mut descriptors = Descriptors::new(
        [
            (WATER, water),
            (LAVA, lava),
            (RAIL, rail),
            (WET, inside(water)),
            (HOT, inside(lava)),
        ]
        .into_iter(),
    );
    let shapes = [RAIL, WET, HOT].map(|id| (id, 4, vec![])).to_vec();
    descriptors.shapes = wyram_core::shape::Shapes::new(shapes).unwrap();
    let [blue, orange, green] = [[20, 90, 200], [255, 128, 0], [40, 220, 90]];
    let colors = [
        (WATER, blue),
        (LAVA, orange),
        (RAIL, green),
        (WET, blue),
        (HOT, orange),
    ];
    let kinds = Kinds::new(&HashMap::from(colors), &descriptors);
    let area = |id: u16| {
        let mut world = VoxelWorld::default();
        world.receive_packed(HOME, 1, data(|p| if p.x == 8 { id } else { 0 }));
        Area::new(&around(HOME).map(|key| world.chunk(key).cloned()), &kinds)
    };
    // Past the thin part, light is colored as by water alone. The part itself stops it.
    let cell = |x, y| IVec3::new(x, y, 8) + SIDE;
    let (wet, clear) = (area(WET), area(WATER));
    let share = clear.passes(cell(7, 3), cell(9, 4));
    assert!(share.is_some_and(|share| share.x < share.z));
    assert_eq!(wet.passes(cell(7, 3), cell(9, 4)), share);
    assert!(clear.passes(cell(7, 3), cell(9, 3)).is_some());
    assert!(wet.passes(cell(7, 3), cell(9, 3)).is_none());
    // Lava lets nothing through, with or without a block in it.
    assert!(area(HOT).passes(cell(7, 3), cell(9, 4)).is_none());

    let light = |id| kinds.get(id).light;
    assert_eq!((light(WET), light(HOT)), (light(RAIL), light(LAVA)));
    assert!(light(WATER).is_none());

    // The eye is in the liquid, all around the rail and up to the usual surface.
    let mut world = VoxelWorld::default();
    world.receive_packed(HOME, 1, data(|p| if p.y == 0 { WET } else { 0 }));
    let mut glow = Glow::new();
    glow.set_kinds(kinds);
    let corner = (IVec3::from(HOME) * SIDE).as_vec3();
    let eye = |y| glow.liquid_at(&world, corner + Vec3::new(3.1, y, 3.1));
    assert!(eye(0.95).is_some_and(|liquid| liquid.color.z == 1.0 && !liquid.emissive));
    assert!(eye(1.05).is_none());
}

#[test]
fn light_goes_through_cutouts_and_over_layers() {
    use wyram_core::shape::{GROUND_COVER, LAYER, SPRAY, Shapes};
    let [reed, hot_reed, turf, litter] = [40, 41, 42, 43];
    let lava = RenderDescriptor {
        emissive: true,
        liquid: LAVA,
        ..Default::default()
    };
    let around = RenderDescriptor {
        block: reed,
        ..lava
    };
    let mut descriptors = Descriptors::new([(LAVA, lava), (hot_reed, around)].into_iter());
    let shapes = [
        (reed, SPRAY),
        (hot_reed, SPRAY),
        (turf, LAYER + 2),
        (litter, GROUND_COVER),
    ];
    descriptors.shapes = Shapes::new(shapes.map(|(id, code)| (id, code, vec![])).into()).unwrap();
    let colors = [LAVA, reed, hot_reed, turf, litter].map(|id| (id, [128; 3]));
    let kinds = Kinds::new(&HashMap::from(colors), &descriptors);
    let passes = |id: u16, y: i32| {
        let mut world = VoxelWorld::default();
        world.receive_packed(HOME, 1, data(|p| if p.x == 8 { id } else { 0 }));
        let area = Area::new(&around_home(&world), &kinds);
        let cell = |x, y| IVec3::new(x, y, 8) + SIDE;
        area.passes(cell(7, 3), cell(9, y)).is_some()
    };
    assert!(passes(reed, 3));
    assert!(passes(litter, 2));
    assert!(passes(turf, 3));
    // From the middle of one place to that of the next but one below, right through the layer.
    assert!(!passes(turf, 2));
    assert!(!passes(hot_reed, 3));
}

fn around_home(world: &VoxelWorld) -> [Option<Arc<Chunk>>; 27] {
    around(HOME).map(|key| world.chunk(key).cloned())
}
