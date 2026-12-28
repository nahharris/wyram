//! Keeps hands out of the head and the chest, and what they hold out of the head. Each pose can be right
//! and a change between two of them still lead a hand through the face, and a head that looks down comes to
//! the hands by itself. So this looks at the body as it is about to be drawn, whichever poses led there.
use crate::rig::{Cuboid, Held, Pose, Rig};
use glam::{Mat4, Quat, Vec3};

/// How far something moves out of the way at most, as a part of the height of the body.
const MOST: f32 = 0.3;
/// The same for the head, where the arms can't go any further.
const NOD: f32 = 0.09;
/// How deep a hand may lie on the chest.
const TOUCH: f32 = 0.045;
const TRIES: usize = 4;

/// A box as three halves of its edges, around its middle.
#[derive(Clone, Copy)]
struct Solid {
    middle: Vec3,
    halves: [Vec3; 3],
}
impl Solid {
    fn new(part: &Cuboid, place: &Mat4) -> Self {
        let half = Vec3::from_array(part.size) * 0.5;
        Self {
            middle: place.transform_point3(Vec3::from_array(part.center)),
            halves: [Vec3::X * half.x, Vec3::Y * half.y, Vec3::Z * half.z]
                .map(|half| place.transform_vector3(half)),
        }
    }
    fn reach(&self, axis: Vec3) -> f32 {
        self.halves.iter().map(|half| half.dot(axis).abs()).sum()
    }
    /// The place on the longest line through its middle that is closest to this one.
    fn closest(&self, to: Vec3) -> Vec3 {
        let long = |a: &Vec3, b: &Vec3| a.length_squared().total_cmp(&b.length_squared());
        let line = self.halves.into_iter().max_by(long).unwrap();
        let along = (to - self.middle).dot(line) / line.length_squared().max(1e-9);
        self.middle + line * along.clamp(-1., 1.)
    }
    /// The move that takes `other` out of this box, straight away from its middle. It goes to nothing
    /// evenly where the two only touch, so nothing snaps.
    /// Out of a `chest` it goes away from the middle of the back instead, so to the front or a side.
    fn parting(&self, other: &Self, chest: bool) -> Vec3 {
        let mut way = other.closest(self.middle) - self.middle;
        if chest {
            way = (way - self.halves[2]).reject_from(self.halves[1]);
        }
        let way = way.normalize_or(-self.halves[2].normalize_or(Vec3::Z));
        let between = other.middle - self.middle;
        let crossed = |a: Vec3| other.halves.map(|b| a.cross(b));
        let axes = self.halves.into_iter().chain(other.halves);
        let axes = axes.chain(self.halves.into_iter().flat_map(crossed));
        let mut least = f32::INFINITY;
        for axis in axes.filter_map(|axis| axis.try_normalize()) {
            let axis = axis * way.dot(axis).signum();
            let missing = self.reach(axis) + other.reach(axis) - between.dot(axis);
            if missing <= 0. || self.reach(axis) + other.reach(axis) <= between.dot(axis).abs() {
                return Vec3::ZERO;
            }
            least = least.min(missing / way.dot(axis).max(1e-3));
        }
        way * least
    }
}
fn longer(a: Vec3, b: Vec3) -> Vec3 {
    if b.length_squared() > a.length_squared() {
        b
    } else {
        a
    }
}

/// How the joints of a body are turned and moved away from its pose. It follows what is needed within a
/// moment, so a hand that a fast change leads through the head goes around it instead of jumping past.
#[derive(Default)]
pub struct Clearance {
    moved: Vec<(Quat, Vec3)>,
}
impl Clearance {
    /// Seconds after which about a third of the way is left.
    const EASE: f32 = 0.03;

    pub fn apply(
        &mut self,
        rig: &Rig,
        pose: &Pose,
        held: &Held,
        second: Option<(Vec3, f32)>,
        dt: f32,
    ) -> Pose {
        let mut free = pose.clone();
        rig.clear(&mut free, held, second);
        let to = between(pose, &free);
        if self.moved.len() != to.len() {
            self.moved = to;
        } else {
            let part = 1. - (-dt / Self::EASE).exp();
            for ((turn, shift), to) in self.moved.iter_mut().zip(to) {
                *turn = turn.slerp(to.0, part).normalize();
                *shift = shift.lerp(to.1, part);
            }
        }
        let bones = free.bones.iter_mut().zip(&pose.bones);
        for ((free, wanted), (turn, shift)) in bones.zip(&self.moved) {
            free.rotation = (wanted.rotation * *turn).normalize();
            free.offset = wanted.offset + *shift;
        }
        // The other hand never leaves what both hold, and it lets go from where it was drawn.
        if let Some((at, amount)) = second.filter(|(_, amount)| *amount >= 1.) {
            rig.grasp(&mut free, held.left, at, amount);
            self.moved = between(pose, &free);
        }
        free
    }
}
/// What turns and moves each joint of one pose to that of another.
fn between(from: &Pose, to: &Pose) -> Vec<(Quat, Vec3)> {
    let joints = from.bones.iter().zip(&to.bones);
    joints
        .map(|(from, to)| {
            let turn = from.rotation.inverse() * to.rotation;
            (turn, to.offset - from.offset)
        })
        .collect()
}

