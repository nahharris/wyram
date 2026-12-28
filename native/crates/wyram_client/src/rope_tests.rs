//! What a player sees of ropes and hooks: every check reads drawn vertices.
use crate::{
    camera::View,
    characters::Scene,
    replica::{Replica, Snapshot},
    world::VoxelWorld,
};
use glam::Vec3;
use serde_json::{Value, json};

const HOOK: Vec3 = Vec3::new(0.5, 9., -11.);
/// The near side of a wall at z = -12, and ground at y = 0.
fn world() -> VoxelWorld {
    let mut world = VoxelWorld::default();
    for x in -1..=0 {
        for y in -1..=1 {
            for z in -2..=1 {
                let blocks = (0..wyram_core::BLOCK_COUNT as i32).flat_map(|at| {
                    let solid = y * 16 + at / 256 < 0 || z * 16 + at / 16 % 16 == -13;
                    u16::from(solid).to_le_bytes()
                });
                assert!(world.receive_packed([x, y, z], 1, blocks.collect()));
            }
        }
    }
    world
}
fn rope(data: Value) -> Value {
    json!([{"kind": "glow", "data": {"size": 3}}, {"kind": "rope", "data": data}])
}
fn attached(hook: Vec3, length: f32) -> Value {
    let way = (hook - Vec3::new(0.5, 1., 0.5)).normalize().to_array();
    rope(json!({"state":"attached","hook":hook.to_array(),"way":way,"length":length}))
}
fn ready() -> Value {
    rope(json!({"state":"ready","range":32.0}))
}
fn waiting() -> Value {
    rope(json!({"state":"waiting","range":32.0,"place":[0.5,1.6,-9.0]}))
}
fn snapshot(id: &str, sequence: u64, shown: Value) -> Snapshot {
    serde_json::from_value(json!({"id":id,"model":"person","x":0.5,"y":1.6,"z":0.5,
        "feet":[0.5,0.,0.5],"velocity":[0.,0.,0.],"radius":0.28,"height":1.8,"eye_height":1.6,
        "yaw":0.,"pitch":0.,"sequence":sequence,"epoch":0,"unavailable":false,"grounded":true,
        "shown":shown}))
    .unwrap()
}

struct Stage {
    scene: Scene,
    player: Replica,
    world: VoxelWorld,
    view: View,
    sequence: u64,
}
impl Stage {
    fn new() -> Self {
        // The box of the body has its right hand at the bottom of the arm, 0.8 above the feet.
        let model = json!({"id":"person","base_height":1.8,"capabilities":[],
            "attachments":{"left_hand":"left","right_hand":"arm"},"bones":[
            {"name":"body","parent":null,"role":"root","pivot":[0,0,0],"boxes":[
                {"center":[0,0.9,0],"size":[0.4,1.8,0.3],"color":[9,9,9]}]},
            {"name":"left","parent":"body","role":"left_lower_arm","pivot":[-0.4,1.2,0],"boxes":[
                {"center":[0,-0.2,0],"size":[0.1,0.4,0.1],"color":[9,9,9]}]},
            {"name":"arm","parent":"body","role":"right_lower_arm","pivot":[0.4,1.2,0],"boxes":[
                {"center":[0,-0.2,0],"size":[0.1,0.4,0.1],"color":[9,9,9]}]}]});
        let mut scene = Scene::default();
        scene.models(vec![serde_json::from_value(model).unwrap()], vec![]);
        Self {
            scene,
            player: Replica::default(),
            world: world(),
            view: View {
                position: Vec3::new(0.5, 1.6, 0.5),
                direction: Vec3::NEG_Z,
                show_player: true,
            },
            sequence: 0,
        }
    }
    fn tell(&mut self, shown: Value) {
        self.sequence += 1;
        let player = self
            .scene
            .receive(vec![snapshot("player", self.sequence, shown)]);
        self.player.accept(player.unwrap());
    }
    /// All vertices that are seen, without the 108 of the player's body.
    fn frame(&mut self) -> Vec<Vec3> {
        let (vertices, seen) =
            self.scene
                .vertices(&self.player, &self.world, &self.view, 90., 0.02);
        let body = if self.view.show_player { 108 } else { 0 };
        let places = vertices[..seen - body].iter();
        places.map(|v| Vec3::from_array(v.position)).collect()
    }
    fn after(&mut self, seconds: f32) -> Vec<Vec3> {
        let frames = (seconds / 0.02).round() as usize;
        (0..frames).map(|_| self.frame()).last().unwrap()
    }
}
fn nearest(vertices: &[Vec3], to: Vec3) -> f32 {
    let gaps = vertices.iter().map(|v| v.distance(to));
    gaps.fold(f32::INFINITY, f32::min)
}
const HAND: Vec3 = Vec3::new(0.9, 0.8, 0.5);
/// How far the middle of the rope hangs below the straight line.
fn sag(vertices: &[Vec3], hook: Vec3) -> f32 {
    let middle = HAND.lerp(hook, 0.5);
    let beside = |v: &&Vec3| (v.z - middle.z).abs() < 0.6;
    let low = vertices.iter().filter(beside).map(|v| v.y);
    middle.y - low.fold(f32::INFINITY, f32::min)
}

