use super::*;
use base64::Engine;
fn world(wall: Option<(usize, usize)>) -> VoxelWorld {
    let mut w = VoxelWorld::default();
    let mut bytes = vec![0; wyram_core::BYTE_COUNT];
    if let Some((axis, at)) = wall {
        for x in 0..16 {
            for y in 0..16 {
                for z in 0..16 {
                    if [x, y, z][axis] == at {
                        bytes[((y * 16 + z) * 16 + x) * 2] = 1;
                    }
                }
            }
        }
    }
    w.receive_chunk(
        [0, 0, 0],
        1,
        &base64::engine::general_purpose::STANDARD.encode(bytes),
    );
    w
}
#[test]
fn modes_cycle_zoom_is_bounded_and_views_face_the_character() {
    let mut c = Camera::default();
    let eye = Vec3::new(8., 3., 8.);
    let aim = Vec3::NEG_Z;
    let w = world(None);
    let first = c.view(eye, aim, &w, 0.28);
    assert_eq!(first.position, eye);
    assert!(!first.show_player);
    c.cycle();
    let third = c.view(eye, aim, &w, 0.28);
    assert!(third.position.z > eye.z);
    assert!(third.direction.dot(aim) > 0.99);
    assert!(third.show_player);
    c.cycle();
    let front = c.view(eye, aim, &w, 0.28);
    assert!(front.position.z < eye.z);
    assert!(front.direction.dot(aim) < -0.99);
    c.zoom(-100.);
    assert_eq!(c.distance, 6.);
    c.zoom(100.);
    assert_eq!(c.distance, 1.);
    c.cycle();
    assert_eq!(c.mode, Mode::First);
}
#[test]
fn walls_ceilings_and_unknown_terrain_cannot_leave_camera_embedded() {
    let eye = Vec3::new(8., 3., 8.);
    let mut c = Camera::default();
    c.cycle();
    let wall = c.view(eye, Vec3::NEG_Z, &world(Some((2, 10))), 0.28);
    assert!(wall.position.z < 9.9 && wall.position.z > 9.);
    let ceiling = c.view(
        eye,
        Vec3::new(0., -0.7, -0.7).normalize(),
        &world(Some((1, 4))),
        0.28,
    );
    assert!(ceiling.position.y < 3.9);
    let close = c.view(
        Vec3::new(8., 3., 8.7),
        Vec3::NEG_Z,
        &world(Some((2, 9))),
        0.28,
    );
    assert!(!close.show_player);
    let missing = c.view(eye, Vec3::NEG_Z, &VoxelWorld::default(), 0.28);
    assert_eq!(missing.position, eye);
    assert!(!missing.show_player);
    let partial = c.view(Vec3::new(8., 3., 15.), Vec3::NEG_Z, &world(None), 0.28);
    assert_eq!(partial.position, Vec3::new(8., 3., 15.));
}
#[test]
fn moving_and_posture_sized_targets_keep_camera_independent_of_aim() {
    let mut c = Camera::default();
    let w = world(None);
    c.cycle();
    for y in [0.45, 0.85, 1.26, 1.62] {
        let eye = Vec3::new(8., y, 8.);
        let view = c.view(eye, Vec3::NEG_Z, &w, 0.28);
        assert!(view.position.y > eye.y && view.position.y < eye.y + 0.13);
        assert!((view.position.distance(eye) - 3.).abs() < 1e-4);
    }
    let a = c.view(Vec3::new(8., 2., 8.), Vec3::NEG_Z, &w, 0.28);
    let b = c.view(Vec3::new(9., 2., 8.), Vec3::NEG_Z, &w, 0.28);
    assert!(b.position.abs_diff_eq(a.position + Vec3::X, 1e-5));
}

