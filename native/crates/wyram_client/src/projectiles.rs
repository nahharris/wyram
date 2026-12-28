//! What creatures shoot and throw. Elixir decides where each one flies, what it meets and whether it
//! snaps; this only draws it between two steps.
use crate::{
    rig::{Cuboid, Rig, cuboid},
    world::{Vertex, VoxelWorld},
};
use glam::{Mat4, Quat, Vec3};
use serde::Deserialize;
use std::collections::HashMap;
#[cfg(not(target_arch = "wasm32"))]
use std::time::Instant;
#[cfg(target_arch = "wasm32")]
use web_time::Instant;

/// How a kind of projectile looks. It points up, with its middle at the origin.
#[derive(Clone, Debug, Deserialize)]
pub struct Kind {
    pub id: String,
    pub boxes: Vec<Cuboid>,
    /// How often it turns over in a second of flight.
    #[serde(default)]
    pub spin: f32,
}
impl Kind {
    /// How far its point is from its middle.
    fn point(&self) -> f32 {
        let ends = self.boxes.iter().map(|b| b.center[1] + b.size[1] * 0.5);
        ends.fold(0., f32::max)
    }
    fn thickness(&self) -> f32 {
        let sides = self.boxes.iter().map(|b| b.size[0].min(b.size[2]));
        sides.fold(0., f32::max)
    }
}

#[derive(Clone, Copy, Debug, Deserialize, PartialEq)]
#[serde(rename_all = "snake_case")]
pub enum State {
    Flying,
    Loose,
    /// Its point is in a block.
    Held,
    /// On the ground.
    Lying,
    /// Its place and direction are as seen from the feet and the front of a body.
    InCreature,
}

/// One of them, as the engine tells about it whenever it changed.
#[derive(Clone, Debug, Deserialize)]
pub struct Told {
    pub id: u64,
    pub kind: String,
    pub state: State,
    pub at: [f32; 3],
    pub way: [f32; 3],
    pub velocity: [f32; 3],
    /// The body that it is stuck in.
    #[serde(default)]
    pub on: Option<String>,
    /// Who shot it, while it flies.
    #[serde(default)]
    pub by: Option<String>,
    #[serde(default)]
    pub broken: bool,
}

struct Shown {
    told: Told,
    since: Instant,
    /// Seconds in its present state, whole or broken.
    age: f32,
    /// From the eyes, where it starts, to the hand that shot it.
    hand: Option<Vec3>,
    turned: f32,
    /// The bone that it is stuck in, and where on it. The last one says whether it is in what is strapped to
    /// the body instead, and gone with that.
    bone: Option<(usize, Mat4, bool)>,
}

/// How deep the point goes into what it hit, in blocks.
const DEEP: f32 = 0.12;
/// How long a shot takes from the hand to its real way, in seconds.
const LEAVES: f32 = 0.12;
/// Only this many vertices are drawn, of the nearest ones first.
pub const MAX_VERTICES: usize = 1024 * 36;
/// Further away they are too small to see, in blocks.
const FAR: f32 = 96.;
/// How long the pieces of a broken one are there, in seconds.
const PIECES: f32 = 2.5;

#[derive(Default)]
pub struct Projectiles {
    pub kinds: HashMap<String, Kind>,
    shown: HashMap<u64, Shown>,
}
impl Projectiles {
    pub fn receive(&mut self, changed: Vec<Told>, gone: &[u64]) {
        for id in gone {
            self.shown.remove(id);
        }
        for told in changed {
            let before = self.shown.remove(&told.id);
            let same = before
                .as_ref()
                .is_some_and(|b| b.told.state == told.state && b.told.broken == told.broken);
            let (age, hand, turned, bone) = match before {
                Some(b) if same => (b.age, b.hand, b.turned, b.bone),
                Some(b) => (0., None, b.turned, None),
                None => (0., None, 0., None),
            };
            let shown = Shown {
                since: Instant::now(),
                age,
                hand,
                turned,
                bone,
                told,
            };
            self.shown.insert(shown.told.id, shown);
        }
    }

