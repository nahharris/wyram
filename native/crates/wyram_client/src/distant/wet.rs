//! Equal geometry with different water needs separate quads.

use crate::descriptors::RenderDescriptor;

/// The handle and signed height of the surface in quarter blocks. At most
/// one eighth of a block is lost for flowing water. See light.wgsl.
pub fn pack(top: i32, id: u16, block: RenderDescriptor) -> u32 {
    if !block.is_clear_liquid() {
        return 0;
    }
    let height = top as f32 + block.top();
    u32::from(id) | (((height * 4.0).round() as i32 as u32) << 16)
}

#[derive(PartialEq, Eq, PartialOrd, Ord)]
pub struct Floor {
    pub face: usize,
    pub y: i32,
    pub id: u16,
    pub water: u32,
}

pub fn extends(last: &(i32, i32, u32), from: i32, water: u32) -> bool {
    from <= last.1 + 1 && last.2 == water
}

/// Equal faces of one plane. Along X and Z, `at` names the plane in cells.
#[derive(PartialEq, Eq, PartialOrd, Ord)]
pub struct Wall {
    pub face: usize,
    pub at: i32,
    pub bottom: i32,
    pub top: i32,
    pub id: u16,
    pub water: u32,
}
