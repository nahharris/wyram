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
            // Runs of one color would be fewer quads, but a corner in the middle of the side of another
            // one leaves holes once both are rounded.
            for (at, &pixel) in faces[kind].iter().enumerate() {
                if cutout && pixel == EMPTY {
                    continue;
                }
                let [x, y] = [at % SIDE, at / SIDE].map(|at| at as f32 * step);
                let a = normal * 0.5 + right * (x - 0.5) + up * (0.5 - y);
                let b = a - up * step;
                let c = b + right * step;
                let d = a + right * step;
                let corners = [a, b, c, d].map(|mut point| {
                    point.y = (point.y + 0.5) * height - 0.5;
                    point
                });
                quads.push(Quad {
                    corners,
                    paint: Paint::plain(pixel),
                    shaded: Paint::plain(pixel.map(|v| (v as f32 * tint).round() as u8)),
                });
            }
        }
        Self {
            height,
            quads: quads.into_boxed_slice(),
        }
    }
}
