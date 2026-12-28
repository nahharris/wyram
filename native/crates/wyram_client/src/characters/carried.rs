use super::*;

pub(super) const MAX_VERTICES: usize = 6 * 6 * paint::PIXELS;
pub(super) const MAX_WEAPON_VERTICES: usize = 16 * 36;

pub(super) fn pose(model: &Rig, pose: &mut rig::Pose, left: bool) {
    // Bring the carried piece outside the body's silhouette in the rear view.
    if let Some(arm) = model.role(if left { "left_arm" } else { "right_arm" }) {
        let lift = Quat::from_rotation_z(if left { -0.72 } else { 0.72 });
        pose.bones[arm].rotation = pose[arm].rotation.slerp(lift, 0.82);
    }
    let role = if left {
        "left_lower_arm"
    } else {
        "right_lower_arm"
    };
    if let Some(arm) = model.role(role) {
        pose.bones[arm].rotation = pose[arm].rotation.slerp(Quat::from_rotation_x(1.25), 0.8);
    }
}

/// How much an arm between two strikes is on its way to where it holds its weapon ready.
pub(super) fn readier(amount: f32, idle: bool, dt: f32) -> f32 {
    const RISE: f32 = 0.15;
    const LEAVE: f32 = 0.05;
    (amount + if idle { dt / RISE } else { -dt / LEAVE }).clamp(0., 1.)
}
/// Bends the arm that holds a weapon by this `amount`, which brings the weapon up from the ground.
pub(super) fn ready(model: &Rig, pose: &mut rig::Pose, left: bool, amount: f32) {
    let side = if left { "left" } else { "right" };
    if let Some(arm) = model.role(&format!("{side}_lower_arm")) {
        let bent = Quat::from_rotation_x(0.85);
        pose.bones[arm].rotation = pose[arm].rotation.slerp(bent, 0.8 * amount).normalize();
    }
}

/// The arms with a two-handed weapon. They go from one use of it to the next from where they are, because
/// the body below them has its own standard pose between two strikes.
#[derive(Default)]
pub(super) struct Hands {
    using: Use,
    /// How much both hands hold it.
    holding: f32,
    /// The main arm as it was drawn last, and as it was when the use changed.
    drawn: [Quat; 3],
    from: [Quat; 3],
    /// How much is left of the change.
    fading: f32,
}
/// What the body does with a two-handed weapon.
#[derive(Clone, Copy, Default, PartialEq)]
pub(super) enum Use {
    /// The other hand has something else to do.
    #[default]
    Free,
    /// Holds it ahead of the chest.
    Carry,
    /// Holds a bow in its fist, across the arm.
    Across,
    Strike,
}
impl Hands {
    pub(super) fn holding(&self) -> f32 {
        self.holding
    }
    pub(super) fn pose(
        &mut self,
        model: &Rig,
        pose: &mut rig::Pose,
        (left, grip, carried): (bool, Vec3, rig::Carried),
        using: Use,
        dt: f32,
    ) {
        if self.using != using {
            (self.using, self.from, self.fading) = (using, self.drawn, 1.);
        }
        self.fading = (self.fading - dt / 0.12).max(0.);
        let step = dt / 0.12;
        let one = matches!(using, Use::Free | Use::Across);
        let step = if one { -step } else { step };
        self.holding = (self.holding + step).clamp(0., 1.);
        let carried = carry(left, carried);
        for (at, bone) in main_arm(model, left).into_iter().enumerate() {
            let Some(bone) = bone else { continue };
            let turn = &mut pose.bones[bone].rotation;
            if using == Use::Carry {
                *turn = carried[at];
            }
            if using == Use::Across && at == 2 {
                *turn = across(left);
            }
            *turn = turn.slerp(self.from[at], self.fading).normalize();
            self.drawn[at] = *turn;
        }
        if self.holding > 0. {
            model.grasp(pose, left, grip, self.holding);
        }
    }
}
/// The angles of the main arm as in a pose: forward, out and turned, in degrees. The hammer is ahead of the
/// chest there, where the other hand reaches it. The strikes with one end there.
pub(super) const CARRIED: rig::Carried = rig::Carried {
    arm: [[48., -10., -50.], [58., 0., 0.], [-82., 75., 76.]],
    raise: 6.,
};
/// The hand with a bow that isn't used. Along the arm, as a blade, half of the bow would be inside the arm.
/// It is turned a little inward, so that the string is at the palm instead of in the wrist, and
/// tips ahead, so that its end isn't in the eyes of its player.
fn across(left: bool) -> Quat {
    const INWARD: f32 = 35.;
    const AHEAD: f32 = 25.;
    let inward = if left { INWARD } else { -INWARD };
    Quat::from_rotation_x(-(90. + AHEAD).to_radians())
        * Quat::from_rotation_y(inward.to_radians())
        * Quat::from_rotation_x(rig::Rig::LEAN.to_radians())
}
fn main_arm(model: &Rig, left: bool) -> [Option<usize>; 3] {
    let side = if left { "left" } else { "right" };
    ["arm", "lower_arm", "hand"].map(|part| model.role(&format!("{side}_{part}")))
}
fn carry(left: bool, carried: rig::Carried) -> [Quat; 3] {
    let out = if left { -1. } else { 1. };
    carried.arm.map(|angles| {
        let [forward, aside, turn] = angles.map(f32::to_radians);
        Quat::from_rotation_x(forward)
            * Quat::from_rotation_z(out * aside)
            * Quat::from_rotation_y(-out * turn)
    })
}