#[test]
fn selected_piece_follows_the_chosen_hand_in_both_views() {
    use crate::paint::{Paint, Palette};
    let mut stage = Stage::new();
    stage.tell(ready());
    let red = [201, 12, 5];
    let blue = [8, 11, 211];
    let palette = Palette::new(
        &[(1, red), (2, blue)].into(),
        &Default::default(),
        &Default::default(),
        0,
    );
    stage.scene.pieces = palette.pieces;
    for show in [false, true] {
        stage.view.show_player = show;
        for left in [false, true] {
            stage.scene.left_handed = left;
            // What is held in first person is relative to the eye already.
            let eye = if show {
                stage.view.position
            } else {
                Vec3::ZERO
            };
            for (selection, color) in [(Some(1), red), (Some(2), blue), (None, red)] {
                stage.scene.selected = selection;
                let (vertices, seen) =
                    stage
                        .scene
                        .vertices(&stage.player, &stage.world, &stage.view, 70., 0.02);
                if selection.is_none() {
                    assert_eq!(seen, if show { 108 } else { 0 });
                    continue;
                }
                let piece: Vec<_> = vertices[..seen]
                    .iter()
                    .filter(|v| v.paint == Paint::plain(color))
                    .collect();
                assert!(!piece.is_empty());
                if !show {
                    let bottom = piece.iter().any(|v| {
                        let p = Vec3::from_array(v.position) - eye;
                        p.y < p.z * 0.7002
                    });
                    assert!(bottom, "held block must cross the bottom edge");
                }
                for vertex in piece {
                    let p = Vec3::from_array(vertex.position) - eye;
                    assert_eq!(p.x < 0., left);
                    if !show {
                        assert!(p.z < -0.05 && p.y < 0.);
                        let x = p.x.abs() / (-p.z * 0.7002 * 4. / 3.);
                        assert!((0.2..0.98).contains(&x), "{x}");
                    }
                }
            }
        }
    }
}

#[test]
fn a_thin_cutout_keeps_its_top_and_bottom_when_switching_hands() {
    use crate::paint::{PIXELS, Paint, Piece};
    let mut stage = Stage::new();
    stage.tell(ready());
    let mut faces = [[[255, 0, 255]; PIXELS]; 3];
    faces[0][0] = [100, 1, 2];
    faces[2][0] = [3, 4, 200];
    stage.scene.pieces.insert(1, Piece::new(faces, 0.5, true));
    stage.scene.selected = Some(1);
    for left in [false, true] {
        stage.scene.left_handed = left;
        let (vertices, seen) =
            stage
                .scene
                .vertices(&stage.player, &stage.world, &stage.view, 70., 0.02);
        let face = |color| {
            vertices[..seen]
                .iter()
                .filter(|v| v.paint == Paint::plain(color))
                .map(|v| Vec3::from_array(v.position))
                .collect::<Vec<_>>()
        };
        let top = face([100, 1, 2]);
        let bottom = face([3, 4, 200]);
        assert_eq!((top.len(), bottom.len()), (6, 6));
        assert!((top[0].y - bottom[0].y - 1.8 * 0.21 * 0.5).abs() < 1e-5);
        for (quad, sign) in [(top, 1.), (bottom, -1.)] {
            assert!((quad[1] - quad[0]).cross(quad[2] - quad[0]).y * sign > 0.);
        }
    }
}

