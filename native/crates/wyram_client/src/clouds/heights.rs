//! Where the layers of clouds are, and what an eye at some height has above and below it.
//! The proofs in `verification/kani` read this very file, so it needs nothing else of the game.

pub const LAYERS: usize = 3;
/// How thick the layers may be, in blocks and as a share of the room above them. Veils are flat.
/// Rain clouds stay low enough for most islands of the layer above their base to rise out of them.
const THICKEST: [f32; LAYERS] = [64.0, 34.0, 0.0];
const ROOM: f32 = 0.65;
/// The light changes over at least this many blocks for an eye that passes a layer.
pub const PASSING: f32 = 40.0;

/// Where a layer begins and ends, in blocks.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Slab {
    pub base: f32,
    pub top: f32,
}

/// The heights at which the layers begin, from the lowest to the highest.
#[derive(Clone, Copy, Debug, PartialEq, serde::Deserialize)]
pub struct Heights(pub [f32; LAYERS]);

impl Default for Heights {
    /// Same as in `Wyram.WorldGen.Clouds`.
    fn default() -> Self {
        Self([600.0, 750.0, 950.0])
    }
}

impl Heights {
    /// The layers never touch, as long as the heights rise.
    pub fn slabs(&self) -> [Slab; LAYERS] {
        std::array::from_fn(|i| {
            let base = self.0[i];
            let room = self.0.get(i + 1).map_or(0.0, |next| (next - base) * ROOM);
            Slab {
                base,
                top: base + THICKEST[i].min(room).max(0.0),
            }
        })
    }
}

/// How much of a layer is above an eye: all of it from below, nothing from above, and a part on
/// the way through.
pub fn overhead(slab: Slab, eye: f32) -> f32 {
    1.0 - ramp(slab.base, slab.top.max(slab.base + PASSING), eye)
}

/// The layers in the order in which a line of sight meets them.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Order {
    /// Looking up, this one comes first, and then the ones after it.
    pub up: usize,
    /// Looking down, as many as this can be met. The last of them comes first.
    pub down: usize,
}

/// An eye inside a layer meets it first in both directions.
pub fn order(slabs: [Slab; LAYERS], eye: f32) -> Order {
    let mut order = Order { up: 0, down: 0 };
    for slab in slabs {
        order.up += usize::from(slab.top < eye);
        order.down += usize::from(slab.base < eye);
    }
    order
}

/// Rises smoothly from 0 to 1 between two values.
pub fn ramp(from: f32, to: f32, x: f32) -> f32 {
    let x = ((x - from) / (to - from)).clamp(0.0, 1.0);
    x * x * (3.0 - 2.0 * x)
}
