use crate::paint::Paint;
use crate::posed::OwnView;
use crate::world::Vertex;
use glam::{Mat4, Quat, Vec3};
use serde::Deserialize;
use std::collections::HashMap;

pub const MAX_VERTICES: usize = 16 * 64 * 36;
/// The models and poses of a game, as its plugins define them.
#[cfg(any(test, diagnostics))]
#[derive(Deserialize)]
pub struct Catalog {
    pub models: Vec<Source>,
    pub poses: Vec<serde_json::Value>,
    #[cfg(test)]
    #[serde(default)]
    pub weapons: Vec<Weapon>,
}
#[derive(Clone, Debug, Deserialize)]
pub struct Source {
    pub id: String,
    pub base_height: f32,
    pub bones: Vec<Bone>,
    pub attachments: HashMap<String, String>,
    pub capabilities: Vec<String>,
}
#[derive(Clone, Debug, Deserialize)]
pub struct Bone {
    pub name: String,
    pub parent: Option<String>,
    pub role: String,
    pub pivot: [f32; 3],
    pub boxes: Vec<Cuboid>,
}
#[derive(Clone, Debug, Deserialize)]
pub struct Cuboid {
    pub center: [f32; 3],
    pub size: [f32; 3],
    pub color: [u8; 3],
}
/// Something that a character holds. The hand is at the origin, and it points up.
#[derive(Debug, Deserialize)]
pub struct Weapon {
    pub id: String,
    pub boxes: Vec<Cuboid>,
    /// Where the other hand holds it, if it takes both.
    #[serde(default)]
    pub second_grip: Option<[f32; 3]>,
    #[serde(default)]
    pub string: Option<Bowstring>,
    #[serde(default)]
    pub carried: Option<Carried>,
    /// What it shoots.
    #[serde(default)]
    pub projectile: Option<String>,
}
/// Something that a character wears in a gadget slot.
#[derive(Debug, Deserialize)]
pub struct Gadget {
    pub id: String,
    pub boxes: Vec<Cuboid>,
    #[serde(default)]
    pub place: Option<Place>,
}
/// Where others see a gadget on a body.
#[derive(Clone, Copy, Debug, Deserialize, PartialEq)]
#[serde(rename_all = "snake_case")]
pub enum Place {
    /// On the lower arm without the weapon. Its boxes have their origin at the middle of that arm, X out of
    /// its outer side and Y towards the elbow.
    Arm,
}
/// How a weapon for both hands is held between two attacks: angles of the main arm, its lower arm and its
/// hand, and how far the eyes of its player see it raised.
#[derive(Clone, Copy, Debug, Deserialize)]
pub struct Carried {
    pub arm: [[f32; 3]; 3],
    pub raise: f32,
}
/// The string of a bow: where it is tied, where its middle is at rest and where at a full draw.
#[derive(Clone, Copy, Debug, Deserialize)]
pub struct Bowstring {
    pub ends: [[f32; 3]; 2],
    pub rest: [f32; 3],
    pub drawn: [f32; 3],
    pub color: [u8; 3],
}
impl Bowstring {
    /// Where its middle is with this much of a full draw.
    pub fn middle(&self, part: f32) -> Vec3 {
        Vec3::from_array(self.rest).lerp(Vec3::from_array(self.drawn), part.clamp(0., 1.))
    }
    /// Its two halves, as boxes with their places on the weapon.
    pub fn halves(&self, part: f32) -> [(Cuboid, Mat4); 2] {
        const THICK: f32 = 0.011;
        let middle = self.middle(part);
        self.ends.map(|end| {
            let way = Vec3::from_array(end) - middle;
            let half = Cuboid {
                center: [0.; 3],
                size: [THICK, way.length() + THICK, THICK],
                color: self.color,
            };
            let turn = Quat::from_rotation_arc(Vec3::Y, way.normalize_or(Vec3::Y));
            (
                half,
                Mat4::from_rotation_translation(turn, middle + way * 0.5),
            )
        })
    }
}
/// What is in one hand, the left one or the right one, and on the other arm.
#[derive(Default)]
pub struct Held<'a> {
    pub boxes: &'a [Cuboid],
    /// Boxes of it that move, with their places: a string and what lies on it.
    pub moving: Vec<(Cuboid, Mat4)>,
    pub left: bool,
    /// The other hand holds it too.
    pub both: bool,
    /// Its own player aims past it, so it stays at its side of the aim.
    pub beside: bool,
    /// Strapped to the lower arm of the other side.
    pub strapped: &'a [Cuboid],
    /// How far that is on its way from the arm to the back: 0 is on the arm, and 1 on the back.
    pub back: f32,
}
#[derive(Clone, Copy)]
pub struct BonePose {
    pub rotation: Quat,
    pub offset: Vec3,
}
impl Default for BonePose {
    fn default() -> Self {
        Self {
            rotation: Quat::IDENTITY,
            offset: Vec3::ZERO,
        }
    }
}
/// Where a body is held, as parts of a whole. What is left floats in the middle of its space.
#[derive(Clone, Copy)]
pub struct Hold {
    /// The lowest part is on the ground.
    pub ground: f32,
    /// The feet also stay where they stand at rest.
    pub feet: f32,
    /// The highest part is at the top of the space the character fills.
    pub ceiling: f32,
}
impl Hold {
    const fn new(ground: f32, feet: f32, ceiling: f32) -> Self {
        Self {
            ground,
            feet,
            ceiling,
        }
    }
    pub const GROUND: Self = Self::new(1., 0., 0.);
    pub const FEET: Self = Self::new(1., 1., 0.);
    pub const CEILING: Self = Self::new(0., 0., 1.);
    pub const NOTHING: Self = Self::new(0., 0., 0.);
    fn lerp(self, to: Self, part: f32) -> Self {
        let mix = |a: f32, b: f32| a + (b - a) * part;
        Self::new(
            mix(self.ground, to.ground),
            mix(self.feet, to.feet),
            mix(self.ceiling, to.ceiling),
        )
    }
}
/// How every bone of a rig turns, and where the body is held.
#[derive(Clone)]
pub struct Pose {
    pub bones: Vec<BonePose>,
    /// How far the lowest part is above the ground.
    pub lift: f32,
    pub hold: Hold,
    /// How much taller than the standing body its space is, in units of the model.
    pub room: f32,
}
impl Default for Pose {
    fn default() -> Self {
        Self {
            bones: Vec::new(),
            lift: 0.,
            hold: Hold::GROUND,
            room: 0.,
        }
    }
}
impl Pose {
    pub fn resting(rig: &Rig) -> Self {
        Self {
            bones: vec![BonePose::default(); rig.source.bones.len()],
            ..Self::default()
        }
    }
    /// A pose from turns as seen from the feet, not from the parent, so it does not matter which
    /// bone carries which. A bone without a turn follows its parent. Also gives all turns.
    pub fn turned(rig: &Rig, bones: &[Option<Quat>]) -> (Self, Vec<Quat>) {
        let mut pose = Self::resting(rig);
        let mut turns: Vec<Quat> = Vec::with_capacity(bones.len());
        for (at, turn) in bones.iter().enumerate() {
            let parent = rig
                .parent(at)
                .map_or(Quat::IDENTITY, |parent| turns[parent]);
            let turn = turn.unwrap_or(parent);
            pose.bones[at].rotation = (parent.inverse() * turn).normalize();
            turns.push(turn);
        }
        (pose, turns)
    }
    /// Everything but the bones, part of the way to another pose.
    pub fn move_toward(&mut self, to: &Self, part: f32) {
        self.lift += (to.lift - self.lift) * part;
        self.room += (to.room - self.room) * part;
        self.hold = self.hold.lerp(to.hold, part);
    }
}
impl std::ops::Deref for Pose {
    type Target = [BonePose];
    fn deref(&self) -> &[BonePose] {
        &self.bones
    }
}
pub struct Rig {
    pub source: Source,
    origins: Vec<Vec3>,
    parents: Vec<Option<usize>>,
    roles: HashMap<String, usize>,
}
impl Rig {
    pub fn import(source: Source) -> Result<Self, &'static str> {
        if !label(&source.id)
            || !source.base_height.is_finite()
            || !(0.1..=8.0).contains(&source.base_height)
            || source.bones.is_empty()
            || source.bones.len() > 32
            || source.capabilities.len() > 16
            || !source.capabilities.iter().all(|name| label(name))
        {
            return Err("invalid rig header");
        }
        let mut names = HashMap::new();
        let mut origins: Vec<Vec3> = Vec::new();
        let mut parents = Vec::new();
        let mut roles = HashMap::new();
        let mut parts = 0;
        for (index, bone) in source.bones.iter().enumerate() {
            if !label(&bone.name)
                || names.contains_key(&bone.name)
                || !vector(bone.pivot)
                || bone.boxes.len() > 8
            {
                return Err("invalid rig bone");
            }
            let parent = match &bone.parent {
                None if index == 0 => None,
                Some(name) => Some(*names.get(name).ok_or("parent must precede child")?),
                _ => return Err("rig requires exactly one root"),
            };
            if !bone.role.is_empty()
                && (!label(&bone.role) || roles.insert(bone.role.clone(), index).is_some())
            {
                return Err("duplicate or invalid role");
            }
            let origin = parent.map_or(Vec3::ZERO, |at| origins[at]) + Vec3::from_array(bone.pivot);
            for part in &bone.boxes {
                if !vector(part.center)
                    || !part
                        .size
                        .iter()
                        .all(|v| v.is_finite() && *v > 0.0 && *v <= 8.0)
                {
                    return Err("invalid cuboid");
                }
                let center = origin + Vec3::from_array(part.center);
                let half = Vec3::from_array(part.size) * 0.5;
                let low = center - half;
                let high = center + half;
                if low.y < -0.0001
                    || high.y > source.base_height + 0.0001
                    || low.x < -8.0
                    || high.x > 8.0
                    || low.z < -8.0
                    || high.z > 8.0
                {
                    return Err("rig is outside feet-space bounds");
                }
            }
            parts += bone.boxes.len();
            names.insert(bone.name.clone(), index);
            origins.push(origin);
            parents.push(parent);
        }
        if parts == 0
            || parts > 64
            || source.attachments.len() > 16
            || !source
                .attachments
                .iter()
                .all(|(name, bone)| label(name) && names.contains_key(bone))
        {
            return Err("invalid rig parts or attachments");
        }
        Ok(Self {
            source,
            origins,
            parents,
            roles,
        })
    }
    pub fn role(&self, name: &str) -> Option<usize> {
        self.roles.get(name).copied()
    }
    pub fn is_humanoid(&self) -> bool {
        self.source.capabilities.iter().any(|c| c == "humanoid")
    }
    /// Where the joint of a bone rests.
    pub fn origin(&self, bone: usize) -> Vec3 {
        self.origins[bone]
    }
    pub fn parent(&self, bone: usize) -> Option<usize> {
        self.parents[bone]
    }
    /// The bone with this role if it hangs from `top`, and where it rests as seen from there.
    pub fn below(&self, top: usize, role: &str) -> Option<(usize, Vec3)> {
        let found = self.role(role)?;
        let (mut at, mut offset) = (found, Vec3::ZERO);
        while at != top {
            offset += Vec3::from_array(self.source.bones[at].pivot);
            at = self.parents[at]?;
        }
        Some((found, offset))
    }
    /// How far the boxes of a bone reach below its joint.
    pub fn depth(&self, bone: usize) -> f32 {
        self.source.bones[bone]
            .boxes
            .iter()
            .map(|part| part.size[1] * 0.5 - part.center[1])
            .fold(0., f32::max)
    }
    /// From the hip to the sole, through the knee and the ankle if the leg has them.
    pub fn leg_length(&self) -> f32 {
        let length = [
            ["left_leg", "left_lower_leg", "left_foot"],
            ["right_leg", "right_lower_leg", "right_foot"],
        ]
        .into_iter()
        .filter_map(|roles| Some((self.role(roles[0])?, roles)))
        .flat_map(|(hip, roles)| roles.map(|role| self.below(hip, role)))
        .flatten()
        .map(|(bone, offset)| self.depth(bone) - offset.y)
        .fold(0., f32::max);
        if length > 0. {
            length
        } else {
            self.source.base_height * 0.2
        }
    }
    /// Rope poses are authored right-handed. Reflect only the two arm chains
    /// across the sagittal plane, leaving facing, feet and camera unchanged.
    pub fn mirror_arms(&self, pose: &mut Pose) {
        for (left, right) in [
            ("left_arm", "right_arm"),
            ("left_lower_arm", "right_lower_arm"),
        ] {
            if let (Some(a), Some(b)) = (self.role(left), self.role(right)) {
                pose.bones.swap(a, b);
                for index in [a, b] {
                    let bone = &mut pose.bones[index];
                    bone.offset.x = -bone.offset.x;
                    bone.rotation.y = -bone.rotation.y;
                    bone.rotation.z = -bone.rotation.z;
                }
            }
        }
    }
    /// Where every bone is in this pose.
    pub(crate) fn transforms(&self, pose: &Pose) -> Vec<Mat4> {
        let mut transforms: Vec<Mat4> = Vec::with_capacity(self.source.bones.len());
        for (index, bone) in self.source.bones.iter().enumerate() {
            let turn = pose.bones.get(index).copied().unwrap_or_default();
            let transform = self.parents[index].map_or(Mat4::IDENTITY, |at| transforms[at])
                * Mat4::from_translation(Vec3::from_array(bone.pivot) + turn.offset)
                * Mat4::from_quat(turn.rotation);
            transforms.push(transform);
        }
        transforms
    }
    /// How far the feet have moved from where they stand at rest, on average.
    fn astray(&self, transforms: &[Mat4]) -> Vec3 {
        let feet = ["left", "right"].into_iter().filter_map(|side| {
            let mut leg = ["foot", "lower_leg", "leg"].into_iter();
            let bone = leg.find_map(|part| self.role(&format!("{side}_{part}")))?;
            let end = Vec3::NEG_Y * self.depth(bone);
            Some(transforms[bone].transform_point3(end) - self.origins[bone] - end)
        });
        let feet: Vec<_> = feet.collect();
        feet.iter().sum::<Vec3>() / feet.len().max(1) as f32
    }
    #[cfg(test)]
    pub fn vertices(&self, feet: Vec3, yaw: f32, standing_height: f32, pose: &Pose) -> Vec<Vertex> {
        self.drawn(feet, yaw, standing_height, pose, &Held::default())
            .0
    }
    pub(crate) fn hand_bone(&self, left: bool) -> Option<usize> {
        let name = if left { "left_hand" } else { "right_hand" };
        let name = self.source.attachments.get(name)?;
        self.source.bones.iter().position(|b| b.name == *name)
    }
    /// The palm of a hand, as seen from its bone.
    pub(crate) fn palm(&self, bone: usize) -> Vec3 {
        Vec3::Y * (self.source.base_height * 0.045 - self.depth(bone))
    }
    /// How far something in a hand leans from its arm, in degrees.
    pub(crate) const LEAN: f32 = 145.;
    /// Where a hand holds something. It leans from the palm towards where the arm points, so an arm that
    /// hangs down carries it ahead and an arm that reaches out makes it reach further.
    pub(crate) fn grip(&self, transforms: &[Mat4], left: bool) -> Option<Mat4> {
        let bone = self.hand_bone(left)?;
        Some(
            transforms[bone]
                * Mat4::from_translation(self.palm(bone))
                * Mat4::from_rotation_x(-Self::LEAN.to_radians()),
        )
    }
    /// The palm of the main hand, a place on what it holds, and the palm of the other hand.
    #[cfg(test)]
    pub fn palms(&self, pose: &Pose, left: bool, at: Vec3) -> [Vec3; 3] {
        let transforms = self.transforms(pose);
        let palm = |left| {
            let hand = self.hand_bone(left).unwrap();
            transforms[hand].transform_point3(self.palm(hand))
        };
        let grip = self.grip(&transforms, left).unwrap();
        [palm(left), grip.transform_point3(at), palm(!left)]
    }
    /// Whether a place on what the main hand holds is inside of the other arm.
    #[cfg(test)]
    pub fn in_other_arm(&self, pose: &Pose, left: bool, at: Vec3) -> bool {
        let transforms = self.transforms(pose);
        let at = self.grip(&transforms, left).unwrap().transform_point3(at);
        let side = if left { "right" } else { "left" };
        let arm = [format!("{side}_arm"), format!("{side}_lower_arm")];
        arm.iter().filter_map(|role| self.role(role)).any(|bone| {
            let at = transforms[bone].inverse().transform_point3(at);
            self.source.bones[bone].boxes.iter().any(|part| {
                let far = (at - Vec3::from_array(part.center)).abs();
                far.cmplt(Vec3::from_array(part.size) * 0.5).all()
            })
        })
    }
    /// Brings the other hand to a place on what the main one holds, or `amount` of the way there. The
    /// shoulder gives in a little for it. A body without elbows only holds with the main hand.
    pub fn grasp(&self, pose: &mut Pose, left: bool, at: Vec3, amount: f32) {
        const SHRUG: f32 = 0.09;
        let side = if left { "right" } else { "left" };
        let (Some(arm), Some(hand)) = (self.role(&format!("{side}_arm")), self.hand_bone(!left))
        else {
            return;
        };
        // What an earlier grasp gave in doesn't count again.
        pose.bones[arm].offset = Vec3::ZERO;
        let transforms = self.transforms(pose);
        let Some(grip) = self.grip(&transforms, left) else {
            return;
        };
        let lower = format!("{side}_lower_arm");
        let Some((lower, elbow)) = self.below(arm, &lower) else {
            return;
        };
        let to = grip.transform_point3(at);
        let from = transforms[arm].transform_point3(Vec3::ZERO);
        let palm = transforms[hand].transform_point3(self.palm(hand));
        let bend = transforms[lower].transform_point3(Vec3::ZERO);
        let (upper, fore) = (elbow.length(), (palm - bend).length());
        let way = (to - from).normalize_or(Vec3::NEG_Z);
        let far = from.distance(to);
        let shrug = (far - (upper + fore) * 0.999).clamp(0., self.source.base_height * SHRUG);
        let far = (far - shrug).clamp((upper - fore).abs() + 0.001, (upper + fore) * 0.999);
        let body = self.parents[arm].map_or(Quat::IDENTITY, |at| turn_of(&transforms[at]));
        // The elbow points out and down.
        let out = self.origins[arm].x.signum();
        let pole = body * Vec3::new(out, -0.9, 0.3);
        let pole = pole.reject_from(way).normalize_or(Vec3::NEG_Y);
        let along = (upper * upper + far * far - fore * fore) / (2. * far);
        let aside = (upper * upper - along * along).max(0.).sqrt();
        let bend = way * along + pole * aside;
        let hinge = pole.cross(way);
        let hanging = |down: Vec3| {
            let up = -down.normalize();
            Quat::from_mat3(&glam::Mat3::from_cols(hinge, up, hinge.cross(up)))
        };
        let (first, second) = (hanging(bend), hanging(way * far - bend));
        let bones = &mut pose.bones;
        bones[arm].offset = body.inverse() * way * shrug * amount;
        for (bone, turn) in [
            (arm, body.inverse() * first),
            (lower, first.inverse() * second),
        ] {
            let from = bones[bone].rotation;
            bones[bone].rotation =
                crate::jointed::turn(from, crate::jointed::toward(from, turn), amount);
        }
    }
    /// The lower arm that something is strapped to, and which side that is: 1 for the right one.
    fn strap_arm(&self, held: &Held) -> Option<(usize, f32)> {
        let (role, out) = if held.left {
            ("right_lower_arm", 1.)
        } else {
            ("left_lower_arm", -1.)
        };
        let bone = self.role(role).filter(|_| !held.strapped.is_empty())?;
        Some((bone, out))
    }
    /// What is strapped on. Its place is the one after those of the bones, and its boxes are seen from there.
    pub fn strapped(&self, held: &Held) -> Option<(usize, Vec<Cuboid>)> {
        let (_, out) = self.strap_arm(held)?;
        let boxes = held.strapped.iter().map(|part| {
            let [x, y, z] = part.center;
            Cuboid {
                center: [out * x, y, z],
                ..part.clone()
            }
        });
        Some((self.source.bones.len(), boxes.collect()))
    }
    /// Where what is strapped on is: at the middle of the lower arm, on the back, or on its way around the
    /// side of the body from one to the other.
    fn strap_place(&self, transforms: &[Mat4], held: &Held) -> Option<Mat4> {
        let (bone, out) = self.strap_arm(held)?;
        let on_arm = Mat4::from_translation(Vec3::NEG_Y * self.depth(bone) * 0.5);
        let on_arm = transforms[bone] * on_arm;
        let Some(torso) = self.role("torso").filter(|_| held.back > 0.) else {
            return Some(on_arm);
        };
        let body = transforms[torso];
        let on_arm = body.inverse() * on_arm;
        let on_back = self.on_back(torso, bone, out, held.strapped);
        let part = held.back.clamp(0., 1.);
        let part = part * part * (3. - 2. * part);
        // Around the axis of the body, so that it never goes through it.
        let around = |place: &Mat4| {
            let at = place.w_axis;
            let mut angle = (out * at.x).atan2(at.z);
            if angle < -std::f32::consts::FRAC_PI_4 {
                angle += std::f32::consts::TAU;
            }
            (angle, at.x.hypot(at.z), at.y)
        };
        let (from, to) = (around(&on_arm), around(&on_back));
        let mix = |a: f32, b: f32| a + (b - a) * part;
        let bulge = self.source.base_height * 0.1 * (part * std::f32::consts::PI).sin();
        let (angle, far) = (mix(from.0, to.0), mix(from.1, to.1) + bulge);
        let at = Vec3::new(
            out * angle.sin() * far,
            mix(from.2, to.2),
            angle.cos() * far,
        );
        let turn = turn_of(&on_arm).slerp(turn_of(&on_back), part);
        Some(body * Mat4::from_rotation_translation(turn.normalize(), at))
    }
    /// Flat against the back, as the torso sees it: its outer side is behind, and what is up on a raised
    /// arm is up here too. It is as far from the back as it was from the arm.
    fn on_back(&self, torso: usize, arm: usize, out: f32, boxes: &[Cuboid]) -> Mat4 {
        let parts = |bone: usize| self.source.bones[bone].boxes.iter();
        // The head is there too when its owner looks ahead.
        let head = self.role("head").into_iter().flat_map(parts);
        let back = parts(torso)
            .chain(head)
            .map(|b| b.center[2] + b.size[2] * 0.5)
            .fold(0., f32::max);
        let arm = parts(arm)
            .map(|b| b.center[0].abs() + b.size[0] * 0.5)
            .fold(0., f32::max);
        let middle = parts(torso).map(|b| b.center[1]).sum::<f32>();
        let middle = middle / parts(torso).count().max(1) as f32;
        let ends = |b: &Cuboid, side: f32| b.center[2] + side * b.size[2] * 0.5;
        let low = boxes
            .iter()
            .map(|b| ends(b, -1.))
            .fold(f32::INFINITY, f32::min);
        let high = boxes
            .iter()
            .map(|b| ends(b, 1.))
            .fold(f32::NEG_INFINITY, f32::max);
        let turn = glam::Mat3::from_cols(Vec3::Z * out, Vec3::X * -out, Vec3::NEG_Y);
        Mat4::from_rotation_translation(
            Quat::from_mat3(&turn),
            Vec3::new(0., middle + (low + high) * 0.5, back - arm),
        )
    }
    fn strap(&self, to: &mut Vec<Vertex>, transforms: &[Mat4], held: &Held) {
        let place = self.strap_place(transforms, held);
        if let (Some(place), Some((_, boxes))) = (place, self.strapped(held)) {
            for part in &boxes {
                cuboid(to, part, place);
            }
        }
    }
    /// Draws what a hand holds.
    fn held(&self, to: &mut Vec<Vertex>, transforms: &[Mat4], held: &Held) {
        let Some(grip) = self.grip(transforms, held.left) else {
            return;
        };
        for part in held.boxes {
            cuboid(to, part, grip);
        }
        for (part, place) in &held.moving {
            cuboid(to, part, grip * *place);
        }
    }
    /// What is strapped on, as seen from the feet.
    #[cfg(test)]
    pub fn vertices_of_shield(&self, pose: &Pose, held: &Held) -> Vec<Vertex> {
        let mut vertices = Vec::new();
        self.strap(&mut vertices, &self.transforms(pose), held);
        vertices
    }
    /// Every box of the body with the name of its part, and those of what it holds, with their places.
    #[cfg(test)]
    pub fn solids(&self, pose: &Pose, held: &Held) -> Vec<(String, Mat4)> {
        let transforms = self.transforms(pose);
        let solid = |part: &Cuboid, place: Mat4| {
            place
                * Mat4::from_scale_rotation_translation(
                    Vec3::from_array(part.size) * 0.5,
                    Quat::IDENTITY,
                    Vec3::from_array(part.center),
                )
        };
        let bones = self.source.bones.iter().zip(&transforms);
        let mut all: Vec<_> = bones
            .flat_map(|(bone, place)| {
                let boxes = bone.boxes.iter();
                boxes.map(move |part| (bone.role.clone(), solid(part, *place)))
            })
            .collect();
        if let Some(grip) = self.grip(&transforms, held.left) {
            let boxes = held.boxes.iter();
            all.extend(boxes.map(|part| ("weapon".into(), solid(part, grip))));
        }
        let place = self.strap_place(&transforms, held);
        if let (Some(place), Some((_, boxes))) = (place, self.strapped(held)) {
            all.extend(boxes.iter().map(|b| ("shield".into(), solid(b, place))));
        }
        all
    }
    /// The middle of the end of the hand that a rope starts from. A body without one uses its middle.
    fn hand(&self, transforms: &[Mat4], left: bool) -> Vec3 {
        match self.hand_bone(left) {
            Some(bone) => transforms[bone].transform_point3(Vec3::NEG_Y * self.depth(bone)),
            None => Vec3::Y * self.source.base_height * 0.6,
        }
    }
    fn boxes(&self, to: &mut Vec<Vertex>, transforms: &[Mat4], shown: impl Fn(usize) -> bool) {
        for (index, bone) in self.source.bones.iter().enumerate() {
            for part in bone.boxes.iter().filter(|_| shown(index)) {
                cuboid(to, part, transforms[index]);
            }
        }
    }
    /// Some parts of the player's own body as its eyes see them, with everything that hangs from them.
    /// They follow the look, so a fist goes where the player aims. `eyes` places what is seen from
    /// there, with the look along -Z.
    pub fn own(
        &self,
        view: &OwnView,
        eyes: Mat4,
        [standing_height, eye_height]: [f32; 2],
        pose: &Pose,
        held: Option<&Held>,
    ) -> Vec<Vertex> {
        let tops: Vec<_> = view
            .parts
            .iter()
            .filter_map(|name| self.role(name))
            .collect();
        let shown = |bone| {
            let mut at = Some(bone);
            while let Some(bone) = at.filter(|bone| !tops.contains(bone)) {
                at = self.parents[bone];
            }
            at.is_some()
        };
        let transforms = self.transforms(pose);
        let scale = standing_height.max(0.1) / self.source.base_height;
        let lower = match held {
            Some(held) if held.both => self.below_eyes(&transforms, eye_height / scale),
            _ => Vec3::ZERO,
        };
        let aside = match held {
            Some(held) if held.beside => self.beside_aim(&transforms, held.left),
            _ => Vec3::ZERO,
        };
        let place = Mat4::from_rotation_x(view.raise.to_radians())
            * Mat4::from_translation(Vec3::NEG_Y * eye_height)
            * Mat4::from_scale(Vec3::splat(scale))
            * Mat4::from_translation(lower + aside);
        // Nobody sees the own back.
        let strapped = held.filter(|held| {
            let arm = self.strap_arm(held);
            held.back <= 0. && arm.is_some_and(|(bone, _)| shown(bone))
        });
        let below = strapped.and_then(|held| {
            let (_, boxes) = self.strapped(held)?;
            let on = self.strap_place(&transforms, held)?;
            Some(below_aim(&boxes, place * on, standing_height))
        });
        let below = below.unwrap_or_default();
        let place = eyes * Mat4::from_translation(below) * place;
        let mut vertices = Vec::new();
        for index in (0..transforms.len()).filter(|&index| shown(index)) {
            let start = vertices.len();
            self.boxes(&mut vertices, &transforms, |bone| bone == index);
            let limb = tops.contains(&index).then(|| self.joint(index)).flatten();
            // Turned up into the view, the end at the body would float in front of the eyes.
            let shift = limb.map_or(Vec3::ZERO, |_| {
                let body = self.body_end(index, standing_height, eye_height);
                eyes.transform_point3(body)
                    - (place * transforms[index]).transform_point3(Vec3::ZERO)
            });
            let local = transforms[index].inverse();
            for vertex in &mut vertices[start..] {
                let point = Vec3::from_array(vertex.position);
                let near = limb.map_or(0., |joint| {
                    (1. - local.transform_point3(point).y / joint).clamp(0., 1.)
                });
                vertex.position = (place.transform_point3(point) + shift * near).to_array();
            }
        }
        if let Some(held) = held {
            let start = vertices.len();
            if self.hand_bone(held.left).is_some_and(shown) {
                self.held(&mut vertices, &transforms, held);
            }
            if strapped.is_some() {
                self.strap(&mut vertices, &transforms, held);
            }
            for vertex in &mut vertices[start..] {
                let point = Vec3::from_array(vertex.position);
                vertex.position = place.transform_point3(point).to_array();
            }
        }
        vertices
    }
    /// How far both arms move, so that the eyes of a body that is low or leans back are never between them.
    fn below_eyes(&self, transforms: &[Mat4], eyes: f32) -> Vec3 {
        const NECK: f32 = 0.186;
        let arms = ["left_arm", "right_arm"].map(|name| self.role(name));
        let [Some(left), Some(right)] = arms else {
            return Vec3::ZERO;
        };
        let at = |bone: usize| transforms[bone].transform_point3(Vec3::ZERO);
        let middle = at(left).midpoint(at(right));
        let highest = eyes - self.source.base_height * NECK;
        Vec3::new(0., (highest - middle.y).min(0.), (-middle.z).min(0.))
    }
    /// How far to its side the weapon moves, so that it never covers the aim.
    fn beside_aim(&self, transforms: &[Mat4], left: bool) -> Vec3 {
        const ASIDE: f32 = 0.08;
        let side = if left { -1. } else { 1. };
        self.grip(transforms, left).map_or(Vec3::ZERO, |grip| {
            let least = self.source.base_height * ASIDE;
            Vec3::X * side * (least - side * grip.w_axis.x).max(0.)
        })
    }
    /// How far down a limb its elbow or knee is, or its end without one. None for a part that doesn't hang.
    fn joint(&self, bone: usize) -> Option<f32> {
        let children = (0..self.parents.len()).filter(|&child| self.parents[child] == Some(bone));
        let joint = children
            .map(|child| self.source.bones[child].pivot[1])
            .reduce(f32::min)
            .unwrap_or_else(|| -self.depth(bone));
        (joint < 0.).then_some(joint)
    }
    /// Where the body holds a limb, as seen from the eyes: at the side it is on, but always below the
    /// view and a little behind it, also while the eyes are low.
    fn body_end(&self, bone: usize, standing_height: f32, eye_height: f32) -> Vec3 {
        let at = self.origins[bone] * standing_height.max(0.1) / self.source.base_height;
        let low = (at.y - eye_height).min(-0.25 * standing_height);
        Vec3::new(at.x, low, 0.1 * standing_height)
    }
    /// The vertices of the body with what it holds, where its left and its right hand are, and where
    /// each bone is, with what is strapped on last.
    pub fn drawn(
        &self,
        feet: Vec3,
        yaw: f32,
        standing_height: f32,
        pose: &Pose,
        held: &Held,
    ) -> (Vec<Vertex>, [Vec3; 2], Vec<Mat4>) {
        let transforms = self.transforms(pose);
        let mut local = Vec::new();
        self.boxes(&mut local, &transforms, |_| true);
        let low = local
            .iter()
            .map(|v| v.position[1])
            .fold(f32::INFINITY, f32::min);
        let high = local
            .iter()
            .map(|v| v.position[1])
            .fold(f32::NEG_INFINITY, f32::max);
        let hold = pose.hold;
        let floating = 1. - hold.ground - hold.ceiling;
        let mut shift = Vec3::Y
            * (hold.ground * (pose.lift - low)
                + hold.ceiling * (self.source.base_height + pose.room - high)
                + floating * pose.room * 0.5);
        if hold.feet > 0. {
            let astray = self.astray(&transforms);
            shift -= Vec3::new(astray.x, 0., astray.z) * hold.feet;
        }
        // It never lifts the body.
        self.held(&mut local, &transforms, held);
        self.strap(&mut local, &transforms, held);
        // Immutable uniform size, independent of posture and posed bounds.
        let scale = standing_height.max(0.1) / self.source.base_height;
        let world = Mat4::from_translation(feet) * Mat4::from_rotation_y(-yaw);
        let place = |point: Vec3| world.transform_point3((point + shift) * scale);
        for vertex in &mut local {
            vertex.position = place(Vec3::from_array(vertex.position)).to_array();
        }
        let hands = [true, false].map(|left| place(self.hand(&transforms, left)));
        let scaled = world * Mat4::from_scale(Vec3::splat(scale)) * Mat4::from_translation(shift);
        let strap = self.strap_place(&transforms, held);
        let bones = transforms.iter().chain(&strap).map(|bone| scaled * *bone);
        let bones = bones.collect();
        (local, hands, bones)
    }
}
/// How far a shield moves down and ahead, so that it never covers the aim. `place` is as the eyes see it.
fn below_aim(boxes: &[Cuboid], place: Mat4, standing_height: f32) -> Vec3 {
    const BELOW: f32 = 0.1;
    const AHEAD: f32 = 0.12;
    let ahead = standing_height * AHEAD;
    let corners = boxes.iter().flat_map(|part| {
        let (center, half) = (
            Vec3::from_array(part.center),
            Vec3::from_array(part.size) * 0.5,
        );
        (0..8).map(move |corner| {
            let side = |bit: i32| if corner >> bit & 1 == 0 { -1. } else { 1. };
            center + half * Vec3::new(side(0), side(1), side(2))
        })
    });
    let down = corners
        .map(|corner| place.transform_point3(corner))
        .map(|at| at.y + BELOW * (ahead - at.z))
        .fold(0., f32::max);
    Vec3::new(0., -down, -ahead)
}
fn turn_of(transform: &Mat4) -> Quat {
    transform.to_scale_rotation_translation().1
}
fn label(value: &str) -> bool {
    !value.is_empty() && value.len() <= 64
}
fn vector(value: [f32; 3]) -> bool {
    value.iter().all(|v| v.is_finite() && v.abs() <= 8.0)
}
pub(crate) fn cuboid(vertices: &mut Vec<Vertex>, part: &Cuboid, transform: Mat4) {
    let center = Vec3::from_array(part.center);
    let half = Vec3::from_array(part.size) * 0.5;
    let faces = [
        [
            [-1., -1., -1.],
            [-1., 1., -1.],
            [1., 1., -1.],
            [1., -1., -1.],
        ],
        [[-1., -1., 1.], [1., -1., 1.], [1., 1., 1.], [-1., 1., 1.]],
        [
            [-1., -1., -1.],
            [-1., -1., 1.],
            [-1., 1., 1.],
            [-1., 1., -1.],
        ],
        [[1., -1., -1.], [1., 1., -1.], [1., 1., 1.], [1., -1., 1.]],
        [
            [-1., -1., -1.],
            [1., -1., -1.],
            [1., -1., 1.],
            [-1., -1., 1.],
        ],
        [[-1., 1., -1.], [-1., 1., 1.], [1., 1., 1.], [1., 1., -1.]],
    ];
    let paint = Paint::plain(part.color);
    for corners in faces {
        for index in [0, 1, 2, 0, 2, 3] {
            let point = center + Vec3::from_array(corners[index]) * half;
            vertices.push(Vertex {
                position: transform.transform_point3(point).to_array(),
                paint,
            });
        }
    }
}
#[cfg(test)]
#[path = "rig_tests.rs"]
mod tests;

#[cfg(diagnostics)]
pub fn validate_file(path: &str) -> Result<[usize; 2], String> {
    let bytes = std::fs::read(path).map_err(|error| error.to_string())?;
    let catalog: Catalog = serde_json::from_slice(&bytes).map_err(|error| error.to_string())?;
    let sources = catalog.models;
    if sources.is_empty() || sources.len() > 16 {
        return Err("invalid model catalog size".into());
    }
    let count = sources.len();
    let mut names = std::collections::HashSet::new();
    for source in sources {
        if !names.insert(source.id.clone()) {
            return Err("duplicate model id".into());
        }
        Rig::import(source).map_err(str::to_string)?;
    }
    Ok([count, crate::posed::validate(catalog.poses)?])
}