/// The arms with a weapon as their own player sees them. Between two strikes the eyes see them somewhere else
/// than others do, and each strike turns them up by its own angle. They go from one to the next from where
/// they were drawn.
#[derive(Default)]
pub(super) struct OwnArms {
    /// The strike that is shown, if any.
    shows: Option<String>,
    drawn: Option<(rig::Pose, f32)>,
    from: Option<(rig::Pose, f32)>,
    /// Whether the arms come from where only the eyes saw them.
    turns: bool,
    /// How much is left of the change, and how long all of it takes.
    fading: f32,
    length: f32,
}
impl OwnArms {
    /// Whether the arms still come from between two strikes, or start to with this one.
    pub(super) fn rises(&self, shows: Option<&str>) -> bool {
        if self.shows.as_deref() == shows {
            self.turns && self.fading > 0.
        } else {
            self.shows.is_none()
        }
    }
    /// `shows` is the strike with the time in which a body goes over to it.
    pub(super) fn follow(
        &mut self,
        (shows, blend): (Option<&str>, f32),
        raise: &mut f32,
        pose: &mut rig::Pose,
        dt: f32,
    ) {
        const REST: f32 = 0.12;
        if self.shows.as_deref() != shows {
            self.turns = self.shows.is_none() || shows.is_none();
            self.from = self.drawn.take();
            self.shows = shows.map(str::to_owned);
            self.length = if shows.is_some() { blend } else { REST };
            self.fading = 1.;
        }
        self.fading = (self.fading - dt / self.length.max(0.02)).max(0.);
        let same = |from: &&(rig::Pose, f32)| self.fading > 0. && from.0.len() == pose.len();
        if let Some((from, high)) = self.from.as_ref().filter(same) {
            let left = self.fading * self.fading * (3. - 2. * self.fading);
            *raise += (high - *raise) * left;
            let bones = pose.bones.iter_mut().zip(&from.bones);
            for (to, from) in bones.filter(|_| self.turns) {
                to.rotation = to.rotation.slerp(from.rotation, left).normalize();
                to.offset = to.offset.lerp(from.offset, left);
            }
        }
        self.drawn = Some((pose.clone(), *raise));
    }
    /// How the weapon in the right hand was turned in the last picture.
    #[cfg(test)]
    pub(super) fn weapon(&self, model: &Rig) -> Option<Quat> {
        let (pose, raise) = self.drawn.as_ref()?;
        let grip = model.grip(&model.transforms(pose), false)?;
        let turn = grip.to_scale_rotation_translation().1;
        Some(Quat::from_rotation_x(raise.to_radians()) * turn)
    }
}

/// The player's own arms between two strikes with a two-handed weapon.
pub(super) fn rest_of_both(
    model: &Rig,
    left: bool,
    (grip, carried): (Vec3, rig::Carried),
) -> (OwnView, rig::Pose) {
    let mut pose = rig::Pose::resting(model);
    for (bone, turn) in main_arm(model, left).into_iter().zip(carry(left, carried)) {
        if let Some(bone) = bone {
            pose.bones[bone].rotation = turn;
        }
    }
    model.grasp(&mut pose, left, grip, 1.);
    let view = OwnView {
        parts: vec!["left_arm".into(), "right_arm".into()],
        raise: carried.raise,
    };
    (view, pose)
}

