//! The handles through which the renderer reaches the graphics card.
//!
//! Builds with diagnostics use handles that note what passes through them, so that a frame capture
//! tells of the calls that were made and not of a second count that can drift from them. All other
//! builds use those of `wgpu` itself, under the same names.
#[cfg(diagnostics)]
pub mod ledger;
#[cfg(diagnostics)]
mod watched;

#[cfg(diagnostics)]
pub use watched::{
    BindGroup, Buffer, CommandEncoder, Device, Queue, RenderPass, RenderPipeline, ShaderModule,
    Texture, TextureView, watch,
};
#[cfg(not(diagnostics))]
pub use wgpu::{
    BindGroup, Buffer, CommandEncoder, Device, Queue, RenderPass, RenderPipeline, ShaderModule,
    Texture, TextureView,
};

/// Handles for tests that capture nothing.
#[cfg(test)]
pub fn plain(gpu: (wgpu::Device, wgpu::Queue)) -> (Device, Queue) {
    #[cfg(diagnostics)]
    let gpu = watch(gpu, false);
    gpu
}

#[cfg(all(test, diagnostics))]
#[path = "gpu/capture_tests.rs"]
mod capture_tests;
