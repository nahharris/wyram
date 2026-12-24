#![cfg(kani)]
#![allow(dead_code, reason = "the proofs use only parts of the included files")]
//! What each harness promises stands in the coverage table of the verify-wyram skill.
mod client;
mod immersion;
mod packed;
mod sweep;

// The files of the client itself, so that they can't drift. They name each other from the root.
#[path = "../../../native/crates/wyram_client/src/double_tap.rs"]
mod double_tap;
#[path = "../../../native/crates/wyram_client/src/effects.rs"]
mod effects;
#[path = "../../../native/crates/wyram_client/src/replica.rs"]
mod replica;

/// Stands in for the terrain of the client, which the proofs of the sweep cover.
mod world {
    pub struct VoxelWorld;
    impl VoxelWorld {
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
