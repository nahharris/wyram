//! The biomes of one realm never change another, and the air is shared out completely.
//! Part of `worldgen` for Kani only.
//!
//! Two worlds are compared at the same place. They have the same seed and settings, except
//! that one realm has other biomes, and one more of them.
use super::*;
use realms::{lift, ramp};
use std::cell::Cell;

/// `Noise.slack` in Lean, 2^-35.
const SLACK: f64 = 1.0 / 34_359_738_368.0;
/// No ground is anywhere near as high or deep as this.
const FAR: f64 = 1_000_000.0;
/// The ids of a biome: surface, soil, rock and water.
type Ids = [u16; 4];

/// What both worlds have in common at the place.
struct Ghost {
    changed: Cell<Realm>,
    /// The biomes of each realm, apart from the changed one.
    biomes: Cell<[[Ids; 2]; 4]>,
    place: Cell<[f64; 3]>,
    climate: Cell<[f64; 6]>,
    shaped: Cell<f64>,
    uneven: Cell<f64>,
    island: Cell<Option<(i32, i32)>>,
    rift_width: Cell<f64>,
    /// The noise of each field and the place that it was asked for.
    noise: Cell<[(f64, Option<[f64; 3]>); 5]>,
    /// The choice of each realm and the climate that it was made in.
    choices: Cell<[Option<(usize, f64, [f64; 6])>; 4]>,
    lift: Cell<Option<(f64, f64, f64)>>,
    shares: Cell<[f64; 4]>,
}
unsafe impl Sync for Ghost {}
static GHOST: Ghost = Ghost {
    changed: Cell::new(Realm::Surface),
    biomes: Cell::new([[[0; 4]; 2]; 4]),
    place: Cell::new([0.0; 3]),
    climate: Cell::new([0.0; 6]),
    shaped: Cell::new(0.0),
    uneven: Cell::new(0.0),
    island: Cell::new(None),
    rift_width: Cell::new(0.0),
    noise: Cell::new([(0.0, None); 5]),
    choices: Cell::new([None; 4]),
    lift: Cell::new(None),
    shares: Cell::new([0.0; 4]),
};

fn between(low: f64, high: f64) -> f64 {
    let value = kani::any();
    kani::assume(low <= value && value <= high);
    value
}

fn any_noise() -> f64 {
    between(-SLACK, 1.0 + SLACK)
}

/// The land is the same in both worlds: `the_land_reads_no_biome`.
fn known_land(_: &Generator, p: [f64; 3]) -> Land {
    assert!(p == GHOST.place.get(), "the land of another place");
    Land {
        fields: [GHOST.uneven.get(); 6],
        climate: GHOST.climate.get(),
        shaped: GHOST.shaped.get(),
    }
}

/// `Islands` knows nothing about biomes.
fn known_island(_: &Islands, _: u64, p: [f64; 3]) -> Option<(i32, i32)> {
    assert!(p == GHOST.place.get(), "the island of another place");
    GHOST.island.get()
}

fn known_width(_: &Carver) -> f64 {
    GHOST.rift_width.get()
}

/// Any noise, but the same whenever the same is asked.
fn known_noise(_: u64, field: Field, p: [f64; 3]) -> f64 {
    let slot = match field.salt {
        113 => 0,
        127 => 1,
        131 => 2,
        139 => 3,
        _ => 4,
    };
    let mut noise = GHOST.noise.get();
    assert!(noise[slot].1.is_none_or(|q| p == q), "noise elsewhere");
    noise[slot].1 = Some(p);
    GHOST.noise.set(noise);
    noise[slot].0
}

/// Any choice, but the same for the same biomes in the same climate. The real one looks at
/// nothing else: `choosing_reads_no_other_biome`.
fn known_choice(
    _: &Generator,
    realm: Realm,
    biomes: &[Biome],
    climate: impl Fn() -> [f64; 6],
    p: [f64; 3],
) -> (usize, f64) {
    assert!(p == GHOST.place.get(), "a biome of another place");
    let index: usize = kani::any();
    kani::assume(index < biomes.len());
    let offset = any_offset();
    if realm == GHOST.changed.get() {
        return (index, offset);
    }
    assert!(biomes.len() == 2, "biomes of another realm");
    let own = GHOST.biomes.get()[realm as usize];
    let ids = |b: &Biome| [b.surface, b.soil, b.rock, b.water];
    assert!(
        ids(&biomes[0]) == own[0] && ids(&biomes[1]) == own[1],
        "biomes of another realm"
    );
    let climate = climate();
    let mut choices = GHOST.choices.get();
    let (index, offset, first) = *choices[realm as usize].get_or_insert((index, offset, climate));
    assert!(climate == first, "another climate");
    GHOST.choices.set(choices);
    (index, offset)
}