#[test]
fn looking_up_or_down_does_not_turn_the_view_further_sideways() {
    let world = world(None);
    let eye = Vec3::splat(8.);
    let mut camera = Camera::default();
    camera.cycle();
    for zoom in 0..=20 {
        camera.distance = 1. + zoom as f32 * 0.25;
        // The edit ray tries one point every tenth of a block.
        for step in 1..=60 {
            let reach = step as f32 * 0.1;
            let measure = |pitch: f32| {
                let aim = Vec3::new(0., pitch.sin(), -pitch.cos());
                let target = eye + aim * reach;
                let offset = camera.offset(aim, -1., 1.);
                let direction = target - (eye + offset);
                // Also sweep the camera at the ends and middle of the zoom range.
                if matches!(zoom, 0 | 8 | 20) && matches!(step, 1 | 5 | 30 | 60) {
                    let v = camera.view_at(eye, aim, target, &world, 0.375, 1.);
                    assert!(v.show_player);
                    assert!(v.position.distance(eye) <= 6.001);
                    assert!(v.direction.dot(direction.normalize()) > 0.99999);
                }
                direction.x.abs().atan2(-direction.z).to_degrees()
            };
            let level = measure(0.);
            let mut previous = measure(-1.55);
            assert!(previous <= level + 0.1);
            for i in -154..=155 {
                let pitch = i as f32 * 0.01;
                let turn = measure(pitch);
                assert!(
                    turn <= level + 0.1,
                    "at {pitch} rad, zoom {}, target {reach}: {turn} vs {level}",
                    camera.distance
                );
                assert!(
                    (turn - previous).abs() < 1.,
                    "step from {previous} to {turn}"
                );
                previous = turn;
            }
        }
    }
}

#[test]
fn steep_pitch_large_bodies_and_negative_chunk_edges_use_safe_fallbacks() {
    let mut c = Camera::default();
    c.cycle();
    let w = world(None);
    let eye = Vec3::new(8., 3., 8.);
    for pitch in [-1.55_f32, 1.55] {
        let aim = Vec3::new(0., pitch.sin(), -pitch.cos());
        let v = c.view(eye, aim, &w, 0.28);
        assert!(v.position.is_finite() && v.direction.is_finite());
    }
    c.zoom(100.);
    assert!(!c.view(eye, Vec3::NEG_Z, &w, 2.).show_player);
    let unknown = c.view(Vec3::new(-0.1, 3., -0.1), Vec3::NEG_Z, &w, 0.28);
    assert!(!unknown.show_player);
}

#[test]
fn third_person_offsets_the_shoulder_and_converges_on_the_edit_ray() {
    let mut c = Camera::default();
    c.cycle();
    let eye = Vec3::new(8., 3., 8.);
    let aim = Vec3::NEG_Z;
    let w = world(Some((2, 4)));
    let view = c.view(eye, aim, &w, 0.28);
    assert!(view.position.x > eye.x + 0.4);
    let target = w.aim_point(eye, aim);
    assert!(view.direction.dot((target - view.position).normalize()) > 0.99999);
    assert_eq!(target.z, 5.); // Exact south face of the selected cell.
    assert_eq!(w.edit_target(eye, aim, false), Some([8, 3, 4]));
}
#[test]
fn eye_height_blends_without_translation_lag_and_resets_on_teleport() {
    let w = world(None);
    let mut c = Camera::default();
    let mut s: crate::replica::Snapshot = serde_json::from_value(serde_json::json!({
        "id":"player","x":8.,"y":1.62,"z":8.,"feet":[8.,0.,8.],
        "velocity":[0.,0.,0.],"radius":0.28,"height":1.8,"eye_height":1.62,
        "yaw":0.,"pitch":0.,"sequence":1,"epoch":1,"unavailable":false
    }))
    .unwrap();
    let origin = Vec3::new(8., 1.62, 8.);
    assert_eq!(c.eye(origin, Some(&s), 0.02, &w, &Feel::default()), origin);
    s.eye_height = 0.85;
    s.height = 1.;
    let crouched = Vec3::new(9., 0.85, 8.);
    let blended = c.eye(crouched, Some(&s), 0.02, &w, &Feel::default());
    assert_eq!(blended.x, 9.);
    assert!(blended.y > 0.85 && blended.y < 1.62);
    s.epoch = 2;
    assert!(
        c.eye(crouched, Some(&s), 0.02, &w, &Feel::default())
            .abs_diff_eq(crouched, 1e-6)
    );
    let dip = Feel {
        dip: 0.2,
        ..Feel::default()
    };
    assert!((crouched.y - c.eye(crouched, Some(&s), 0.02, &w, &dip).y - 0.2).abs() < 1e-5);
    let unknown = VoxelWorld::default();
    assert_eq!(c.eye(crouched, Some(&s), 0.02, &unknown, &dip), crouched);
    // The dip is over as soon as it says so.
    let after = c.eye(crouched, Some(&s), 0.02, &w, &Feel::default());
    assert!(after.abs_diff_eq(crouched, 1e-6));
}

