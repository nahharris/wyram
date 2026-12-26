use super::*;

pub(super) const MAX_VERTICES: usize = 6 * 6 * paint::PIXELS + 2 * 36;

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

/// Keep the item clear of the crosshair and the left carousel at every FOV.
/// Compensate depth along the off-axis sightline so wide views do not stretch it.
pub(super) fn first(
    vertices: &mut Vec<Vertex>,
    model: &Rig,
    left: bool,
    view: &View,
    up: Vec3,
    aspect: f32,
    fov: f32,
) -> Mat4 {
    let side = if left { -1. } else { 1. };
    let aspect = if aspect > 0. { aspect } else { 4. / 3. };
    let right = view
        .direction
        .cross(up.normalize_or(Vec3::Y))
        .normalize_or(Vec3::X);
    let up = right.cross(view.direction);
    let half = (fov.to_radians() * 0.5).tan();
    let ray = view.direction + (right * (side * aspect * 0.62) - up * 0.62) * half;
    let depth = 0.14;
    let unit = depth * half * 0.31 * aspect.min(1.);
    let grip = Mat4::from_cols(
        (right * unit).extend(0.),
        (up * unit).extend(0.),
        (-ray * unit).extend(0.),
        (view.position + ray * depth).extend(1.),
    );
    let role = if left {
        "left_lower_arm"
    } else {
        "right_lower_arm"
    };
    if let Some(arm) = model.role(role) {
        let boxes = &model.source.bones[arm].boxes;
        for (center, size, part) in [
            ([0., -0.78, 0.], [0.68, 0.52, 0.65], boxes.last()),
            ([0., -1.38, 0.], [0.74, 0.78, 0.7], boxes.first()),
        ] {
            if let Some(part) = part {
                rig::cuboid(
                    vertices,
                    &rig::Cuboid {
                        center,
                        size,
                        color: part.color,
                    },
                    grip,
                );
            }
        }
    }
    grip * Mat4::from_rotation_x(0.46) * Mat4::from_rotation_y(side * 0.65)
}

/// One quad per run of same-colored texels, in piece-local coordinates.
pub(super) fn draw(vertices: &mut Vec<Vertex>, piece: &Piece, transform: Mat4) {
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
                for point in [a, b, c, a, c, d] {
                    vertices.push(Vertex {
                        position: transform.transform_point3(point).to_array(),
                        paint: Paint::plain(run[0]),
                    });
                }
            }
        }
    }
}