    /// Those in the world, not in a body. `hands` says where the hands of creatures are.
    pub fn vertices(
        &mut self,
        to: &mut Vec<Vertex>,
        world: &VoxelWorld,
        eye: Vec3,
        hands: &HashMap<String, Vec3>,
        dt: f32,
    ) {
        let mut near: Vec<_> = self
            .shown
            .values_mut()
            .filter(|shown| shown.told.state != State::InCreature)
            .filter_map(|shown| {
                shown.age += dt;
                let kind = self.kinds.get(&shown.told.kind)?;
                let place = shown.place(kind, world, hands, dt);
                let far = place.w_axis.truncate().distance(eye);
                (far < FAR).then_some((far, kind, place, shown))
            })
            .collect();
        near.sort_by(|a, b| a.0.total_cmp(&b.0));
        let start = to.len();
        for (_, kind, place, shown) in near {
            if to.len() - start + 2 * 36 * kind.boxes.len() > MAX_VERTICES {
                break;
            }
            if shown.told.broken {
                pieces(to, kind, place, shown.age);
            } else {
                whole(to, kind, place);
            }
        }
    }

    /// One of this kind on a string whose middle is here, ready to go ahead of what holds it.
    pub fn nocked(&self, kind: &str, middle: Vec3) -> Vec<(Cuboid, Mat4)> {
        let Some(kind) = self.kinds.get(kind) else {
            return vec![];
        };
        let place = Mat4::from_translation(middle + Vec3::NEG_Z * kind.point())
            * Mat4::from_rotation_x(-std::f32::consts::FRAC_PI_2);
        kind.boxes.iter().map(|b| (b.clone(), place)).collect()
    }

    /// Those in this body and in what is strapped to it. `bones` says where each of its bones
    /// is, and what is strapped on.
    pub fn stuck(
        &mut self,
        to: &mut Vec<Vertex>,
        id: &str,
        model: &Rig,
        bones: &[Mat4],
        (feet, yaw): (Vec3, f32),
        strapped: Option<&(usize, Vec<Cuboid>)>,
    ) {
        for shown in self.shown.values_mut() {
            if shown.told.state != State::InCreature || shown.told.on.as_deref() != Some(id) {
                continue;
            }
            let Some(kind) = self.kinds.get(&shown.told.kind) else {
                continue;
            };
            let (bone, place, outside) = *shown.bone.get_or_insert_with(|| {
                let front = Quat::from_rotation_y(-yaw);
                let at = feet + front * Vec3::from_array(shown.told.at);
                let way = front * Vec3::from_array(shown.told.way).normalize_or(Vec3::NEG_Z);
                let met = strapped.and_then(|(bone, boxes)| {
                    Some((*bone, met(boxes, bones.get(*bone)?, at, way)?))
                });
                let outside = met.is_some();
                let (bone, at) = met.unwrap_or_else(|| nearest(model, bones, at));
                let on = bones.get(bone).copied().unwrap_or(Mat4::IDENTITY);
                (bone, on.inverse() * pointing(at, way, kind), outside)
            });
            if outside && strapped.is_none() {
                continue;
            }
            if let Some(on) = bones.get(bone) {
                whole(to, kind, *on * place);
            }
        }
    }
}

impl Shown {
    /// Where its middle is and how it is turned.
    fn place(
        &mut self,
        kind: &Kind,
        world: &VoxelWorld,
        hands: &HashMap<String, Vec3>,
        dt: f32,
    ) -> Mat4 {
        let told = &self.told;
        let velocity = Vec3::from_array(told.velocity);
        let way = Vec3::from_array(told.way).normalize_or(Vec3::NEG_Z);
        let mut at = Vec3::from_array(told.at);
        let turns = match told.state {
            State::Flying => kind.spin,
            State::Loose => 1.5 * (velocity.length() / 6.).min(1.),
            _ => 0.,
        };
        self.turned += turns * std::f32::consts::TAU * dt;
        if matches!(told.state, State::Flying | State::Loose) {
            // As far as the engine is ahead at most, and never into a block.
            let by = velocity * self.since.elapsed().as_secs_f32().min(0.04);
            at = world.ray(at, by).position;
        }
        let straight = Quat::from_rotation_arc(Vec3::Y, way);
        let across = way.cross(Vec3::Y).normalize_or(Vec3::X);
        let turn = Quat::from_axis_angle(across, -self.turned) * straight;
        match told.state {
            State::Flying => {
                let hand = told.by.as_ref().and_then(|by| hands.get(by));
                if self.hand.is_none() {
                    self.hand = Some(hand.map_or(Vec3::ZERO, |hand| *hand - at));
                }
                let left = (1. - self.age / LEAVES).max(0.);
                let from = self.hand.unwrap_or_default() * left;
                Mat4::from_rotation_translation(turn, at + from)
            }
            State::Loose => Mat4::from_rotation_translation(turn, at),
            State::Lying => {
                // Each one lies on another side.
                let roll = Quat::from_rotation_y(told.id as f32 * 2.4);
                let up = Vec3::Y * kind.thickness() * 0.5;
                Mat4::from_rotation_translation(straight * roll, at + up)
            }
            State::Held | State::InCreature => Mat4::from_rotation_translation(
                straight,
                at + way * (DEEP.min(kind.point()) - kind.point()),
            ),
        }
    }
}

