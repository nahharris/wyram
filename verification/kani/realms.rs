//! The biomes of one realm never change another, and the air is shared out completely.
//! Part of `worldgen` for Kani only.
//!
//! Two worlds are compared at the same place. They have the same seed and settings, except
//! that one realm has other biomes, and one more of them.
use super::*;
use proofs::without_biomes;
use realms::{lift, ramp};
use std::cell::Cell;

/// `Noise.slack` in Lean, 2^-35.
const SLACK: f64 = 1.0 / 34_359_738_368.0;
/// No ground is anywhere near as high or deep as this.
const FAR: f64 = 1_000_000.0;
const COVER_SALT: u64 = 73;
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
    /// The noise of each field and the place that it was asked for.
    noise: Cell<[(f64, Option<[f64; 3]>); 5]>,
    /// A block, the caves from 4 blocks below it to 4 above as bits, and whether it is in a
    /// rift.
    block: Cell<[i32; 3]>,
    caves: Cell<u16>,
    rift: Cell<bool>,
    /// The choice of each realm and the climate that it was made in.
    choices: Cell<[Option<(usize, f64, f64, [f64; 6])>; 4]>,
    /// How high the mesas of the surface reach.
    summits: Cell<[i32; 3]>,
    /// The first mesa: its summit, the ground, the share of the biome, and what came out.
    mesa: Cell<Option<(i32, i32, f64, (i32, bool))>>,
    lift: Cell<Option<(f64, f64, f64)>>,
    /// The roof of the underworld, and the first ground with the offset that led to it.
    roof: Cell<i32>,
    ground: Cell<Option<(f64, i32)>>,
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
    noise: Cell::new([(0.0, None); 5]),
    block: Cell::new([0; 3]),
    caves: Cell::new(0),
    rift: Cell::new(false),
    choices: Cell::new([None; 4]),
    summits: Cell::new([0; 3]),
    mesa: Cell::new(None),
    lift: Cell::new(None),
    roof: Cell::new(0),
    ground: Cell::new(None),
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
        detail: 0.,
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

/// All that `caves_read_no_biome` promises, but the same whenever the same is asked.
fn known_cave(_: &Generator, c: &Carver, p: [i32; 3], surface: i32) -> bool {
    let block = GHOST.block.get();
    assert!(p[0] == block[0] && p[2] == block[2], "a cave elsewhere");
    let step = p[1] - block[1] + 4;
    assert!((0..9).contains(&step), "a cave elsewhere");
    let open = if c.kind == 0 {
        GHOST.caves.get() >> step & 1 == 1
    } else {
        GHOST.rift.get()
    };
    open && c.reaches(p[1], surface)
}

/// The noise of cover, which only the block itself asks for.
fn known_cover_noise(_: u64, field: Field, p: [f64; 3]) -> f64 {
    assert!(field.salt == COVER_SALT && p == GHOST.place.get());
    GHOST.uneven.get()
}