#[test]
fn strides_move_only_the_eye_of_the_character() {
    let s: crate::replica::Snapshot = serde_json::from_value(serde_json::json!({
        "id":"player","x":8.,"y":1.62,"z":8.,"feet":[8.,0.,8.],
        "velocity":[10.,0.,0.],"radius":0.28,"height":1.8,"eye_height":1.62,
        "yaw":std::f32::consts::FRAC_PI_2,"pitch":0.,"sequence":1,"epoch":1,"unavailable":false
    }))
    .unwrap();
    let approved = Vec3::new(8., 1.62, 8.);
    let w = world(None);
    let bob = Feel {
        bob: [0.03, 0.02],
        ..Feel::default()
    };
    let mut c = Camera::default();
    // Looking toward positive X, positive Z is to the right.
    let eye = c.eye(approved, Some(&s), 0.02, &w, &bob);
    assert!(
        eye.abs_diff_eq(approved + Vec3::new(0., -0.03, 0.02), 1e-5),
        "{eye}"
    );
    for _ in 0..2 {
        c.cycle();
        assert_eq!(c.eye(approved, Some(&s), 0.02, &w, &bob), approved);
    }
}

#[test]
fn a_camera_falls_back_at_speed_but_never_out_of_reach() {
    let w = world(None);
    let eye = Vec3::new(8., 3., 7.);
    let mut c = Camera::default();
    c.cycle();
    let mut far = |zoom, back| {
        c.zoom(zoom);
        let target = w.aim_point(eye, Vec3::NEG_Z);
        let view = c.view_at(eye, Vec3::NEG_Z, target, &w, 0.28, back);
        assert!(view.show_player);
        assert!(view.direction.dot((target - view.position).normalize()) > 0.99999);
        view.position.distance(eye)
    };
    assert!((far(0., 1.2) - 3.6).abs() < 1e-4);
    assert!((far(-100., 1.2) - 6.).abs() < 1e-4);
    assert!((far(0., 1.) - 6.).abs() < 1e-4);
}

#[test]
fn the_eye_goes_more_gently_under_water_and_back_up() {
    let w = world(None);
    let mut s: crate::replica::Snapshot = serde_json::from_value(serde_json::json!({
        "id":"player","x":8.,"y":9.125,"z":8.,"feet":[8.,8.,8.],
        "velocity":[0.,0.,0.],"radius":0.375,"height":1.375,"eye_height":1.125,
        "yaw":0.,"pitch":0.,"sequence":1,"epoch":1,"unavailable":false
    }))
    .unwrap();
    // How far the eye still has to go a tenth of a second after another posture.
    let mut left = |mode: &str, from: f32, to: f32| {
        let mut c = Camera::default();
        (s.mode, s.eye_height) = (mode.into(), from);
        c.eye(
            Vec3::new(8., 8. + from, 8.),
            Some(&s),
            0.02,
            &w,
            &Feel::default(),
        );
        s.eye_height = to;
        let place = Vec3::new(8., 8. + to, 8.);
        let eye = (0..5).fold(place, |_, _| {
            c.eye(place, Some(&s), 0.02, &w, &Feel::default())
        });
        ((eye.y - place.y) / (from - to)).abs()
    };
    let walking = left("sneak", 1.125, 0.5);
    let diving = left("dive", 1.125, 0.5);
    let surfacing = left("swim", 0.5, 1.125);
    assert!(
        walking < 0.15 && diving > 0.25 && diving < 0.6,
        "{walking} {diving}"
    );
    assert!((diving - surfacing).abs() < 0.01, "{surfacing}");
}