/// Where a shot along `way` that hit the space of a body at `at` goes into one of these boxes first. They
/// are seen from a bone, and can be ahead of that space, but not on the far side of the body.
fn met(boxes: &[Cuboid], bone: &Mat4, at: Vec3, way: Vec3) -> Option<Vec3> {
    const REACH: f32 = 1.5;
    const LONG: f32 = REACH + 0.3;
    let from = at - way * REACH;
    let back = bone.inverse();
    let (start, line) = (
        back.transform_point3(from),
        back.transform_vector3(way * LONG),
    );
    let part = boxes.iter().filter_map(|part| {
        let center = Vec3::from_array(part.center);
        let half = Vec3::from_array(part.size) * 0.5;
        let (a, b) = (
            (center - half - start) / line,
            (center + half - start) / line,
        );
        let (first, last) = (a.min(b).max_element(), a.max(b).min_element());
        (first <= last && (0. ..=1.).contains(&first)).then_some(first)
    });
    let part = part.min_by(f32::total_cmp)?;
    Some(from + way * LONG * part)
}

/// The projectile with its point just inside of what it met.
fn pointing(at: Vec3, way: Vec3, kind: &Kind) -> Mat4 {
    let turn = Quat::from_rotation_arc(Vec3::Y, way);
    Mat4::from_rotation_translation(turn, at + way * (DEEP.min(kind.point()) - kind.point()))
}

/// The bone whose boxes are nearest to a place, and the nearest place in it. The space that a shot meets is a
/// little larger than the body that one sees.
fn nearest(model: &Rig, bones: &[Mat4], at: Vec3) -> (usize, Vec3) {
    let mut best = (f32::INFINITY, 0, at);
    for (index, bone) in model.source.bones.iter().enumerate() {
        let Some(on) = bones.get(index) else { continue };
        let local = on.inverse().transform_point3(at);
        for part in &bone.boxes {
            let (center, half) = (
                Vec3::from_array(part.center),
                Vec3::from_array(part.size) * 0.5,
            );
            let inside = local.clamp(center - half, center + half);
            let place = on.transform_point3(inside);
            let far = place.distance(at);
            if far < best.0 {
                best = (far, index, place);
            }
        }
    }
    (best.1, best.2)
}

fn whole(to: &mut Vec<Vertex>, kind: &Kind, place: Mat4) {
    for part in &kind.boxes {
        cuboid(to, part, place);
    }
}

/// Both halves fall apart, and get small in the end.
fn pieces(to: &mut Vec<Vertex>, kind: &Kind, place: Mat4, age: f32) {
    let apart = (age * 5.).min(1.);
    let size = ((PIECES - age) / 0.4).clamp(0.01, 1.);
    for up in [true, false] {
        let side = if up { 1. } else { -1. };
        let half = Mat4::from_translation(Vec3::new(0.09 * apart, 0.05 * apart, 0.) * side)
            * Mat4::from_rotation_z(-0.7 * apart * side)
            * Mat4::from_scale(Vec3::splat(size));
        for part in &kind.boxes {
            if let Some(part) = half_of(part, up) {
                cuboid(to, &part, place * half);
            }
        }
    }
}

/// The part of a box above the middle of the projectile, or below it.
fn half_of(part: &Cuboid, up: bool) -> Option<Cuboid> {
    let (mut low, mut high) = (
        part.center[1] - part.size[1] * 0.5,
        part.center[1] + part.size[1] * 0.5,
    );
    if up {
        low = low.max(0.);
    } else {
        high = high.min(0.);
    }
    let mut half = part.clone();
    half.center[1] = (low + high) * 0.5;
    half.size[1] = high - low;
    (high > low).then_some(half)
}

#[cfg(test)]
#[path = "projectiles_tests.rs"]
mod tests;
