use crate::paint::{self, Piece};
use crate::{
    animation::Animator,
    camera::View,
    clear::Clearance,
    hits::{self, Label},
    posed::{OwnView, Poses},
    projectiles::{self, Projectiles},
    replica::{Replica, Snapshot},
    rig::{self, Held, Rig, Source},
    rope::{self, Hand, Line},
    world::{Vertex, VoxelWorld},
};
use glam::{Mat4, Quat, Vec3};

mod carried;
#[cfg(test)]
mod clash_tests;
mod spin;
use std::collections::{HashMap, HashSet};

/// How many characters are drawn.
const MOST: usize = 16;
pub const MAX_VERTICES: usize = rig::MAX_VERTICES / MOST * (MOST + 1)
    + MOST * rope::MAX_VERTICES
    // A weapon and a shield.
    + 2 * (MOST + 1) * carried::MAX_WEAPON_VERTICES
    + carried::MAX_VERTICES
    + projectiles::MAX_VERTICES
    // Those in bodies.
    + 16 * 1024;

#[derive(Default)]
pub struct Scene {
    pub left_handed: bool,
    pub selected: Option<u16>,
    pub pieces: HashMap<u16, Piece>,
    pub weapons: HashMap<String, rig::Weapon>,
    pub gadgets: HashMap<String, rig::Gadget>,
    pub projectiles: Projectiles,
    pub aspect: f32,
    /// Fraction of the window width reserved on the selected hand’s side.
    pub hand_inset: f32,
    pub up: Vec3,
    pub bob: [f32; 2],
    /// What the player holds in first person. These vertices are relative to the eye, because places
    /// far from the center of the world are too coarse for something this small. They are visible
    /// but never cast a shadow into the world.
    pub foreground: std::ops::Range<u32>,
    models: HashMap<String, Rig>,
    poses: Poses,
    peers: HashMap<String, Replica>,
    animators: HashMap<String, Animator>,
    ropes: HashMap<String, Line>,
    hands: HashMap<String, carried::Hands>,
    /// How much the arm of each holds a weapon ready between two strikes.
    ready: HashMap<String, f32>,
    shields: HashMap<String, carried::ShieldArm>,
    clearances: HashMap<String, Clearance>,
    /// The arms of the player as its own eyes see them.
    own_arms: carried::OwnArms,
    spin: spin::Spin,
    /// Where the main hand of each was in the last frame.
    palms: HashMap<String, Vec3>,
    /// The boxes of the player as they were drawn last.
    #[cfg(test)]
    pub solids: Vec<(String, Mat4)>,
}
/// The body as the eyes see it that turned with it.
fn turn_back(model: &Rig, pose: &mut rig::Pose, spin: f32) {
    if let Some(root) = model.role("root") {
        pose.bones[root].rotation = Quat::from_rotation_y(-spin) * pose[root].rotation;
    }
}
impl Scene {
    pub fn models(&mut self, sources: Vec<Source>, poses: Vec<serde_json::Value>) {
        self.poses = Poses::import(poses);
        self.models.clear();
        self.animators.clear();
        self.ropes.clear();
        self.hands.clear();
        self.ready.clear();
        self.shields.clear();
        self.clearances.clear();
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
        let present: HashSet<_> = snapshots.iter().take(MOST).map(|s| s.id.clone()).collect();
        self.peers.retain(|id, _| present.contains(id));
        self.animators.retain(|id, _| present.contains(id));
        self.ropes.retain(|id, _| present.contains(id));
        self.hands.retain(|id, _| present.contains(id));
        self.ready.retain(|id, _| present.contains(id));
        self.shields.retain(|id, _| present.contains(id));
        self.clearances.retain(|id, _| present.contains(id));
        self.palms.retain(|id, _| present.contains(id));
        let mut player = None;
        for snapshot in snapshots.into_iter().take(MOST) {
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
    /// Whether a line from the eyes meets somebody else.
    pub fn meets(&self, eye: Vec3, way: Vec3) -> bool {
        self.peers.values().any(|replica| {
            replica.state.as_ref().is_some_and(|state| {
                let feet = Vec3::from_array(state.feet);
                let side = Vec3::new(state.radius, 0., state.radius);
                crosses(eye, way, feet - side, feet + side + Vec3::Y * state.height)
            })
        })
    }
    /// The hits that the others show, with the eye, where it looks and what is up there.
    pub fn hits(&self, world: &VoxelWorld, view: [Vec3; 3], field_of_view: f32) -> Vec<Label> {
        let labels = self.peers.values().filter_map(|replica| {
            let state = replica.state.as_ref()?;
            let feet = replica.sample(world) - Vec3::Y * state.eye_height;
            hits::label(state, feet, view, field_of_view)
        });
        labels.collect()
    }
    /// How far the view of the player turns with its body in a strike that goes once around, in radians to
    /// the left. Only the picture turns. Where the player aims stays the same. It doesn't turn unless `on`.
    pub fn spin(&mut self, player: &Replica, on: bool, dt: f32) -> f32 {
        let shown = player.state.as_ref().filter(|_| on).and_then(|state| {
            let pose = state.pose.as_ref().filter(|_| !state.unavailable)?;
            let motion = self.poses.get(&pose.id)?;
            let time = pose.elapsed + player.age().clamp(0., 0.04);
            let part = motion.part(f64::from(time), pose.seconds, 0.);
            Some((pose.id.as_str(), pose.elapsed, motion.spin(part)?))
        });
        self.spin.follow(shown, dt)
    }
    /// The part of its present stride that the player made, unless it doesn't walk or run now.
    pub fn stride(&self) -> Option<f32> {
        self.animators.get("player")?.stride()
    }
    /// Everyone with their ropes in one batch, and how many of the vertices the eye sees. The rest
    /// only throw a shadow.
    pub fn vertices(
        &mut self,
        player: &Replica,
        world: &VoxelWorld,
        view: &View,
        field_of_view: f32,
        dt: f32,
    ) -> (Vec<Vertex>, usize) {
        let mut vertices = Vec::new();
        let mut seen = 0;
        self.foreground = 0..0;
        self.projectiles
            .vertices(&mut vertices, world, view.position, &self.palms, dt);
        for replica in self.peers.values().chain([player]) {
            let Some(state) = &replica.state else {
                continue;
            };
            let Some(model) = self.models.get(&state.model) else {
                continue;
            };
            let feet = replica.sample(world) - Vec3::Y * state.eye_height;
            let animator = self.animators.entry(state.id.clone()).or_default();
            let height = state.standing_height.unwrap_or(model.source.base_height);
            let local = std::ptr::eq(replica, player);
            let left = local && self.left_handed;
            let weapon = state.weapon.as_ref().and_then(|id| self.weapons.get(id));
            let piece = self
                .selected
                .filter(|_| local && weapon.is_none())
                .and_then(|id| self.pieces.get(&id));
            let motion = state
                .pose
                .as_ref()
                .and_then(|pose| self.poses.get(&pose.id));
            let own = motion.and_then(|motion| motion.own_view.as_ref());
            // A strike with the arm that carries something.
            let arm = if left { "left_arm" } else { "right_arm" };
            let busy = own.is_some_and(|own| own.parts.iter().any(|part| part == arm));
            let using_rope = state.pose.is_some()
                && matches!(
                    rope::Rope::of(state),
                    Some(rope::Rope::Flying { .. } | rope::Rope::Attached { .. })
                );
            // A rope hangs from the main hand, or from the other one next to a weapon.
            let roped_left = left != weapon.is_some();
            animator.mirrored = using_rope && roped_left && own.is_none();
            let mut poses = animator.sample(model, &self.poses, state, dt, replica.age());
            let draw = state.draw();
            let away = draw.is_some_and(|draw| draw.away);
            let second = weapon.and_then(|weapon| weapon.second_grip);
            let carried = weapon.and_then(|weapon| weapon.carried);
            let carried = carried.unwrap_or(carried::CARRIED);
            // While it draws, the other hand is at the string, even on a rope.
            let string = weapon.and_then(|weapon| weapon.string);
            let part = draw.map_or(0., |draw| draw.part);
            let pulls = string.is_some() && draw.is_some_and(|draw| draw.pulls);
            let mut moving = vec![];
            if let Some(string) = string {
                moving.extend(string.halves(part));
                let shot = weapon.and_then(|weapon| weapon.projectile.as_ref());
                if let Some(shot) = shot.filter(|_| pulls && second.is_none() || part >= 1.) {
                    moving.extend(self.projectiles.nocked(shot, string.middle(part)));
                }
            }
            let shield = state.worn.iter().flatten().find_map(|id| {
                let gadget = self.gadgets.get(id)?;
                (gadget.place == Some(rig::Place::Arm)).then_some(&gadget.boxes[..])
            });
            // Nobody has an arm for a shield next to a weapon for both. It is on the back then.
            let on_back = second.is_some() || string.is_some();
            let back = shield.map(|_| {
                let shields = self.shields.entry(state.id.clone());
                let arm = shields.or_insert_with(|| carried::ShieldArm::new(on_back));
                arm.stow(on_back, dt)
            });
            let mut held = Held {
                strapped: shield.unwrap_or_default(),
                back: back.unwrap_or_default(),
                moving,
                boxes: weapon
                    .filter(|_| !away)
                    .map_or(&[], |weapon| &weapon.boxes[..]),
                left,
                // The view stays where it is when the string is let go. Eyes near the ground are below the
                // arms of any pose.
                both: string.is_some() && busy
                    || second.is_some() && !using_rope
                    || state.posture == "prone",
                beside: string.is_some() && second.is_none() && busy,
            };
            let idle =
                !busy && !state.unavailable && state.action.is_none() && state.posture != "prone";
            if second.is_none() && string.is_none() {
                self.hands.remove(&state.id);
            }
            let holds_ready = second.is_none()
                && (piece.is_some() || weapon.is_some())
                && !busy
                && !using_rope
                && state.grounded
                && !state.unavailable
                && state.action.is_none()
                && state.posture != "prone";
            if second.is_none() && weapon.is_some() {
                let first = f32::from(holds_ready);
                let ready = self.ready.entry(state.id.clone()).or_insert(first);
                *ready = carried::readier(*ready, holds_ready, dt);
                carried::ready(model, &mut poses, left, *ready);
            } else {
                self.ready.remove(&state.id);
                if holds_ready {
                    carried::pose(model, &mut poses, left);
                }
            }
            let other = if left { "right_arm" } else { "left_arm" };
            if shield.is_some() {
                let free = !on_back
                    && !motion.is_some_and(|motion| motion.moves(other))
                    && !(using_rope && roped_left != left)
                    && !state.unavailable
                    && state.action.is_none()
                    && state.posture != "prone";
                let arm = self.shields.entry(state.id.clone()).or_default();
                arm.pose(model, &mut poses, !left, free, dt);
            } else {
                self.shields.remove(&state.id);
            }
            let middle = string.map(|string| string.middle(part));
            let mut holds = None;
            if let Some(grip) = middle
                .filter(|_| pulls)
                .or(second.map(Vec3::from_array))
                .or(middle)
            {
                let using = match (using_rope, busy) {
                    _ if pulls => carried::Use::Strike,
                    _ if second.is_none() && !busy => carried::Use::Across,
                    _ if second.is_none() => carried::Use::Free,
                    (false, true) => carried::Use::Strike,
                    (false, false) if idle => carried::Use::Carry,
                    _ => carried::Use::Free,
                };
                let hands = self.hands.entry(state.id.clone()).or_default();
                hands.pose(model, &mut poses, (left, grip, carried), using, dt);
                holds = Some((grip, hands.holding()));
            }
            if let Some(arm) = self.shields.get_mut(&state.id) {
                arm.leave(model, &mut poses, !left, on_back, dt);
            }
            // The player sees its own arms where the pose has them.
            let clearance = self.clearances.entry(state.id.clone()).or_default();
            let free = clearance.apply(model, &poses, &held, holds, dt);
            #[cfg(test)]
            if local {
                self.solids = model.solids(&free, &held);
            }
            let (mut body, hands, bones) = model.drawn(feet, animator.yaw(), height, &free, &held);
            let strapped = model.strapped(&held);
            let place = (feet, state.heading());
            self.projectiles.stuck(
                &mut body,
                &state.id,
                model,
                &bones,
                place,
                strapped.as_ref(),
            );
            let hidden = !view.show_player && local;
            let palm = if hidden {
                beside(view, left)
            } else {
                hands[usize::from(!left)]
            };
            self.palms.insert(state.id.clone(), palm);
            let start = vertices.len();
            // It would hide a strike from its own player on that side.
            let side = if left { "left" } else { "right" };
            let covers = own.is_some_and(|own| own.parts.iter().any(|part| part.starts_with(side)));
            if hidden {
                let right = view.direction.cross(self.up).normalize_or(Vec3::X);
                let up = right.cross(view.direction);
                let eyes = Mat4::from_cols(
                    right.extend(0.),
                    up.extend(0.),
                    (-view.direction).extend(0.),
                    Vec3::ZERO.extend(1.),
                );
                let sizes = [height, state.eye_height];
                let sway = Vec3::new(self.bob[1], -self.bob[0], 0.) * 0.3 * height;
                let swayed = eyes * Mat4::from_translation(sway);
                // Its player sees a shield on the arm at once, and none on the back.
                held.back = f32::from(on_back);
                let shield = shield.filter(|_| !on_back);
                // The arm with a shield is always there too, and goes its own way.
                let shows = own.and_then(|own| {
                    let there = own.parts.iter().any(|part| part == other);
                    there.then_some(own.raise)
                });
                // The view turned as far as the body did.
                turn_back(model, &mut poses, self.spin.angle());
                let both = second.filter(|_| !using_rope).map(Vec3::from_array);
                let arm = self.shields.get_mut(&state.id);
                if let Some(arm) = arm.filter(|_| shield.is_some()) {
                    let (view, pose) = arm.own(model, &poses, !left, shows, dt);
                    vertices.extend(model.own(&view, swayed, sizes, &pose, Some(&held)));
                }
                if let Some(own) = own {
                    let shielded = shield.is_some();
                    let parts = own.parts.iter().filter(|part| !shielded || *part != other);
                    let mut own = OwnView {
                        parts: parts.cloned().collect(),
                        raise: own.raise,
                    };
                    let mut pose = poses.clone();
                    if weapon.is_some() && covers {
                        let shown = state.pose.as_ref().map(|pose| pose.id.as_str());
                        // Nothing has to be there at once while a strike only winds up.
                        let winds_up = state.pose.as_ref().is_some_and(|pose| pose.part.is_some());
                        let blend = motion.map_or(0., |motion| motion.blend);
                        let blend = if winds_up { 0.2 } else { blend };
                        let arms = &mut self.own_arms;
                        if arms.rises(shown) && both.is_none() && string.is_none() {
                            // The body comes from where only others see its arms.
                            pose = animator.aim().clone();
                            turn_back(model, &mut pose, self.spin.angle());
                        }
                        arms.follow((shown, blend), &mut own.raise, &mut pose, dt);
                        if let Some(grip) = both {
                            model.grasp(&mut pose, left, grip, 1.);
                        }
                    }
                    vertices.extend(model.own(&own, eyes, sizes, &pose, Some(&held)));
                }
                // The arm that holds a weapon is always there.
                if weapon.is_some() && !covers {
                    let (mut rest, mut pose) = match both {
                        Some(grip) => carried::rest_of_both(model, left, (grip, carried)),
                        None => {
                            let bone = model.role(&format!("{side}_hand"));
                            let hand = bone.map(|bone| poses[bone].rotation);
                            let hand = hand.filter(|_| string.is_some() && second.is_none());
                            carried::rest(model, left, hand.unwrap_or_default())
                        }
                    };
                    let arms = &mut self.own_arms;
                    arms.follow((None, 0.), &mut rest.raise, &mut pose, dt);
                    if let Some(grip) = both {
                        model.grasp(&mut pose, left, grip, 1.);
                    }
                    vertices.extend(model.own(&rest, swayed, sizes, &pose, Some(&held)));
                } else if weapon.is_none() {
                    self.own_arms = carried::OwnArms::default();
                }
            }
            if let Some(piece) = piece.filter(|_| !(hidden && covers)) {
                let transform = if hidden {
                    carried::first(self, view, field_of_view, piece.height)
                } else {
                    let size = height * 0.21;
                    Mat4::from_translation(hands[usize::from(!left)])
                        * Mat4::from_rotation_y(-animator.yaw())
                        * Mat4::from_scale(Vec3::splat(size))
                        * Mat4::from_translation(Vec3::new(
                            if left { -0.39 } else { 0.39 },
                            0.43,
                            -0.14,
                        ))
                        * Mat4::from_rotation_y(if left { -0.5 } else { 0.5 })
                };
                carried::draw(&mut vertices, piece, transform, hidden);
            }
            if hidden {
                self.foreground = start as u32..vertices.len() as u32;
            }
            let hand = Hand {
                place: if hidden {
                    below(view, field_of_view, roped_left)
                } else if pulls {
                    // Both hands are busy, and the rope is tied to the belt.
                    feet + Vec3::Y * height * 0.4
                } else {
                    hands[usize::from(!roped_left)]
                },
                eyes: hidden.then_some([view.position, view.direction]),
            };
            let rope = self.ropes.entry(state.id.clone()).or_default();
            rope.draw(&mut vertices, state, world, hand, [replica.age(), dt]);
            if hidden {
                seen = vertices.len();
            }
            vertices.extend(body);
            if !hidden {
                seen = vertices.len();
            }
        }
        vertices.truncate(MAX_VERTICES);
        let drawn = vertices.len() as u32;
        self.foreground = self.foreground.start.min(drawn)..self.foreground.end.min(drawn);
        let seen = seen.min(vertices.len());
        (vertices, seen)
    }
}

/// Whether a line goes through a box.
fn crosses(from: Vec3, way: Vec3, low: Vec3, high: Vec3) -> bool {
    let (mut first, mut last) = (0f32, 1f32);
    for axis in 0..3 {
        if way[axis].abs() < 1e-6 {
            if from[axis] < low[axis] || from[axis] > high[axis] {
                return false;
            }
            continue;
        }
        let ends = [low[axis], high[axis]].map(|end| (end - from[axis]) / way[axis]);
        first = first.max(ends[0].min(ends[1]));
        last = last.min(ends[0].max(ends[1]));
    }
    first <= last
}

/// About where the player sees the own main hand.
fn beside(view: &View, left: bool) -> Vec3 {
    let right = view.direction.cross(Vec3::Y).normalize_or(Vec3::X);
    let up = right.cross(view.direction);
    view.position + view.direction * 0.5 + right * if left { -0.3 } else { 0.3 } - up * 0.12
}

/// Where the rope of a player without a body starts: ahead on the chosen side, just below the view.
fn below(view: &View, field_of_view: f32, left: bool) -> Vec3 {
    const AHEAD: f32 = 0.4;
    let edge = (field_of_view.to_radians() * 0.5).tan() * AHEAD;
    let right = view.direction.cross(Vec3::Y).normalize_or(Vec3::X);
    let up = right.cross(view.direction);
    view.position + view.direction * AHEAD + right * (if left { -0.8 } else { 0.8 } * edge)
        - up * (1.1 * edge)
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
            let view = View {
                position: Vec3::Y,
                direction: Vec3::NEG_Z,
                show_player: show,
            };
            let (vertices, seen) = scene.vertices(&player, &world, &view, 70., 0.01);
            (vertices.len(), seen)
        };
        assert_eq!(count(true), (72, 72));
        assert_eq!(count(false), (72, 36));
    }
}