/// The player's own arm between two strikes, with the weapon beside the aiming point. A strike with a
/// blade ends in this pose too, so the arm goes on without a jump.
/// `hand` is how the hand is turned.
pub(super) fn rest(model: &Rig, left: bool, hand: Quat) -> (OwnView, rig::Pose) {
    let (side, out) = if left { ("left", -1.) } else { ("right", 1.) };
    let mut pose = rig::Pose::resting(model);
    let mut turn = |role: String, forward: f32, aside: f32| {
        if let Some(bone) = model.role(&role) {
            pose.bones[bone].rotation = Quat::from_rotation_x(forward.to_radians())
                * Quat::from_rotation_z((out * aside).to_radians());
        }
    };
    turn(format!("{side}_arm"), 44., 16.);
    turn(format!("{side}_lower_arm"), 55., 0.);
    if let Some(bone) = model.role(&format!("{side}_hand")) {
        pose.bones[bone].rotation = hand;
    }
    let view = OwnView {
        parts: vec![format!("{side}_arm")],
        raise: 14.,
    };
    (view, pose)
}

/// The arm with a shield. It carries the shield upright at its side until it has something to do, and goes
/// from one to the other from where it is.
#[derive(Default)]
pub(super) struct ShieldArm {
    /// How much it only carries the shield, as others see it.
    carries: f32,
    /// The same for the eyes of its player, and how far they see it raised.
    rests: f32,
    raise: Option<f32>,
    /// How far the shield is on its way to the back.
    back: f32,
    /// Both hands have something else to hold.
    busy: bool,
    /// The arm as it was drawn last, as it was when it let go of that, and how much is left of the way from
    /// there.
    drawn: [Quat; 3],
    from: [Quat; 3],
    fading: f32,
}
impl ShieldArm {
    const CARRIED: [[f32; 2]; 2] = [[14., 12.], [78., 0.]];
    const RAISE: f32 = 14.;
    /// Where its player sees it come from, out of the view.
    const BELOW: f32 = -40.;
    /// How long the shield takes from the arm to the back, in seconds.
    const STOWS: f32 = 0.3;

    /// The one of somebody who is seen for the first time.
    pub(super) fn new(on_back: bool) -> Self {
        Self {
            back: f32::from(on_back),
            busy: on_back,
            ..Self::default()
        }
    }
    /// How far the shield is on its way to the back now.
    pub(super) fn stow(&mut self, on_back: bool, dt: f32) -> f32 {
        let step = dt / Self::STOWS;
        self.back = (self.back + if on_back { step } else { -step }).clamp(0., 1.);
        if on_back {
            (self.raise, self.rests) = (Some(Self::BELOW), 1.);
        }
        self.back
    }
    /// The arm goes on from where it held a weapon for both hands.
    pub(super) fn leave(
        &mut self,
        model: &Rig,
        pose: &mut rig::Pose,
        left: bool,
        busy: bool,
        dt: f32,
    ) {
        if self.busy && !busy {
            (self.from, self.fading) = (self.drawn, 1.);
        }
        self.busy = busy;
        self.fading = (self.fading - dt / 0.12).max(0.);
        for (at, bone) in main_arm(model, left).into_iter().enumerate() {
            let Some(bone) = bone else { continue };
            let turn = &mut pose.bones[bone].rotation;
            *turn = turn.slerp(self.from[at], self.fading).normalize();
            self.drawn[at] = *turn;
        }
    }

