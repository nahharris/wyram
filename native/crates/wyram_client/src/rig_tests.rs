use crate::rig::{Pose, Rig, Source};
use glam::Vec3;

fn source(prefix: &str) -> Source {
    serde_json::from_value(serde_json::json!({"id":prefix,"base_height":1.8,"capabilities":["humanoid"],"attachments":{"head":format!("{prefix}_body")},"bones":[{"name":format!("{prefix}_root"),"parent":null,"role":"root","pivot":[0,0,0],"boxes":[]},{"name":format!("{prefix}_body"),"parent":format!("{prefix}_root"),"role":"torso","pivot":[0,0,0],"boxes":[{"center":[0,0.9,0],"size":[0.5,1.8,0.3],"color":[120,150,170]}]}]})).unwrap()
}

#[test]
fn editable_sources_import_and_substitute_by_role_without_fixed_bone_names() {
    let first = Rig::import(source("first")).unwrap();
    let second = Rig::import(source("other")).unwrap();
    assert_eq!(first.role("torso"), second.role("torso"));
    let vertices = second.vertices(Vec3::new(10.0, 2.0, -3.0), 0.0, 1.4, &Pose::default());
    assert_eq!(vertices.len(), 36);
    let min = vertices
        .iter()
        .map(|v| v.position[1])
        .fold(f32::INFINITY, f32::min);
    let max = vertices
        .iter()
        .map(|v| v.position[1])
        .fold(f32::NEG_INFINITY, f32::max);
    assert!((min - 2.0).abs() < 1e-5);
    assert!((max - 3.4).abs() < 1e-5);
}

#[test]
fn invalid_hierarchy_geometry_and_attachment_references_are_rejected() {
    let mut model = source("bad");
    model.bones[1].parent = Some("missing".into());
    assert!(Rig::import(model).is_err());
    let mut model = source("bad");
    model.bones[1].boxes[0].size[0] = 0.0;
    assert!(Rig::import(model).is_err());
    let mut model = source("bad");
    model.attachments.insert("head".into(), "missing".into());
    assert!(Rig::import(model).is_err());
}

#[test]
fn rotated_cuboids_keep_lengths_and_right_angles() {
    use crate::rig::BonePose;
    use glam::Quat;
    let r = Rig::import(source("rigid")).unwrap();
    let rest = r.vertices(Vec3::ZERO, 0., 1.8, &Pose::default());
    for angle in [0.3, 0.9, 1.57, 2.1] {
        let bones = vec![
            BonePose::default(),
            BonePose {
                rotation: Quat::from_rotation_x(angle),
                offset: Vec3::ZERO,
            },
        ];
        let poses = Pose {
            bones,
            ..Pose::default()
        };
        let posed = r.vertices(Vec3::ZERO, 0.7, 1.8, &poses);
        for i in 0..36 {
            for j in i + 1..36 {
                let distance = |v: &[crate::world::Vertex]| {
                    Vec3::from_array(v[i].position).distance(Vec3::from_array(v[j].position))
                };
                assert!(
                    (distance(&rest) - distance(&posed)).abs() < 1e-5,
                    "pose {angle} distorts cuboid"
                );
            }
        }
    }
}

#[test]
fn every_rig_triangle_winds_outward_for_back_face_culling() {
    let feet = Vec3::new(4.0, 2.0, -3.0);
    let rig = Rig::import(source("wound")).unwrap();
    let center = feet + Vec3::Y * 0.9;
    for yaw in [0.0, 0.7, 2.5] {
        for triangle in rig.vertices(feet, yaw, 1.8, &Pose::default()).chunks(3) {
            let [a, b, c] = [0, 1, 2].map(|i| Vec3::from_array(triangle[i].position));
            assert!((b - a).cross(c - a).dot(a - center) > 0.0);
        }
    }
}

/// Hip at 3, knee at 1.75 and ankle at 0.5 blocks. The leg roles may be renamed.
fn legged(lower: &str, foot: &str) -> Rig {
    let part = |low: f32, high: f32| serde_json::json!([{"center":[0.,(low+high)/2.,0.],"size":[0.5,high-low,0.5],"color":[9,9,9]}]);
    Rig::import(serde_json::from_value(serde_json::json!({"id":"legged","base_height":4,"capabilities":["humanoid"],"attachments":{},"bones":[
        {"name":"root","parent":null,"role":"root","pivot":[0,0,0],"boxes":part(3.,4.)},
        {"name":"thigh","parent":"root","role":"left_leg","pivot":[0,3,0],"boxes":part(-1.5,0.)},
        {"name":"shin","parent":"thigh","role":lower,"pivot":[0,-1.25,0],"boxes":part(-1.5,0.25)},
        {"name":"foot","parent":"shin","role":foot,"pivot":[0,-1.25,0],"boxes":part(-0.5,0.)},
    ]})).unwrap()).unwrap()
}

#[test]
fn leg_length_reaches_from_the_hip_to_the_sole_through_every_joint() {
    let whole = legged("left_lower_leg", "left_foot").leg_length();
    assert!((whole - 3.0).abs() < 1e-6, "{whole}");
    // A foot that hangs from an unnamed bone still belongs to the leg.
    assert_eq!(legged("", "left_foot").leg_length(), whole);
    let footless = legged("left_lower_leg", "").leg_length();
    assert!((footless - 2.75).abs() < 1e-6, "{footless}");
    let straight = legged("", "").leg_length();
    assert!((straight - 1.5).abs() < 1e-6, "{straight}");
}
