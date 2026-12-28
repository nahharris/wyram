//! Solid faces are seen from one side only. Those of a chunk or a tile lie sorted by the way they
//! look, so that one test of the eye leaves out a whole group. The proofs in `verification/kani`
//! read this very file, so it needs only `faces.rs`.
use std::ops::Range;

use crate::faces::Record;

/// Towards +X, +Z, +Y, -X, -Z and -Y. An eye mostly sees neighbors in this order, which then take
/// one draw. The last group holds all faces without such a direction and is always drawn.
const GROUPS: usize = 7;
/// Hidden faces between two groups that are drawn anyway, as another draw costs more.
const JOINED: u32 = 256;
/// The camera rounds places, by less than a block even at the border of the world. An eye that is
/// only this far behind a face counts as in front of it.
const NEAR: f32 = 1.0;

/// Up to one range of faces for each group. Many are empty.
pub type Runs = [Range<u32>; GROUPS + 1];

#[derive(Clone, Copy, Debug)]
#[cfg_attr(target_arch = "wasm32", derive(serde::Serialize, serde::Deserialize))]
pub struct Groups {
    /// Where each group ends among the faces. The next one starts there.
    ends: [u32; GROUPS],
    /// The plane of each group that is the first to show its front to an eye.
    planes: [f32; GROUPS - 1],
}

impl Default for Groups {
    fn default() -> Self {
        Self {
            ends: [0; GROUPS],
            planes: [f32::INFINITY; GROUPS - 1],
        }
    }
}

/// The group of a direction in `chunk_mesh::FACES`.
fn group(direction: u32) -> usize {
    match direction {
        0 => 0,
        4 => 1,
        2 => 2,
        1 => 3,
        5 => 4,
        3 => 5,
        _ => GROUPS - 1,
    }
}

/// How far a point lies along the direction of a group.
fn along(group: usize, point: [f32; 3]) -> f32 {
    let at = point[[0, 2, 1][group % 3]];
    if group < 3 { at } else { -at }
}

impl Groups {
    /// Sorts the faces. `look` tells the direction of a face and `corner` any of its corners.
    pub fn sort(
        faces: &mut [Record],
        look: impl Fn(Record) -> u32,
        corner: impl Fn(Record) -> [f32; 3],
    ) -> Self {
        let mut groups = Self::default();
        let mut sizes = [0; GROUPS];
        for face in &*faces {
            let group = group(look(*face));
            sizes[group] += 1;
            if group < GROUPS - 1 {
                groups.widen(group, corner(*face));
            }
        }
        let mut start = 0;
        for (end, size) in groups.ends.iter_mut().zip(sizes) {
            *end = start;
            start += size;
        }
        let unsorted = faces.to_vec();
        for face in unsorted {
            let next = &mut groups.ends[group(look(face))];
            faces[*next as usize] = face;
            *next += 1;
        }
        groups
    }

    /// Takes a face through this point into a group with a direction.
    fn widen(&mut self, group: usize, point: [f32; 3]) {
        self.planes[group] = self.planes[group].min(along(group, point));
    }

    /// Whether the eye may see the front of any face of a group.
    fn shows(&self, group: usize, eye: [f32; 3]) -> bool {
        group == GROUPS - 1 || along(group, eye) + NEAR > self.planes[group]
    }

    /// The faces to draw for an eye.
    pub fn runs(&self, eye: [f32; 3]) -> Runs {
        let mut runs = Runs::default();
        let mut run = 0..0;
        let mut start = 0;
        for (group, end) in self.ends.into_iter().enumerate() {
            if end > start && self.shows(group, eye) {
                if run.is_empty() {
                    run.start = start;
                } else if start - run.end > JOINED {
                    runs[group] = run;
                    run = start..end;
                }
                run.end = end;
            }
            start = end;
        }
        runs[GROUPS] = run;
        runs
    }
}

/// Whether a session of a development build starts without the faces that point away from the eye.
#[cfg(diagnostics)]
pub fn wanted() -> bool {
    std::env::var("WYRAM_SKIP_BACK_FACES").as_deref() != Ok("0")
}

/// These faces at once.
pub fn all(faces: Range<u32>) -> Runs {
    let mut runs = Runs::default();
    runs[0] = faces;
    runs
}

#[cfg(test)]
#[path = "facing_tests.rs"]
mod tests;

#[cfg(kani)]
#[path = "../../../../verification/kani/facing.rs"]
mod proofs;