/// Far more than any biome may ask for.
fn any_offset() -> f64 {
    between(-FAR, FAR)
}

/// All that `biomes_lift_the_ground_by_at_most_64` promises.
fn known_lift(shaped: f64, offset: f64) -> f64 {
    let result = between(-64.0, 64.0);
    match GHOST.lift.get() {
        Some((s, o, known)) if s == shaped && o == offset => known,
        _ => {
            GHOST.lift.set(Some((shaped, offset, result)));
            result
        }
    }
}

#[kani::proof]
fn biomes_lift_the_ground_by_at_most_64() {
    let moved = lift(between(-FAR, FAR), any_offset());
    assert!(moved >= -64.0 && moved <= 64.0, "lifted too far");
}

fn biome(realm: Realm, [surface, soil, rock, water]: Ids) -> Biome {
    Biome {
        realm,
        climate: [0.5; 6],
        surface,
        soil,
        rock,
        water,
        elevation_offset: 0,
        features: vec![],
        structures: vec![],
    }
}

/// The parts of `Settings::valid` that matter here.
fn any_heights() -> (i32, i32, i32, Realms) {
    let (min_y, height, sea_level): (i32, i32, i32) = kani::any();
    kani::assume(min_y >= -4096 && min_y <= 4095);
    kani::assume(height >= 64 && height <= 2048 && min_y + height <= 4096);
    kani::assume(sea_level >= min_y + 8 && sea_level <= min_y + height - 8);
    let realms = Realms {
        highest_land: kani::any(),
        deepest_sea: kani::any(),
        underworld: kani::any(),
        skies: kani::any(),
    };
    kani::assume(realms.valid());
    (min_y, height, sea_level, realms)
}

/// A world with two biomes in each realm, or `more` in the changed one. `present` says
/// which realms have any.
fn world(settings: &Settings, present: [bool; 4], changed: Option<[Ids; 3]>) -> Generator {
    let known = GHOST.biomes.get();
    let mut biomes = Vec::with_capacity(9);
    let realms = std::array::from_fn(|i| {
        let (realm, start) = (Realm::ALL[i], biomes.len());
        match changed {
            Some(others) if realm == GHOST.changed.get() => {
                biomes.push(biome(realm, others[0]));
                biomes.push(biome(realm, others[1]));
                biomes.push(biome(realm, others[2]));
            }
            _ => {
                biomes.push(biome(realm, known[i][0]));
                biomes.push(biome(realm, known[i][1]));
            }
        }
        // Biomes of a missing realm belong to no range, as if they were not there.
        start..if present[i] { biomes.len() } else { start }
    });
    let islands = Settings::default().islands;
    Generator {
        seed: 0,
        settings: Settings {
            biomes,
            carvers: vec![settings.carvers[0].clone()],
            islands: islands.filter(|_| present[3]),
            ..*settings
        },
        realms,
    }
}

/// Whose blocks fill a height, or none for air between the realms.
fn owner(g: &Generator, c: &Column, y: i32) -> Option<Realm> {
    let land = if c.sea.is_some() {
        Realm::Ocean
    } else {
        Realm::Surface
    };
    if c.underworld.is_some_and(|(roof, _)| y <= roof) {
        Some(Realm::Underworld)
    } else if y <= c.height {
        Some(land)
    } else if c.island.is_some_and(|(low, top)| low <= y && y <= top) {
        Some(Realm::Skies)
    } else {
        (y <= g.settings.sea_level).then_some(land)
    }
}

