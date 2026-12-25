//! Check the game's comparisons on arbitrary rounded crossing times. Like
//! Ray.lean this abstracts division. Unlike a visited whole cell, a box that
//! the line only grazes at a single instant does not count.
use super::{Side, Span, first_face, intersect};

#[kani::proof]
#[kani::unwind(5)]
fn connecting_rays_find_the_first_entry() {
    let from: [f64; 3] = kani::any();
    let by: [f64; 3] = kani::any();
    let low: [f64; 3] = kani::any();
    let high: [f64; 3] = kani::any();
    // Times at the lower and upper planes, in spatial order, not time order.
    let left: [f64; 3] = kani::any();
    let right: [f64; 3] = kani::any();
    let bounds = std::array::from_fn(|i| {
        kani::assume(from[i].is_finite() && by[i].is_finite());
        kani::assume(low[i].is_finite() && high[i].is_finite() && low[i] < high[i]);
        kani::assume(!left[i].is_nan() && !right[i].is_nan());
        Span {
            low: low[i],
            high: high[i],
        }
    });
    let result = first_face(from, by, bounds, |i, plane| {
        assert!(by[i] != 0., "parallel axes cannot divide");
        assert!(plane == low[i] || plane == high[i]);
        if plane == low[i] { left[i] } else { right[i] }
    });

    // Independent predicate for membership at a given instant. A flat axis
    // uses floor ownership. A moving axis owns entry and excludes departure.
    let inside = |t: f64| {
        (0..3).all(|i| {
            if by[i] > 0. {
                left[i] <= t && t < right[i]
            } else if by[i] < 0. {
                right[i] <= t && t < left[i]
            } else {
                low[i] <= from[i] && from[i] < high[i]
            }
        })
    };
    let t: f64 = kani::any();
    kani::assume((0.0..=1.0).contains(&t));
    if inside(t) {
        assert!(
            result.is_some_and(|(entry, _)| entry <= t),
            "missed an entry"
        );
    }
    if let Some((entry, face)) = result {
        assert!(
            (0.0..=1.0).contains(&entry) && inside(entry),
            "hit outside the box"
        );
        let mut first = None;
        for i in 0..3 {
            if first.is_none() {
                if by[i] > 0. && left[i] == entry {
                    first = Some((i, low[i]));
                } else if by[i] < 0. && right[i] == entry {
                    first = Some((i, high[i]));
                }
            }
        }
        assert_eq!(face, first, "wrong entry face");
        assert!(face.is_some() || entry == 0.);
        kani::cover!(entry == 1. && by[1] == 0. && by[2] == 0., "endpoint");
        kani::cover!(entry == 0. && face.is_some(), "on a face");
        kani::cover!(by == [0.; 3], "stationary inside");
    }
}

// Run the complete calculation, including division, on an axial line with
// either sign. Sixteenth starts and endpoints include every core boundary.
#[kani::proof]
#[kani::unwind(5)]
fn connecting_axial_rays_name_the_face() {
    let axis: usize = kani::any();
    kani::assume(axis < 3);
    let w: i32 = kani::any();
    kani::assume((1..=7).contains(&w));
    let start: i32 = kani::any();
    kani::assume((-16..=32).contains(&start));
    let increasing: bool = kani::any();
    let mut from = [0.5; 3];
    let mut by = [0.; 3];
    from[axis] = f64::from(start) / 16.;
    by[axis] = if increasing { 1. } else { -1. };
    let span = Span {
        low: f64::from(8 - w) / 16.,
        high: f64::from(8 + w) / 16.,
    };
    let answer = intersect(from, by, [span; 3]);
    // Signed distance in sixteenths to the entry plane.
    let distance = if increasing {
        8 - w - start
    } else {
        start - (8 + w)
    };
    if distance > 16 || distance <= -2 * w {
        assert!(answer.is_none());
    } else if distance < 0 {
        assert_eq!(answer, Some((from, None)));
    } else {
        let side = if increasing {
            [Side::West, Side::Bottom, Side::North][axis]
        } else {
            [Side::East, Side::Top, Side::South][axis]
        };
        let mut point = from;
        point[axis] = if increasing { span.low } else { span.high };
        assert_eq!(answer, Some((point, Some(side))), "wrong axial hit");
    }
}
