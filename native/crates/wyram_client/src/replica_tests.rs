use super::*;

fn snapshot(sequence: u64, epoch: u64) -> Snapshot {
    serde_json::from_value(serde_json::json!({"id":"player","x":0.5,"y":1.62,"z":0.5,"feet":[0.5,0.0,0.5],"velocity":[1.0,0.0,0.0],"radius":0.28,"height":1.8,"eye_height":1.62,"yaw":0.0,"pitch":0.0,"sequence":sequence,"epoch":epoch,"unavailable":false})).unwrap()
}

#[test]
fn reconciliation_rejects_old_snapshots_and_teleport_epochs() {
    let mut replica = Replica::default();
    assert!(replica.accept(snapshot(1, 0)));
    assert!(!replica.accept(snapshot(1, 0)));
    assert!(replica.accept(snapshot(2, 1)));
    assert!(!replica.accept(snapshot(100, 0)));
    assert!(!replica.accept(snapshot(1, 1)));
    assert!(replica.accept(snapshot(0, 2)));
}

#[test]
fn missing_visual_terrain_freezes_prediction_at_authoritative_position() {
    let mut replica = Replica::default();
    replica.accept(snapshot(1, 0));
    let predicted = replica.sample(&crate::world::VoxelWorld::default());
    assert_eq!(predicted, Vec3::new(0.5, 1.62, 0.5));
}

#[test]
fn traversal_prediction_stays_within_the_approved_target() {
    let state: Snapshot = serde_json::from_value(serde_json::json!({"id":"player","x":0.5,"y":4.58,"z":0.5,"feet":[0.5,2.96,0.5],"velocity":[0.0,4.0,0.0],"radius":0.28,"height":1.8,"eye_height":1.62,"yaw":0.0,"pitch":0.0,"sequence":1,"epoch":0,"unavailable":false,"action":{"kind":"hang","phase":"rise","target":[1.5,3.0,0.5]}})).unwrap();
    assert!((state.approved_delta(0.04).y - 0.04).abs() < 1e-6);
    assert_eq!(state.approved_delta(0.04).x, 0.0);
    assert_eq!(
        snapshot(1, 0).approved_delta(0.04),
        Vec3::new(0.04, 0.0, 0.0)
    );
}

#[test]
fn prediction_stops_at_the_target_of_any_action() {
    let mut value = serde_json::json!({"id":"player","x":0.5,"y":1.62,"z":0.5,"feet":[0.5,0.0,0.5],"velocity":[8.0,-5.0,-3.0],"radius":0.28,"height":1.8,"eye_height":1.62,"yaw":0.0,"pitch":0.0,"sequence":1,"epoch":0,"unavailable":false});
    value["action"] = serde_json::json!({"kind":"vault","phase":"over","target":[0.6,-0.1,2.0]});
    let state: Snapshot = serde_json::from_value(value).unwrap();
    // It stops at the target on the axes that lead there, and doesn't go away from it.
    let way = state.approved_delta(0.04);
    assert!(way.abs_diff_eq(Vec3::new(0.1, -0.1, 0.0), 1e-6), "{way}");
}

#[test]
fn other_action_snapshots_decode_without_a_target() {
    let mut value = serde_json::to_value(serde_json::json!({"id":"player","x":0.5,"y":1.62,"z":0.5,"feet":[0.5,0.0,0.5],"velocity":[1.0,0.0,0.0],"radius":0.28,"height":1.0,"eye_height":0.85,"yaw":0.0,"pitch":0.0,"sequence":1,"epoch":0,"unavailable":false})).unwrap();
    value["action"] = serde_json::json!({"kind":"slide","phase":"active","elapsed":0.02,"speed":9.0,"direction":[1.0,0.0]});
    let state: Snapshot = serde_json::from_value(value).unwrap();
    assert_eq!(state.approved_delta(0.04), Vec3::new(0.04, 0.0, 0.0));
}

#[test]
fn roll_prediction_cannot_overshoot_a_negative_target() {
    let state: Snapshot = serde_json::from_value(serde_json::json!({"id":"player","x":0.5,"y":0.85,"z":0.5,"feet":[0.5,0.0,0.5],"velocity":[-9.0,0.0,0.0],"radius":0.28,"height":0.6,"eye_height":0.45,"yaw":0.0,"pitch":0.0,"sequence":1,"epoch":0,"unavailable":false,"action":{"kind":"roll","phase":"active","target":[0.46,0.0,0.5],"elapsed":0.34,"duration":0.35}})).unwrap();
    assert!((state.approved_delta(0.04).x + 0.04).abs() < 1e-6);
}

#[test]
fn snapshots_tell_the_facing_of_the_body_and_how_far_a_pose_is() {
    let mut value = serde_json::json!({"id":"player","x":0.5,"y":1.62,"z":0.5,"feet":[0.5,0.0,0.5],"velocity":[1.0,0.0,0.0],"radius":0.28,"height":1.0,"eye_height":0.85,"yaw":2.0,"pitch":0.0,"sequence":1,"epoch":0,"unavailable":false,"facing":null,"pose":{"id":"game:a","elapsed":0.0,"seconds":null}});
    let read =
        |value: &serde_json::Value| -> Snapshot { serde_json::from_value(value.clone()).unwrap() };
    assert_eq!(read(&value).heading(), 2.0);
    assert_eq!(read(&value).pose.unwrap().part, None);
    value["facing"] = serde_json::json!(-1.5);
    value["pose"]["part"] = serde_json::json!(0.5);
    assert_eq!(read(&value).heading(), -1.5);
    assert_eq!(read(&value).pose.unwrap().part, Some(0.5));
}
#[cfg(diagnostics)]
#[test]
fn the_first_presented_frame_retains_the_actual_snapshot_across_coalescing() {
    let mut replica = super::Replica::default();
    let mut state = snapshot(12, 3);
    state.trace_jump = Some(8);
    assert!(replica.accept(state));
    assert_eq!(replica.jump_frame(), None);
    replica.presented();
    assert_eq!(replica.jump_frame(), Some([8, 12, 1]));
    let mut later = snapshot(14, 3);
    later.trace_jump = Some(8);
    assert!(replica.accept(later));
    replica.presented();
    assert_eq!(replica.jump_frame(), Some([8, 12, 1]));
    assert!(replica.accept(snapshot(1, 4)));
    assert_eq!(replica.jump_frame(), None);
}
