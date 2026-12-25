//! Grappling hooks and their ropes, as snapshots show them. Elixir decides where a hook flies and
//! whether it holds; this only draws it from the hand to the hook.
use crate::{
    replica::Snapshot,
    rig::{Cuboid, cuboid},
    world::{Vertex, VoxelWorld},
};
use glam::{Mat4, Quat, Vec3};
use serde::Deserialize;

/// The rope of a creature with the ability. See `Wyram.Ability.Hook` for the fields.
#[derive(Clone, Copy, Debug, Deserialize, PartialEq)]
#[serde(tag = "state", rename_all = "snake_case")]
pub enum Rope {
    /// The hook is in the hand, and would go this far.
    Ready { range: f32 },
    /// The key is down, and nobody knows yet whether that is a tap. The next hook would go for this
    /// place, or none would fly.
    Waiting {
        range: f32,
        #[serde(default)]
        place: Option<[f32; 3]>,
    },
    Flying {
        hook: [f32; 3],
        way: [f32; 3],
        speed: f32,
        #[serde(default)]
        range: f32,
    },
    Attached {
        hook: [f32; 3],
        way: [f32; 3],
        /// How much rope there is at most.
        length: f32,
        #[serde(default)]
        range: f32,
    },
}
impl Rope {
    /// How far the next hook would go. The rope of a plugin may leave it out while a hook is out.
    pub fn range(&self) -> f32 {
        match *self {
            Self::Ready { range }
            | Self::Waiting { range, .. }
            | Self::Flying { range, .. }
            | Self::Attached { range, .. } => range,
        }
    }

    /// The way that the next hook would fly from these eyes, if any would.
    pub fn next_way(&self, eyes: Vec3, look: Vec3) -> Option<Vec3> {
        match *self {
            Self::Waiting { place, .. } => (Vec3::from_array(place?) - eyes).try_normalize(),
            _ => Some(look),
        }
    }

    pub fn of(state: &Snapshot) -> Option<Self> {
        let shown = state.shown.iter().find(|shown| shown.kind == "rope")?;
        Self::deserialize(&shown.data).ok()
    }
}

/// How thick a rope is, in blocks.
const THICK: f32 = 0.05;
/// The rope that comes toward the eyes gets thinner, or it would cover the view.
const THIN: f32 = 0.008;
/// How far from the eyes it has its full thickness.
const FULL: f32 = 5.;
/// The cosines of the angles between look and hook at which it is gone and at which it is all there.
const LEAVES: [f32; 2] = [0.1, 0.45];
/// Far away it gets thicker by this much per block, or it would break into dots on the screen.
const FAR: f32 = 0.003;
const PIECE: f32 = 0.5;
const PIECES: usize = 64;
/// How much a slack rope hangs down, as a part of its length, and at most.
const SAG: f32 = 0.05;
const DEEPEST: f32 = 1.4;
/// A rope gets straight over the last blocks of its length.
const TIGHTENS: f32 = 3.;
/// How fast it starts to sag, as a part of the way per second.
const SETTLE: f32 = 7.;
/// Seconds in which a hook that let go comes back.
const RETURN: f32 = 0.18;
const FIBER: [[u8; 3]; 2] = [[156, 124, 78], [126, 97, 58]];
const IRON: [u8; 3] = [104, 108, 114];
const EDGE: [u8; 3] = [142, 147, 153];
/// From the tip of the hook to the ring that holds the rope.
const SHAFT: f32 = 0.34;
/// The shaft, the ring and two pieces for each of the four claws.
const PARTS: usize = 10;
pub const MAX_VERTICES: usize = (PIECES + PARTS) * 36;

/// The end of a rope that a creature holds.
#[derive(Clone, Copy)]
pub struct Hand {
    pub place: Vec3,
    /// The eyes and their direction, if this is the edge of the player's own view.
    pub eyes: Option<[Vec3; 2]>,
}
impl Hand {
    /// How much of its thickness a rope to this place has, from 0 to 1. When the hook leaves the view of
    /// the player, only the rope right beside the eyes would be left in it.
    fn shows(&self, tip: Vec3) -> f32 {
        self.eyes.map_or(1., |[eyes, ahead]| {
            let ahead = (tip - eyes).normalize_or_zero().dot(ahead);
            let part = ((ahead - LEAVES[0]) / (LEAVES[1] - LEAVES[0])).clamp(0., 1.);
            part * part * (3. - 2. * part)
        })
    }
}

