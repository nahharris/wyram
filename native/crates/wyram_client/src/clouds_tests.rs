use super::heights::{Order, PASSING};
use super::*;

const USUAL: Heights = Heights([600.0, 750.0, 950.0]);

/// Heights that a plugin may choose, down to the smallest room between them.
fn choices() -> impl Iterator<Item = Heights> {
    [
        [600.0, 750.0, 950.0],
        [1.0, 65.0, 129.0],
        [300.0, 900.0, 4096.0],
        [100.0, 164.0, 2000.0],
    ]
    .into_iter()
    .map(Heights)
}

#[test]
fn layers_have_room_between_them() {
    for heights in choices() {
        let [rain, scattered, veils] = heights.slabs();
        assert!(
            rain.base < rain.top && rain.top < scattered.base,
            "{heights:?}"
        );
        assert!(scattered.base < scattered.top && scattered.top < veils.base);
        assert_eq!(veils.base, veils.top);
    }
    assert!(USUAL.slabs()[RAIN].top > 660.0);
}

#[test]
fn a_layer_is_overhead_below_it_and_gone_above_it() {
    for heights in choices() {
        for slab in heights.slabs() {
            let above = slab.top.max(slab.base + PASSING);
            assert_eq!(overhead(slab, slab.base), 1.0);
            assert_eq!(overhead(slab, slab.base - 500.0), 1.0);
            assert_eq!(overhead(slab, above), 0.0);
            assert_eq!(overhead(slab, above + 500.0), 0.0);
            let mut last = 1.0;
            for step in 0..=400 {
                let eye = slab.base + (above - slab.base) * step as f32 / 400.0;
                let share = overhead(slab, eye);
                assert!((0.0..=1.0).contains(&share));
                assert!((0.0..0.01).contains(&(last - share)), "{eye}");
                last = share;
            }
        }
    }
}

#[test]
fn a_line_of_sight_meets_the_nearest_layer_first() {
    for heights in choices() {
        let slabs = heights.slabs();
        for eye in (-1000..5000).map(|eye| eye as f32 + 0.5) {
            let Order { up, down } = order(slabs, eye);
            // How far up or down the eye has to look to where it enters a layer.
            let above = |i: usize| (slabs[i].base - eye).max(0.0);
            let below = |i: usize| (eye - slabs[i].top).max(0.0);
            for (i, slab) in slabs.iter().enumerate() {
                assert_eq!(i >= up, slab.top >= eye, "{eye}");
                assert_eq!(i < down, slab.base < eye, "{eye}");
            }
            assert!((up + 1..LAYERS).all(|i| above(i - 1) < above(i)));
            assert!((1..down).all(|i| below(i) < below(i - 1)));
        }
    }
}

#[test]
fn every_layer_drifts_on_its_own_and_never_jumps() {
    // One second moves none of them by more than a square, also where the picture repeats.
    let mut seen = [[0.0; 2]; LAYERS];
    for second in 0..20_000 {
        for (layer, last) in seen.iter_mut().enumerate() {
            let now = drift(layer, second as f32);
            for (now, last) in now.iter().zip(last.iter()) {
                assert!((0.0..SIDE as f32).contains(now));
                let step = (now - last).rem_euclid(SIDE as f32);
                assert!(step < 1.0 || step > SIDE as f32 - 0.01, "{layer}: {step}");
            }
            *last = now;
        }
    }
    // Seen from the ground, higher clouds still pass faster.
    let speed = |i: usize| WINDS[i][0].hypot(WINDS[i][1]) / USUAL.0[i];
    assert!(speed(0) < speed(1) && speed(1) < speed(2));
}

#[test]
fn a_layer_covers_as_much_of_the_sky_as_it_is_told() {
    let picture = picture();
    for layer in 0..LAYERS {
        for share in [0.1, 0.35, 0.5, 0.9] {
            let least = 256.0 * (1.0 - share);
            let covered = picture.iter().filter(|v| f32::from(v[layer]) >= least);
            let found = covered.count() as f32 / picture.len() as f32;
            assert!((found - share).abs() < 0.01, "{layer}: {found} {share}");
        }
    }
}

#[test]
fn the_picture_repeats_without_a_seam_and_its_layers_differ() {
    let picture = picture();
    let at =
        |x: usize, z: usize, layer: usize| i32::from(picture[z % SIDE * SIDE + x % SIDE][layer]);
    for layer in 0..LAYERS {
        // Squares on both sides of the seam differ as little as anywhere else.
        let across = |x: usize| -> i32 {
            let steps = (0..SIDE).map(|z| (at(x, z, layer) - at(x + 1, z, layer)).abs());
            steps.sum::<i32>() / SIDE as i32
        };
        assert!(across(SIDE - 1) < 40, "{layer}: {}", across(SIDE - 1));
        let other = (layer + 1) % LAYERS;
        let same =
            (0..SIDE * SIDE).filter(|i| picture[*i][layer].abs_diff(picture[*i][other]) < 13);
        assert!(same.count() < SIDE * SIDE / 5);
    }
}

#[test]
fn storms_flicker_softly_and_strike_upward_now_and_then() {
    let mut strikes = 0;
    let mut flashes = 0;
    let mut last = 0.0;
    // Ten minutes.
    for step in 0..12_000 {
        let seconds = step as f32 * 0.05;
        let Rising { away, light } = flicker(seconds);
        assert!((0.0..=1.0).contains(&light));
        assert!((250.0..1200.0).contains(&away.length()) && away.y == 0.0);
        let begins = light > last + 0.15;
        flashes += u32::from(begins);
        strikes += u32::from(begins && rises(seconds));
        last = light;
    }
    // Far below three flashes in a second, which can cause seizures.
    assert!((150..600).contains(&flashes), "{flashes}");
    assert!((10..120).contains(&strikes), "{strikes}");
}
