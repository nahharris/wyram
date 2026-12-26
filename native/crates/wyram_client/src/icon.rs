//! Pictures of blocks in the inventory and the hotbar.
use base64::Engine;

use crate::paint;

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
    fn blocks_without_an_icon_show_their_side_at_twice_its_size() {
        let mut face = [[0; 3]; paint::PIXELS];
        face[paint::SIDE + 7] = [4, 5, 6];
        let icon = Icon::enlarged(&face);
        let runs: Vec<_> = icon.runs().filter(|run| run.3 == [4, 5, 6]).collect();
        assert_eq!(runs, [(14, 2, 2, [4, 5, 6]), (14, 3, 2, [4, 5, 6])]);
    }
}
