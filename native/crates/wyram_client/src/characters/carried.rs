use super::*;
use crate::posed::OwnView;

pub(super) const MAX_VERTICES: usize = 6 * 6 * paint::PIXELS;
pub(super) const MAX_WEAPON_VERTICES: usize = 16 * 36;

/// Rope poses are authored right-handed. Reflect only the two arm chains
/// across the sagittal plane, leaving facing, feet and camera unchanged.
pub(super) fn mirror_arms(model: &Rig, pose: &mut rig::Pose) {
    for (left, right) in [
        ("left_arm", "right_arm"),
        ("left_lower_arm", "right_lower_arm"),
    ] {
        if let (Some(a), Some(b)) = (model.role(left), model.role(right)) {
            pose.bones.swap(a, b);
            for index in [a, b] {
                let bone = &mut pose.bones[index];
                bone.offset.x = -bone.offset.x;
                bone.rotation.y = -bone.rotation.y;
                bone.rotation.z = -bone.rotation.z;
            }
        }
    }
}

pub(super) fn pose(model: &Rig, pose: &mut rig::Pose, left: bool) {
    // Bring the carried piece outside the body's silhouette in the rear view.
    if let Some(arm) = model.role(if left { "left_arm" } else { "right_arm" }) {
        let lift = Quat::from_rotation_z(if left { -0.72 } else { 0.72 });
        pose.bones[arm].rotation = pose[arm].rotation.slerp(lift, 0.82);
    }
    let role = if left {
        "left_lower_arm"
    } else {
        "right_lower_arm"
    };
    if let Some(arm) = model.role(role) {
        pose.bones[arm].rotation = pose[arm].rotation.slerp(Quat::from_rotation_x(1.25), 0.8);
    }
}

/// Bends the arm that holds a weapon, which brings the weapon up from the ground.
pub(super) fn ready(model: &Rig, pose: &mut rig::Pose, left: bool) {
    let side = if left { "left" } else { "right" };
    if let Some(arm) = model.role(&format!("{side}_lower_arm")) {
        let bent = Quat::from_rotation_x(0.85);
        pose.bones[arm].rotation = pose[arm].rotation.slerp(bent, 0.8);
    }
}

/// The player's own arm between two strikes, with the weapon beside the aiming point. A strike with a
/// blade ends in this pose too, so the arm goes on without a jump.
pub(super) fn rest(model: &Rig, left: bool) -> (OwnView, rig::Pose) {
    let (side, out) = if left { ("left", -1.) } else { ("right", 1.) };
    let mut pose = rig::Pose::resting(model);
    let mut turn = |role: String, forward: f32, aside: f32| {
        if let Some(bone) = model.role(&role) {
            pose.bones[bone].rotation = Quat::from_rotation_x(forward.to_radians())
                * Quat::from_rotation_z((out * aside).to_radians());
        }
    };
    turn(format!("{side}_arm"), 44., 16.);
    turn(format!("{side}_lower_arm"), 55., 0.);
    let view = OwnView {
        parts: vec![format!("{side}_arm")],
        raise: 14.,
    };
    (view, pose)
}

/// Project a small 3D scene into the lower corner. The world FOV scales the
/// image plane only. A fixed depth scale keeps perspective stable during zoom.
pub(super) fn first(scene: &Scene, view: &View, fov: f32, height: f32) -> Mat4 {
    let side = if scene.left_handed { -1. } else { 1. };
    let (up, aspect, bob) = (scene.up, scene.aspect, scene.bob);
    let aspect = if aspect > 0. { aspect } else { 4. / 3. };
    let right = view
        .direction
        .cross(up.normalize_or(Vec3::Y))
        .normalize_or(Vec3::X);
    let up = right.cross(view.direction);
    let half = (fov.to_radians() * 0.5).tan();
    // Scale to the space between the aiming point and the hand-side edge.
    let available = aspect * (1. - 2. * scene.hand_inset);
    let size = 0.64 * (available / 1.32).min(1.);
    let x = side * (available * 0.93 - size * 0.72 + bob[1] * (size / 0.64));
    // Lift the smaller block into view on narrow screens without moving it sideways.
    let lift = (0.42 - size).max(0.);
    let y = -1. + size * 0.32 + lift - bob[0] * 0.6;
    let ray = view.direction + (right * x + up * y) * half;
    let depth = 0.14;
    let unit = depth * half * size;
    Mat4::from_cols(
        (right * unit).extend(0.),
        (up * unit).extend(0.),
        (-ray * depth * 0.30).extend(0.),
        (view.position + ray * depth).extend(1.),
    ) * Mat4::from_rotation_x(0.47)
        * Mat4::from_rotation_y(side * 0.62)
        // Keep the top of thin pieces in view.
        * Mat4::from_translation(Vec3::Y * (1. - height))
}

pub(super) fn draw(vertices: &mut Vec<Vertex>, piece: &Piece, transform: Mat4, foreground: bool) {
    vertices.reserve(piece.quads.len() * 6);
    for quad in &piece.quads {
        let [a, b, c, d] = quad
            .corners
            .map(|point| transform.transform_point3(point).to_array());
        let paint = if foreground { quad.shaded } else { quad.paint };
        vertices.extend([a, b, c, a, c, d].map(|position| Vertex { position, paint }));
    }
}
