//! Vertical limits in the real generator. Share the settings builders in plain.rs.
use super::*;

fn sample(_: u64, _: Field, _: [f64; 3]) -> f64 {
    any_noise()
}

fn carvers() -> Vec<Carver> {
    let mut list: Vec<_> = (0..4).map(any_carver).collect();
    list.truncate(kani::any());
    list
}

fn clipped(c: &Carver, low: i32, high: i32) -> bool {
    c.min_y > low && c.max_y <= high
}

/// Any accepted list, including empty and disjoint intervals. Six fields and six
/// climate axes are the longest loops in validation. Noise cannot grant reach.
#[kani::proof]
#[kani::unwind(7)]
#[kani::stub(settings::Structure::valid, any_verdict)]
#[kani::stub(settings::valid_features, any_verdicts)]
fn carvers_are_cut_to_the_world() {
    let settings = any_settings(carvers());
    let low = settings.min_y;
    let count = settings.carvers.len();
    let Ok(g) = Generator::new(kani::any(), settings) else {
        return;
    };
    let high = g.bounds().1;
    kani::cover!(
        count == 4 && high - low == 2047,
        "four carvers in a tall world"
    );
    kani::cover!(
        count == 0 && high - low == 63,
        "no carvers in a short world"
    );
    for c in &g.settings.carvers {
        assert!(clipped(c, low, high), "limits outside the cut");
    }
    std::mem::forget(g);
}

// Allow the entire range proved by rifts_are_narrow for every comparison.
fn width(_: &Carver) -> f64 {
    let value = kani::any();
    kani::assume(may_be_width(value));
    value
}

#[kani::proof]
#[kani::unwind(7)]
#[kani::stub(noise::sample, sample)]
#[kani::stub(settings::Carver::rift_width, width)]
fn carvers_leave_the_lowest_layer_whole() {
    let g = any_generator(carvers());
    let (low, high) = g.bounds();
    let (x, y, z, surface): (i32, i32, i32, i32) = kani::any();
    kani::assume(low <= y && y <= high && low <= surface && surface <= high);
    for c in &g.settings.carvers {
        kani::assume(clipped(c, low, high));
        assert!(!c.reaches(low, surface), "reaches the lowest layer");
    }
    assert!(!g.carved([x, low, z], surface), "a chunk loses its floor");

    // Any step of the distant search. It stops at low at the latest, since
    // each jump strictly descends and leaves the next height in the world.
    if let Some(c) = g.carver([x, y, z], surface) {
        let next = c.open_down_to(y) - 1;
        kani::cover!(c.kind == 0 && next == low, "cave just above the floor");
        kani::cover!(
            c.kind == 1 && next == low && y > low + 1,
            "rift to the floor"
        );
        assert!(low <= next && next < y, "a tile skips the floor or stalls");
    }
    std::mem::forget(g);
}

// Generator::land passes the relative height before realm shaping, biome
// offsets and clamping. No world setting is available to this calculation.
#[kani::proof]
fn elevation_counts_from_the_sea() {
    let above: f64 = kani::any();
    kani::assume(above.is_finite());
    let expected = ((above + 192.0) / 512.0).clamp(0.0, 1.0);
    kani::cover!(above == 0.0, "at sea level");
    kani::cover!(above < -192.0, "below the range");
    kani::cover!(above > 320.0, "above the range");
    assert!(
        elevation(above).to_bits() == expected.to_bits(),
        "elevation changed"
    );
}
