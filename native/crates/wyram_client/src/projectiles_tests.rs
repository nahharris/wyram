use super::*;
use crate::rig::Catalog;

fn arrow() -> Kind {
    let shaft =
        serde_json::json!({"center": [0, 0, 0], "size": [0.05, 0.8, 0.05], "color": [9, 9, 9]});
    serde_json::from_value(serde_json::json!({"id": "arrow", "boxes": [shaft]})).unwrap()
}
fn told(state: &str, at: [f32; 3], way: [f32; 3]) -> Told {
    serde_json::from_value(
        serde_json::json!({"id": 7, "kind": "arrow", "state": state, "at": at,
        "way": way, "velocity": [0, 0, 0], "on": "you", "by": "me"}),
    )
    .unwrap()
}
fn shown(told: Told) -> Projectiles {
    let mut all = Projectiles::default();
    all.kinds.insert("arrow".into(), arrow());
    all.receive(vec![told], &[]);
    all
}
fn drawn(all: &mut Projectiles, hands: &HashMap<String, Vec3>, dt: f32) -> Vec<Vec3> {
    let mut vertices = Vec::new();
    all.vertices(&mut vertices, &VoxelWorld::default(), Vec3::ZERO, hands, dt);
    vertices
        .iter()
        .map(|v| Vec3::from_array(v.position))
        .collect()
}
fn ends(points: &[Vec3], axis: usize) -> [f32; 2] {
    let values = points.iter().map(|p| p[axis]);
    [
        values.clone().fold(f32::INFINITY, f32::min),
        values.fold(f32::NEG_INFINITY, f32::max),
    ]
}

#[test]
fn only_the_point_goes_into_a_block() {
    let mut all = shown(told("held", [0., 1., -3.], [0., 0., -1.]));
    let [point, end] = ends(&drawn(&mut all, &HashMap::new(), 0.01), 2);
    assert!((point - (-3. - DEEP)).abs() < 1e-4, "{point}");
    assert!((end - point - 0.8).abs() < 1e-4);
}

#[test]
fn on_the_ground_it_lies_flat_on_top() {
    let mut all = shown(told("lying", [0., 2., -3.], [1., 0., 0.]));
    let points = drawn(&mut all, &HashMap::new(), 0.01);
    let [low, high] = ends(&points, 1);
    assert!(low > 1.98 && high < 2.08, "{low} {high}");
}

#[test]
fn a_shot_leaves_from_the_hand_and_joins_its_way() {
    let hands = HashMap::from([("me".to_string(), Vec3::new(0.4, 0.8, 0.))]);
    let mut all = shown(told("flying", [0., 1., 0.], [0., 0., -1.]));
    let middle = |points: Vec<Vec3>| points.iter().sum::<Vec3>() / points.len() as f32;
    let first = middle(drawn(&mut all, &hands, 0.));
    assert!(first.distance(hands["me"]) < 0.01, "{first}");
    let later = middle(drawn(&mut all, &hands, LEAVES));
    assert!(later.distance(Vec3::Y) < 0.01, "{later}");
}

#[test]
fn what_is_gone_is_not_drawn_and_a_broken_one_falls_in_two() {
    let mut broken = told("loose", [0., 1., 0.], [0., 0., -1.]);
    broken.broken = true;
    let mut all = shown(broken);
    assert_eq!(drawn(&mut all, &HashMap::new(), 0.1).len(), 72);
    all.receive(vec![], &[7]);
    assert!(drawn(&mut all, &HashMap::new(), 0.1).is_empty());
}

#[test]
fn the_nearest_ones_are_drawn_when_there_are_too_many() {
    let mut all = shown(told("lying", [0., 0., 0.], [1., 0., 0.]));
    let many = (0..2000).map(|id| Told {
        id,
        at: [id as f32 * 0.04, 0., 0.],
        ..told("lying", [0.; 3], [1., 0., 0.])
    });
    all.receive(many.collect(), &[]);
    let points = drawn(&mut all, &HashMap::new(), 0.);
    assert!(points.len() <= MAX_VERTICES && points.len() > MAX_VERTICES / 2);
    assert!(ends(&points, 0)[1] < 45.);
}

/// Stuck in a body, the point stays inside of the same limb in every pose.
#[test]
fn it_follows_the_limb_that_it_is_stuck_in() {
    let text = include_str!("fixtures/dwarves.json");
    let mut catalog: Catalog = serde_json::from_str(text).unwrap();
    let model = Rig::import(catalog.models.remove(0)).unwrap();
    let held = crate::rig::Held::default();
    let height = model.source.base_height;
    let arm = model.role("left_arm").unwrap();
    let mut pose = crate::rig::Pose::resting(&model);
    for (at, way) in [
        ([0., height * 0.5, -0.4], [0., 0., 1.]),
        ([-0.4, height * 0.5, 0.], [1., 0., 0.]),
        ([0., height + 0.05, 0.], [0., -1., 0.]),
    ] {
        let mut all = shown(told("in_creature", at, way));
        let mut depths = Vec::new();
        for (feet, yaw, lift) in [(Vec3::ZERO, 0., 0.), (Vec3::new(5., 1., 3.), 2., 1.2)] {
            pose.bones[arm].rotation = Quat::from_rotation_x(lift);
            let (_, _, bones) = model.drawn(feet, yaw, height, &pose, &held);
            let mut vertices = Vec::new();
            all.stuck(&mut vertices, "you", &model, &bones, (feet, yaw), None);
            all.stuck(&mut vertices, "somebody", &model, &bones, (feet, yaw), None);
            assert_eq!(vertices.len(), 36);
            let (bone, ..) = all.shown[&7].bone.unwrap();
            let inside = vertices.iter().filter(|v| {
                let local = bones[bone]
                    .inverse()
                    .transform_point3(Vec3::from_array(v.position));
                model.source.bones[bone].boxes.iter().any(|b| {
                    let far = (local - Vec3::from_array(b.center)).abs();
                    far.cmple(Vec3::from_array(b.size) * 0.5 + 0.03).all()
                })
            });
            depths.push((bone, inside.count()));
        }
        assert_eq!(depths[0], depths[1]);
        assert!(depths[0].1 >= 12, "the point is in the limb: {depths:?}");
    }
}

