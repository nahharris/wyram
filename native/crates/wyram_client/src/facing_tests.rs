use super::*;
use crate::faces::Record;
use crate::passages::tests::dice;

/// A stand-in for a packed face: its direction, a place along that axis and a number.
fn face(direction: u32, place: f32, number: u32) -> Record {
    [direction, place.to_bits(), number, 0]
}

fn corner(face: Record) -> [f32; 3] {
    // Other axes must not matter.
    let mut corner = [f32::NAN; 3];
    corner[face[0] as usize / 2] = f32::from_bits(face[1]);
    corner
}

fn sorted(faces: &mut [Record]) -> Groups {
    Groups::sort(faces, |face| face[0], corner)
}

fn drawn(groups: &Groups, faces: &[Record], eye: [f32; 3]) -> Vec<Record> {
    let runs = groups.runs(eye).into_iter();
    runs.flat_map(|run| &faces[run.start as usize..run.end as usize])
        .copied()
        .collect()
}

#[test]
fn an_eye_between_two_faces_of_a_group_keeps_both() {
    for direction in 0..6 {
        for places in [[10.0, 90.0], [90.0, 10.0]] {
            let mut faces = places.map(|place| face(direction, place, 0));
            let groups = sorted(&mut faces);
            let count = |place| drawn(&groups, &faces, [place; 3]).len();
            let [low, high] = if direction % 2 == 0 { [0, 2] } else { [2, 0] };
            assert_eq!([count(0.0), count(50.0), count(100.0)], [low, 2, high]);
        }
    }
}

#[test]
fn faces_without_a_direction_are_always_drawn() {
    let mut faces = [6, 0, 7].map(|direction| face(direction, 10.0, direction));
    let groups = Groups::sort(
        &mut faces,
        |face| face[0],
        |face| {
            assert!(face[0] < 6);
            corner(face)
        },
    );
    assert_eq!(faces.map(|face| face[0]), [0, 6, 7]);
    let behind = drawn(&groups, &faces, [0.0; 3]);
    assert_eq!(behind, &faces[1..]);
}

#[test]
fn far_groups_take_a_draw_each_and_near_ones_share_it() {
    for (between, draws) in [(JOINED, 1), (JOINED + 1, 2)] {
        let mut faces = vec![face(0, 0.0, 0)];
        faces.extend((0..between).map(|number| face(4, 100.0, number)));
        faces.push(face(2, 0.0, 0));
        let runs = sorted(&mut faces).runs([50.0; 3]);
        assert_eq!(runs.iter().filter(|run| !run.is_empty()).count(), draws);
    }
}

#[test]
fn every_face_in_front_of_the_eye_is_drawn_once() {
    let mut dice = dice(277);
    for _ in 0..500 {
        let count = dice(1500) as u32;
        let named = 1 + dice(8);
        let mut faces: Vec<_> = (0..count)
            .map(|number| face(dice(named) as u32, dice(64) as f32, number))
            .collect();
        let before = faces.clone();
        let groups = Groups::sort(
            &mut faces,
            |face| face[0],
            |face| [f32::from_bits(face[1]); 3],
        );
        let mut again = faces.clone();
        again.sort_by_key(|face| face[2]);
        assert_eq!(again, before, "a face is gone or there twice");
        let eye = [(); 3].map(|()| dice(80) as f32 - 8.0);
        let drawn = drawn(&groups, &faces, eye);
        let mut numbers: Vec<_> = drawn.iter().map(|face| face[2]).collect();
        numbers.sort();
        assert!(numbers.is_sorted_by(|a, b| a < b), "a face is drawn twice");
        for [direction, place, number, _] in before {
            let (axis, place) = (direction as usize / 2, f32::from_bits(place));
            let seen = match direction {
                0 | 2 | 4 => eye[axis] > place,
                1 | 3 | 5 => eye[axis] < place,
                _ => true,
            };
            assert!(!seen || numbers.binary_search(&number).is_ok());
        }
    }
}