/// The real `Generator::column` and `base` of both worlds, at any height. A block may
/// only differ where one of the worlds has a block of the changed realm.
fn leaves_the_others(changed: Realm) {
    GHOST.changed.set(changed);
    GHOST.biomes.set(kani::any());
    GHOST.climate.set(kani::any());
    kani::assume(GHOST.climate.get().iter().all(|v| !v.is_nan()));
    GHOST.shaped.set(between(-FAR, FAR));
    GHOST.uneven.set(any_noise());
    GHOST.rift_width.set(between(0.0, 0.05));
    GHOST
        .noise
        .set(std::array::from_fn(|_| (any_noise(), None)));
    let (low, top) = kani::any();
    kani::assume(low <= top);
    GHOST.island.set(kani::any::<bool>().then_some((low, top)));

    let (min_y, height, sea_level, realms) = any_heights();
    let carver = Carver {
        kind: kani::any(),
        field: Field {
            scale: 48.0,
            octaves: 2,
            salt: 71,
        },
        threshold: between(0.5, 0.95),
        min_y: kani::any(),
        max_y: kani::any(),
        surface_buffer: kani::any(),
    };
    kani::assume(carver.surface_buffer >= 0 && carver.surface_buffer <= 32);
    let settings = Settings {
        min_y,
        height,
        sea_level,
        realms,
        carvers: vec![carver],
        islands: None,
        biomes: vec![],
        ..Settings::default()
    };
    let mut present: [bool; 4] = kani::any();
    // Without a biome, the surface takes the place of a realm. So one that has any keeps one.
    (present[0], present[changed as usize]) = (true, true);
    let one = world(&settings, present, None);
    let two = world(&settings, present, Some(kani::any()));

    let p: [i32; 3] = kani::any();
    kani::assume(valid_position(p));
    let (low, high) = one.bounds();
    kani::assume(low <= p[1] && p[1] <= high);
    GHOST.place.set([f64::from(p[0]), 0.0, f64::from(p[2])]);
    let (a, b) = (one.column(p[0], p[2]), two.column(p[0], p[2]));

    let same = |realm: Realm, i: usize, j: usize| {
        i - one.realms[realm as usize].start == j - two.realms[realm as usize].start
    };
    let sea = a.sea.is_some();
    let land = if sea { Realm::Ocean } else { Realm::Surface };
    assert!(sea == b.sea.is_some(), "another coast");
    if changed != land {
        assert!(a.height == b.height, "another ground");
        assert!(a.sea == b.sea && same(land, a.land, b.land), "another land");
    }
    match (a.underworld, b.underworld) {
        (Some((roof, i)), Some((other, j))) => {
            assert!(roof == other, "another roof");
            assert!(roof >= low && roof < a.height, "a roof above the ground");
            let kept = changed == Realm::Underworld || same(Realm::Underworld, i, j);
            assert!(kept, "another underworld");
            kani::cover!(a.height != b.height, "another ground above the roof");
        }
        (one, other) => assert!(one.is_none() && other.is_none(), "another underworld"),
    }
    assert!(a.island == b.island, "another island");
    if let (Some(i), Some(j)) = (a.skies, b.skies) {
        let kept = changed == Realm::Skies || same(Realm::Skies, i, j);
        assert!(kept, "other skies");
    }
    assert!(a.skies.is_some() == b.skies.is_some(), "other skies");

    let (id, other) = (one.base(p, &a), two.base(p, &b));
    kani::cover!(id != other, "a changed block");
    kani::cover!(id == 0 && p[1] <= a.height, "a cave");
    let changes = owner(&one, &a, p[1]) == Some(changed) || owner(&two, &b, p[1]) == Some(changed);
    assert!(id == other || changes, "a block of another realm");
    std::mem::forget((one, two, settings));
}

macro_rules! leaves_the_others {
    ($name:ident, $realm:expr) => {
        #[kani::proof]
        #[kani::unwind(11)]
        #[kani::stub(Generator::land, known_land)]
        #[kani::stub(Generator::choose, known_choice)]
        #[kani::stub(settings::Islands::at, known_island)]
        #[kani::stub(settings::Carver::rift_width, known_width)]
        #[kani::stub(noise::sample, known_noise)]
        #[kani::stub(realms::lift, known_lift)]
        fn $name() {
            leaves_the_others($realm);
        }
    };
}
leaves_the_others!(the_surface_leaves_the_others, Realm::Surface);
leaves_the_others!(the_ocean_leaves_the_others, Realm::Ocean);
leaves_the_others!(the_underworld_leaves_the_others, Realm::Underworld);
leaves_the_others!(the_skies_leave_the_others, Realm::Skies);

fn free_noise(_: u64, _: Field, _: [f64; 3]) -> f64 {
    any_noise()
}

