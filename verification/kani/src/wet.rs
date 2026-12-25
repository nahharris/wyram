//! The packed quarter height is relative to world zero, including below sea level.
#[path = "../../../native/crates/wyram_client/src/distant/wet.rs"]
mod wet;

#[kani::proof]
fn distant_water_keeps_its_handle_and_signed_height() {
    let (id, top, fill): (u16, i32, f32) = kani::any();
    let block = crate::descriptors::RenderDescriptor {
        liquid: kani::any(),
        opacity: kani::any(),
        height: fill,
        block: kani::any(),
        emissive: kani::any(),
    };
    let dry = block.liquid == 0 || block.opacity == 255;
    kani::assume(dry || (id != 0 && (-4096..=4095).contains(&top) && 0.0 < fill && fill <= 1.0));
    let word = wet::pack(top, id, block);
    if dry {
        assert!(word == 0, "a dry face reports water");
        kani::cover!(id == 0 && top == i32::MAX, "open sky");
        kani::cover!(block.liquid != 0, "opaque liquid");
        return;
    }
    let quarters = (word as i32) >> 16;
    assert!(word as u16 == id, "distant water lost its handle");
    assert!((-16384..=16384).contains(&quarters));
    let height = top as f32 + fill;
    assert!(
        (quarters as f32 * 0.25 - height).abs() <= 0.125,
        "distant surface moved more than an eighth"
    );
    kani::cover!(id == u16::MAX && quarters == 16384, "world ceiling");
    kani::cover!(quarters == -16384, "world floor");
    kani::cover!(quarters == -1, "one quarter below zero");
}

#[kani::proof]
fn different_water_separates_distant_faces() {
    let (a, b): (u32, u32) = kani::any();
    let (face, at, bottom, top, id): (usize, i32, i32, i32, u16) = kani::any();
    kani::assume(-4096 <= bottom && bottom <= top && top <= 4095);
    let floor = |water| wet::Floor {
        face,
        y: top,
        id,
        water,
    };
    let wall = |water| wet::Wall {
        face,
        at,
        bottom,
        top,
        id,
        water,
    };
    assert!(
        floor(a).cmp(&floor(b)).is_eq() == (a == b),
        "floor joined different waters"
    );
    assert!(
        wall(a).cmp(&wall(b)).is_eq() == (a == b),
        "wall joined different waters"
    );
    let from: i32 = kani::any();
    assert!(
        wet::extends(&(bottom, top, a), from, b) == (from <= top + 1 && a == b),
        "wall crossed a waterline"
    );
    kani::cover!(a == 0 && b != 0 && from == top + 1, "shoreline");
    kani::cover!(a != b && a as u16 == b as u16, "different depths");
}
