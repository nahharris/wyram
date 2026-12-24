use super::*;

fn message(hour: f32) -> Message {
    Message {
        hour,
        hours_per_second: 1.0 / 60.0,
        weather: "changing".to_owned(),
        clouds: 0.3,
    }
}

fn at(hour: f32) -> Mood {
    under(hour, 0.3)
}

fn under(hour: f32, clouds: f32) -> Mood {
    let mut sky = Sky::default();
    sky.receive(Message {
        clouds,
        ..message(hour)
    });
    sky.mood()
}

fn brightness(color: Vec3) -> f32 {
    color.dot(Vec3::new(0.25, 0.6, 0.15))
}

#[test]
fn time_goes_on_between_messages() {
    let mut sky = Sky::default();
    sky.receive(message(23.5));
    for _ in 0..600 {
        sky.advance(0.1);
    }
    assert!((sky.hour - 0.5).abs() < 0.01, "{}", sky.hour);
    // A message that is slightly off does not make the sun jump.
    sky.receive(message(0.51));
    assert!((sky.hour - 0.5).abs() < 0.01);
    for _ in 0..50 {
        sky.advance(0.1);
    }
    let there = 0.51 + 5.0 / 60.0;
    assert!((sky.hour - there).abs() < 0.002, "{}", sky.hour);
}

#[test]
fn skipped_time_sweeps_forward() {
    let mut sky = Sky::default();
    sky.receive(message(22.0));
    sky.receive(message(1.0));
    let mut last = 0.0;
    for _ in 0..60 {
        sky.advance(0.05);
        let since = (sky.hour - 22.0).rem_euclid(24.0);
        assert!(since >= last && since < 3.2, "{since} after {last}");
        last = since;
    }
    assert!(last > 2.9, "{last}");
    // Nearly a whole day also goes forward.
    sky.receive(message(0.0));
    sky.advance(0.2);
    assert!((5.0..11.0).contains(&sky.hour), "{}", sky.hour);
}

#[test]
fn weather_eases_in() {
    let mut sky = Sky::default();
    sky.receive(message(12.0));
    sky.receive(Message {
        clouds: 1.0,
        ..message(12.0)
    });
    assert!((sky.mood().clouds - 0.3).abs() < 1e-6);
    sky.advance(0.1);
    let soon = sky.mood().clouds;
    assert!(soon > 0.3 && soon < 0.5, "{soon}");
    sky.advance(10.0);
    assert!(sky.mood().clouds > 0.99);
}

#[test]
fn the_day_is_bright_and_the_night_dark() {
    let [noon, dusk, night] = [12.0, 18.0, 0.0].map(at);
    for part in [
        |m: &Mood| brightness(m.sky),
        |m: &Mood| brightness(m.zenith),
        |m: &Mood| brightness(m.sun),
    ] {
        assert!(part(&noon) > part(&night) * 5.0);
    }
    assert!(brightness(dusk.sky) < brightness(noon.sky));
    // Evenings are red, and eyes get used to the dark.
    assert!(dusk.horizon.x > dusk.horizon.z);
    assert!(noon.horizon.z > noon.horizon.x);
    assert!(night.exposure > noon.exposure);
    assert!(night.saturation < noon.saturation);
    assert!(night.stars > 0.9 && noon.stars < 0.01);
    assert!(night.moon == 1.0 && noon.moon == 0.0);
}

#[test]
fn light_never_comes_from_below_and_never_jumps() {
    let steps = 24 * 200;
    let moods: Vec<_> = (0..=steps).map(|i| at(i as f32 / 200.0)).collect();
    for (i, pair) in moods.windows(2).enumerate() {
        let hour = i as f32 / 200.0;
        assert!(pair[0].toward.y > -0.04, "{hour}");
        assert!((pair[0].toward.length() - 1.0).abs() < 1e-4);
        for part in [
            |m: &Mood| m.sun,
            |m: &Mood| m.sky,
            |m: &Mood| m.ground,
            |m: &Mood| m.dark,
            |m: &Mood| m.horizon,
            |m: &Mood| m.zenith,
        ] {
            let change = (part(&pair[1]) - part(&pair[0])).abs().max_element();
            assert!(change < 0.06, "{hour}: {change}");
        }
        assert!((pair[1].exposure - pair[0].exposure).abs() < 0.06);
        // The sun and the moon swap while neither gives light.
        if pair[0].moon != pair[1].moon {
            assert!(pair[0].sun.max_element() + pair[1].sun.max_element() < 0.02);
        }
    }
}

#[test]
fn shadows_turn_in_steps_while_the_sun_glides() {
    let moods: Vec<_> = (0..100).map(|i| at(10.0 + i as f32 / 1000.0)).collect();
    let count = |part: fn(&Mood) -> Vec3| {
        moods
            .windows(2)
            .filter(|pair| part(&pair[0]) != part(&pair[1]))
            .count()
    };
    // The sun turns by 1.5 degrees in a tenth of an hour.
    assert!((5..=9).contains(&count(|m| m.toward)));
    assert!(count(|m| m.body) > 90);
    for mood in &moods {
        assert!(mood.toward.dot(mood.body) > 0.99999);
    }
}

#[test]
fn an_overcast_sky_hides_the_sun_and_the_stars() {
    let (clear, grey) = (under(12.0, 0.2), under(12.0, 1.0));
    assert!(brightness(grey.sun) < brightness(clear.sun) * 0.5);
    let spread = |c: Vec3| (c.max_element() - c.min_element()) / c.max_element();
    assert!(spread(grey.zenith) < spread(clear.zenith) * 0.6);
    assert!(under(0.0, 1.0).stars < 0.05);
}
