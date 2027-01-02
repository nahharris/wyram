use super::*;

fn message(hour: f32) -> Message {
    Message {
        biome: None,
        hour,
        hours_per_second: 1.0 / 60.0,
        weather: "changing".to_owned(),
        now: Weather {
            scattered: 0.3,
            ..Weather::default()
        },
        air: Air::default(),
        cloud_heights: Heights::default(),
        atmosphere: Atmosphere::default(),
    }
}

fn at(hour: f32) -> Mood {
    in_weather(hour, message(hour).now).mood(0.0)
}

/// Below some rain clouds.
fn under(hour: f32, rain_clouds: f32) -> Mood {
    in_weather(
        hour,
        Weather {
            rain_clouds,
            ..Weather::default()
        },
    )
    .mood(0.0)
}

fn in_weather(hour: f32, now: Weather) -> Sky {
    let mut sky = Sky::default();
    sky.receive(Message {
        now,
        ..message(hour)
    });
    sky
}

const STORM: Weather = Weather {
    rain_clouds: 1.0,
    scattered: 0.4,
    veils: 0.6,
    rain: 1.0,
    storm: 1.0,
    fog: 0.0,
};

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
        now: STORM,
        ..message(12.0)
    });
    assert_eq!(sky.mood(0.0).clouds, [0.0, 0.3, 0.0]);
    sky.advance(0.1);
    let soon = sky.mood(0.0).clouds[0];
    assert!(soon > 0.05 && soon < 0.3, "{soon}");
    assert!((0.05..0.3).contains(&sky.mood(0.0).rain));
    sky.advance(10.0);
    assert!(sky.mood(0.0).clouds[0] > 0.99 && sky.mood(0.0).rain > 0.99);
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
fn fog_and_rain_thicken_the_air() {
    let fog = |hour, fog, rain| {
        let now = Weather {
            scattered: 0.5,
            rain,
            fog,
            ..Weather::default()
        };
        in_weather(hour, now).mood(0.0).fog
    };
    let clear = fog(12.0, 0.0, 0.0);
    assert!(clear > 0.0);
    // Evenings are hazy.
    assert!(fog(18.0, 0.0, 0.0) > clear * 1.5);
    assert!(fog(12.0, 0.0, 1.0) > clear * 2.0);
    assert!(fog(12.0, 1.0, 0.0) > fog(12.0, 0.0, 1.0) * 2.0);
}

#[test]
fn the_air_of_a_place_eases_in_and_colors_the_distance() {
    let mut sky = Sky::default();
    sky.receive(message(12.0));
    let usual = sky.mood(0.0);
    sky.receive(Message {
        air: Air {
            haze: 5.0,
            tint: [1.0, 0.5, 0.25],
        },
        ..message(12.0)
    });
    assert_eq!(sky.mood(0.0).fog, usual.fog);
    sky.advance(0.1);
    let soon = sky.mood(0.0);
    assert!(soon.fog > usual.fog && soon.fog < usual.fog * 3.0);
    sky.advance(10.0);
    let there = sky.mood(0.0);
    assert!((there.fog / usual.fog - 5.0).abs() < 0.01, "{}", there.fog);
    for (there, usual) in [(there.horizon, usual.horizon), (there.zenith, usual.zenith)] {
        let share = there / usual;
        assert!((share - Vec3::new(1.0, 0.5, 0.25)).abs().max_element() < 0.01);
    }
    // Lights stay as they are.
    assert_eq!(there.dark, usual.dark);
}

#[test]
fn a_message_may_say_nothing_about_the_air() {
    let text = r#"{"hour":8,"hours_per_second":0.1,"weather":"clear","rain_clouds":0,"scattered":0.1,"veils":0.2,
        "rain":0,"storm":0,"fog":0"#;
    let plain: Message = serde_json::from_str(&format!("{text}}}")).unwrap();
    assert_eq!((plain.air.haze, plain.air.tint), (1.0, [1.0; 3]));
    assert_eq!(plain.cloud_heights, Heights([600.0, 750.0, 950.0]));
    let air = r#","haze":2.5,"tint":[1,0.5,0],"cloud_heights":[200,300,400]}"#;
    let colored: Message = serde_json::from_str(&format!("{text}{air}")).unwrap();
    assert_eq!((colored.air.haze, colored.air.tint), (2.5, [1.0, 0.5, 0.0]));
    assert_eq!(colored.cloud_heights, Heights([200.0, 300.0, 400.0]));
}

