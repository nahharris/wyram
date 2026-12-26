//! The last hit that a creature shows, as text above its head. The practice dummies do so. Elixir
//! measures the hit, and this only says it.
use crate::replica::Snapshot;
use glam::{Mat4, Vec3};
use serde::Deserialize;

/// From further away the text would hide the creature.
const FAR: f32 = 24.;
/// How far above the head it stands, in blocks.
const ABOVE: f32 = 0.35;

/// What a creature publishes under `:hit`.
#[derive(Debug, Deserialize)]
struct Hit {
    part: String,
    kind: String,
    /// A fraction of full health.
    harm: f32,
    /// What the closing speed made of it, from 1 to 2.
    speed: f32,
    /// The speed that it gave to the body, in blocks per second.
    push: f32,
    count: u64,
}

pub struct Label {
    /// From the middle of the window to the right and down, in halves of its height.
    pub place: [f32; 2],
    pub lines: [String; 3],
}

/// Where a place in the world is on the screen, unless it is behind the eye. `up` leans the view,
/// and `field_of_view` is in degrees.
pub fn on_screen(
    [eye, direction, up]: [Vec3; 3],
    field_of_view: f32,
    place: Vec3,
) -> Option<[f32; 2]> {
    let to = Mat4::look_to_rh(eye, direction, up).transform_point3(place);
    let height = -to.z * (field_of_view.to_radians() * 0.5).tan();
    (to.z < -0.05).then(|| [to.x / height, -to.y / height])
}

/// The label of a creature whose feet are drawn here, if it shows a hit.
pub fn label(state: &Snapshot, feet: Vec3, view: [Vec3; 3], field_of_view: f32) -> Option<Label> {
    let shown = state.shown.iter().find(|shown| shown.kind == "hit")?;
    let hit = Hit::deserialize(&shown.data).ok()?;
    if feet.distance(view[0]) > FAR {
        return None;
    }
    let head = feet + Vec3::Y * (state.height + ABOVE);
    Some(Label {
        place: on_screen(view, field_of_view, head)?,
        lines: [
            format!("{} {}", capital(&hit.part), hit.kind),
            format!("Harm {:.0}%  Speed x{:.1}", hit.harm * 100., hit.speed),
            format!("Push {:.1}  Hit {}", hit.push, hit.count),
        ],
    })
}

fn capital(word: &str) -> String {
    let mut letters = word.chars();
    letters.next().map_or_else(String::new, |first| {
        first.to_uppercase().chain(letters).collect()
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    fn dummy(shown: serde_json::Value) -> Snapshot {
        serde_json::from_value(json!({"id":"dummy","x":0.0,"y":1.25,"z":-5.0,
            "feet":[0.0,0.0,-5.0],"velocity":[0.0,0.0,0.0],"radius":0.3,"height":1.5,
            "eye_height":1.25,"yaw":0.0,"pitch":0.0,"sequence":1,"epoch":1,
            "unavailable":false,"shown":shown}))
        .unwrap()
    }

    #[test]
    fn a_hit_is_written_above_the_head_that_took_it() {
        let hit = json!([{"kind":"hit","data":{"part":"head","kind":"blunt","harm":0.124,
            "speed":1.52,"push":4.0,"count":7}}]);
        let view = [Vec3::new(0., 1.2, 0.), Vec3::NEG_Z, Vec3::Y];
        let at = |z| label(&dummy(hit.clone()), Vec3::new(0., 0., z), view, 70.);
        let label = at(-5.).unwrap();
        assert_eq!(
            label.lines,
            ["Head blunt", "Harm 12%  Speed x1.5", "Push 4.0  Hit 7"]
        );
        assert!(label.place[0].abs() < 1e-4 && label.place[1] < 0.);
        assert!(at(5.).is_none(), "behind the eye");
        assert!(at(-30.).is_none(), "far away");
    }

    #[test]
    fn a_creature_that_shows_no_hit_has_no_label() {
        let view = [Vec3::ZERO, Vec3::NEG_Z, Vec3::Y];
        for shown in [json!([]), json!([{"kind":"hit","data":{"part":"head"}}])] {
            assert!(label(&dummy(shown), Vec3::NEG_Z * 5., view, 70.).is_none());
        }
    }
}