#[test]
fn held_block_hugs_the_corner_and_clears_the_carousel_through_sway() {
    let mut stage = Stage::new();
    stage.tell(ready());
    stage.view.show_player = false;
    stage.scene.selected = Some(1);
    stage.scene.pieces.insert(
        1,
        crate::paint::Piece::new([[[128; 3]; crate::paint::PIXELS]; 3], 1., false),
    );
    for [w, h] in [[480., 360.], [960., 540.]] {
        for left in [false, true] {
            stage.scene.left_handed = left;
            stage.scene.aspect = w / h;
            let mut hud = crate::hud::Hud::new(Default::default());
            hud.settings.left_handed = left;
            stage.scene.hand_inset = hud.hand_inset() / w;
            hud.settings.minimap = crate::settings::Visibility::Dynamic;
            assert_eq!(stage.scene.hand_inset, hud.hand_inset() / w);
            for sway in [-0.018, 0., 0.018] {
                stage.scene.bob = [if sway == 0. { 0. } else { 0.032 }, sway];
                let (vertices, _) =
                    stage
                        .scene
                        .vertices(&stage.player, &stage.world, &stage.view, 90., 0.02);
                let mut low = glam::Vec2::splat(f32::INFINITY);
                let mut high = -low;
                for index in stage.scene.foreground.clone() {
                    let p = Vec3::from_array(vertices[index as usize].position);
                    assert_eq!(p.x < 0., left);
                    // Distance from the hand-side edge and height above the bottom.
                    let point = glam::vec2(w - h * p.x.abs() / -p.z, h + h * p.y / -p.z) * 0.5;
                    low = low.min(point);
                    high = high.max(point);
                }
                if sway == 0. {
                    // Resting heights in pixels before lowering the hand.
                    let previous = match (left, w as u32) {
                        (true, 480) => 110.6,
                        (false, 480) => 131.4,
                        _ => 197.1,
                    };
                    assert!(
                        (0.85..=0.90).contains(&(high.y / previous)),
                        "{w} left={left} {high}"
                    );
                }
                // Only the left corner has to clear the carousel at 40.
                let clearance = match (left, w as u32) {
                    (true, 480) => 44.0..65.0,
                    (true, _) => 44.0..74.0,
                    _ => 0.0..40.0,
                };
                assert!(
                    clearance.contains(&low.x),
                    "{w} left={left} bounds {low} {high}"
                );
                assert!(high.x < w * 0.5 - 8., "keep the crosshair clear");
                assert!(
                    low.y < 0. && high.y > h * 0.22,
                    "large and cropped at the bottom {w} {left} {low} {high}"
                );
            }
        }
    }
}