/// A shot that a shield is in the way of stays in the shield, wherever the arm goes, and goes with it.
#[test]
fn it_stays_in_the_shield_that_it_meets() {
    let text = include_str!("fixtures/dwarves.json");
    let mut catalog: Catalog = serde_json::from_str(text).unwrap();
    let model = Rig::import(catalog.models.remove(0)).unwrap();
    let height = model.source.base_height;
    let shield = [crate::rig::Cuboid {
        center: [0.15, 0., 0.],
        size: [0.05, 0.8, 0.8],
        color: [1; 3],
    }];
    let held = crate::rig::Held {
        strapped: &shield,
        ..Default::default()
    };
    let arm = model.role("left_lower_arm").unwrap();
    let mut pose = crate::rig::Pose::resting(&model);
    // From the left, and from the right through the body.
    for (way, met) in [([1., 0., 0.], true), ([-1., 0., 0.], false)] {
        let mut all = shown(told(
            "in_creature",
            [-0.375 * way[0], height * 0.4, 0.],
            way,
        ));
        for lift in [0., 1.2] {
            pose.bones[arm].rotation = Quat::from_rotation_x(lift);
            let (_, _, bones) = model.drawn(Vec3::ZERO, 0., height, &pose, &held);
            let strapped = model.strapped(&held);
            let mut vertices = Vec::new();
            let feet = (Vec3::ZERO, 0.);
            all.stuck(
                &mut vertices,
                "you",
                &model,
                &bones,
                feet,
                strapped.as_ref(),
            );
            assert_eq!(vertices.len(), 36);
            let (bone, _, outside) = all.shown[&7].bone.unwrap();
            assert_eq!(outside, met);
            if met {
                assert_eq!(bone, model.source.bones.len());
                let (_, boxes) = strapped.unwrap();
                let front = boxes[0].center[0] - boxes[0].size[0] * 0.5;
                let deepest = vertices
                    .iter()
                    .map(|v| {
                        bones[bone]
                            .inverse()
                            .transform_point3(Vec3::from_array(v.position))
                            .x
                    })
                    .fold(f32::NEG_INFINITY, f32::max);
                assert!((deepest - front - DEEP).abs() < 0.03, "{deepest} {front}");
            }
        }
        let (_, _, bones) = model.drawn(Vec3::ZERO, 0., height, &pose, &held);
        let mut vertices = Vec::new();
        all.stuck(&mut vertices, "you", &model, &bones, (Vec3::ZERO, 0.), None);
        assert_eq!(vertices.is_empty(), met, "the shield was taken off");
    }
}

/// Whoever takes a weapon for both hands has the shield on the back, with whatever is stuck in it.
#[test]
fn it_goes_with_the_shield_from_the_arm_to_the_back() {
    let text = include_str!("fixtures/dwarves.json");
    let mut catalog: Catalog = serde_json::from_str(text).unwrap();
    let model = Rig::import(catalog.models.remove(0)).unwrap();
    let height = model.source.base_height;
    let shield = [crate::rig::Cuboid {
        center: [0.15, 0., 0.],
        size: [0.05, 0.8, 0.8],
        color: [1; 3],
    }];
    let pose = crate::rig::Pose::resting(&model);
    let mut held = crate::rig::Held {
        strapped: &shield,
        back: 1.,
        ..Default::default()
    };
    // From behind, and from ahead through the body.
    for (way, met) in [([0., 0., -1.], true), ([0., 0., 1.], false)] {
        let at = [0., height * 0.55, -0.375 * way[2]];
        let mut all = shown(told("in_creature", at, way));
        let mut before: Option<Vec3> = None;
        for step in (0..=30).rev() {
            held.back = step as f32 / 30.;
            let (_, _, bones) = model.drawn(Vec3::ZERO, 0., height, &pose, &held);
            let strapped = model.strapped(&held);
            let mut vertices = Vec::new();
            let feet = (Vec3::ZERO, 0.);
            all.stuck(
                &mut vertices,
                "you",
                &model,
                &bones,
                feet,
                strapped.as_ref(),
            );
            assert_eq!(all.shown[&7].bone.unwrap().2, met);
            let now = Vec3::from_array(vertices[0].position);
            let far = before.map_or(0., |before| before.distance(now));
            assert!(far < 0.12, "{far} blocks in one step at {step}");
            before = Some(now);
        }
    }
}
