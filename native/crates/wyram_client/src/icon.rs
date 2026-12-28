//! Pictures of blocks and weapons in the inventory and the hotbar.
use base64::Engine;

use crate::paint;
use crate::rig::{Cuboid, Gadget, Place};

pub const SIDE: usize = 16;

/// Rows of RGBA pixels, which are either opaque or empty.
#[derive(Clone, Debug, PartialEq)]
pub struct Icon(Vec<[u8; 4]>);

impl Icon {
    /// Reads an icon as sent by the engine.
    pub fn decode(text: &str) -> Option<Self> {
        let bytes = base64::engine::general_purpose::STANDARD
            .decode(text)
            .ok()?;
        let (pixels, rest) = bytes.as_chunks::<4>();
        (rest.is_empty() && pixels.len() == SIDE * SIDE).then(|| Self(pixels.to_vec()))
    }

    /// The drawing of a face at twice its size.
    pub fn enlarged(face: &paint::Pixels) -> Self {
        let pixel = |i: usize| {
            let [r, g, b] = face[i / SIDE / 2 * paint::SIDE + i % SIDE / 2];
            [r, g, b, 255]
        };
        Self((0..SIDE * SIDE).map(pixel).collect())
    }

    /// Something made of boxes, seen from its right side and pointing up to the right.
    pub fn of(boxes: &[Cuboid]) -> Self {
        let ends = |sign: f32| {
            boxes
                .iter()
                .map(move |b| b.center[1] + sign * b.size[1] / 2.)
        };
        let low = ends(-1.).fold(f32::INFINITY, f32::min);
        let high = ends(1.).fold(f32::NEG_INFINITY, f32::max);
        let middle = SIDE as f32 / 2.;
        // The longest diagonal that still leaves room for a guard, and for anything wide near an end.
        let wide = boxes.iter().map(|b| {
            let along = (b.center[1] - (low + high) / 2.).abs() + b.size[1] / 2.;
            along + b.center[2].abs() + b.size[2] / 2.
        });
        let corner = middle * std::f32::consts::SQRT_2;
        let pixel = (high - low).max(0.01) / (SIDE as f32 * 1.25);
        let pixel = wide.fold(pixel, |pixel, wide| pixel.max(wide / corner));
        let color = |i: usize| {
            let right = (i % SIDE) as f32 + 0.5 - middle;
            let up = middle - (i / SIDE) as f32 - 0.5;
            let turn = std::f32::consts::FRAC_1_SQRT_2 * pixel;
            let at = [(low + high) / 2. + (right + up) * turn, (right - up) * turn];
            let hit = boxes.iter().filter(|b| {
                (at[0] - b.center[1]).abs() <= b.size[1] / 2.
                    && (at[1] - b.center[2]).abs() <= b.size[2].max(pixel) / 2.
            });
            let near = |b: &&Cuboid| b.center[0] + b.size[0] / 2.;
            hit.max_by(|a, b| near(a).total_cmp(&near(b)))
                .map_or([0; 4], |b| [b.color[0], b.color[1], b.color[2], 255])
        };
        Self((0..SIDE * SIDE).map(color).collect())
    }

    /// A gadget from the side that others see of it.
    pub fn of_gadget(gadget: &Gadget) -> Self {
        if gadget.place != Some(Place::Arm) {
            return Self::of(&gadget.boxes);
        }
        // The front of an arm that hangs down is the upper side of what it holds up.
        let up = |[x, y, z]: [f32; 3]| [x, -z, y];
        let turned = gadget.boxes.iter().map(|part| Cuboid {
            center: up(part.center),
            size: up(part.size).map(f32::abs),
            color: part.color,
        });
        Self::of(&turned.collect::<Vec<_>>())
    }

    /// The same with every pixel of one color empty.
    pub fn without(mut self, [r, g, b]: [u8; 3]) -> Self {
        for pixel in &mut self.0 {
            if *pixel == [r, g, b, 255] {
                *pixel = [0; 4];
            }
        }
        self
    }