#[test]
fn first_person_shades_only_the_block_and_keeps_its_frame_through_zoom() {
    use crate::paint::{PIXELS, Paint, Piece};
    let mut stage = Stage::new();
    stage.tell(ready());
    stage.view.show_player = false;
    stage.scene.selected = Some(1);
    stage
        .scene
        .pieces
        .insert(1, Piece::new([[[128; 3]; PIXELS]; 3], 1., false));
    for aspect in [4. / 3., 16. / 9., 21. / 9.] {
        stage.scene.aspect = aspect;
        let mut reference = None;
        for left in [false, true] {
            stage.scene.left_handed = left;
            for fov in [50_f32, 70., 110.] {
                let (vertices, seen) =
                    stage
                        .scene
                        .vertices(&stage.player, &stage.world, &stage.view, fov, 0.02);
                let mut shades = std::collections::BTreeSet::new();
                let mut low = glam::Vec2::splat(f32::INFINITY);
                let mut high = -low;
                for v in &vertices[..seen] {
                    assert_ne!(v.paint, Paint::plain([9; 3]), "visible arm");
                    shades.insert(v.paint);
                    let p = Vec3::from_array(v.position);
                    let screen = glam::vec2(p.x.abs() / aspect, -p.y)
                        / (-p.z * (fov.to_radians() * 0.5).tan());
                    low = low.min(screen);
                    high = high.max(screen);
                }
                assert!(shades.len() >= 3, "top and sides need distinct shading");
                assert!(low.x > 0.2 && high.x < 1. && high.x > 0.88);
                assert!((0.18..0.4).contains(&low.y) && high.y > 1.);
                let bounds = [low.x, low.y, high.x, high.y];
                for (a, b) in bounds.into_iter().zip(*reference.get_or_insert(bounds)) {
                    assert!((a - b).abs() < 0.001, "framing changed with hand or FOV");
                }
            }
        }
    }
}

#[test]
fn reeling_reaches_overhead_with_the_chosen_arm() {
    for left in [false, true] {
        let mut stage = Stage::new();
        let catalog: crate::rig::Catalog =
            serde_json::from_str(include_str!("fixtures/dwarves.json")).unwrap();
        stage.scene.models(catalog.models, catalog.poses);
        stage.scene.left_handed = left;
        let mut player = snapshot("player", 1, attached(HOOK, 12.));
        player.model = "wyram:player".into();
        player.grounded = false;
        player.pose = Some(
            serde_json::from_value(json!({"id":"wyram:reel","elapsed":0.5,"part":0.5})).unwrap(),
        );
        stage.player.accept(player);
        let (vertices, seen) =
            stage
                .scene
                .vertices(&stage.player, &stage.world, &stage.view, 70., 0.02);
        let start = vertices[..seen]
            .iter()
            .filter(|v| v.paint == crate::paint::Paint::plain([156, 124, 78]))
            .map(|v| Vec3::from_array(v.position))
            .min_by(|a, b| a.y.total_cmp(&b.y))
            .unwrap();
        assert!(start.y > 1.45 && (start.x < 0.5) == left, "{left}: {start}");
    }
}

#[test]
fn left_hand_moves_the_rope_origin_but_keeps_the_hook() {
    let mut stage = Stage::new();
    stage.scene.left_handed = true;
    stage.tell(attached(HOOK, 32.));
    let rope = stage.after(0.5);
    assert!(nearest(&rope, Vec3::new(0.1, 0.8, 0.5)) < 0.06);
    assert!(nearest(&rope, HOOK) < 0.15);
    stage.view.show_player = false;
    let rope = stage.frame();
    assert!(nearest(&rope, Vec3::new(0.18, 1.16, 0.1)) < 0.06);
    assert!(nearest(&rope, HOOK) < 0.15);
}

#[test]
fn next_to_a_weapon_the_rope_hangs_from_the_other_hand() {
    for left in [false, true] {
        let mut stage = Stage::new();
        stage.scene.left_handed = left;
        let sword = serde_json::from_value(json!({"id": "sword", "boxes": []})).unwrap();
        stage.scene.weapons.insert("sword".into(), sword);
        let mut player = snapshot("player", 1, attached(HOOK, 32.));
        player.weapon = Some("sword".into());
        stage.player.accept(player);
        let rope = stage.after(0.5);
        let hands = [Vec3::new(0.1, 0.8, 0.5), HAND];
        assert!(nearest(&rope, hands[usize::from(left)]) < 0.06);
        assert!(nearest(&rope, hands[usize::from(!left)]) > 0.3);
        stage.view.show_player = false;
        let near = |x: f32| Vec3::new(x, 1.16, 0.1);
        let rope = stage.frame();
        let [own, other] = if left { [0.18, 0.82] } else { [0.82, 0.18] };
        assert!(nearest(&rope, near(other)) < 0.06 && nearest(&rope, near(own)) > 0.3);
        assert!(nearest(&rope, HOOK) < 0.15);
    }
}