/// Kani knows no powers of fractions. This proof is about reading, not about results.
fn any_power(_: f64, _: i32) -> f64 {
    between(0.0, 256.0)
}

/// A world whose biomes lie nowhere in memory. Kani stops at any attempt to read one.
fn world_without_readable_biomes() -> Generator {
    let nowhere = std::ptr::NonNull::<Biome>::dangling().as_ptr();
    Generator {
        seed: kani::any(),
        settings: Settings {
            borders: kani::any::<bool>().then(|| Field::new(96.0, 211)),
            biomes: unsafe { Vec::from_raw_parts(nowhere, 8, 8) },
            ..Settings::default()
        },
        realms: [0..2, 2..4, 4..6, 6..8],
    }
}

#[kani::proof]
#[kani::unwind(10)]
#[kani::stub(noise::sample, free_noise)]
#[kani::stub(f64::powi, any_power)]
fn the_land_reads_no_biome() {
    let g = world_without_readable_biomes();
    let land = g.land([0.0; 3]);
    kani::cover!(true, "the land has a shape");
    std::mem::forget((g, land));
}

#[kani::proof]
#[kani::unwind(10)]
fn weighing_reads_no_other_biome() {
    let g = world_without_readable_biomes();
    let mut own = [
        biome(Realm::Skies, [1; 4]),
        biome(Realm::Skies, [2; 4]),
        biome(Realm::Skies, [3; 4]),
    ];
    own[1].climate = [0.6; 6];
    assert!(g.weights(&own, [0.5; 6]).len() == 3);
    std::mem::forget((g, own));
}

fn any_weights(_: &Generator, biomes: &[Biome], _: [f64; 6]) -> Vec<f64> {
    assert!(biomes.len() == 2);
    vec![between(0.0, 1.0), between(0.0, 1.0)]
}

#[kani::proof]
#[kani::unwind(10)]
#[kani::stub(noise::sample, free_noise)]
#[kani::stub(Generator::weights, any_weights)]
fn choosing_reads_no_other_biome() {
    let g = world_without_readable_biomes();
    let realm = any_realm();
    let own = [biome(realm, [1; 4]), biome(realm, [2; 4])];
    let count = if kani::any() { 1 } else { 2 };
    let (index, _) = g.choose(realm, &own[..count], || [0.5; 6], [0.0; 3]);
    kani::cover!(count == 2 && g.settings.borders.is_some(), "a border");
    kani::cover!(count == 2 && g.settings.borders.is_none(), "scattered");
    assert!(index < count, "a biome of another realm");
    std::mem::forget((g, own));
}

fn any_realm() -> Realm {
    let index: usize = kani::any();
    kani::assume(index < 4);
    Realm::ALL[index]
}

fn accepted(_: &Settings) -> bool {
    true
}

/// `Generator::new` puts every biome into the range of its realm, in the order in which
/// the plugins list them.
#[kani::proof]
#[kani::unwind(6)]
#[kani::stub(settings::Settings::valid, accepted)]
fn every_biome_belongs_to_its_realm() {
    let listed: [usize; 3] = kani::any();
    kani::assume(listed.iter().all(|realm| *realm < 4));
    let one = |i: usize| biome(Realm::ALL[listed[i]], [i as u16; 4]);
    let settings = Settings {
        biomes: vec![one(0), one(1), one(2)],
        carvers: vec![],
        ..Settings::default()
    };
    let Ok(g) = Generator::new(0, settings) else {
        unreachable!()
    };
    let (i, realm): (usize, usize) = kani::any();
    kani::assume(i < 3 && realm < 4);
    let biomes = &g.settings.biomes;
    assert!(biomes.len() == 3 && g.realms[3].end == 3);
    let inside = g.realms[realm].contains(&i);
    assert!(inside == (biomes[i].realm as usize == realm), "misplaced");
    let number = usize::from(biomes[i].rock);
    assert!(listed[number] == biomes[i].realm as usize, "another biome");
    if i > 0 && biomes[i - 1].realm == biomes[i].realm {
        assert!(biomes[i - 1].rock < biomes[i].rock, "another order");
        kani::cover!(true, "two biomes of one realm");
    }
    assert!(g.settings.islands.is_some() == listed.contains(&3));
    std::mem::forget(g);
}

#[kani::proof]
fn ramps_stay_between_0_and_1() {
    let x: f64 = kani::any();
    kani::assume(!x.is_nan());
    let y = ramp(x);
    assert!(y >= 0.0 && y <= 1.0, "beyond the whole");
}

