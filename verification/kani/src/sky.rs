//! Clouds and weather for an eye at any height: rain and its darkness end at the top of the
//! rain clouds, amounts stay between 0 and 1, and the nearest layer comes first. This checks
//! the real files of the client. What the shaders make of it is only tested.
#[path = "../../../native/crates/wyram_client/src/clouds/heights.rs"]
#[allow(dead_code)]
mod clouds;
#[path = "../../../native/crates/wyram_client/src/sky/weather.rs"]
mod weather;
use clouds::*;
use weather::Weather;

/// The heights that a plugin may choose: whole numbers from 1 to 4096, at least 64 apart.
/// `Wyram.WorldGen.Clouds.problem/1` refuses all others.
fn any_heights() -> Heights {
    let [low, middle, high]: [u16; LAYERS] = kani::any();
    kani::assume(1 <= low && low <= 4096 - 128);
    kani::assume(low + 64 <= middle && middle <= 4096 - 64);
    kani::assume(middle + 64 <= high && high <= 4096);
    Heights([low, middle, high].map(f32::from))
}

fn any_eye() -> f32 {
    let eye: f32 = kani::any();
    kani::assume(!eye.is_nan());
    eye
}

/// A number from 0 to 1.
fn any_amount() -> f32 {
    let amount = kani::any();
    kani::assume(0.0 <= amount && amount <= 1.0);
    amount
}

fn any_weather() -> Weather {
    Weather {
        rain_clouds: any_amount(),
        scattered: any_amount(),
        veils: any_amount(),
        rain: any_amount(),
        storm: any_amount(),
        fog: any_amount(),
    }
}

/// Where the light no longer knows of a layer.
fn end(slab: Slab) -> f32 {
    slab.top.max(slab.base + PASSING)
}

/// For all heights and any eye. Entering a layer means to reach its nearer side, or to be
/// inside already.
#[kani::proof]
#[kani::unwind(4)]
fn the_nearest_layer_comes_first() {
    let slabs = any_heights().slabs();
    let eye = any_eye();
    let Order { up, down } = order(slabs, eye);
    let i: usize = kani::any();
    kani::assume(i < LAYERS);
    let slab = slabs[i];
    assert!(slab.base <= slab.top, "a layer ends below its base");
    assert!((i >= up) == (eye <= slab.top), "wrong layers above");
    assert!((i < down) == (slab.base < eye), "wrong layers below");
    if i > 0 {
        let lower = slabs[i - 1];
        assert!(lower.top < slab.base, "layers touch");
        if i > up {
            assert!(lower.base.max(eye) < slab.base.max(eye), "not upward");
        }
        if i < down {
            assert!(slab.top.min(eye) > lower.top.min(eye), "not downward");
        }
    }
    kani::cover!(up == 1 && down == 2, "an eye inside the middle layer");
    kani::cover!(up == 1 && down == 1, "an eye between two layers");
    kani::cover!(up == 0 && down == 0, "an eye below all layers");
    kani::cover!(up == LAYERS && down == LAYERS, "an eye above all layers");
}

/// All of a layer is overhead up to its base, and nothing from its end on.
#[kani::proof]
#[kani::unwind(4)]
fn a_layer_is_overhead_only_below_its_end() {
    let slabs = any_heights().slabs();
    let i: usize = kani::any();
    kani::assume(i < LAYERS);
    let eye = any_eye();
    let share = overhead(slabs[i], eye);
    if eye <= slabs[i].base {
        assert!(share == 1.0, "a part is missing below the layer");
    }
    if eye >= end(slabs[i]) {
        assert!(share == 0.0, "something is left above the layer");
    }
    kani::cover!(eye <= slabs[i].base);
    kani::cover!(eye >= end(slabs[i]));
    kani::cover!(0.0 < share && share < 1.0, "an eye on the way through");
}

/// Also on the way through.
#[kani::proof]
fn a_ramp_stays_between_nothing_and_all() {
    // `ramp` cuts its place to this range before it bends it.
    let x = any_amount();
    let share = ramp(0.0, 1.0, x);
    assert!(0.0 <= share && share <= 1.0, "outside of 0 to 1");
}

/// What `overhead` may give, by the two proofs above.
fn some_overhead(slab: Slab, eye: f32) -> f32 {
    let share = any_amount();
    kani::assume(eye > slab.base || share == 1.0);
    kani::assume(eye < end(slab) || share == 0.0);
    share
}

/// No rain and no darkness of its clouds is left for an eye above them. Below them nothing is
/// missing.
#[kani::proof]
#[kani::unwind(4)]
#[kani::stub(clouds::overhead, some_overhead)]
fn rain_and_its_darkness_stay_below_the_rain_clouds() {
    let heights = any_heights();
    let eye = any_eye();
    let now = any_weather();
    let seen = now.seen_from(eye, heights);
    let rain_clouds = heights.slabs()[0];
    if eye >= end(rain_clouds) {
        assert!(seen.rain == 0.0, "rain above its clouds");
        assert!(seen.rain_clouds == 0.0, "darkness above the rain clouds");
    }
    if eye <= rain_clouds.base {
        assert!(seen.rain == now.rain, "less rain below its clouds");
        assert!(seen.rain_clouds == now.rain_clouds, "less darkness");
    }
    kani::cover!(eye >= end(rain_clouds) && now.rain > 0.0);
    kani::cover!(eye <= rain_clouds.base && now.rain > 0.0);
}

/// At any height, nobody sees more of any part of the weather than there is.
#[kani::proof]
#[kani::unwind(4)]
#[kani::stub(clouds::overhead, some_overhead)]
fn an_eye_never_sees_more_weather_than_there_is() {
    let parts = |weather: Weather| {
        [
            weather.rain_clouds,
            weather.scattered,
            weather.veils,
            weather.rain,
            weather.storm,
            weather.fog,
        ]
    };
    let now = any_weather();
    let seen = now.seen_from(any_eye(), any_heights());
    let part: usize = kani::any();
    kani::assume(part < 6);
    let [seen, now] = [seen, now].map(|weather| parts(weather)[part]);
    assert!(0.0 <= seen && seen <= now, "more than there is");
}

/// On the way to what the engine says, amounts stay between 0 and 1.
#[kani::proof]
#[kani::unwind(7)]
fn weather_on_its_way_stays_between_nothing_and_all() {
    // Every part follows the same line of code.
    let mut now = Weather {
        rain: any_amount(),
        ..Weather::default()
    };
    let goal = Weather {
        rain: any_amount(),
        ..Weather::default()
    };
    now.approach(goal, any_amount());
    assert!(0.0 <= now.rain && now.rain <= 1.0, "outside of 0 to 1");
}