    fn bones(model: &Rig, left: bool) -> [Option<usize>; 2] {
        let side = if left { "left" } else { "right" };
        ["arm", "lower_arm"].map(|part| model.role(&format!("{side}_{part}")))
    }
    fn turns(left: bool) -> [Quat; 2] {
        let out = if left { -1. } else { 1. };
        Self::CARRIED.map(|[forward, aside]| {
            Quat::from_rotation_x(forward.to_radians())
                * Quat::from_rotation_z((out * aside).to_radians())
        })
    }
    /// `left` is the side of the shield.
    pub(super) fn pose(
        &mut self,
        model: &Rig,
        pose: &mut rig::Pose,
        left: bool,
        free: bool,
        dt: f32,
    ) {
        self.carries = toward(self.carries, free, dt);
        // The arm still swings a little with the steps.
        let amount = self.carries * 0.85;
        for (bone, turn) in Self::bones(model, left).into_iter().zip(Self::turns(left)) {
            if let Some(bone) = bone {
                pose.bones[bone].rotation = pose[bone].rotation.slerp(turn, amount).normalize();
            }
        }
    }
    /// What its own player sees of it: the arm as the pose `raised` this much has it, or else at rest.
    pub(super) fn own(
        &mut self,
        model: &Rig,
        pose: &rig::Pose,
        left: bool,
        raised: Option<f32>,
        dt: f32,
    ) -> (OwnView, rig::Pose) {
        let to = raised.unwrap_or(Self::RAISE);
        let raise = self.raise.map_or(to, |from| {
            self.rests = toward(self.rests, raised.is_none(), dt);
            to + (from - to) * (-dt / 0.05).exp()
        });
        if self.raise.is_none() {
            self.rests = f32::from(raised.is_none());
        }
        self.raise = Some(raise);
        let mut seen = pose.clone();
        for bone in &mut seen.bones {
            bone.rotation = bone.rotation.slerp(Quat::IDENTITY, self.rests);
            bone.offset *= 1. - self.rests;
        }
        for (bone, turn) in Self::bones(model, left).into_iter().zip(Self::turns(left)) {
            if let Some(bone) = bone {
                let from = pose[bone].rotation;
                seen.bones[bone].rotation = from.slerp(turn, self.rests).normalize();
            }
        }
        let side = if left { "left" } else { "right" };
        let view = OwnView {
            parts: vec![format!("{side}_arm")],
            raise,
        };
        (view, seen)
    }
}
fn toward(amount: f32, up: bool, dt: f32) -> f32 {
    let step = dt / 0.12;
    (amount + if up { step } else { -step }).clamp(0., 1.)
}

/// Project a small 3D scene into the lower corner. The world FOV scales the
/// image plane only. A fixed depth scale keeps perspective stable during zoom.
/// It is relative to the eye, see `Scene::foreground`.
pub(super) fn first(scene: &Scene, view: &View, fov: f32, height: f32) -> Mat4 {
    let side = if scene.left_handed { -1. } else { 1. };
    let (up, aspect, bob) = (scene.up, scene.aspect, scene.bob);
    let aspect = if aspect > 0. { aspect } else { 4. / 3. };
    let right = view
        .direction
        .cross(up.normalize_or(Vec3::Y))
        .normalize_or(Vec3::X);
    let up = right.cross(view.direction);
    let half = (fov.to_radians() * 0.5).tan();
    // Scale to the space between the aiming point and the hand-side edge.
    let available = aspect * (1. - 2. * scene.hand_inset);
    let size = 0.64 * (available / 1.32).min(1.);
    let x = side * (available * 0.93 - size * 0.72 + bob[1] * (size / 0.64));
    // Lift the smaller block into view on narrow screens without moving it sideways.
    let lift = (0.42 - size).max(0.);
    let y = -1. + size * 0.32 + lift - bob[0] * 0.6;
    let ray = view.direction + (right * x + up * y) * half;
    let depth = 0.14;
    let unit = depth * half * size;
    Mat4::from_cols(
        (right * unit).extend(0.),
        (up * unit).extend(0.),
        (-ray * depth * 0.30).extend(0.),
        (ray * depth).extend(1.),
    ) * Mat4::from_rotation_x(0.47)
        * Mat4::from_rotation_y(side * 0.62)
        // Keep the top of thin pieces in view.
        * Mat4::from_translation(Vec3::Y * (1. - height))
}