/// The biggest box of a part of the body, drawn in by this much on each side.
fn trunk(rig: &Rig, role: &str, touch: f32) -> Option<(usize, Cuboid)> {
    let bone = rig.role(role)?;
    let size = |part: &&Cuboid| part.size.iter().product::<f32>();
    let boxes = rig.source.bones[bone].boxes.iter();
    let part = boxes.max_by(|a, b| size(a).total_cmp(&size(b)))?;
    let size = part.size.map(|size| (size - 2. * touch).max(0.01));
    Some((bone, Cuboid { size, ..*part }))
}

impl Rig {
    /// Moves the hands out of the head. `second` is where the other hand holds the same thing, and how much
    /// it does. The hands keep how they are turned, so what they hold keeps its aim.
    pub fn clear(&self, pose: &mut Pose, held: &Held, second: Option<(Vec3, f32)>) {
        let Some((head, skull)) = trunk(self, "head", 0.) else {
            return;
        };
        let chest = trunk(self, "torso", self.source.base_height * TOUCH);
        let most = self.source.base_height * MOST;
        let mut left_over = Vec3::ZERO;
        for tried in 0..=TRIES {
            let transforms = self.transforms(pose);
            let skull = Solid::new(&skull, &transforms[head]);
            let chest = chest
                .as_ref()
                .map(|(bone, part)| Solid::new(part, &transforms[*bone]));
            let [main, other] = [held.left, !held.left].map(|left| {
                let side = if left { "left" } else { "right" };
                let lower = self.role(&format!("{side}_lower_arm"));
                lower.map_or(Vec3::ZERO, |bone| {
                    let boxes = self.source.bones[bone].boxes.iter();
                    boxes
                        .map(|part| {
                            let part = Solid::new(part, &transforms[bone]);
                            let chest =
                                chest.map_or(Vec3::ZERO, |chest| chest.parting(&part, true));
                            longer(skull.parting(&part, false), chest)
                        })
                        .fold(Vec3::ZERO, longer)
                })
            });
            let weapon = self
                .grip(&transforms, held.left)
                .map_or(Vec3::ZERO, |grip| {
                    let boxes = held.boxes.iter();
                    boxes
                        .map(|part| skull.parting(&Solid::new(part, &grip), false))
                        .fold(Vec3::ZERO, longer)
                });
            let main = longer(main, weapon);
            left_over = longer(main, other);
            if left_over == Vec3::ZERO {
                return;
            }
            if tried == TRIES {
                break;
            }
            match second {
                // Both hands go together.
                Some((at, amount)) if amount >= 1. => {
                    self.shift(pose, held.left, left_over.clamp_length_max(most));
                    self.grasp(pose, held.left, at, amount);
                }
                _ => {
                    self.shift(pose, held.left, main.clamp_length_max(most));
                    self.shift(pose, !held.left, other.clamp_length_max(most));
                }
            }
        }
        let transforms = self.transforms(pose);
        let neck = self
            .parent(head)
            .map_or(Quat::IDENTITY, |at| turned(&transforms[at]));
        let away = left_over.clamp_length_max(self.source.base_height * NOD);
        pose.bones[head].offset -= neck.inverse() * away;
    }
    /// Moves a hand by this much, as far as its arm reaches, and turns the elbow the same way.
    fn shift(&self, pose: &mut Pose, left: bool, by: Vec3) {
        if by == Vec3::ZERO {
            return;
        }
        let side = if left { "left" } else { "right" };
        let arm = self.role(&format!("{side}_arm"));
        let (Some(arm), Some(hand)) = (arm, self.hand_bone(left)) else {
            return;
        };
        let Some((lower, elbow)) = self.below(arm, &format!("{side}_lower_arm")) else {
            return;
        };
        let transforms = self.transforms(pose);
        let place = |bone: usize| transforms[bone].transform_point3(Vec3::ZERO);
        let (from, bend) = (place(arm), place(lower));
        let palm = transforms[hand].transform_point3(self.palm(hand));
        let (upper, fore) = (elbow.length(), (palm - bend).length());
        let to = palm + by - from;
        let way = to.normalize_or(Vec3::NEG_Z);
        let far = to.length();
        let far = far.clamp((upper - fore).abs() + 0.001, (upper + fore) * 0.999);
        // An arm that is almost straight says little about its elbow.
        let body = self
            .parent(arm)
            .map_or(Quat::IDENTITY, |at| turned(&transforms[at]));
        let usual = body * Vec3::new(self.origin(arm).x.signum(), -0.9, 0.3);
        let pole = (bend + by - from) / upper + usual * 0.02;
        let pole = pole.reject_from(way).normalize_or(Vec3::NEG_Y);
        let along = (upper * upper + far * far - fore * fore) / (2. * far);
        let aside = (upper * upper - along * along).max(0.).sqrt();
        let new = way * along + pole * aside;
        // The smallest turn of each part, so that no sleeve twists.
        let swing = |old: Vec3, new: Vec3| {
            Quat::from_rotation_arc(old.normalize_or(Vec3::Y), new.normalize_or(Vec3::Y))
        };
        let above = turned(&transforms[lower]);
        let first = swing(bend - from, new) * turned(&transforms[arm]);
        let second = swing(palm - bend, way * far - new) * above;
        let grip = turned(&transforms[hand]);
        pose.bones[arm].rotation = (body.inverse() * first).normalize();
        pose.bones[lower].rotation = (first.inverse() * second).normalize();
        if hand != lower {
            pose.bones[hand].rotation = (second.inverse() * grip).normalize();
        }
    }
}
fn turned(transform: &Mat4) -> Quat {
    transform.to_scale_rotation_translation().1
}
