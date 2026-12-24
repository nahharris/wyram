use super::*;
use serde_json::{Value, json};

fn snapshot(changes: &Value) -> Snapshot {
    let mut state = json!({"id":"player","x":0.,"y":1.125,"z":0.,"feet":[0.,0.,0.],"velocity":[0.,0.,0.],
        "radius":0.375,"height":1.375,"eye_height":1.125,"yaw":0.,"pitch":0.,"sequence":1,
        "epoch":1,"unavailable":false,"grounded":true});
    for (key, value) in changes.as_object().unwrap() {
        state[key] = value.clone();
    }
    serde_json::from_value(state).unwrap()
}
fn moving(speed: f32) -> Snapshot {
    snapshot(&json!({"velocity":[0., 0., -speed]}))
}
fn falling(speed: f32) -> Snapshot {
    snapshot(&json!({"velocity":[0., -speed, 0.], "grounded":false}))
}
/// What the camera does after moving evenly for this long.
fn settled(speed: f32) -> Feel {
    let mut effects = Effects::default();
    let state = moving(speed);
    for _ in 0..120 {
        effects.advance(Some(&state), None, true, 1. / 60.);
    }
    effects.feel()
}
/// How far the eye drops in each frame after an impact.
fn landing(impact: f32, rate: f32) -> Vec<f32> {
    let mut effects = Effects::default();
    effects.advance(Some(&falling(impact)), None, true, 1. / rate);
    let still = snapshot(&json!({}));
    let frames = 0..rate as usize;
    frames
        .map(|_| {
            effects.advance(Some(&still), None, true, 1. / rate);
            effects.feel().dip
        })
        .collect()
}
fn deepest(drops: &[f32]) -> f32 {
    drops.iter().copied().fold(0., f32::max)
}

#[test]
fn the_view_widens_with_the_real_speed_and_clearly_at_a_run() {
    for calm in [0., 2., 5.] {
        assert_eq!(settled(calm).zoom, 1., "{calm}");
        assert_eq!(settled(calm).back, 1., "{calm}");
    }
    let degrees = |speed| settled(speed).field_of_view(70.) - 70.;
    assert!((8. ..12.).contains(&degrees(10.)), "{}", degrees(10.));
    let growing: Vec<_> = [5., 7., 10., 15., 20., 25., 30.].map(degrees).to_vec();
    assert!(growing.is_sorted_by(|a, b| b - a > 0.5), "{growing:?}");
    assert!(growing[6] < 25.);
    // Also for a player who likes it wide already.
    assert!(settled(30.).field_of_view(110.) < 130.);
    assert!(settled(10.).back > 1.05 && settled(30.).back < 1.5);

    // A run-up builds it up with the speed, and a wall ends it within a moment.
    let mut effects = Effects::default();
    let mut before = 1.;
    for frame in 1..=36 {
        effects.advance(Some(&moving(frame as f32 / 3.6)), None, true, 1. / 60.);
        let zoom = effects.feel().zoom;
        assert!(zoom >= before && zoom - before < 0.02);
        before = zoom;
    }
    assert!(before > 1.1);
    for _ in 0..30 {
        effects.advance(Some(&moving(0.)), None, true, 1. / 60.);
        assert!(before - effects.feel().zoom < 0.05);
        before = effects.feel().zoom;
    }
    assert!(before < 1.02);
}

#[test]
fn a_long_fall_counts_as_speed_and_a_jump_does_not() {
    let after = |speed: f32| {
        let mut effects = Effects::default();
        for _ in 0..60 {
            effects.advance(Some(&falling(speed)), None, true, 1. / 60.);
        }
        effects.feel()
    };
    assert_eq!(after(10.7).zoom, 1.);
    assert!(after(25.).zoom > 1.2);
    assert_eq!(after(10.7).lines, 0.);
    assert!(after(35.).lines > 0.3);
}