#[test]
fn blended_eye_keeps_reticle_on_the_authoritative_edit_target() {
    let w = world(Some((2, 4)));
    let approved = Vec3::new(8., 1.62, 8.);
    let visual = Vec3::new(8., 1.2, 8.);
    let target = w.aim_point(approved, Vec3::NEG_Z);
    let mut c = Camera::default();
    for mode in [Mode::First, Mode::Third] {
        c.mode = mode;
        let view = c.view_at(visual, Vec3::NEG_Z, target, &w, 0.28, 1.);
        assert!(view.direction.dot((target - view.position).normalize()) > 0.99999);
    }
}
#[test]
fn the_complete_shoulder_offset_stays_out_of_side_walls() {
    let mut c = Camera::default();
    c.cycle();
    let eye = Vec3::new(8.7, 3., 8.);
    let view = c.view(eye, Vec3::NEG_Z, &world(Some((0, 9))), 0.28);
    assert!(view.position.x <= 8.88 + 1e-5);
}

#[test]
fn the_dwarf_head_leaves_the_reticle_clear_in_third_person() {
    let mut c = Camera::default();
    c.cycle();
    let eye = Vec3::new(8., 1.125, 8.);
    let view = c.view(eye, Vec3::NEG_Z, &world(None), 0.375);
    let at_head = view.position + view.direction * (eye - view.position).dot(view.direction);
    assert!(at_head.distance(eye) > 0.375 + 0.0625);
}

#[test]
fn a_player_who_hangs_from_an_edge_still_sees_themselves_when_looking_away() {
    // Blocks fill everything from z 8 on, up to y 4. The eyes are a little above that edge.
    let mut w = VoxelWorld::default();
    let mut bytes = vec![0; wyram_core::BYTE_COUNT];
    for y in 0..4 {
        for z in 8..16 {
            for x in 0..16 {
                bytes[((y * 16 + z) * 16 + x) * 2] = 1;
            }
        }
    }
    w.receive_chunk(
        [0, 0, 0],
        1,
        &base64::engine::general_purpose::STANDARD.encode(bytes),
    );
    let eye = Vec3::new(8., 4.05, 8. - 0.376);
    let state = |facing: serde_json::Value| -> crate::replica::Snapshot {
        serde_json::from_value(serde_json::json!({
            "id":"player","x":8.,"y":eye.y,"z":eye.z,"feet":[8.,2.93,eye.z],
            "velocity":[0.,0.,0.],"radius":0.375,"height":1.375,"eye_height":1.125,
            "yaw":0.,"pitch":0.,"sequence":1,"epoch":1,"unavailable":false,"facing":facing
        }))
        .unwrap()
    };
    let aim = Vec3::new(0., -0.2, -1.).normalize();
    let mut c = Camera::default();
    c.cycle();
    let hanging = state(serde_json::json!(std::f32::consts::PI));
    let mut last = eye.y + 0.2;
    for _ in 0..60 {
        assert_eq!(c.eye(eye, Some(&hanging), 0.01, &w, &Feel::default()), eye);
        let view = c.view(eye, aim, &w, 0.375);
        if view.show_player {
            assert!(view.position.y - last < 0.9);
            last = view.position.y;
        }
    }
    let view = c.view(eye, aim, &w, 0.375);
    assert!(view.show_player);
    assert!(view.position.distance(eye) > 2., "{}", view.position);
    // First person stays in the eyes.
    c.mode = Mode::First;
    assert_eq!(c.view(eye, aim, &w, 0.375).position, eye);
}