/// The heights in blocks that go in here are never far from each other.
fn any_ramp(_: f64) -> f64 {
    between(0.0, 1.0)
}

fn any_shares() -> (Option<i32>, [f64; 4]) {
    let (_, _, _, realms) = any_heights();
    let y: i32 = kani::any();
    let roof: Option<i32> = kani::any();
    kani::assume(y >= -8192 && y <= 8192);
    kani::assume(roof.is_none_or(|roof| roof >= -8192 && roof <= 8192));
    (roof, realms.air(y, between(-FAR, FAR), roof))
}

/// That they add up to 1 is `Air.shares_add_up` in Lean, about a copy of `Realms::air`.
#[kani::proof]
#[kani::stub(realms::ramp, any_ramp)]
fn no_share_of_the_air_is_negative() {
    let (roof, shares) = any_shares();
    assert!(shares[0] >= 0.0 && shares[1] >= 0.0, "a negative share");
    assert!(shares[2] >= 0.0 && shares[3] >= 0.0, "a negative share");
    assert!(roof.is_some() || shares[2] == 0.0, "air of no underworld");
}

/// `no_share_of_the_air_is_negative` says more about them. Here only their way matters.
fn known_shares(_: &Realms, _: i32, _: f64, roof: Option<i32>) -> [f64; 4] {
    let mut shares = GHOST.shares.get();
    if roof.is_none() {
        shares[2] = 0.0;
    }
    GHOST.shares.set(shares);
    shares
}

/// Weights that show which biome got what, without any rounding. `Air.parts_add_up` in Lean
/// covers the real ones.
fn plain_weights(_: &Generator, biomes: &[Biome], _: [f64; 6]) -> Vec<f64> {
    assert!(biomes.len() == 2 && biomes[0].realm == biomes[1].realm);
    vec![1.0, 2.0]
}

/// `Generator::air` hands the share of each realm to its own biomes. Those of the surface
/// get the shares of an ocean or skies without any.
fn shares_reach_their_biomes(present: [bool; 4]) {
    GHOST.shares.set(std::array::from_fn(|_| between(0.0, 1.0)));
    GHOST.uneven.set(any_noise());
    let mut biomes = Vec::with_capacity(8);
    let mut realms = [0..0, 0..0, 0..0, 0..0];
    let mut i = 0;
    while i < 4 {
        let start = biomes.len();
        if present[i] {
            biomes.push(biome(Realm::ALL[i], [1; 4]));
            biomes.push(biome(Realm::ALL[i], [2; 4]));
        }
        realms[i] = start..biomes.len();
        i += 1;
    }
    let g = Generator {
        seed: 0,
        settings: Settings {
            biomes,
            ..Settings::default()
        },
        realms,
    };
    let air = g.air([0, kani::any::<i16>().into(), 0]);
    assert!(air.len() == g.settings.biomes.len());
    let mut shares = GHOST.shares.get();
    assert!(present[2] || shares[2] == 0.0, "air of no underworld");
    if !present[1] {
        shares[0] += shares[1];
    }
    if !present[3] {
        shares[0] += shares[3];
    }
    let mut i = 0;
    while i < 4 {
        if present[i] {
            let start = g.realms[i].start;
            assert!(air[start] == shares[i], "a share of another realm");
            assert!(air[start + 1] == 2.0 * shares[i], "a share is lost");
        }
        i += 1;
    }
    std::mem::forget(g);
}

macro_rules! shares_reach_their_biomes {
    ($name:ident, $underworld:expr) => {
        #[kani::proof]
        #[kani::unwind(10)]
        #[kani::stub(Generator::land, known_land)]
        #[kani::stub(Generator::weights, plain_weights)]
        #[kani::stub(realms::Realms::air, known_shares)]
        #[kani::stub(noise::sample, free_noise)]
        fn $name() {
            for (ocean, skies) in [(true, true), (true, false), (false, true), (false, false)] {
                shares_reach_their_biomes([true, ocean, $underworld, skies]);
            }
            kani::cover!(true, "all worlds are done");
        }
    };
}
shares_reach_their_biomes!(shares_reach_their_biomes_above_an_underworld, true);
shares_reach_their_biomes!(shares_reach_their_biomes_without_an_underworld, false);