#[test]
fn the_view_dips_on_landing_more_for_harder_impacts_and_comes_back() {
    let [jump, heavy, hardest] = [10.7, 20.8, 40.].map(|impact| landing(impact, 60.));
    assert!((0.03..0.09).contains(&deepest(&jump)), "{}", deepest(&jump));
    assert!(deepest(&heavy) > 2. * deepest(&jump));
    assert!(deepest(&hardest) > 1.5 * deepest(&heavy) && deepest(&hardest) < 0.4);
    for drops in [&jump, &heavy, &hardest] {
        let low = drops
            .iter()
            .position(|drop| *drop == deepest(drops))
            .unwrap();
        // Down in about a tenth of a second, and up again without passing the middle.
        assert!((3..=9).contains(&low), "{low}");
        assert!(drops[30] < 0.12 * deepest(drops));
        assert!(drops.iter().all(|drop| *drop >= 0.));
        assert!(drops[low..].is_sorted_by(|a, b| a >= b));
    }
    // Walking and stepping down a little is no landing.
    assert_eq!(deepest(&landing(3., 60.)), 0.);
    // A crouched eye doesn't reach the ground.
    let mut effects = Effects::default();
    let low = |grounded: bool| {
        snapshot(
            &json!({"velocity":[0., if grounded {0.} else {-40.}, 0.],"grounded":grounded,"eye_height":0.5}),
        )
    };
    effects.advance(Some(&low(false)), None, true, 0.02);
    for _ in 0..10 {
        effects.advance(Some(&low(true)), None, true, 0.02);
        assert!(effects.feel().dip <= 0.2);
    }
}

/// The feel in each frame of a fall into water, which slows a body by this part each second.
fn dive(speed: f32, drag: f32, floor: Option<f32>) -> Vec<Feel> {
    let mut effects = Effects::default();
    let dt = 1. / 60.;
    for _ in 0..60 {
        effects.advance(Some(&falling(speed)), None, true, dt);
    }
    let mut feels = vec![effects.feel()];
    let mut now = speed;
    for _ in 0..120 {
        now *= (-drag * dt).exp();
        let landed = floor.is_some_and(|floor| now <= floor);
        let state = if landed {
            snapshot(&json!({}))
        } else {
            falling(now)
        };
        effects.advance(Some(&state), None, true, dt);
        feels.push(effects.feel());
    }
    feels
}

#[test]
fn water_takes_the_speed_out_of_the_view_little_by_little_and_without_an_impact() {
    let feels = dive(30., 4., None);
    assert!(feels[0].zoom > 1.25 && feels[0].lines > 0.3);
    for pair in feels.windows(2) {
        // No jolt at the surface: the view only narrows, and never by much in one frame.
        let narrower = pair[0].zoom - pair[1].zoom;
        assert!((0. ..0.04).contains(&narrower), "{narrower}");
        assert!(pair[1].lines <= pair[0].lines);
        assert_eq!(pair[1].dip, 0.);
    }
    assert!(feels[10].zoom > 1.1, "{}", feels[10].zoom);
    assert!(feels[119].zoom < 1.02 && feels[119].lines == 0.);
    // The floor of the pool counts with the speed that the water left.
    let deepest = |floor| {
        let dips = dive(30., 4., Some(floor)).into_iter().map(|feel| feel.dip);
        dips.fold(0., f32::max)
    };
    assert_eq!(deepest(3.), 0.);
    assert!(deepest(20.) > 0.1);
}

#[test]
fn leaping_and_climbing_out_do_not_jolt_the_view() {
    let mut effects = Effects::default();
    let dt = 1. / 60.;
    // Up out of the water at full speed, over the top, and down on a bank.
    for frame in 0..40 {
        let up = 9. - 36. * dt * frame as f32;
        let state = snapshot(&json!({"velocity":[0., up.max(-8.), -5.], "grounded":false}));
        let before = effects.feel();
        effects.advance(Some(&state), None, true, dt);
        let after = effects.feel();
        assert!((after.zoom - before.zoom).abs() < 0.02 && after.dip == 0.);
    }
    // Pulled over a bank, a character arrives without a fall.
    let mut effects = Effects::default();
    for _ in 0..30 {
        let state = snapshot(&json!({"velocity":[0., 5., 0.], "grounded":false}));
        effects.advance(Some(&state), None, true, dt);
    }
    effects.advance(Some(&moving(3.)), None, true, dt);
    assert_eq!((effects.feel().dip, effects.feel().zoom), (0., 1.));
}

