//! At most eight coarse terrain jobs can occupy the worker and its result
//! queue. Retain only the latest columns for each other tile still in view.
use super::{Descriptors, Tile, TileColumns, TileKey, TileMesh, mesh};
use crate::browser::jobs::Worker;
use std::collections::{HashMap, VecDeque};

pub struct Tiles {
    worker: Worker,
    waiting: HashMap<TileKey, Tile>,
    order: VecDeque<TileKey>,
    // One sequential worker returns one result per request, in order.
    active: VecDeque<Option<TileKey>>,
}

impl Tiles {
    pub fn new() -> Self {
        Self {
            worker: Worker::Tile,
            waiting: HashMap::new(),
            order: VecDeque::new(),
            active: VecDeque::new(),
        }
    }

    fn invalidate(&mut self, key: TileKey) {
        // Testing only wanted.contains(key) would accept old heights after
        // forget -> receive at the same key while its first job was running.
        for slot in &mut self.active {
            if *slot == Some(key) {
                *slot = None;
            }
        }
    }

    pub fn receive(&mut self, tile: Tile) {
        let key = tile.key;
        self.invalidate(key);
        if self.waiting.insert(key, tile).is_none() {
            self.order.push_back(key);
        }
    }

    pub fn forget(&mut self, key: TileKey) {
        self.invalidate(key);
        if self.waiting.remove(&key).is_some() {
            self.order.retain(|k| *k != key);
        }
    }

    pub fn dispatch(&mut self) {
        while self.active.len() < 8 {
            let Some(key) = self.order.pop_front() else {
                break;
            };
            self.worker.send(&self.waiting.remove(&key).unwrap());
            self.active.push_back(Some(key));
        }
    }

    pub fn try_recv(&mut self) -> Result<(TileKey, TileMesh), ()> {
        loop {
            let mesh = self.worker.try_recv()?;
            if let Some(key) = self.active.pop_front().expect("outstanding tile job") {
                return Ok((key, mesh));
            }
        }
    }
}

pub fn build(bytes: &[u8], descriptors: &Descriptors) -> Vec<u8> {
    let tile: Tile = bincode::deserialize(bytes).expect("distant snapshot");
    let columns = TileColumns::decode(&tile.columns).expect("distant columns");
    bincode::serialize(&mesh::build(tile.key, &columns, descriptors)).expect("distant mesh")
}