#[test]
fn a_rope_goes_from_the_hand_to_the_hook() {
    let mut stage = Stage::new();
    stage.tell(ready());
    assert!(stage.frame().is_empty(), "nothing hangs around unused");
    stage.tell(attached(HOOK, 32.));
    let rope = stage.after(0.5);
    assert!(nearest(&rope, HAND) < 0.06, "{}", nearest(&rope, HAND));
    assert!(nearest(&rope, HOOK) < 0.15, "{}", nearest(&rope, HOOK));
    // There is no gap on the way.
    let mut far: Vec<_> = rope.iter().map(|v| v.distance(HAND)).collect();
    far.sort_by(f32::total_cmp);
    assert!(far.windows(2).all(|pair| pair[1] - pair[0] < 0.8));
}

#[test]
fn a_slack_rope_sags_smoothly_and_a_tight_one_is_straight() {
    let mut stage = Stage::new();
    stage.tell(attached(HOOK, 32.));
    let mut before = sag(&stage.frame(), HOOK);
    let first = before;
    for _ in 0..60 {
        let now = sag(&stage.frame(), HOOK);
        assert!((now - before).abs() < 0.12, "{before} {now}");
        before = now;
    }
    assert!(before > first + 0.3, "{first} {before}");
    stage.tell(attached(HOOK, HOOK.distance(HAND)));
    let tight = sag(&stage.after(1.), HOOK);
    assert!(tight < 0.45, "{tight}");
}

#[test]
fn a_slack_rope_lies_on_the_ground_instead_of_below_it() {
    let mut stage = Stage::new();
    let low = Vec3::new(0.5, 0.3, -12.);
    stage.tell(attached(low, 32.));
    let rope = stage.after(1.);
    let deepest = rope.iter().map(|v| v.y).fold(f32::INFINITY, f32::min);
    assert!(deepest > -0.05 && deepest < 0.2, "{deepest}");
}

#[test]
fn a_flying_hook_moves_on_between_snapshots_but_not_into_a_wall() {
    let mut stage = Stage::new();
    let flying =
        |z: f32| rope(json!({"state":"flying","hook":[0.5,1.6,z],"way":[0,0,-1],"speed":60.}));
    let tip = |vertices: Vec<Vec3>| vertices.iter().map(|v| v.z).fold(f32::INFINITY, f32::min);
    stage.tell(flying(-4.));
    let first = tip(stage.frame());
    std::thread::sleep(std::time::Duration::from_millis(15));
    let next = tip(stage.frame());
    assert!(first < -3.9 && first > -5.2, "{first}");
    assert!(next < first - 0.6 && next > -6.5, "{first} {next}");
    stage.tell(flying(-11.9));
    std::thread::sleep(std::time::Duration::from_millis(15));
    let wall = tip(stage.frame());
    assert!(wall < -11.8 && wall > -12.1, "{wall}");
}

#[test]
fn a_hook_that_lets_go_comes_back_and_is_gone() {
    // Also while the key is down and the next hook hasn't been thrown.
    for shown in [ready, waiting] {
        comes_back(shown);
    }
}
fn comes_back(shown: fn() -> Value) {
    let mut stage = Stage::new();
    stage.tell(attached(HOOK, 32.));
    stage.after(0.5);
    stage.tell(shown());
    let mut last = f32::INFINITY;
    let mut frames = 0;
    loop {
        let rope = stage.frame();
        if rope.is_empty() {
            break;
        }
        let far = rope.iter().map(|v| v.distance(HAND)).fold(0., f32::max);
        assert!(far <= last + 0.01, "{far} {last}");
        (last, frames) = (far, frames + 1);
        assert!(frames < 25, "it takes less than half a second");
    }
    assert!(frames > 3, "it doesn't vanish at once");

    // Nothing comes back after a teleport.
    stage.tell(attached(HOOK, 32.));
    stage.after(0.5);
    let mut moved = snapshot("player", 1, shown());
    moved.epoch = 1;
    stage.player.accept(moved);
    assert!(stage.frame().is_empty());
}