/// What was drawn of a rope last.
#[derive(Default)]
pub struct Line {
    epoch: u64,
    /// Where the tip was, and which way the hook pointed.
    tip: Option<(Vec3, Vec3)>,
    sag: f32,
    /// How long ago the hook let go.
    returning: f32,
}
impl Line {
    pub fn draw(
        &mut self,
        vertices: &mut Vec<Vertex>,
        state: &Snapshot,
        world: &VoxelWorld,
        hand: Hand,
        [age, dt]: [f32; 2],
    ) {
        if self.epoch != state.epoch {
            *self = Self {
                epoch: state.epoch,
                ..Self::default()
            };
        }
        let rope = Rope::of(state);
        let (tip, way, slack) = match rope {
            Some(Rope::Flying {
                hook, way, speed, ..
            }) => {
                let (hook, way) = (Vec3::from_array(hook), Vec3::from_array(way));
                // A hook goes on between two snapshots, but Elixir says where it holds.
                let ahead = way * speed * age.clamp(0., 0.04);
                let tip = world.ray(hook, ahead).position;
                (tip, way, 0.4)
            }
            Some(Rope::Attached {
                hook, way, length, ..
            }) => {
                let hook = Vec3::from_array(hook);
                let left = length - hook.distance(hand.place);
                let slack = (left / TIGHTENS).clamp(0., 1.);
                (hook, Vec3::from_array(way), slack)
            }
            _ => {
                let Some((tip, way)) = self.tip else {
                    return;
                };
                self.returning += dt / RETURN;
                if self.returning >= 1. {
                    self.tip = None;
                    self.sag = 0.;
                    return;
                }
                let part = self.returning * self.returning;
                self.sag *= 1. - self.returning;
                hook_and_rope(
                    vertices,
                    world,
                    hand,
                    (tip.lerp(hand.place, part), way),
                    [self.sag, hand.shows(tip)],
                );
                return;
            }
        };
        let Some(way) = way.try_normalize() else {
            return;
        };
        let deep = (tip.distance(hand.place) * SAG).min(DEEPEST) * slack;
        self.sag += (deep - self.sag) * (1. - (-SETTLE * dt).exp());
        self.returning = 0.;
        self.tip = Some((tip, way));
        let shows = hand.shows(tip);
        hook_and_rope(vertices, world, hand, (tip, way), [self.sag, shows]);
    }
}

fn hook_and_rope(
    vertices: &mut Vec<Vertex>,
    world: &VoxelWorld,
    hand: Hand,
    (tip, way): (Vec3, Vec3),
    [sag, shows]: [f32; 2],
) {
    if shows <= 0. {
        return;
    }
    let turn = Quat::from_rotation_arc(Vec3::NEG_Z, way);
    hook(vertices, Mat4::from_rotation_translation(turn, tip));
    let (from, to) = (hand.place, tip - way * SHAFT);
    let count = ((from.distance(to) / PIECE).ceil() as usize).clamp(1, PIECES);
    let place = |i: usize| {
        let part = i as f32 / count as f32;
        let line = from.lerp(to, part);
        let hangs = Vec3::Y * (sag * 4. * part * (1. - part));
        above_ground(world, line, line - hangs)
    };
    let mut start = place(0);
    for i in 0..count {
        let end = place(i + 1);
        let along = end - start;
        let Some(way) = along.try_normalize() else {
            continue;
        };
        let far = start.distance(from);
        let near = hand.eyes.map_or(1., |_| (far / FULL).min(1.));
        let thick = (THIN + (THICK - THIN) * near).max(far * FAR) * shows;
        let piece = Cuboid {
            center: [0.; 3],
            // A little longer, so that no gap opens where the rope bends.
            size: [thick, thick, along.length() + thick * 0.5],
            color: FIBER[i % 2],
        };
        let turn = Quat::from_rotation_arc(Vec3::NEG_Z, way);
        let at = Mat4::from_rotation_translation(turn, start + along * 0.5);
        cuboid(vertices, &piece, at);
        start = end;
    }
}

/// A rope goes through terrain, but what only hangs down lies on top of it.
fn above_ground(world: &VoxelWorld, line: Vec3, hangs: Vec3) -> Vec3 {
    let hit = world.ray(line, hangs - line).hit;
    match hit {
        Some(hit) if hit.side.is_some() => {
            let top = (hit.cell[1] + 1) as f32 + THICK * 0.5;
            Vec3::new(hangs.x, top.min(line.y), hangs.z)
        }
        _ => hangs,
    }
}

/// A hook with its tip in the middle, which points toward negative Z.
fn hook(vertices: &mut Vec<Vertex>, at: Mat4) {
    let mut part = |center: [f32; 3], size: [f32; 3], color, turn: Mat4| {
        let part = Cuboid {
            center,
            size,
            color,
        };
        cuboid(vertices, &part, at * turn);
    };
    let middle = Mat4::IDENTITY;
    part([0., 0., SHAFT * 0.5], [0.07, 0.07, SHAFT], IRON, middle);
    part([0., 0., SHAFT], [0.12, 0.12, 0.05], EDGE, middle);
    for side in 0..4 {
        let around = Mat4::from_rotation_z(side as f32 * std::f32::consts::FRAC_PI_2);
        // Each claw goes out from the tip and bends back.
        part([0., 0.1, 0.04], [0.06, 0.2, 0.06], IRON, around);
        part([0., 0.18, 0.12], [0.05, 0.05, 0.14], EDGE, around);
    }
}

#[cfg(test)]
#[path = "rope_tests.rs"]
mod tests;
