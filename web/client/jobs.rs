//! The three pipelines use separate FIFO workers. Each owns a Wasm instance
//! and a read-only copy of the hello catalog. Only snapshots cross the boundary.
use serde::{Serialize, de::DeserializeOwned};
use std::cell::OnceCell;
use std::sync::Arc;
use wasm_bindgen::JsCast;
use wasm_bindgen::prelude::*;

use super::fail;
use crate::{ServerPacket, by_id, distant, glow, meshing, world::Descriptors};

#[wasm_bindgen(module = "/jobs.js")]
extern "C" {
    type Jobs;
    /// One `Jobs` for each pipeline, or none if any of them cannot start.
    #[wasm_bindgen(catch)]
    fn launch(
        module: JsValue,
        catalog: &js_sys::Uint8Array,
        pipelines: &js_sys::Array,
        error: JsValue,
    ) -> Result<js_sys::Array, JsValue>;
    #[wasm_bindgen(method)]
    fn initialized(this: &Jobs) -> bool;
    #[wasm_bindgen(method)]
    fn submit(this: &Jobs, bytes: &[u8]);
    #[wasm_bindgen(method)]
    fn pop(this: &Jobs) -> Option<Vec<u8>>;
    #[wasm_bindgen(method)]
    fn stop(this: &Jobs);
}

thread_local! {
    static POOL: OnceCell<[Jobs; 3]> = const { OnceCell::new() };
}

/// A player can go offline before encountering their first glowing block.
/// Instantiate *all* three pipelines before telling the page it can start.
pub fn start(hello: &[u8]) -> Result<(), &'static str> {
    POOL.with(|pool| {
        if pool.get().is_some() {
            return Err("The engine started a second world on the same page.");
        }
        let catalog = js_sys::Uint8Array::from(hello);
        // In the order of `Worker`.
        let pipelines = js_sys::Array::of3(&"mesh".into(), &"glow".into(), &"tile".into());
        let error = Closure::<dyn Fn(String)>::new(|reason: String| fail(&reason));
        let workers: Vec<Jobs> = launch(
            wasm_bindgen::module(),
            &catalog,
            &pipelines,
            error.into_js_value(),
        )
        .map_err(|_| "The browser could not start a rendering worker.")?
        .iter()
        .map(JsCast::unchecked_into)
        .collect();
        // Workers that the session cannot keep must not outlive this call.
        let stop = |workers: &[Jobs]| workers.iter().for_each(Jobs::stop);
        let workers: [Jobs; 3] = workers.try_into().map_err(|workers: Vec<Jobs>| {
            stop(&workers);
            "The browser could not start a rendering worker."
        })?;
        pool.set(workers).map_err(|workers| {
            stop(&workers);
            "The rendering workers are already running."
        })
    })
}

pub fn ready() -> bool {
    POOL.with(|pool| {
        pool.get()
            .is_some_and(|workers| workers.iter().all(Jobs::initialized))
    })
}

pub fn stop() {
    POOL.with(|pool| {
        if let Some(workers) = pool.get() {
            workers.iter().for_each(Jobs::stop);
        }
    });
}

/// The owner bounds outstanding requests, including replies waiting for upload.
#[derive(Clone, Copy)]
pub enum Worker {
    Mesh,
    Glow,
    Tile,
}

impl Worker {
    fn with<T>(self, f: impl FnOnce(&Jobs) -> T) -> T {
        POOL.with(|pool| f(&pool.get().expect("catalog before terrain")[self as usize]))
    }

    pub fn send(self, job: &impl Serialize) {
        self.with(|worker| worker.submit(&bincode::serialize(job).expect("worker input")));
    }

    pub fn try_recv<T: DeserializeOwned>(self) -> Result<T, ()> {
        let bytes = self.with(Jobs::pop).ok_or(())?;
        Ok(bincode::deserialize(&bytes).expect("worker result"))
    }
}

/// Created only inside a Web Worker, using the same decoder as the canvas.
#[wasm_bindgen]
pub struct Builder {
    descriptors: Arc<Descriptors>,
    kinds: glow::Kinds,
}

#[wasm_bindgen]
impl Builder {
    #[wasm_bindgen(constructor)]
    pub fn new(hello: &[u8]) -> Self {
        let Some(ServerPacket::Hello {
            colors,
            descriptors,
            connecting,
            ..
        }) = crate::decode_packet(hello)
        else {
            panic!("missing worker catalog");
        };
        let mut descriptors = Descriptors::new(by_id(descriptors).into_iter());
        descriptors.shapes = wyram_core::shape::Shapes::new(connecting).expect("connecting shapes");
        let kinds = glow::Kinds::new(&by_id(colors), &descriptors);
        Self {
            descriptors: Arc::new(descriptors),
            kinds,
        }
    }

    pub fn mesh(&self, bytes: &[u8]) -> Vec<u8> {
        meshing::build(bytes, &self.descriptors)
    }

    pub fn glow(&self, bytes: &[u8]) -> Vec<u8> {
        glow::build(bytes, &self.kinds)
    }

    pub fn tile(&self, bytes: &[u8]) -> Vec<u8> {
        distant::build(bytes, &self.descriptors)
    }
}