#[test]
fn the_view_dips_in_a_bounce_as_in_a_landing_and_not_when_a_fall_ends_in_the_air() {
    let rising = |transition: &str| {
        snapshot(&json!({"velocity":[0., 12., 0.], "grounded":false, "transition":transition}))
    };
    let after = |impact: f32, next: &Snapshot, rate: f32| {
        let mut effects = Effects::default();
        effects.advance(Some(&falling(impact)), None, true, 1. / rate);
        let frames = 0..rate as usize / 2;
        let drops = frames.map(|_| {
            effects.advance(Some(next), None, true, 1. / rate);
            effects.feel().dip
        });
        drops.collect::<Vec<_>>()
    };
    for impact in [10.7, 20.8, 40.] {
        let bounce = after(impact, &rising("bounce"), 60.);
        assert_eq!(bounce, landing(impact, 60.)[..30]);
        assert!(deepest(&bounce) > 0.03);
    }
    let [slow, fast] = [30., 240.].map(|rate| after(25., &rising("bounce"), rate));
    assert!((1..15).all(|tick| (slow[tick - 1] - fast[tick * 8 - 1]).abs() < 1e-4));
    // Flying or swimming up again is no impact, and neither is a wall that throws a creature back.
    assert_eq!(deepest(&after(20., &rising("idle"), 60.)), 0.);
    let wall =
        snapshot(&json!({"velocity":[6., -20., 0.], "grounded":false, "transition":"bounce"}));
    assert_eq!(deepest(&after(20., &wall, 60.)), 0.);
}

#[test]
fn effects_are_the_same_at_every_frame_rate() {
    let [slow, usual, fast] = [30., 60., 240.].map(|rate| landing(25., rate));
    for tick in 1..15 {
        let at = |drops: &[f32], per: usize| drops[tick * per - 1];
        assert!((at(&slow, 1) - at(&usual, 2)).abs() < 1e-4);
        assert!((at(&slow, 1) - at(&fast, 8)).abs() < 1e-4);
    }
    let zoom = |rate: f32| {
        let mut effects = Effects::default();
        for _ in 0..(rate * 0.2) as usize {
            effects.advance(Some(&moving(12.)), None, true, 1. / rate);
        }
        effects.feel().zoom
    };
    assert!((zoom(30.) - zoom(240.)).abs() < 1e-4);
}

#[test]
fn a_run_sways_with_the_strides_and_a_walk_does_not() {
    let sway = |speed: f32, strides: Option<f32>| {
        let mut effects = Effects::default();
        let (mut low, mut high, mut side) = (f32::INFINITY, 0_f32, 0_f32);
        for frame in 0..240 {
            let strides = strides.map(|rate| (rate * frame as f32 / 60.).fract());
            effects.advance(Some(&moving(speed)), strides, true, 1. / 60.);
            if frame > 60 {
                low = low.min(effects.feel().bob[0]);
                high = high.max(effects.feel().bob[0]);
                side = side.max(effects.feel().bob[1].abs());
            }
        }
        (high - low, side)
    };
    assert_eq!(sway(5., Some(5.)), (0., 0.));
    let (up, side) = sway(10., Some(5.));
    assert!((0.015..0.05).contains(&up) && (0.008..0.04).contains(&side));
    // In the air and in a skid the legs make no strides.
    assert!(sway(10., None).0 < 1e-3);
    // It goes on evenly where the count of a stride starts over, and once in three strides.
    let mut effects = Effects::default();
    let mut places = vec![];
    for frame in 0..360 {
        effects.advance(
            Some(&moving(10.)),
            Some((frame as f32 / 30.).fract()),
            true,
            1. / 60.,
        );
        places.push(effects.feel().bob);
    }
    for (frame, place) in places.iter().enumerate().skip(200) {
        let [here, before] = [place, &places[frame - 1]];
        assert!((here[0] - before[0]).abs() < 0.005 && (here[1] - before[1]).abs() < 0.005);
        assert!((here[1] - places[frame - 90][1]).abs() < 1e-4);
        assert!((here[1] + places[frame - 45][1]).abs() < 1e-4);
    }
}

