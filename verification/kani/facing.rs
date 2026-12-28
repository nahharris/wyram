//! No face that shows its front to the eye is left out. Part of `facing` in the client for Kani
//! only.
use super::*;
use crate::chunk_mesh::FACES;

const NAMED: usize = GROUPS - 1;

fn finite() -> [f32; 3] {
    let point: [f32; 3] = kani::any();
    kani::assume(point.iter().all(|v| v.is_finite()));
    point
}

fn planes() -> [f32; NAMED] {
    let planes: [f32; NAMED] = kani::any();
    kani::assume(planes.iter().all(|v| !v.is_nan()));
    planes
}

/// Whether an eye is in front of a face with this corner. Its normal is an axis.
fn in_front(direction: usize, corner: [f32; 3], eye: [f32; 3]) -> bool {
    let normal = FACES[direction].0;
    (0..3).any(|axis| match normal[axis] {
        1 => eye[axis] > corner[axis],
        -1 => eye[axis] < corner[axis],
        _ => false,
    })
}

/// One step of `sort` from any faces before it. So a group is left out only if the eye is behind
/// each of its faces, however many there are.
#[kani::proof]
fn a_group_shows_every_face_in_front_of_the_eye() {
    let mut groups = Groups {
        ends: kani::any(),
        planes: planes(),
    };
    let before = groups;
    let direction: usize = kani::any();
    kani::assume(direction < 6);
    let (corner, eye) = (finite(), finite());
    let own = group(direction as u32);
    assert!(own < NAMED, "a direction without a group");
    groups.widen(own, corner);
    if in_front(direction, corner, eye) {
        assert!(
            groups.shows(own, eye),
            "a face in front of the eye is left out"
        );
    }
    for other in 0..GROUPS {
        assert!(
            groups.shows(other, eye) || !before.shows(other, eye),
            "one more face hides those before it"
        );
        kani::cover!(!groups.shows(other, eye), "a group that is left out");
    }
    kani::cover!(
        before.shows(own, eye) && !in_front(direction, corner, eye),
        "an eye between two faces of a group"
    );
}

#[kani::proof]
fn faces_without_a_direction_are_always_shown() {
    let direction: u32 = kani::any();
    kani::assume(direction >= 6);
    let groups = Groups {
        ends: kani::any(),
        planes: planes(),
    };
    assert!(group(direction) == NAMED);
    assert!(groups.shows(NAMED, kani::any()), "a face is left out");
}

/// Any number of faces in each group, and any groups that the eye sees.
#[kani::proof]
fn every_face_of_a_shown_group_is_drawn_once() {
    let groups = Groups {
        ends: kani::any(),
        planes: planes(),
    };
    kani::assume(groups.ends.is_sorted());
    let eye = finite();
    let face: u32 = kani::any();
    let mut shown = false;
    let mut start = 0;
    for (group, end) in groups.ends.into_iter().enumerate() {
        shown |= (start..end).contains(&face) && groups.shows(group, eye);
        start = end;
    }
    let mut draws = 0;
    let mut last = 0;
    let mut parts = 0;
    for run in groups.runs(eye) {
        if run.is_empty() {
            continue;
        }
        assert!(run.start >= last, "two draws overlap");
        last = run.end;
        parts += 1;
        draws += u32::from(run.contains(&face));
    }
    assert!(last <= groups.ends[GROUPS - 1], "a draw leaves the mesh");
    assert!(draws <= 1, "a face is drawn twice");
    assert!(draws == 1 || !shown, "a shown face is left out");
    kani::cover!(parts == 3, "three draws");
    kani::cover!(draws == 1 && !shown, "hidden faces between two groups");
    kani::cover!(draws == 0 && face < last, "a face is left out");
}

/// `sort` moves each face into the range of its group and changes none.
#[kani::proof]
#[kani::unwind(9)]
fn sorted_faces_lie_in_their_group() {
    const FACES: usize = 3;
    let directions: [u8; FACES] = kani::any();
    kani::assume(directions.iter().all(|direction| *direction < 8));
    let mut faces = [0, 1, 2].map(|i| [directions[i].into(), i as u32, 0, 0]);
    let groups = Groups::sort(&mut faces, |face| face[0], |_| [0.0; 3]);
    let mut there = [false; FACES];
    let mut start = 0;
    for (at, end) in groups.ends.into_iter().enumerate() {
        assert!(start <= end);
        for (i, face) in faces.iter().enumerate() {
            if (start..end).contains(&(i as u32)) {
                assert!(group(face[0]) == at, "a face lies in another group");
            }
        }
        start = end;
    }
    assert!(start == FACES as u32, "a face lies in no group");
    for face in faces {
        for (number, there) in there.iter_mut().enumerate() {
            if face[1] == number as u32 {
                assert!(!*there, "a face is there twice");
                assert!(face[0] == u32::from(directions[number]), "another face");
                *there = true;
            }
        }
    }
    assert!(there == [true; FACES], "a face is gone");
    kani::cover!(directions == [3, 7, 0], "the other way around");
}
