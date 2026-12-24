use crate::{
    animation::Animator,
    posed::Poses,
    replica::{Replica, Snapshot},
    rig::{MAX_VERTICES, Rig, Source},
    world::{Vertex, VoxelWorld},
};
use glam::Vec3;
use std::collections::{HashMap, HashSet};

#[derive(Default)]
pub struct Scene {
    models: HashMap<String, Rig>,
    poses: Poses,
    peers: HashMap<String, Replica>,
    animators: HashMap<String, Animator>,
}
impl Scene {
    pub fn models(&mut self, sources: Vec<Source>, poses: Vec<serde_json::Value>) {
        self.poses = Poses::import(poses);
        self.models.clear();
        self.animators.clear();
        for source in sources.into_iter().take(16) {
            match Rig::import(source) {
                Ok(rig) => {
                    self.models.insert(rig.source.id.clone(), rig);
                }
                Err(reason) => eprintln!("character model rejected: {reason}"),
            }
        }
    }
    pub fn receive(&mut self, snapshots: Vec<Snapshot>) -> Option<Snapshot> {
        let present: HashSet<_> = snapshots.iter().take(16).map(|s| s.id.clone()).collect();
        self.peers.retain(|id, _| present.contains(id));
        self.animators.retain(|id, _| present.contains(id));
        let mut player = None;
        for snapshot in snapshots.into_iter().take(16) {
            if snapshot.id == "player" {
                player = Some(snapshot);
            } else {
                self.peers
                    .entry(snapshot.id.clone())
                    .or_default()
                    .accept(snapshot);
            }
        }
        player
    }
    /// The part of its present stride that the player made, unless it doesn't walk or run now.
    pub fn stride(&self) -> Option<f32> {
        self.animators.get("player")?.stride()
    }
    /// Everyone in one batch, and how many of the vertices the eye sees. The rest only
    /// throw a shadow.
    pub fn vertices(
        &mut self,
        player: &Replica,
        world: &VoxelWorld,
        show_player: bool,
        dt: f32,
    ) -> (Vec<Vertex>, usize) {
        let mut vertices = Vec::new();
        let mut seen = 0;
        for replica in self.peers.values().chain([player]) {
            let Some(state) = &replica.state else {
                continue;
            };
            let Some(model) = self.models.get(&state.model) else {
                continue;
            };
            let feet = replica.sample(world) - Vec3::Y * state.eye_height;
            let poses = self.animators.entry(state.id.clone()).or_default().sample(
                model,
                &self.poses,
                state,
                dt,
                replica.age(),
            );
            vertices.extend(model.vertices(
                feet,
                state.yaw,
                state.standing_height.unwrap_or(model.source.base_height),
                &poses,
            ));
            if show_player || !std::ptr::eq(replica, player) {
                seen = vertices.len();
            }
        }
        vertices.truncate(MAX_VERTICES);
        let seen = seen.min(vertices.len());
        (vertices, seen)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn scene() -> Scene {
        let model = serde_json::json!({"id": "person", "base_height": 1.8,
            "capabilities": [], "attachments": {}, "bones": [{"name": "body",
            "parent": null, "role": "root", "pivot": [0, 0, 0], "boxes": [
            {"center": [0, 0.9, 0], "size": [0.5, 1.8, 0.3], "color": [9, 9, 9]}]}]});
        let mut scene = Scene::default();
        scene.models(vec![serde_json::from_value(model).unwrap()], vec![]);
        scene
    }

    fn snapshot(id: &str) -> Snapshot {
        serde_json::from_value(serde_json::json!({"id": id, "model": "person",
            "x": 0.5, "y": 1.62, "z": 0.5, "feet": [0.5, 0.0, 0.5], "velocity": [0, 0, 0],
            "radius": 0.28, "height": 1.8, "eye_height": 1.62, "yaw": 0.0, "pitch": 0.0,
            "sequence": 1, "epoch": 0, "unavailable": false}))
        .unwrap()
    }

    #[test]
    fn a_hidden_player_comes_last_and_only_throws_a_shadow() {
        let mut scene = scene();
        let mut player = Replica::default();
        player.accept(
            scene
                .receive(vec![snapshot("player"), snapshot("other")])
                .unwrap(),
        );
        let world = VoxelWorld::default();
        let mut count = |show| {
            let (vertices, seen) = scene.vertices(&player, &world, show, 0.01);
            (vertices.len(), seen)
        };
        assert_eq!(count(true), (72, 72));
        assert_eq!(count(false), (72, 36));
    }
}
