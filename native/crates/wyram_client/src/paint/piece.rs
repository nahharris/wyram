use super::{EMPTY, Paint, Pixels, SIDE};
use glam::Vec3;

/// The local mesh is fixed at palette preparation. Only the hand transform
/// and the choice of foreground shading change during play.
pub struct Piece {
    pub height: f32,
    pub quads: Box<[Quad]>,
}

pub struct Quad {
    pub corners: [Vec3; 4],
    pub paint: Paint,
    pub shaded: Paint,
}

impl Piece {
    pub fn new(faces: [Pixels; 3], height: f32, cutout: bool) -> Self {
        let mut quads = Vec::new();
        for (normal, right, kind) in [
            (Vec3::Y, Vec3::X, 0),
            (Vec3::NEG_Y, Vec3::X, 2),
            (Vec3::Z, Vec3::X, 1),
            (Vec3::NEG_Z, Vec3::NEG_X, 1),
            (Vec3::X, Vec3::NEG_Z, 1),
            (Vec3::NEG_X, Vec3::Z, 1),
        ] {
            // Local fill keeps the faces distinct even in flat ambient light.
            let tint = if normal.z != 0. {
                1.
            } else if normal == Vec3::Y {
                1.28
            } else {
                0.76
            };
            let up = normal.cross(right);
            let step = 1. / SIDE as f32;
            for (y, row) in faces[kind].as_chunks::<{ SIDE }>().0.iter().enumerate() {
                let mut x = 0;
                for run in row.chunk_by(|a, b| a == b) {
                    let start = x;
                    x += run.len();
                    if cutout && run[0] == EMPTY {
                        continue;
                    }
                    let a = normal * 0.5
                        + right * (start as f32 * step - 0.5)
                        + up * (0.5 - y as f32 * step);
                    let b = a - up * step;
                    let d = a + right * (run.len() as f32 * step);
                    let c = d - up * step;
                    let corners = [a, b, c, d].map(|mut point| {
                        point.y = (point.y + 0.5) * height - 0.5;
                        point
                    });
                    quads.push(Quad {
                        corners,
                        paint: Paint::plain(run[0]),
                        shaded: Paint::plain(run[0].map(|v| (v as f32 * tint).round() as u8)),
                    });
                }
            }
        }
        Self {
            height,
            quads: quads.into_boxed_slice(),
        }
    }
}