#[test]
fn a_player_in_first_person_sees_the_rope_come_from_below_the_view() {
    let mut stage = Stage::new();
    stage.view.show_player = false;
    stage.tell(attached(HOOK, 32.));
    let rope = stage.after(0.5);
    assert!(nearest(&rope, HOOK) < 0.15);
    // With a view of 90 degrees the edge is as far down as ahead.
    let start = rope
        .iter()
        .min_by(|a, b| {
            a.distance(stage.view.position)
                .total_cmp(&b.distance(stage.view.position))
        })
        .unwrap();
    let seen = *start - stage.view.position;
    assert!(-seen.y >= -seen.z, "{seen}");
    assert!(seen.x > 0.1 && -seen.z > 0.1, "{seen}");
    // Close to the eye it is thin.
    let thick = |z: f32| {
        let near = rope.iter().filter(|v| (v.z - z).abs() < 0.3);
        let side: Vec<_> = near.map(|v| v.x).collect();
        side.iter().fold(f32::MIN, |a, b| a.max(*b)) - side.iter().fold(f32::MAX, |a, b| a.min(*b))
    };
    assert!(thick(0.2) < 0.4);
    // The body and nothing else throws only a shadow.
    let (all, seen) = stage
        .scene
        .vertices(&stage.player, &stage.world, &stage.view, 90., 0.02);
    assert_eq!(all.len() - seen, 108);
}

#[test]
fn a_rope_over_the_head_never_crosses_right_before_the_eyes() {
    // On a swing the hook goes from ahead of the player over the head to behind it.
    let mut ahead = 0;
    for aside in [-9., -4., -1., 0., 1., 4., 9.] {
        for step in 0..=24 {
            let angle = step as f32 / 24. * std::f32::consts::PI;
            let mut stage = Stage::new();
            stage.view.show_player = false;
            let hook = Vec3::new(aside, 10. * angle.sin(), -10. * angle.cos());
            let hook = stage.view.position + hook;
            stage.tell(attached(hook, 0.));
            stage.frame();
            for released in [false, true] {
                if released {
                    stage.tell(ready());
                }
                let rope = stage.frame();
                for side in rope.chunks(3) {
                    for (from, to) in [(0, 1), (1, 2), (2, 0)] {
                        for part in 0..=20 {
                            let place = side[from].lerp(side[to], part as f32 / 20.);
                            let [x, y, z] = (place - stage.view.position).to_array();
                            let seen = z < -0.05 && x.abs() < -z * 1.8 && y.abs() < -z;
                            assert!(!seen || z < -0.3, "{hook} {released}: {place}");
                            ahead += usize::from(seen);
                        }
                    }
                }
            }
        }
    }
    assert!(ahead > 1000);
}

#[test]
fn everyone_sees_the_ropes_of_others() {
    let mut stage = Stage::new();
    stage.view.show_player = false;
    let mut count = |shown: Value| {
        stage.sequence += 1;
        let others = vec![
            snapshot("player", stage.sequence, ready()),
            snapshot("other", stage.sequence, shown),
        ];
        let player = stage.scene.receive(others).unwrap();
        stage.player.accept(player);
        let (_, seen) = stage
            .scene
            .vertices(&stage.player, &stage.world, &stage.view, 90., 0.02);
        seen
    };
    assert_eq!(count(ready()), 108);
    assert!(count(attached(HOOK, 32.)) > 108 + 20 * 36);
}

#[test]
fn a_rope_that_makes_no_sense_is_not_drawn() {
    let mut stage = Stage::new();
    for data in [
        json!({}),
        json!({"state":"attached"}),
        json!({"state":"flying","hook":[0,0],"way":[0,0,-1],"speed":60}),
        json!({"state":"stuck","hook":[0,0,0]}),
        json!({"state":"attached","hook":[0.5,9e5,0.5],"way":[0,0,0],"length":3}),
    ] {
        stage.tell(rope(data));
        let drawn = stage.frame();
        assert!(drawn.iter().all(|v| v.is_finite()), "{drawn:?}");
        assert!(drawn.len() < 100 * 36);
    }
}