/// Any choice, but the same for the same biomes in the same climate. The real one looks at
/// nothing else: `choosing_reads_no_other_biome`.
fn known_choice(
    g: &Generator,
    realm: Realm,
    biomes: &[Biome],
    climate: impl Fn() -> [f64; 6],
    p: [f64; 3],
) -> (usize, f64, f64) {
    assert!(p == GHOST.place.get(), "a biome of another place");
    let index: usize = kani::any();
    kani::assume(index < biomes.len());
    let (offset, weight) = (any_offset(), between(0.0, 1.0));
    if realm == GHOST.changed.get() {
        return (index, offset, weight);
    }
    assert!(biomes.len() == 2, "biomes of another realm");
    // `world` puts the same biomes there in both worlds.
    let own = &g.settings.biomes[g.realms[realm as usize].start];
    assert!(std::ptr::eq(&biomes[0], own), "biomes of another realm");
    let climate = climate();
    let mut choices = GHOST.choices.get();
    let (index, offset, weight, first) =
        *choices[realm as usize].get_or_insert((index, offset, weight, climate));
    assert!(climate == first, "another climate");
    GHOST.choices.set(choices);
    (index, offset, weight)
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

/// Any ground on the right side of the shore and above the underworld.
fn may_be_ground(realms: &Realms, shaped: f64, roof: i32, ground: i32) -> bool {
    let (low, high) = if shaped < 0.0 {
        (realms.deepest_sea, -1)
    } else {
        (0, realms.highest_land)
    };
    let inside = low <= ground && ground <= high && roof < ground;
    // Land that a mesa can still raise is as far from the underworld as moved ground.
    inside && (shaped < 0.0 || ground == high || roof <= ground - 32)
}

/// Biomes may move the ground, but then it stays further above the underworld than any
/// carver stays away from its top.
fn may_be_moved(roof: i32, ground: i32, other: i32) -> bool {
    ground == other || (roof <= ground - 32 && roof <= other - 32)
}

/// All that `known_ground` and `known_roof` allow.
#[kani::proof]
#[kani::stub(realms::lift, known_lift)]
fn no_biome_moves_the_ground_to_the_underworld() {
    let (_, _, _, realms) = any_heights();
    let shaped = between(-FAR, FAR);
    let roof = realms.roof(shaped, any_noise());
    let ground = realms.ground(shaped, any_offset());
    let other = realms.ground(shaped, any_offset());
    assert!(roof >= -2_000_000 && roof < 0, "another depth");
    assert!(may_be_ground(&realms, shaped, roof, ground), "another side");
    assert!(may_be_moved(roof, ground, other), "too near");
    kani::cover!(ground != other, "a ground that biomes move");
}

/// Any ground that the proof above allows, but the same for the same offset.
fn known_ground(realms: &Realms, shaped: f64, offset: f64) -> i32 {
    assert!(shaped == GHOST.shaped.get(), "the ground of another place");
    let (roof, ground) = (GHOST.roof.get(), kani::any());
    kani::assume(may_be_ground(realms, shaped, roof, ground));
    match GHOST.ground.get() {
        None => GHOST.ground.set(Some((offset, ground))),
        Some((known, other)) => {
            kani::assume(may_be_moved(roof, ground, other));
            kani::assume(offset != known || ground == other);
        }
    }
    ground
}

/// All that `mesas_only_raise_the_land` promises, but the same for the same mesa. All
/// mesas here have the same noise, as only their summit tells them apart.
fn known_mesas(
    _: u64,
    p: [f64; 3],
    _: Field,
    summit: i32,
    ground: i32,
    weight: f64,
) -> (i32, bool) {
    assert!(p == GHOST.place.get(), "a mesa of another place");
    if let Some((s, g, w, known)) = GHOST.mesa.get()
        && (s, g, w) == (summit, ground, weight)
    {
        return known;
    }
    let result: (i32, bool) = kani::any();
    kani::assume(result.0 >= ground && (ground > 0 || result.0 == ground));
    GHOST.mesa.set(Some((summit, ground, weight, result)));
    result
}

fn any_smooth(_: f64) -> f64 {
    between(0.0, 2.0)
}

#[kani::proof]
fn a_smooth_step_is_never_negative() {
    let x: f64 = kani::any();
    kani::assume(!x.is_nan());
    let y = terrain::smooth(x);
    assert!(y >= 0.0 && y <= 2.0, "a negative step");
}

/// A mesa never brings the ground closer to the underworld, and never leaves the sea.
#[kani::proof]
#[kani::stub(noise::sample, free_noise)]
#[kani::stub(terrain::smooth, any_smooth)]
fn mesas_only_raise_the_land() {
    let (summit, ground): (i32, i32) = kani::any();
    kani::assume(summit >= 1 && summit <= 500);
    kani::assume(ground >= -4096 && ground <= 4096);
    let field = Field::new(400.0, 1);
    let (top, _) = terrain::mesas(0, [0.0; 3], field, summit, ground, between(0.0, 1.0));
    kani::cover!(top > ground, "a mesa");
    assert!(top >= ground, "a mesa lowers the ground");
    assert!(ground > 0 || top == ground, "a mesa in the sea");
}

fn known_roof(_: &Realms, shaped: f64, uneven: f64) -> i32 {
    assert!(shaped == GHOST.shaped.get(), "the roof of another place");
    assert!(uneven == GHOST.uneven.get(), "another roof");
    GHOST.roof.get()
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
        mesas: None,
        bands: vec![],
        grove: None,
        features: vec![],
        structures: vec![],
        rooms: None,
        cover: vec![],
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

/// A world with two biomes in each realm, or three in the changed one if it has `others`.
/// `present` says which realms have any.
fn world(settings: &Settings, present: [bool; 4], others: Option<[Ids; 3]>) -> Generator {
    let known = GHOST.biomes.get();
    let mut biomes = Vec::with_capacity(12);
    let realms = std::array::from_fn(|i| {
        let (realm, start) = (Realm::ALL[i], biomes.len());
        let Some(others) = others else {
            biomes.push(biome(realm, known[i][0]));
            biomes.push(biome(realm, known[i][1]));
            return start..if present[i] { start + 2 } else { start };
        };
        let changed = realm == GHOST.changed.get();
        biomes.push(biome(realm, if changed { others[0] } else { known[i][0] }));
        biomes.push(biome(realm, if changed { others[1] } else { known[i][1] }));
        biomes.push(biome(realm, others[2]));
        // Biomes that belong to no range are as good as not there.
        start..match (present[i], changed) {
            (false, _) => start,
            (true, false) => start + 2,
            (true, true) => start + 3,
        }
    });
    // Only the surface may have mesas. A biome without any is like one whose mesas all stay
    // flat, which `known_mesas` allows.
    let mut summits = GHOST.summits.get();
    if others.is_some() && GHOST.changed.get() == Realm::Surface {
        summits = kani::any();
    }
    let count = if others.is_some() { 3 } else { 2 };
    for (own, summit) in biomes[..count].iter_mut().zip(summits) {
        own.mesas = Some((Field::new(400.0, 1), summit));
    }
    let islands = without_biomes().islands;
    Generator {
        seed: 0,
        settings: Settings {
            biomes,
            carvers: vec![],
            islands: islands.filter(|_| present[3]),
            geology: settings.geology.clone(),
            ..*settings
        },
        realms,
        drainage: Default::default(),
        populations: vec![],
    }
}

/// Whose blocks fill a height, or none for air between the realms.
fn owner(g: &Generator, c: &Column, y: i32) -> Option<Realm> {
    let land = land_of(c);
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

fn land_of(c: &Column) -> Realm {
    if c.sea.is_some() {
        Realm::Ocean
    } else {
        Realm::Surface
    }
}

/// Two worlds at the same place, and the realm that has other biomes in the second one.
struct Pair {
    changed: Realm,
    one: Generator,
    two: Generator,
}

impl Pair {
    /// Whether both columns have the same biome of a realm, or any two of the changed one.
    fn same(&self, realm: Realm, i: usize, j: usize) -> bool {
        let (one, two) = (&self.one.realms, &self.two.realms);
        let (one, two) = (&one[realm as usize], &two[realm as usize]);
        let own = one.start <= i && i < one.end && two.start <= j && j < two.end;
        own && (realm == self.changed || i - one.start == j - two.start)
    }

    /// The other land is the same, or only its ground has another height.
    fn same_land(&self, a: &Column, b: &Column) -> bool {
        let land = land_of(a);
        let same = a.height == b.height && a.exposed == b.exposed && a.sea == b.sea;
        let changes = land == self.changed || same;
        land == land_of(b) && self.same(land, a.land, b.land) && changes
    }

    /// The roof and the biome below it are the same. The roof lies below the ground, and
    /// if the ground has moved, further than any carver stays away from its top.
    fn same_underworld(&self, a: &Column, b: &Column) -> bool {
        match (a.underworld, b.underworld) {
            (None, None) => true,
            (Some((roof, i)), Some((other, j))) => {
                let far = roof <= a.height - 32 && roof <= b.height - 32;
                roof == other
                    && roof >= self.one.bounds().0
                    && roof < a.height
                    && (a.height == b.height || far)
                    && self.same(Realm::Underworld, i, j)
            }
            _ => false,
        }
    }

    fn same_island(&self, a: &Column, b: &Column) -> bool {
        a.island == b.island
            && a.skies.is_some() == a.island.is_some()
            && match (a.skies, b.skies) {
                (None, None) => true,
                (Some(i), Some(j)) => self.same(Realm::Skies, i, j),
                _ => false,
            }
    }
}

/// Any heights and any carver.
fn any_settings() -> Settings {
    let (min_y, height, sea_level, realms) = any_heights();
    Settings {
        min_y,
        height,
        sea_level,
        realms,
        carvers: vec![any_carver()],
        islands: None,
        biomes: vec![],
        ..without_biomes()
    }
}

fn any_carver() -> Carver {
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
    carver
}

/// Any two worlds of which one has other biomes in one realm.
fn any_pair() -> Pair {
    let changed = any_realm();
    GHOST.changed.set(changed);
    GHOST.biomes.set(kani::any());
    GHOST.summits.set(kani::any());
    let settings = any_settings();
    let mut present: [bool; 4] = kani::any();
    // Without a biome, the surface takes the place of a realm. So one that has any keeps one.
    (present[0], present[changed as usize]) = (true, true);
    let one = world(&settings, present, None);
    let two = world(&settings, present, Some(kani::any()));
    std::mem::forget(settings);
    Pair { changed, one, two }
}

fn any_cover() -> Cover {
    let cover = Cover {
        ceiling: kani::any(),
        block: kani::any(),
        field: Field::new(32.0, COVER_SALT),
        threshold: between(0.0, 1.0),
        depth: kani::any(),
    };
    // As `Cover::valid` demands.
    kani::assume(cover.depth >= 1 && cover.depth <= settings::MOST_COVER);
    cover
}

/// The same with a single biome in each realm. `Generator::base` reads no others than the
/// three that a column names, so one of each realm stands for all of them. The rock of the
/// surface changes once, at any height, and that of the underworld has one cover.
fn any_simple_pair() -> Pair {
    let changed = any_realm();
    let settings = any_settings();
    let (ids, others): ([Ids; 4], Ids) = kani::any();
    let bands: [(i32, u16); 2] = kani::any();
    let covers = [any_cover(), any_cover()];
    let world = |second: bool| {
        let own = |i: usize| {
            let other = second && i == changed as usize;
            let mut own = biome(Realm::ALL[i], if other { others } else { ids[i] });
            if i == 0 {
                own.bands = vec![bands[usize::from(other)]];
            }
            if i == 2 {
                own.cover = vec![covers[usize::from(other)].clone()];
            }
            own
        };
        Generator {
            seed: 0,
            settings: Settings {
                biomes: vec![own(0), own(1), own(2), own(3)],
                carvers: vec![settings.carvers[0].clone()],
                islands: None,
                geology: settings.geology.clone(),
                ..settings
            },
            realms: [0..1, 1..2, 2..3, 3..4],
            drainage: Default::default(),
            populations: vec![],
        }
    };
    let (one, two) = (world(false), world(true));
    std::mem::forget(settings);
    Pair { changed, one, two }
}

/// `region_map` starts with `region_ids()?`. Check that exact exit before
/// omitting the atlas calculations. Neither world has seven or twenty profiles.
fn no_region(g: &Generator, _: [f64; 6], _: [f64; 3], _: f64, _: f64) -> Option<regions::Region> {
    assert!(g.region_ids().is_none(), "unexpected atlas in realm pair");
    None
}

/// With no border, `stand` goes straight to the home biome. `stand_for`
/// returns at `grove.as_ref()?` before dispatching to any family.
fn no_stand(g: &Generator, top: &Top, _: [f64; 6], _: [f64; 3]) -> Option<groves::Stand> {
    assert!(top.border.is_none(), "unexpected regional border");
    assert!(
        g.settings.biomes[top.land].grove.is_none(),
        "unexpected grove in realm pair"
    );
    None
}

/// The real `Generator::column` in both worlds.
#[kani::proof]
#[kani::unwind(11)]
#[kani::stub(Generator::land, known_land)]
#[kani::stub(Generator::region, no_region)]
#[kani::stub(Generator::stand, no_stand)]
#[kani::stub(Generator::choose, known_choice)]
#[kani::stub(islands::Islands::at, known_island)]
#[kani::stub(noise::sample, known_noise)]
#[kani::stub(realms::Realms::ground, known_ground)]
#[kani::stub(terrain::mesas, known_mesas)]
#[kani::stub(realms::Realms::roof, known_roof)]
fn every_realm_leaves_the_others() {
    GHOST.climate.set(kani::any());
    kani::assume(GHOST.climate.get().iter().all(|v| !v.is_nan()));
    GHOST.shaped.set(between(-FAR, FAR));
    GHOST.uneven.set(any_noise());
    GHOST
        .noise
        .set(std::array::from_fn(|_| (any_noise(), None)));
    GHOST.island.set(kani::any());
    let roof = kani::any();
    kani::assume(roof >= -2_000_000 && roof < 0);
    GHOST.roof.set(roof);
    let pair = any_pair();
    let changed = pair.changed;
    let (x, z): (i32, i32) = kani::any();
    kani::assume(valid_position([x, 0, z]));
    GHOST.place.set([f64::from(x), 0.0, f64::from(z)]);
    let (a, b) = (pair.one.column(x, z), pair.two.column(x, z));
    assert!(pair.same_land(&a, &b), "another land");
    assert!(pair.same_underworld(&a, &b), "another underworld");
    assert!(pair.same_island(&a, &b), "another island");
    kani::cover!(
        a.underworld.is_some() && a.height != b.height,
        "another ground above the same roof"
    );
    kani::cover!(
        changed == Realm::Skies && a.exposed,
        "a mesa below other skies"
    );
    kani::cover!(changed == Realm::Ocean && a.sea.is_some(), "another ocean");
    kani::cover!(
        changed == Realm::Underworld && a.skies.is_some(),
        "the skies above"
    );
    kani::cover!(changed == Realm::Skies && a.skies.is_some(), "other skies");
    std::mem::forget(pair);
}

/// Any column of a world with one biome in each realm. `same_land` and `same_island` ask for
/// these biomes. Naming them here saves Kani from looking at all others.
fn free_column(underworld: Option<i32>) -> Column {
    let (sea, island): (Option<u16>, Option<(i32, i32)>) = kani::any();
    Column {
        height: kani::any(),
        exposed: kani::any(),
        climate: [0.0; 6],
        land: usize::from(sea.is_some()),
        sea,
        underworld: underworld.map(|roof| (roof, 2)),
        island,
        skies: island.map(|_| 3),
        openings: vec![],
        sealed: vec![],
        trail: vec![],
        stand: None,
        profile: None,
        water: Default::default(),
        strata: None,
    }
}

/// The real `Generator::base` at any height of two columns that the proofs above allow. A
/// block may only differ where one of the worlds has a block of the changed realm. Returns
/// that realm, the block, and what may cover the rock there.
fn blocks_change_only_in_their_realm(roof: Option<i32>) -> (Realm, u16, Option<u16>) {
    GHOST.uneven.set(any_noise());
    GHOST.caves.set(kani::any());
    GHOST.rift.set(kani::any());
    let pair = any_simple_pair();
    let (one, two, changed) = (&pair.one, &pair.two, pair.changed);
    let (a, b) = (free_column(roof), free_column(roof));
    let (low, high) = one.bounds();
    // `Generator::column` keeps the ground within the world.
    kani::assume(a.height >= low + 4 && a.height <= high - 2);
    kani::assume(b.height >= low + 4 && b.height <= high - 2);
    kani::assume(pair.same_land(&a, &b) && pair.same_underworld(&a, &b));
    kani::assume(pair.same_island(&a, &b));
    let p: [i32; 3] = kani::any();
    kani::assume(valid_position(p) && low <= p[1] && p[1] <= high);
    GHOST.block.set(p);
    GHOST.place.set(p.map(f64::from));

    let (id, other) = (one.base(p, &a), two.base(p, &b));
    kani::cover!(id != other, "a changed block");
    kani::cover!(changed == Realm::Skies && id != other, "a changed island");
    kani::cover!(id == 0 && p[1] <= a.height, "a cave");
    let owners = (owner(one, &a, p[1]), owner(two, &b, p[1]));
    let changes = owners.0 == Some(changed) || owners.1 == Some(changed);
    assert!(id == other || changes, "a block of another realm");
    let below = roof.is_some_and(|roof| p[1] <= roof);
    let cover = below.then(|| one.settings.biomes[2].cover[0].block);
    let cover = cover.filter(|id| *id != one.settings.biomes[2].rock);
    std::mem::forget(pair);
    (changed, id, cover)
}

#[kani::proof]
#[kani::unwind(6)]
#[kani::stub(Generator::opens, known_cave)]
#[kani::stub(noise::sample, known_cover_noise)]
fn blocks_change_only_in_their_realm_above_an_underworld() {
    let (changed, id, cover) = blocks_change_only_in_their_realm(Some(kani::any()));
    let covered = cover == Some(id);
    kani::cover!(changed == Realm::Surface && covered, "covered rock");
}

#[kani::proof]
#[kani::unwind(6)]
#[kani::stub(Generator::opens, known_cave)]
#[kani::stub(noise::sample, known_cover_noise)]
fn blocks_change_only_in_their_realm_without_an_underworld() {
    blocks_change_only_in_their_realm(None);
}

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
            ..without_biomes()
        },
        realms: [0..2, 2..4, 4..6, 6..8],
        drainage: Default::default(),
        populations: vec![],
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

/// The real `Generator::opens`. Its answer follows from the seed, the carver, the place and
/// the top of the ground alone.
#[kani::proof]
#[kani::unwind(10)]
#[kani::stub(noise::sample, free_noise)]
fn caves_read_no_biome() {
    let g = world_without_readable_biomes();
    let (carver, p, surface) = (any_carver(), kani::any(), kani::any());
    kani::assume(valid_position(p) && surface >= -4096 && surface <= 4096);
    let open = g.opens(&carver, p, surface);
    kani::cover!(open && carver.kind == 0, "a cave");
    kani::cover!(open && carver.kind != 0, "a rift");
    assert!(!open || carver.reaches(p[1], surface), "a cave too high");
    std::mem::forget((g, carver));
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
    let (index, ..) = g.choose(realm, &own[..count], || [0.5; 6], [0.0; 3]);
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

/// The biomes here have no structures.
fn no_populations(_: &[Biome]) -> Vec<structures::Population> {
    vec![]
}

/// `Generator::new` puts every biome into the range of its realm, in the order in which
/// the plugins list them.
#[kani::proof]
#[kani::unwind(6)]
#[kani::stub(settings::Settings::valid, accepted)]
#[kani::stub(structures::populations, no_populations)]
fn every_biome_belongs_to_its_realm() {
    let listed: [usize; 3] = kani::any();
    kani::assume(listed.iter().all(|realm| *realm < 4));
    let one = |i: usize| biome(Realm::ALL[listed[i]], [i as u16; 4]);
    let settings = Settings {
        biomes: vec![one(0), one(1), one(2)],
        carvers: vec![],
        ..without_biomes()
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
/// get the shares of an ocean or skies without any. Whole numbers are enough to follow
/// them, as only a share of 0 takes another way.
fn shares_reach_their_biomes(present: [bool; 4]) {
    GHOST
        .shares
        .set(std::array::from_fn(|_| f64::from(kani::any::<u8>())));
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
            ..without_biomes()
        },
        realms,
        drainage: Default::default(),
        populations: vec![],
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

fn shares_reach_their_biomes_in_every_world(underworld: bool) {
    for (ocean, skies) in [(true, true), (true, false), (false, true), (false, false)] {
        shares_reach_their_biomes([true, ocean, underworld, skies]);
    }
    kani::cover!(true, "all worlds are done");
}

#[kani::proof]
#[kani::unwind(10)]
#[kani::stub(Generator::land, known_land)]
#[kani::stub(Generator::weights, plain_weights)]
#[kani::stub(realms::Realms::air, known_shares)]
#[kani::stub(noise::sample, free_noise)]
fn shares_reach_their_biomes_above_an_underworld() {
    shares_reach_their_biomes_in_every_world(true);
}

#[kani::proof]
#[kani::unwind(10)]
#[kani::stub(Generator::land, known_land)]
#[kani::stub(Generator::weights, plain_weights)]
#[kani::stub(realms::Realms::air, known_shares)]
#[kani::stub(noise::sample, free_noise)]
fn shares_reach_their_biomes_without_an_underworld() {
    shares_reach_their_biomes_in_every_world(false);
}
