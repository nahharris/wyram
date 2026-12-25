//! Light, clouds and fog far above the land and far below the eye.
use super::underground_tests::World;
use super::*;
use crate::{
    clouds::{self, Heights},
    sky::{self, Weather},
};

const LAND: i16 = 0;
const OVERCAST: Weather = Weather {
    rain_clouds: 1.0,
    scattered: 0.0,
    veils: 0.0,
    rain: 0.0,
    storm: 0.0,
    fog: 0.0,
};

fn over(height: i16) -> World {
    World::new(move |_| vec![(height - 1, 1)])
}

/// The clouds have gaps, so one place says little.
fn places(y: f32) -> impl Iterator<Item = Vec3> {
    (-4..4).map(move |i| Vec3::new(i as f32 * 53.0 + 8.0, y, i as f32 * -37.0 + 8.0))
}

#[test]
#[ignore = "requires a graphics adapter"]
fn nothing_above_the_clouds_is_shaded_or_wet() {
    let mut world = over(LAND);
    world.weather = Weather {
        rain: 1.0,
        ..OVERCAST
    };
    let mood = sky::mood(world.hour, world.weather);
    let open = mood.sun.x * mood.toward.y + mood.sky.x + mood.dark.x;
    for place in places(700.0) {
        let found = world.floor(place)[0];
        assert!((found / open - 1.0).abs() < 0.02, "{place}: {found} {open}");
    }
    let below = places(300.0).filter(|place| world.floor(*place)[0] < open * 0.8);
    assert!(below.count() >= 6);
}

/// At night, clouds are much darker than something white below them.
#[test]
#[ignore = "requires a graphics adapter"]
fn clouds_lie_between_the_eye_and_what_is_behind_them() {
    let mut world = over(LAND);
    world.hour = 0.0;
    let hidden = |world: &mut World, height: f32, ahead: Vec3, distance: f32| {
        let mut seen = 0;
        for eye in places(height) {
            world.weather = Weather::default();
            let clear = world.see(eye, ahead, Some(distance))[0];
            world.weather = OVERCAST;
            seen += usize::from(world.see(eye, ahead, Some(distance))[0] < clear / 2);
        }
        seen
    };
    assert!(hidden(&mut world, 900.0, Vec3::NEG_Y, 899.0) >= 6, "land");
    assert!(hidden(&mut world, 200.0, Vec3::Y, 500.0) >= 6, "a tower");
    // Nothing is hidden before the line of sight has come to them.
    assert_eq!(hidden(&mut world, 900.0, Vec3::NEG_Y, 200.0), 0);
    assert_eq!(hidden(&mut world, 200.0, Vec3::Y, 200.0), 0);
    assert_eq!(hidden(&mut world, 900.0, Vec3::Y, 100.0), 0);
}

#[test]
#[ignore = "requires a graphics adapter"]
fn plugins_choose_the_heights_of_the_clouds() {
    let mut world = over(LAND);
    world.hour = 0.0;
    let mut hidden = |heights: Heights, distance: f32| {
        world.cloud_heights = heights;
        let seen = places(900.0).filter(|eye| {
            world.weather = Weather::default();
            let clear = world.see(*eye, Vec3::NEG_Y, Some(distance))[0];
            world.weather = OVERCAST;
            world.see(*eye, Vec3::NEG_Y, Some(distance))[0] < clear / 2
        });
        seen.count()
    };
    let low = Heights([200.0, 400.0, 500.0]);
    assert_eq!(hidden(low, 500.0), 0);
    assert!(hidden(low, 880.0) >= 6);
    assert!(hidden(Heights::default(), 500.0) >= 6);
}

/// Boxes give way to mist around the eye, and nothing shows where one ends and the other begins.
#[test]
#[ignore = "requires a graphics adapter"]
fn from_inside_a_cloud_there_is_only_mist() {
    // The middle of the thickest cloud, with squares just as thick around it.
    let picture = clouds::picture();
    let value = |x: usize, z: usize| {
        picture[z % clouds::SIDE * clouds::SIDE + x % clouds::SIDE][clouds::RAIN]
    };
    let least = |x: usize, z: usize| {
        let around = (0..=8).flat_map(|dx| (0..=8).map(move |dz| (x + dx, z + dz)));
        around.map(|(x, z)| value(x, z)).min().unwrap()
    };
    let corners = (0..clouds::SIDE).flat_map(|x| (0..clouds::SIDE).map(move |z| (x, z)));
    let (x, z) = corners.max_by_key(|&(x, z)| least(x, z)).unwrap();
    assert!(least(x, z) > 230);
    let middle = |corner: usize| (corner as f32 + 4.5) * clouds::SQUARES[clouds::RAIN];
    let mut world = over(LAND);
    world.hour = 12.0;
    world.weather = OVERCAST;
    for y in [610.0, 625.0, 640.0] {
        let eye = Vec3::new(middle(x), y, middle(z));
        let mut last = None;
        for step in -10..=10 {
            let ahead = Vec3::new(1.0, step as f32 * 0.01, 0.3).normalize();
            let now = world.see(eye, ahead, None)[0];
            if let Some(last) = last.replace(now) {
                assert!(now.abs_diff(last) <= 4, "{y} {step}: {last} {now}");
            }
        }
    }
}

#[test]
#[ignore = "requires a graphics adapter"]
fn fog_on_the_land_is_seen_from_far_above_and_stays_below_the_clouds() {
    let mut world = over(LAND);
    world.hour = 0.0;
    let eye = Vec3::new(8.0, 1000.0, 8.0);
    let mut see = |fog, distance| {
        world.weather = Weather {
            fog,
            ..Default::default()
        };
        world.see(eye, Vec3::NEG_Y, Some(distance))[0]
    };
    let [clear, foggy] = [0.0, 1.0].map(|fog| see(fog, 999.0));
    assert!(foggy < clear / 2, "{foggy} {clear}");
    let [clear, foggy] = [0.0, 1.0].map(|fog| see(fog, 400.0));
    assert!(clear.abs_diff(foggy) <= 2, "{foggy} {clear}");
}

/// The map from above ends 1,200 blocks below the eye.
#[test]
#[ignore = "requires a graphics adapter"]
fn land_beyond_the_end_of_the_map_from_above_is_lit_but_its_caves_are_not() {
    const VALLEY: f32 = -300.0;
    let mut world = World::new(|_| vec![(-341, 1), (-321, 0), (-301, 1)]);
    world.hour = 12.0;
    let mood = sky::mood(world.hour, world.weather);
    let sun = mood.sun.x * mood.toward.y;
    let open = sun + mood.sky.x + mood.dark.x;
    let valley = Vec3::new(8.0, VALLEY, 8.0);
    for height in [0.0, 900.0, 1023.0, 3000.0] {
        let found = world.floor_from(valley, height)[0];
        assert!((found / open - 1.0).abs() < 0.05, "{height}: {found}");
    }
    let cave = world.floor_from(valley.with_y(-340.0), 1023.0)[0];
    assert!(cave < sun + mood.dark.x + 0.01, "{cave}");
    // Whoever is so far above a place sees it from outside, also before its tile has come.
    let (shared, queue) = (&world.shared, &world.queue);
    ground::Slots::default().clear(|place| shared.clear_heights(queue, place));
    let found = world.floor_from(valley, 1023.0)[0];
    assert!((found / open - 1.0).abs() < 0.05, "{found}");
}