#[test]
fn lines_appear_only_well_above_a_run_and_stay_faint() {
    assert_eq!(settled(10.).lines, 0.);
    assert_eq!(settled(12.).lines, 0.);
    let [some, more] = [18., 28.].map(|speed| settled(speed).lines);
    assert!(some > 0. && more > some && more <= 1.);
}

#[test]
fn one_setting_turns_everything_off_and_a_teleport_starts_over() {
    let still = snapshot(&json!({}));
    let mut effects = Effects::default();
    for state in [&moving(30.), &falling(40.), &still, &still] {
        effects.advance(Some(state), Some(0.3), false, 0.02);
        assert_eq!(effects.feel(), Feel::default());
    }
    // Turning it on in the middle of a fall starts with that fall.
    for state in [&moving(30.), &falling(40.), &still] {
        effects.advance(Some(state), Some(0.3), true, 0.02);
    }
    assert_ne!(effects.feel(), Feel::default());
    let elsewhere = snapshot(&json!({"epoch":2}));
    effects.advance(Some(&elsewhere), None, true, 0.02);
    assert_eq!(effects.feel(), Feel::default());
    // Ground that could not be read is no landing.
    effects.advance(
        Some(&snapshot(
            &json!({"epoch":2,"velocity":[0.,-40.,0.],"grounded":false}),
        )),
        None,
        true,
        0.02,
    );
    effects.advance(
        Some(&snapshot(
            &json!({"epoch":2,"unavailable":true,"grounded":false}),
        )),
        None,
        true,
        0.02,
    );
    effects.advance(Some(&elsewhere), None, true, 0.02);
    assert_eq!(effects.feel().dip, 0.);
    effects.advance(None, None, true, 0.02);
    assert_eq!(effects.feel(), Feel::default());
}

#[test]
fn a_long_wild_journey_never_breaks_the_view() {
    let mut seed = 5_u32;
    let mut luck = |sides: u32| {
        seed = seed.wrapping_mul(1_664_525).wrapping_add(1_013_904_223);
        (seed >> 12) % sides
    };
    let mut state = snapshot(&json!({}));
    let mut effects = Effects::default();
    for _ in 0..300_000 {
        // Snapshots come more rarely than frames.
        if luck(3) == 0 {
            let speed = [0., 5., 30., 1000.][luck(4) as usize];
            state.velocity = [0; 3].map(|_| speed * (luck(2001) as f32 / 1000. - 1.));
            state.grounded = luck(2) == 0;
            state.transition = if luck(5) == 0 { "bounce" } else { "" }.into();
        }
        let stride = (luck(2) == 0).then(|| luck(1000) as f32 / 1000.);
        let seconds = [0., 1e-6, 0.002, 0.016, 0.1, 9.][luck(6) as usize];
        effects.advance(Some(&state), stride, true, seconds);
        let feel = effects.feel();
        assert!(
            (-1e-3..=LOWEST * state.eye_height).contains(&feel.dip),
            "{feel:?}"
        );
        assert!((0. ..=BOB).contains(&feel.bob[0]) && feel.bob[1].abs() <= SWAY);
        assert!((1. ..=1. + WIDER).contains(&feel.zoom) && (1. ..=1.2).contains(&feel.back));
        assert!((0. ..=1.).contains(&feel.lines) && (0. ..512.).contains(&feel.travelled));
        assert!(feel.way.is_finite() && feel.way.length() < 1.001);
        assert!((70. ..=WIDEST).contains(&(feel.field_of_view(70.) + 1e-3)));
    }
}

#[test]
fn effects_that_are_off_leave_every_field_of_view_alone() {
    for tenths in 100..=1700 {
        let degrees = tenths as f32 / 10.;
        let seen = Feel::default().field_of_view(degrees);
        assert!((seen - degrees).abs() < 1e-3, "{degrees} became {seen}");
    }
}
