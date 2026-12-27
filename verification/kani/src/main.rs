#![allow(dead_code, reason = "the proofs use only parts of the included files")]
//! Proofs that see the core from outside, and those about the client. What each harness
//! promises stands in the coverage table of the verify-wyram skill.
mod client;
mod connecting;
mod immersion;
mod packed;
mod playing;
mod rooms;
mod solid;
mod submerged;
mod sweep;
mod wet;

// The files of the client itself, so that they can't drift. They name each other from the root.
#[path = "../../../native/crates/wyram_client/src/camera.rs"]
mod camera;
#[path = "../../../native/crates/wyram_client/src/chunk_faces.rs"]
mod chunk_faces;
#[path = "../../../native/crates/wyram_client/src/chunk_mesh.rs"]
mod chunk_mesh;
#[path = "../../../native/crates/wyram_client/src/descriptors.rs"]
mod descriptors;
#[path = "../../../native/crates/wyram_client/src/double_tap.rs"]
mod double_tap;
#[path = "../../../native/crates/wyram_client/src/effects.rs"]
mod effects;
#[path = "../../../native/crates/wyram_client/src/faces.rs"]
mod faces;
#[path = "../../../native/crates/wyram_client/src/facing.rs"]
mod facing;
#[path = "../../../native/crates/wyram_client/src/play.rs"]
mod play;
#[path = "../../../native/crates/wyram_client/src/hotbar.rs"]
mod hotbar;
#[path = "../../../native/crates/wyram_client/src/passages.rs"]
mod passages;
#[path = "../../../native/crates/wyram_client/src/replica.rs"]
mod replica;
#[path = "../../../native/crates/wyram_client/src/sight.rs"]
mod sight;

/// Stands in for reading a rope out of a snapshot: there is none, or it holds on to any place.
mod rope {
    use crate::{client::within, replica::Snapshot};

    pub enum Rope {
        Ready,
        Attached { hook: [f32; 3], length: f32 },
    }
    impl Rope {
        pub fn of(_state: &Snapshot) -> Option<Self> {
            let hook = [within(2e6), within(2e6), within(2e6)];
            let length = kani::any();
            let rope = if kani::any() {
                Self::Ready
            } else {
                Self::Attached { hook, length }
            };
            kani::any::<bool>().then_some(rope)
        }
    }
}

/// Stands in for the drawings of the blocks, which need the graphics card.
mod paint {
    #[derive(Clone, Copy)]
    pub struct Paint;
    impl Paint {
        pub fn block(_id: u16, _face: usize, _clear: bool) -> Self {
            Self
        }
        pub fn submerged(self) -> Self {
            self
        }
        pub fn cutout(self) -> Self {
            self
        }
        pub fn wet(self) -> Self {
            self
        }
    }
}

/// Stands in for the terrain of the client, which the proofs of the sweep cover.
mod world {
    pub use crate::descriptors::Descriptors;

    /// The corner of a face without its layout on the graphics card.
    pub struct Vertex {
        pub position: [f32; 3],
        pub paint: crate::paint::Paint,
    }

    pub struct VoxelWorld;
    impl VoxelWorld {
        // The shoulder check ends before the terrain sweep.
        pub fn camera_eye(&self, eye: glam::Vec3, by: glam::Vec3) -> Option<glam::Vec3> {
            Some(eye + by)
        }

        /// Hands back the way that it was asked to look along.
        pub fn predict_body(
            &self,
            _feet: [f32; 3],
            delta: glam::Vec3,
            _radius: f32,
            _height: f32,
            _eye_height: f32,
        ) -> Option<glam::Vec3> {
            Some(delta)
        }
    }
}

fn main() {}
