//! How blocks are drawn, as the engine describes them. The proofs in `verification/kani` read
//! this very file, so it needs nothing else of the client.
use serde::Deserialize;
use wyram_core::shape::Shapes;

#[derive(Clone, Copy, Debug, Deserialize)]
pub struct RenderDescriptor {
    pub opacity: u8,
    pub emissive: bool,
    pub height: f32,
    pub liquid: u16,
    /// The thin block that stands in the liquid of a submerged place. All else here then
    /// describes the liquid, which fills the place around it.
    #[serde(default)]
    pub block: u16,
}

impl Default for RenderDescriptor {
    fn default() -> Self {
        Self {
            opacity: 255,
            emissive: false,
            height: 1.0,
            liquid: 0,
            block: 0,
        }
    }
}

impl RenderDescriptor {
    pub fn is_clear_liquid(&self) -> bool {
        self.liquid != 0 && self.opacity < 255
    }

    /// Height that a liquid fills. `Descriptors::top` also knows the height of layers.
    pub fn top(&self) -> f32 {
        if self.liquid == 0 { 1.0 } else { self.height }
    }
}

/// Descriptors by block ID. Meshing reads one for almost every visible block.
#[derive(Default)]
pub struct Descriptors {
    blocks: Vec<RenderDescriptor>,
    pub shapes: Shapes,
}

impl Descriptors {
    pub fn new(entries: impl Iterator<Item = (u16, RenderDescriptor)>) -> Self {
        let mut table = Vec::new();
        for (id, descriptor) in entries {
            let id = usize::from(id);
            if table.len() <= id {
                table.resize(id + 1, RenderDescriptor::default());
            }
            table[id] = descriptor;
        }
        Self {
            blocks: table,
            shapes: Shapes::default(),
        }
    }

    pub fn get(&self, id: u16) -> RenderDescriptor {
        self.blocks
            .get(usize::from(id))
            .copied()
            .unwrap_or_default()
    }

    /// Height of the drawn shape. Only liquids and layers are drawn partly filled.
    pub fn top(&self, id: u16) -> f32 {
        match self.shapes.layer(id) {
            Some(height) => f32::from(height) / 8.0,
            None => self.get(id).top(),
        }
    }

    /// Whether nothing can be seen through a block. Air, clear blocks, cutouts, liquids and all
    /// that leaves room in its place hide nothing.
    pub fn hides(&self, id: u16) -> bool {
        let block = self.get(id);
        id != 0
            && block.liquid == 0
            && block.opacity == 255
            && block.height >= 1.0
            && self.shapes.get(id).is_none()
    }

    /// Whether the block is a liquid that shows what lies behind it.
    pub fn is_clear_liquid(&self, id: u16) -> bool {
        self.get(id).is_clear_liquid()
    }
}