    /// Runs of equal pixels in one row: column, row, length and color.
    pub fn runs(&self) -> impl Iterator<Item = (usize, usize, usize, [u8; 3])> {
        self.0.chunks(SIDE).enumerate().flat_map(|(y, row)| {
            let mut x = 0;
            row.chunk_by(|a, b| a == b).filter_map(move |run| {
                let start = x;
                x += run.len();
                let [r, g, b, a] = run[0];
                (a != 0).then_some((start, y, run.len(), [r, g, b]))
            })
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn encoded(pixels: &[[u8; 4]]) -> String {
        base64::engine::general_purpose::STANDARD.encode(pixels.concat())
    }

    #[test]
    fn icons_are_drawn_as_runs_without_their_empty_pixels() {
        let mut pixels = vec![[0; 4]; SIDE * SIDE];
        pixels[SIDE + 3..SIDE + 6].fill([9, 8, 7, 255]);
        pixels[SIDE + 6] = [1, 2, 3, 255];
        let icon = Icon::decode(&encoded(&pixels)).unwrap();
        let runs: Vec<_> = icon.runs().collect();
        assert_eq!(runs, [(3, 1, 3, [9, 8, 7]), (6, 1, 1, [1, 2, 3])]);
        assert!(Icon::decode(&encoded(&pixels[1..])).is_none());
        assert!(Icon::decode("?").is_none());
    }

    #[test]
    fn a_wide_end_fits_into_an_icon() {
        let part = |y: f32, z: f32, size, color| Cuboid {
            center: [0., y, z],
            size,
            color,
        };
        let shaft = part(0., 0., [0.1, 1., 0.1], [1; 3]);
        let tips = [-0.4, 0.4].map(|z| part(0.4, z, [0.1, 0.2, 0.2], [2; 3]));
        let icon = Icon::of(&[shaft, tips[0].clone(), tips[1].clone()]);
        let tip = |x: usize, y: usize| icon.0[y * SIDE + x][0] == 2;
        let seen = |inside: fn(usize, usize) -> bool| {
            (0..SIDE * SIDE).any(|i| inside(i % SIDE, i / SIDE) && tip(i % SIDE, i / SIDE))
        };
        assert!(seen(|x, y| x + y + 2 < SIDE) && seen(|x, y| x + y > SIDE));
    }

    #[test]
    fn a_weapon_points_up_to_the_right() {
        let part = |low: f32, high: f32, color| Cuboid {
            center: [0., (low + high) / 2., 0.],
            size: [0.1, high - low, 0.1],
            color,
        };
        let icon = Icon::of(&[part(-0.2, 0.2, [1; 3]), part(0.2, 0.9, [2; 3])]);
        let runs: Vec<_> = icon.runs().collect();
        let (first, last) = (runs[0], runs[runs.len() - 1]);
        assert_eq!((first.3, last.3), ([2; 3], [1; 3]));
        assert!(first.0 > 10 && first.1 < 5 && last.0 < 5 && last.1 > 10);
    }

    #[test]
    fn blocks_without_an_icon_show_their_side_at_twice_its_size() {
        let mut face = [[0; 3]; paint::PIXELS];
        face[paint::SIDE + 7] = [4, 5, 6];
        let icon = Icon::enlarged(&face);
        let runs: Vec<_> = icon.runs().filter(|run| run.3 == [4, 5, 6]).collect();
        assert_eq!(runs, [(14, 2, 2, [4, 5, 6]), (14, 3, 2, [4, 5, 6])]);
    }

    #[test]
    fn a_shield_shows_its_front_upright() {
        // Tall along the front of the arm, with something at its upper end.
        let part = |center, size, shade| Cuboid {
            center,
            size,
            color: [shade; 3],
        };
        let mut shield = Gadget {
            id: "shield".into(),
            boxes: vec![
                part([0.1, 0., 0.], [0.05, 0.4, 1.], 1),
                part([0.2, 0., -0.45], [0.05, 0.4, 0.1], 2),
            ],
            place: Some(Place::Arm),
        };
        let shades = |icon: &Icon| -> Vec<(usize, u8)> {
            let whole = icon.0.iter().enumerate().filter(|(_, pixel)| pixel[3] > 0);
            whole.map(|(i, pixel)| (i / SIDE, pixel[0])).collect()
        };
        let front = shades(&Icon::of_gadget(&shield));
        let rows = |shade| {
            front
                .iter()
                .filter(move |(_, s)| *s == shade)
                .map(|(row, _)| *row)
        };
        assert!(rows(2).count() > 3);
        assert!(rows(2).max() < rows(1).max());
        shield.place = None;
        assert_eq!(Icon::of_gadget(&shield), Icon::of(&shield.boxes));
    }
}