pub(super) fn draw(vertices: &mut Vec<Vertex>, piece: &Piece, transform: Mat4, foreground: bool) {
    vertices.reserve(piece.quads.len() * 6);
    for quad in &piece.quads {
        let [a, b, c, d] = quad
            .corners
            .map(|point| transform.transform_point3(point).to_array());
        let paint = if foreground { quad.shaded } else { quad.paint };
        vertices.extend([a, b, c, a, c, d].map(|position| Vertex { position, paint }));
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_arms_go_from_one_use_of_a_hammer_to_the_next_without_a_jump() {
        let text = include_str!("../fixtures/dwarves.json");
        let mut catalog: rig::Catalog = serde_json::from_str(text).unwrap();
        let model = Rig::import(catalog.models.remove(0)).unwrap();
        let grip = Vec3::new(0., -0.1625, 0.);
        for left in [false, true] {
            let arms: Vec<_> = ["left_arm", "left_lower_arm", "right_arm", "right_lower_arm"]
                .map(|role| model.role(role).unwrap())
                .into();
            let [main, ..] = main_arm(&model, left).map(Option::unwrap);
            let mut hands = Hands::default();
            let mut before: Option<rig::Pose> = None;
            for using in [Use::Free, Use::Carry, Use::Strike, Use::Carry, Use::Free] {
                let mut wanted = rig::Pose::resting(&model);
                if using == Use::Strike {
                    wanted.bones[main].rotation = Quat::from_rotation_x(1.4);
                }
                for _ in 0..30 {
                    let mut pose = wanted.clone();
                    hands.pose(&model, &mut pose, (left, grip, CARRIED), using, 0.005);
                    for &arm in before.iter().flat_map(|_| &arms) {
                        let last = before.as_ref().unwrap()[arm].rotation;
                        let turn = last.angle_between(pose[arm].rotation).to_degrees();
                        assert!(turn < 15., "{turn} degrees in one step");
                    }
                    before = Some(pose);
                }
                let pose = before.as_ref().unwrap();
                let turn = |bone: usize| pose[bone].rotation.angle_between(wanted[bone].rotation);
                match using {
                    Use::Free => assert!(arms.iter().all(|&arm| turn(arm) < 1e-3)),
                    Use::Strike => assert!(turn(main) < 1e-3),
                    Use::Carry => assert!(turn(main) > 0.5),
                    Use::Across => unreachable!(),
                }
            }
        }
    }

    #[test]
    fn a_bow_that_is_not_used_is_in_the_fist_and_not_in_the_arm() {
        let text = include_str!("../fixtures/dwarves.json");
        let mut catalog: rig::Catalog = serde_json::from_str(text).unwrap();
        let model = Rig::import(catalog.models.remove(0)).unwrap();
        for left in [false, true] {
            let mut pose = rig::Pose::resting(&model);
            ready(&model, &mut pose, left, 1.);
            let [_, lower, _] = main_arm(&model, left).map(Option::unwrap);
            // The grip as the arm sees it, whose elbow is up.
            let grip = |pose: &rig::Pose| {
                let transforms = model.transforms(pose);
                transforms[lower].inverse() * model.grip(&transforms, left).unwrap()
            };
            let along = |pose: &rig::Pose| grip(pose).y_axis.y.abs();
            assert!(along(&pose) > 0.8, "as a blade");
            let mut hands = Hands::default();
            for _ in 0..60 {
                let carried = (left, Vec3::ZERO, CARRIED);
                hands.pose(&model, &mut pose, carried, Use::Across, 0.005);
            }
            assert!(along(&pose) < 0.5);
            // Its string is on the side of the archer, and towards the body.
            let string = grip(&pose).z_axis;
            assert!(string.y > 0.7 && string.x * if left { 1. } else { -1. } > 0.5);
            // The fist closes around it, and it isn't in the sleeve.
            let string = grip(&pose).transform_point3(Vec3::Z * 1.15 / 16.);
            let [_, fist] = &model.source.bones[lower].boxes[..] else {
                panic!("a lower arm has a sleeve and a fist");
            };
            let far = (string - Vec3::from_array(fist.center)).abs();
            assert!(far.cmplt(Vec3::from_array(fist.size) * 0.5).all(), "{far}");
        }
    }

    #[test]
    fn a_shield_follows_its_arm_without_a_jump_and_never_covers_the_aim() {
        let text = include_str!("../fixtures/dwarves.json");
        let mut catalog: rig::Catalog = serde_json::from_str(text).unwrap();
        let model = Rig::import(catalog.models.remove(0)).unwrap();
        let tall = [rig::Cuboid {
            center: [0.14, 0., 0.07],
            size: [0.06, 0.675, 1.075],
            color: [7; 3],
        }];
        let sizes = [1.375, 1.125];
        for left in [false, true] {
            // The weapon is in the other hand.
            let held = rig::Held {
                left: !left,
                strapped: &tall,
                ..rig::Held::default()
            };
            let mut raised = rig::Pose::resting(&model);
            for (bone, turn) in ShieldArm::bones(&model, left).into_iter().zip([1.8, 1.2]) {
                raised.bones[bone.unwrap()].rotation = Quat::from_rotation_x(turn);
            }
            let mut arm = ShieldArm::default();
            let mut before: Option<[Vec3; 2]> = None;
            for step in 0..200 {
                let up = (step / 40) % 2 == 1;
                let mut pose = if up {
                    raised.clone()
                } else {
                    rig::Pose::resting(&model)
                };
                arm.pose(&model, &mut pose, left, !up, 0.005);
                let shown = model.vertices_of_shield(&pose, &held);
                let (view, own) = arm.own(&model, &pose, left, up.then_some(20.), 0.005);
                let seen = model.own(&view, Mat4::IDENTITY, sizes, &own, Some(&held));
                let seen: Vec<_> = seen.iter().filter(|v| v.paint == shown[0].paint).collect();
                assert_eq!(seen.len(), 36, "its player sees it all the time");
                for vertex in &seen {
                    let [_, y, z] = vertex.position;
                    assert!(y <= 0.1 * z + 1e-4, "it covers the aim at {step}: {y} {z}");
                }
                let middle = |all: &[&Vertex]| {
                    let sum: Vec3 = all.iter().map(|v| Vec3::from_array(v.position)).sum();
                    sum / all.len() as f32
                };
                let at = middle(&shown.iter().collect::<Vec<_>>());
                assert!(
                    at.x * if left { -1. } else { 1. } > 0.,
                    "it is on the wrong side"
                );
                let now = [at, middle(&seen)];
                if let Some(before) = before.filter(|_| step % 40 > 0) {
                    let far = before[0].distance(now[0]).max(before[1].distance(now[1]));
                    assert!(far < 0.1, "{far} blocks in one step at {step}");
                }
                before = Some(now);
            }
        }
    }

    /// Takes a hammer and puts it away again, as others see it: the shield goes around the body in small
    /// steps, never through it, and ends flat on the back with its outer side behind.
    #[test]
    fn a_shield_goes_around_the_body_to_the_back_and_returns() {
        let text = include_str!("../fixtures/dwarves.json");
        let mut catalog: rig::Catalog = serde_json::from_str(text).unwrap();
        let model = Rig::import(catalog.models.remove(0)).unwrap();
        // The handle at the arm, and a board whose upper end sticks out further, as on a tower shield.
        let tall = [rig::Cuboid {
            center: [0.15, 0., 0.15],
            size: [0.06, 0.675, 1.],
            color: [7; 3],
        }];
        let torso = model.role("torso").unwrap();
        let body = &model.source.bones[torso].boxes[0];
        let half = Vec3::from_array(body.size) * 0.5;
        for left in [false, true] {
            let mut held = rig::Held {
                left,
                strapped: &tall,
                ..rig::Held::default()
            };
            let mut arm = ShieldArm::new(false);
            let mut hands = Hands::default();
            let mut before: Option<Vec<Vec3>> = None;
            for step in 0..400 {
                let on_back = (step / 100) % 2 == 0;
                let mut pose = rig::Pose::resting(&model);
                held.back = arm.stow(on_back, 0.005);
                arm.pose(&model, &mut pose, !left, !on_back, 0.005);
                if on_back {
                    let grip = Vec3::new(0., -0.1625, 0.);
                    let hold = (left, grip, CARRIED);
                    hands.pose(&model, &mut pose, hold, Use::Carry, 0.005);
                } else {
                    hands = Hands::default();
                }
                arm.leave(&model, &mut pose, !left, on_back, 0.005);
                let shown = model.vertices_of_shield(&pose, &held);
                let shown: Vec<_> = shown.iter().map(|v| Vec3::from_array(v.position)).collect();
                let chest = model.transforms(&pose)[torso].inverse();
                let middle = shown.iter().sum::<Vec3>() / shown.len() as f32;
                let seen = chest.transform_point3(middle) - Vec3::from_array(body.center);
                assert!(
                    seen.x.abs() > half.x || seen.z > half.z,
                    "in the body at {step}: {seen}"
                );
                if on_back && step % 100 == 99 {
                    assert!(seen.x.abs() < 1e-3 && seen.y.abs() < 1e-3, "{seen}");
                    let seen = shown.iter().map(|at| chest.transform_point3(*at));
                    let (near, far) = seen.fold((f32::MAX, f32::MIN), |(near, far), at| {
                        (near.min(at.z), far.max(at.z))
                    });
                    assert!(near > half.z && far < half.z + 0.15, "{near} to {far}");
                }
                if let Some(before) = before {
                    let far = before.iter().zip(&shown).map(|(a, b)| a.distance(*b));
                    let far = far.fold(0., f32::max);
                    assert!(far < 0.1, "{far} blocks in one step at {step}");
                }
                before = Some(shown);
            }
        }
    }
}