#[test]
fn storms_flash_now_and_then() {
    let mut sky = in_weather(0.0, STORM);
    let mut strikes = 0;
    let mut dark = 0;
    let mut last = 0.0;
    for _ in 0..6000 {
        sky.advance(0.1);
        let mood = sky.mood(0.0);
        assert!((0.0..=1.0).contains(&mood.flash));
        // A strike shows one bolt for as long as it lasts.
        strikes += u32::from(mood.flash > 0.02 && last <= 0.02);
        dark += u32::from(mood.flash < 0.002);
        last = mood.flash;
    }
    // Ten minutes. Flashes stay far below a rate that can cause seizures.
    assert!((40..=120).contains(&strikes), "{strikes}");
    assert!(dark > 4000, "{dark}");

    let mut calm = in_weather(
        0.0,
        Weather {
            storm: 0.0,
            ..STORM
        },
    );
    for _ in 0..600 {
        calm.advance(0.1);
        assert_eq!(calm.mood(0.0).flash, 0.0);
    }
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
            |m: &Mood| m.afterglow,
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
fn the_last_sunlight_comes_back_at_dusk_and_fades() {
    let left = |hour| brightness(at(hour).afterglow);
    for hour in [0.0, 5.0, 6.0, 7.0, 12.0, 17.0, 20.0, 23.9] {
        assert_eq!(left(hour), 0.0, "{hour}");
    }
    // It is strongest once the sun is gone, and the ground is dark long before it ends.
    let [low, dusk, late] = [17.8, 18.6, 19.4].map(left);
    assert!(low < dusk * 0.8 && late < dusk * 0.6 && late > dusk * 0.2);
    assert!(left(19.0) > dusk * 0.8);
    assert!(brightness(at(19.0).sky) < brightness(at(12.0).sky) * 0.2);
    // It comes from where the sun goes down.
    assert!(last_toward().x < -0.9 && last_toward().y > 0.1);
}

#[test]
fn clouds_of_the_evening_leave_less_sunlight_for_the_dusk() {
    let clear = brightness(under(18.6, 0.0).afterglow);
    assert!(brightness(under(18.6, 1.0).afterglow) < clear * 0.15);

    let change = |sky: &mut Sky, now, hours: f32| {
        let hour = sky.hour;
        sky.receive(Message {
            now,
            ..message(hour)
        });
        for _ in 0..(hours * 600.0) as u32 {
            sky.advance(0.1);
        }
    };
    // Weather that comes after the sun has gone makes no difference to it.
    let mut late_storm = in_weather(16.0, Weather::default());
    change(&mut late_storm, Weather::default(), 2.1);
    change(&mut late_storm, STORM, 0.5);
    assert!((brightness(late_storm.mood(0.0).afterglow) / clear - 1.0).abs() < 0.05);
    let mut late_sky = in_weather(16.0, STORM);
    change(&mut late_sky, STORM, 2.1);
    change(&mut late_sky, Weather::default(), 0.5);
    assert!(brightness(late_sky.mood(0.0).afterglow) < clear * 0.15);
    // Above the clouds, the evening was clear.
    assert!((brightness(late_sky.mood(3000.0).afterglow) / clear - 1.0).abs() < 0.05);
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

#[test]
fn the_sky_is_clear_above_the_clouds_of_a_storm() {
    // Wherever a plugin puts them.
    for heights in [[600.0, 750.0, 950.0], [200.0, 264.0, 400.0]] {
        let mut storm = in_weather(12.0, STORM);
        storm.goal.as_mut().unwrap().cloud_heights = Heights(heights);
        let clear = under(12.0, 0.0);
        let slabs = Heights(heights).slabs();
        let top = slabs[0].top.max(slabs[0].base + 40.0);
        for height in [top, top + 1.0, heights[2], 3000.0] {
            let above = storm.mood(height);
            assert_eq!([above.sun, above.sky], [clear.sun, clear.sky]);
            assert_eq!([above.horizon, above.zenith], [clear.horizon, clear.zenith]);
        }
        // One still sees the clouds from there, and rain that falls out of them.
        let (below, above) = (storm.mood(heights[0]), storm.mood(top));
        assert_eq!(above.clouds, below.clouds);
        assert_eq!(above.rain, below.rain);
        assert!(brightness(below.sun) < brightness(clear.sun) * 0.5);
        // Nothing jumps on the way through.
        let mut last = brightness(below.sun);
        for step in 0..=((top - heights[0]) as i32 + 100) {
            let sun = brightness(storm.mood(heights[0] - 50.0 + step as f32).sun);
            assert!((-0.001..0.1).contains(&(sun - last)), "{step}");
            last = sun;
        }
    }
}

#[test]
fn a_regional_snow_packet_survives_the_desktop_protocol_and_a_grid_shift() {
    let packet = serde_json::json!({"type":"sky","hour":12.0,"hours_per_second":0.016,
        "weather":"rain","rain":0.8,"rain_clouds":1.,"scattered":0.3,"veils":0.2,"storm":0.,"fog":0.,
        "water_indices":"A".repeat(1024),"water_grid":vec![[0.3,0.65,0.8,46.];64],
        "weather_origin":[-96,0],"weather_grid":vec![[0.5,512.,0.6,0.8];64],
        "wind":[-3.,0.,2.],"water":{"phase":"snow","source":0.8}});
    let Some(crate::ServerPacket::Sky(message)) =
        crate::decode_packet(packet.to_string().as_bytes())
    else {
        panic!("invalid sky packet")
    };
    let mut sky = Sky::default();
    sky.receive(message.clone());
    sky.advance(1.);
    let m = sky.mood(510.);
    assert_eq!(m.wind, [-3., 2., 1., 0.8]);
    assert_eq!(m.origin[2], 96.);
    assert_eq!(m.water_grid[255][3].to_le_bytes(), [77, 166, 204, 46]);
    assert!(m.drift[0][0] > 0. && m.drift[0][0] < 1.);
    let mut next = message;
    next.atmosphere.weather_origin[0] = 0.;
    next.atmosphere.weather_grid.fill([0.; 4]);
    sky.receive(next);
    let m = sky.mood(510.);
    assert_eq!(m.field[6][0], 0.5);
    assert_eq!(m.field[7][0], 0.);
    sky.advance(0.2);
    assert!((0.1..0.5).contains(&sky.mood(510.).field[0][0]));
}
