use super::*;

pub(super) const MAX_VERTICES: usize = 6 * 6 * paint::PIXELS;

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
    // At 480x360 the map leaves only 102px between its border and the
    // center. Fill more of that span while keeping the inner corner off aim.
    let available = aspect * (1. - 2. * scene.hand_inset);
    let span = if scene.left_handed { 1.32 } else { 1.16 };
    let size = 0.64 * (available / span).min(1.);
    let x = side * (available * 0.93 - size * 0.72 + bob[1] * (size / 0.64));
    // Lift the smaller block into view on narrow screens without moving it sideways.
    let lift = (0.42 - size).max(0.);
    let y = -1. + size * 0.46 + lift - bob[0] * 0.6;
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

/// One quad per run of same-colored texels, in piece-local coordinates.
pub(super) fn draw(vertices: &mut Vec<Vertex>, piece: &Piece, transform: Mat4, foreground: bool) {
    let transform = transform
        * Mat4::from_translation(Vec3::Y * (piece.height - 1.) * 0.5)
        * Mat4::from_scale(Vec3::new(1., piece.height, 1.));
    for (normal, right, kind) in [
        (Vec3::Y, Vec3::X, 0),
        (Vec3::NEG_Y, Vec3::X, 2),
        (Vec3::Z, Vec3::X, 1),
        (Vec3::NEG_Z, Vec3::NEG_X, 1),
        (Vec3::X, Vec3::NEG_Z, 1),
        (Vec3::NEG_X, Vec3::Z, 1),
    ] {
        // Local fill keeps the faces distinct even in flat ambient light.
        let tint = if !foreground || normal.z != 0. {
            1.
        } else if normal == Vec3::Y {
            1.28
        } else {
            0.76
        };
        let up = normal.cross(right);
        let step = 1. / paint::SIDE as f32;
        for (y, row) in piece.faces[kind]
            .as_chunks::<{ paint::SIDE }>()
            .0
            .iter()
            .enumerate()
        {
            let mut x = 0;
            for run in row.chunk_by(|a, b| a == b) {
                let start = x;
                x += run.len();
                if piece.cutout && run[0] == [255, 0, 255] {
                    continue;
                }
                let a = normal * 0.5
                    + right * (start as f32 * step - 0.5)
                    + up * (0.5 - y as f32 * step);
                let b = a - up * step;
                let d = a + right * (run.len() as f32 * step);
                let c = d - up * step;
                let paint = Paint::plain(run[0].map(|v| (v as f32 * tint).round() as u8));
                for point in [a, b, c, a, c, d] {
                    vertices.push(Vertex {
                        position: transform.transform_point3(point).to_array(),
                        paint,
                    });
                }
            }
        }
    }
}
