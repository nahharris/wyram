//! Plain chunks against the full computation. Part of `worldgen` for Kani only.
//!
//! Noise is arbitrary here, except for `Noise.limits_hold` in Lean: a value in a box
//! passes the limits of that box by at most `SLACK`.
//!
//! What rooms open is arbitrary too. `caverns.rs` beside this file shows that nothing of it
//! lies above the ground.
use super::*;
use plain::{Filling, Part};
use std::cell::Cell;

#[path = "src/bands.rs"]
mod bands;

/// Scan in declaration order, independently of the binary search. The returned
/// end is inclusive and stops at a declaration even when two IDs are equal.
#[kani::proof]
#[kani::unwind(35)]
fn rock_at_world_height_uses_the_last_declared_bed() {
    let (entries, n) = bands::ordered::<32>();
    let (y, high, base): (i32, i32, u16) = kani::any();
    kani::assume(-4096 <= y && y <= high && high <= 4095);
    let layers = Layers {
        bounds: (-4096, high),
        sea_level: 0,
        roof: -4097,
        deep: 0,
        ground: Ground {
            top: high,
            surface: 1,
            soil: 2,
            rock: base,
        },
        bands: &entries[..n],
        exposed: kani::any(),
        island: None,
        water: 0,
    };
    let mut expected = (base, high);
    for &(start, block) in &entries[..n] {
        if start > y {
            expected.1 = start - 1;
            break;
        }
        expected.0 = block;
    }
    let bed = layers.bed(y);
    assert!(bed.0 == expected.0, "wrong rock at absolute height");
    assert!(bed.1 == expected.1, "wrong last height of the bed");
    if y <= high - 4 || layers.exposed {
        assert!(
            layers.block(y) == Some((expected.0, Some(high))),
            "wrong full block"
        );
    }
    kani::cover!(
        n == 32 && entries[31].0 == y && layers.exposed,
        "last bed on a cliff"
    );
    kani::cover!(n == 0 && y < 0, "unbanded rock");
    kani::cover!(bed.1 == y && y < high, "bed ends here");
}

/// Carry the chosen height and biome through the coordinates of one query.
/// Terrain generation is independent of how the sampled column is drawn.
fn sampled_column(_: &Generator, height: i32, land: i32) -> Column {
    Column {
        height,
        exposed: kani::any(),
        climate: [0.0; 6],
        land: (land % 2) as usize,
        sea: None,
        underworld: None,
        island: None,
        skies: None,
        openings: vec![],
        sealed: vec![],
        trail: vec![],
        stand: None,
        profile: None,
        water: Default::default(),
        strata: (land >= 2).then(rifts::proofs::two_beds),
    }
}

/// Nearby::open writes only the openings and the sealed heights. The height decision never reads them.
fn no_openings<'a>(_: &Nearby<'a>, _: [i32; 2], _: &mut Column)
where
    'a: 'a,
{
}

/// Rendering was checked separately, and cannot write to the sampled column.
fn skip_blocks(
    _: &Generator,
    _: [i32; 2],
    _: &Column,
    _: i32,
    _: &[features::Instance<'_>],
    _: &mut Runs,
) {
}

/// The real caller must protect every band, even when only one of the two
/// biomes has them. The separate thicken harness checks what that means.
#[kani::proof]
#[kani::unwind(35)]
#[kani::stub(Generator::column, sampled_column)]
#[kani::stub(Nearby::open, no_openings)]
#[kani::stub(Generator::surface_blocks, skip_blocks)]
fn the_sampled_column_protects_its_own_bands() {
    let mut g = any_generator(vec![]);
    let (low, high) = g.bounds();
    let height: i32 = kani::any();
    kani::assume(low + 4 <= height && height <= high - 2);
    let land = any_biome();
    let banded = any_biome();
    // Only the presence of beds should matter, whatever their contents.
    let n: usize = kani::any();
    kani::assume(n <= 32);
    let mut table = Vec::from(kani::any::<[(i32, u16); 32]>());
    table.truncate(n);
    g.settings.biomes[banded].bands = table;
    let mut blocks = Runs::default();
    let cell = 1 << (1 + (kani::any::<u8>() % 5));
    let nearby = Nearby::new(&g, [0; 3], [0; 3]);
    let generated: bool = kani::any();
    let query = land as i32 + if generated { 2 } else { 0 };
    let keep = g.surface_column([height, query], cell, (&[], &nearby), &mut blocks);
    let protect = generated || (land == banded && n > 0);
    kani::cover!(generated && cell == 32 && n == 0, "generated beds alone");
    kani::cover!(
        protect && cell == 32 && n == 32,
        "all beds on a coarse cell"
    );
    kani::cover!(!protect && n > 0, "the other biome has bands");
    assert!(
        keep == if protect { height } else { low - 1 },
        "wrong protected height"
    );
    std::mem::forget((g, blocks));
}

#[path = "height.rs"]
mod height;

/// `Noise.slack` in Lean, 2^-35.
const SLACK: f64 = 1.0 / 34_359_738_368.0;

/// What `noise::limits` answered in this run.
#[derive(Clone, Copy)]
struct Box {
    known: bool,
    low: [f64; 3],
    high: [f64; 3],
    least: f64,
    most: f64,
}
const NONE: Box = Box {
    known: false,
    low: [0.0; 3],
    high: [0.0; 3],
    least: 0.0,
    most: 0.0,
};
struct Ghost {
    /// One for each carver.
    boxes: Cell<[Box; 4]>,
    seed: Cell<u64>,
    /// The chunk or box that every question about it has to name.
    chunk: Cell<[[i32; 3]; 2]>,
    structure_touches: Cell<bool>,
    /// What `may_carve` was asked, how far the box reached beyond the chunk, and the answer.
    carving: Cell<(i32, i32, bool)>,
    /// Whether no opening reaches the box around the chunk.
    clear: Cell<bool>,
    /// How deep covers may reach.
    near: Cell<i32>,
    /// The part that was asked for last, and what is known about all of them.
    last: Cell<Option<Part>>,
    known: Cell<Option<Part>>,
    /// The first column, and how many were asked for.
    columns: Cell<(*const Column, usize)>,
    /// What `may_open` was told about the ground, and its answer for each carver.
    top: Cell<i32>,
    may_open: Cell<[bool; 4]>,
    rift_width: Cell<f64>,
}
unsafe impl Sync for Ghost {}
static GHOST: Ghost = Ghost {
    boxes: Cell::new([NONE; 4]),
    seed: Cell::new(0),
    chunk: Cell::new([[0; 3]; 2]),
    structure_touches: Cell::new(false),
    carving: Cell::new((0, 0, false)),
    clear: Cell::new(false),
    near: Cell::new(0),
    last: Cell::new(None),
    known: Cell::new(None),
    columns: Cell::new((std::ptr::null(), 0)),
    top: Cell::new(0),
    may_open: Cell::new([false; 4]),
    rift_width: Cell::new(0.0),
};

fn any_noise() -> f64 {
    let value: f64 = kani::any();
    kani::assume(value >= -SLACK && value <= 1.0 + SLACK);
    value
}

fn any_limits(seed: u64, field: Field, low: [f64; 3], high: [f64; 3]) -> (f64, f64) {
    // What `Noise.limits_hold` needs.
    assert!(seed == GHOST.seed.get());
    assert!((0..3).all(|i| low[i] <= high[i]), "an empty box");
    let (least, most) = (any_noise(), any_noise());
    let mut boxes = GHOST.boxes.get();
    boxes[field.salt as usize] = Box {
        known: true,
        low,
        high,
        least,
        most,
    };
    GHOST.boxes.set(boxes);
    (least, most)
}

fn any_sample(seed: u64, field: Field, p: [f64; 3]) -> f64 {
    assert!(seed == GHOST.seed.get());
    let value = any_noise();
    let b = GHOST.boxes.get()[field.salt as usize];
    if b.known && (0..3).all(|i| b.low[i] <= p[i] && p[i] <= b.high[i]) {
        kani::assume(value >= b.least - SLACK && value <= b.most + SLACK);
    }
    value
}

/// Any shape at all, as `touches` already has to keep the feature away.
fn any_feature_block<'a>(_: &features::Instance<'a>, _: [i32; 3], _: &Column, _: i32) -> u16
where
    'a: 'a,
{
    kani::any()
}

/// Arbitrary membership even in water and outside the tree's box. Only the real
/// growth checks may decide where the plan changes a block.
fn any_root(_: &trees::Tree, _: [i32; 3]) -> bool {
    kani::any()
}

fn any_canopy(_: &trees::Tree, _: &Feature, _: [i32; 3], _: i32, _: i32) -> u16 {
    kani::any()
}

fn known_touch(_: &structures::Instance, min: [i32; 3], max: [i32; 3]) -> bool {
    assert!([min, max] == GHOST.chunk.get(), "asked for another chunk");
    GHOST.structure_touches.get()
}

/// The salt says which carver of the world it is. Carvers that share a salt know even
/// more about their noise than these.
fn any_carver(salt: u64) -> Carver {
    Carver {
        kind: kani::any(),
        field: Field {
            scale: 48.0,
            octaves: 2,
            salt,
        },
        threshold: kani::any(),
        min_y: kani::any(),
        max_y: kani::any(),
        surface_buffer: kani::any(),
    }
}

/// Another block next to the caves of the underworld.
fn any_cover() -> Cover {
    Cover {
        ceiling: kani::any(),
        block: kani::any(),
        field: Field {
            scale: 48.0,
            octaves: 2,
            salt: 0,
        },
        threshold: 0.5,
        depth: kani::any(),
    }
}

fn is_thin(cover: &Cover) -> bool {
    cover.block > 0 && cover.depth >= 1 && cover.depth <= 4
}

/// `Settings::valid` asks this of every cover, so `is_thin` leaves out none.
#[kani::proof]
fn accepted_covers_are_thin() {
    let cover = any_cover();
    if cover.valid() {
        kani::cover!(cover.depth == 4, "the deepest cover");
        assert!(is_thin(&cover), "a cover beyond the proofs");
    }
}

/// What `Generator::new` promises about the settings that the decision and `natural_block`
/// read.
fn in_range(s: &Settings) -> bool {
    s.min_y >= -4096
        && s.min_y <= 4095
        && s.min_y % 16 == 0
        && s.height >= 64
        && s.height <= 2048
        && s.min_y + s.height <= 4096
        && s.height % 16 == 0
        && s.sea_level > s.min_y
        && s.sea_level < s.min_y + s.height
        && s.carvers.iter().all(|c| {
            c.threshold >= 0.5
                && c.threshold <= 0.95
                && c.surface_buffer >= 0
                && c.surface_buffer <= 32
        })
        && s.biomes
            .iter()
            .all(|b| b.surface > 0 && b.soil > 0 && b.rock > 0)
}

fn any_realm() -> Realm {
    let index: usize = kani::any();
    kani::assume(index < 4);
    Realm::ALL[index]
}

fn any_settings(carvers: Vec<Carver>) -> Settings {
    let biome = || Biome {
        realm: any_realm(),
        climate: [0.5; 6],
        surface: kani::any(),
        soil: kani::any(),
        rock: kani::any(),
        water: kani::any(),
        elevation_offset: 0,
        mesas: None,
        bands: vec![],
        grove: None,
        features: vec![],
        structures: vec![],
        rooms: None,
        cover: vec![],
    };
    Settings {
        min_y: kani::any(),
        height: kani::any(),
        sea_level: kani::any(),
        carvers,
        islands: None,
        biomes: vec![biome(), biome()],
        ..without_biomes()
    }
}

/// Any world with two biomes. Settings that nothing here reads keep their defaults.
pub(super) fn any_generator(carvers: Vec<Carver>) -> Generator {
    let settings = any_settings(carvers);
    kani::assume(in_range(&settings));
    let seed = kani::any();
    GHOST.seed.set(seed);
    Generator {
        seed,
        settings,
        // Only choosing a biome reads them.
        realms: std::array::from_fn(|_| 0..0),
        drainage: Default::default(),
        populations: vec![],
    }
}

/// The default settings for proofs that bring their own biomes. Those of the default are
/// never destroyed, as Kani would follow the lists in each of their structures.
pub fn without_biomes() -> Settings {
    let mut settings = Settings::default();
    std::mem::forget(std::mem::take(&mut settings.biomes));
    settings
}

pub(super) fn usual_generator() -> Generator {
    Generator {
        seed: 0,
        settings: Settings::default(),
        realms: std::array::from_fn(|_| 0..0),
        drainage: Default::default(),
        populations: vec![],
    }
}

/// For proofs in which `known_touch` answers for it. It may bring any bed: what a bed keeps
/// and opens reaches a chunk only through the openings and the sealed heights of its
/// columns, and the proofs of `halls` show that every chunk knows those.
fn structure_without_parts() -> structures::Instance {
    structures::Instance {
        parts: vec![],
        realm: any_realm(),
        wear: Default::default(),
        buried: kani::any(),
        planting: kani::any(),
        bed: kani::any::<bool>().then(crate::worldgen::halls::proofs::any_bed),
    }
}

// Neither biome details nor the structure index can change carver limits or materials.
fn any_verdict(_: &Biome, _: Option<&Caverns>) -> bool {
    kani::any()
}
fn no_populations(_: &[Biome]) -> Vec<structures::Population> {
    vec![]
}

/// So `any_generator` leaves out no world that the game can have.
#[kani::proof]
#[kani::unwind(7)]
#[kani::stub(settings::valid_content, any_verdict)]
#[kani::stub(structures::populations, no_populations)]
fn accepted_settings_are_in_range() {
    if let Ok(g) = Generator::new(kani::any(), any_settings(vec![any_carver(0)])) {
        kani::cover!(true, "some settings are accepted");
        assert!(in_range(&g.settings), "a world beyond the proofs");
        std::mem::forget(g);
    }
}

/// Heights far beyond those that `Generator::column` can give.
fn any_height() -> i32 {
    let y = kani::any();
    kani::assume(y >= -1_000_000 && y <= 1_000_000);
    y
}

fn any_biome() -> usize {
    let biome = kani::any();
    kani::assume(biome < 2);
    biome
}

/// Any biomes and heights that `Generator::column` can give. That it keeps the underworld
/// below the ground is part of `Pair::same_underworld` in `realms.rs`. Two openings may lie
/// anywhere below the top of the ground, also across each other.
fn any_column(g: &Generator) -> Column {
    let (height, land) = (any_height(), any_biome());
    let water = g.settings.biomes[land].water;
    let underworld = kani::any::<bool>().then(|| (any_height(), any_biome()));
    kani::assume(underworld.is_none_or(|(roof, _)| roof < height));
    let island = kani::any::<bool>().then(|| (any_height(), any_height()));
    // `what_is_kept_spares_the_lowest_layer_and_the_lid_near_the_sea` shows it.
    let opening = || {
        let [low, high] = [any_height(), any_height()];
        kani::assume(high <= height);
        [low, high]
    };
    Column {
        height,
        exposed: kani::any(),
        climate: [0.0; 6],
        land,
        sea: kani::any::<bool>().then_some(water),
        underworld,
        island,
        skies: island.map(|_| any_biome()),
        openings: vec![opening(), opening()],
        // Only `opened` reads it.
        sealed: vec![],
        trail: any_trail(),
        stand: None,
        profile: None,
        water: crate::worldgen::Water {
            level: kani::any::<bool>().then(any_height),
            ..Default::default()
        },
        strata: None,
    }
}

/// Trails to sealed caverns may hold any two heights, also in open places, above the roof or
/// in another chunk. `opened` and `covered` have to know what to do with them.
fn any_trail() -> Vec<(i32, u16)> {
    vec![(any_height(), kani::any()), (any_height(), kani::any())]
}

/// Any chunk that `chunks` asks the decision for, and any place in it.
fn any_place(g: &Generator) -> ([i32; 3], [i32; 3], [i32; 3]) {
    let key: [i32; 3] = kani::any();
    kani::assume(check_keys(&[key]).is_ok());
    let (min, max) = corners(key);
    kani::assume(!g.is_outside(min, max));
    GHOST.chunk.set([min, max]);
    let p: [i32; 3] = kani::any();
    kani::assume((0..3).all(|i| min[i] <= p[i] && p[i] <= max[i]));
    (min, max, p)
}

/// The box that `decide` asks carvers about: a chunk, and what is near enough above and
/// below it to be covered. Any place in it.
fn any_box(g: &Generator) -> ([i32; 3], [i32; 3], [i32; 3]) {
    let (mut min, mut max, mut p) = any_place(g);
    let near: i32 = kani::any();
    kani::assume(near >= 0 && near <= 4);
    min[1] -= near;
    max[1] += near;
    p[1] = kani::any();
    kani::assume(min[1] <= p[1] && p[1] <= max[1]);
    GHOST.chunk.set([min, max]);
    (min, max, p)
}

fn any_feature() -> Feature {
    let feature = Feature {
        kind: kani::any(),
        block: 5,
        accent: 6,
        spacing: 24,
        density: 1.0,
        radius: kani::any(),
        height: kani::any(),
        salt: 1,
        support_depth: kani::any(),
        root: kani::any(),
        branch: kani::any(),
        hangs: kani::any(),
    };
    // As `valid_features` demands.
    kani::assume(feature.valid_limbs());
    if feature.kind == kelp::KIND {
        kani::assume(!feature.hangs && kelp::valid(&feature, Realm::Ocean));
    }
    kani::assume(feature.radius >= 1 && feature.radius <= 16);
    kani::assume(feature.height >= 1 && feature.height <= 64);
    kani::assume(feature.support_depth >= 0 && feature.support_depth <= 64);
    feature
}

/// `features::instances_where` is the only place that makes them, and it always takes the
/// sea level of the world. Only waterfalls carry water, and `valid_content` keeps them
/// from hanging.
fn any_instance(feature: &Feature, sea_level: i32) -> features::Instance<'_> {
    let anchor: [i32; 3] = kani::any();
    kani::assume(anchor.iter().all(|v| (-2_000_000..=2_000_000).contains(v)));
    features::Instance {
        anchor,
        feature,
        realm: if feature.kind == kelp::KIND {
            Realm::Ocean
        } else if feature.root != 0 {
            // As `valid_content` demands.
            if kani::any() {
                Realm::Surface
            } else {
                Realm::Skies
            }
        } else {
            any_realm()
        },
        sea_level,
        tree: (feature.root != 0).then(trees::proofs::empty),
        kelp: (feature.kind == kelp::KIND).then(kelp::proofs::masks),
        lantern: 0,
        outcrop: None,
        water: (feature.kind == waterfalls::KIND && !feature.hangs && kani::any())
            .then(waterfalls::proofs::any_water),
    }
}

/// Marks a part. `plain::block` hands parts on without looking inside, so knowing which
/// one it is suffices.
fn mark(joined: bool, number: usize) -> Option<Part> {
    let filling = if joined {
        Filling::Open(0)
    } else {
        Filling::Rock(0)
    };
    kani::any::<bool>().then_some((filling, number as i32))
}

/// Some part or none, but only for the next column.
fn next_part(_: &Generator, _: [i32; 2], column: &Column) -> Option<Part> {
    let (first, number) = GHOST.columns.get();
    assert!(
        std::ptr::eq(column, first.wrapping_add(number)),
        "a skipped column"
    );
    GHOST.columns.set((first, number + 1));
    let part = mark(false, number);
    GHOST.last.set(part);
    if number == 0 {
        GHOST.known.set(part);
    }
    part
}

fn any_part() -> Option<Part> {
    let id = kani::any();
    let filling = if kani::any() {
        Filling::Rock(id)
    } else {
        Filling::Open(id)
    };
    kani::any::<bool>().then(|| (filling, kani::any()))
}

/// Some result or none, but only for the column that comes next and all that is known so far.
fn any_join(known: Part, other: Option<Part>) -> Option<Part> {
    assert!(Some(known) == GHOST.known.get(), "earlier columns are lost");
    assert!(other == GHOST.last.get(), "a column is lost");
    let result = mark(true, GHOST.columns.get().1);
    GHOST.known.set(result);
    result
}

fn checked_decide(
    _: &Generator,
    min: [i32; 3],
    max: [i32; 3],
    _: &Area<'_>,
    filling: Filling,
    top: i32,
) -> Option<u16> {
    kani::cover!(true, "a chunk may be plain");
    assert!([min, max] == GHOST.chunk.get(), "another chunk");
    assert!(GHOST.columns.get().1 == 256, "not all columns were asked");
    assert!(Some((filling, top)) == GHOST.known.get(), "another result");
    kani::any()
}

/// `Columns.Step` in Lean: two parts join only if they have the same filling, and the
/// result is as high as both.
#[kani::proof]
fn joined_columns_agree() {
    let (known, other) = (any_part(), any_part());
    kani::assume(known.is_some());
    let known = known.unwrap();
    let joined = plain::join(known, other);
    kani::cover!(joined.is_some(), "columns that agree");
    if let Some((filling, top)) = joined {
        assert!(other.is_some(), "a column that is not plain was ignored");
        let other = other.unwrap();
        assert!(filling == known.0 && filling == other.0, "another filling");
        assert!(
            top >= known.1 && top >= other.1,
            "a higher column was ignored"
        );
    }
}

/// `plain::block` joins all 256 columns, one after the other. `Columns.all_count` in
/// Lean concludes that the filling and top given to `decide` are right for each.
#[kani::proof]
#[kani::unwind(258)]
#[kani::stub(plain::part, next_part)]
#[kani::stub(plain::join, any_join)]
#[kani::stub(plain::decide, checked_decide)]
fn every_column_of_a_plain_chunk_counts() {
    let g = usual_generator();
    let (min, max): ([i32; 3], [i32; 3]) = kani::any();
    GHOST.chunk.set([min, max]);
    // Nothing here reads the columns, so they stay fresh memory. Writing them would cost
    // the solver too much.
    let mut columns = Vec::with_capacity(256);
    unsafe { columns.set_len(256) };
    let area = Area {
        columns,
        features: vec![],
        structures: vec![],
    };
    GHOST.columns.set((area.columns.as_ptr(), 0));
    plain::block(&g, min, max, &area);
    std::mem::forget((g, area));
}

fn known_carving(_: &Generator, min: [i32; 3], max: [i32; 3], top: i32) -> bool {
    let [low, high] = GHOST.chunk.get();
    let near = low[1] - min[1];
    assert!(near >= 0 && near <= 4, "a box beyond the proofs");
    let (below, above) = (low[1] - near, high[1] + near);
    let expected = [[low[0], below, low[2]], [high[0], above, high[2]]];
    assert!([min, max] == expected, "asked for another chunk");
    let answer = kani::any();
    GHOST.carving.set((top, near, answer));
    answer
}

/// What `no_carver_is_forgotten` promises, and nothing else.
fn known_carved(_: &Generator, p: [i32; 3], surface: i32) -> bool {
    let [mut min, mut max] = GHOST.chunk.get();
    let (top, near, may_carve) = GHOST.carving.get();
    min[1] -= near;
    max[1] += near;
    let inside = (0..3).all(|i| min[i] <= p[i] && p[i] <= max[i]);
    let whole = !may_carve && inside && surface <= top;
    !whole && kani::any()
}

/// Whether no opening reaches the chunk and as many blocks above and below it.
fn is_clear(column: &Column, [min, max]: [[i32; 3]; 2], near: i32) -> bool {
    let mut openings = column.openings.iter();
    openings.all(|[low, high]| *high < min[1] - near || *low > max[1] + near)
}

/// What `rock_away_from_openings_and_carvers_is_closed` shows, and nothing else.
fn known_opened(_: &Generator, p: [i32; 3], surface: i32, column: &Column) -> bool {
    let [min, max] = GHOST.chunk.get();
    let (top, near, may_carve) = GHOST.carving.get();
    let (low, high) = (min[1] - near, max[1] + near);
    let beside = min[0] <= p[0] && p[0] <= max[0] && min[2] <= p[2] && p[2] <= max[2];
    let inside = beside && low <= p[1] && p[1] <= high;
    let clear = GHOST.clear.get() || p[1] > column.height;
    let closed = clear && !may_carve && inside && surface <= top;
    !closed && kani::any()
}

/// Where no opening reaches and no carver may open anything, the rock is whole. The same
/// goes for an island close above an opening, as openings end with the ground. Sealed
/// heights only keep more rock, however many there are and wherever they lie.
#[kani::proof]
#[kani::unwind(8)]
#[kani::stub(Generator::carved, known_carved)]
fn rock_away_from_openings_and_carvers_is_closed() {
    let g = usual_generator();
    let key: [i32; 3] = kani::any();
    kani::assume(check_keys(&[key]).is_ok());
    let (min, max) = corners(key);
    GHOST.chunk.set([min, max]);
    let (near, top, surface): (i32, i32, i32) = kani::any();
    kani::assume(near >= 0 && near <= 4 && surface <= top);
    GHOST.carving.set((top, near, false));
    let mut column = whole_ground(any_height());
    let height = column.height;
    let opening = || {
        let [low, high] = [any_height(), any_height()];
        kani::assume(high <= height);
        [low, high]
    };
    column.openings = vec![opening(), opening(), opening()];
    // A sealed cavern, and the rock that two beds of remains keep.
    let kept = || [any_height(), any_height()];
    column.sealed = vec![kept(), kept(), kept()];
    let p: [i32; 3] = kani::any();
    kani::assume((0..3).all(|i| {
        let reach = if i == 1 { near } else { 0 };
        min[i] - reach <= p[i] && p[i] <= max[i] + reach
    }));
    if is_clear(&column, [min, max], near) || p[1] > height {
        kani::cover!(column.is_floor(p[1]), "the floor of a room");
        assert!(!g.opened(p, surface, &column), "an opening is missed");
    }
    std::mem::forget((g, column));
}

/// A column of nothing but ground.
fn whole_ground(height: i32) -> Column {
    Column {
        height,
        exposed: false,
        climate: [0.0; 6],
        land: 0,
        sea: None,
        underworld: None,
        island: None,
        skies: None,
        openings: vec![],
        sealed: vec![],
        trail: vec![],
        stand: None,
        profile: None,
        water: Default::default(),
        strata: None,
    }
}

fn any_cover_noise(_: u64, _: Field, _: [f64; 3]) -> f64 {
    any_noise()
}

/// Exercise the connection without stubbing the lookup. A thin bed can lie
/// wholly inside a chunk whose first and last blocks are both ordinary rock.
#[kani::proof]
#[kani::unwind(8)]
fn a_plain_fill_cannot_erase_an_interior_bed() {
    let mut g = usual_generator();
    let (start, stop, id): (i32, i32, u16) = kani::any();
    kani::assume(-4096 <= start && start < stop && stop <= 4095 && id > 0);
    let base = g.settings.biomes[0].rock;
    g.settings.biomes[0].bands = vec![(start, id), (stop, base)];
    let (bottom, top, y): (i32, i32, i32) = kani::any();
    let (low, high) = g.bounds();
    kani::assume(low <= bottom && bottom <= high - 15 && bottom % 16 == 0);
    kani::assume(bottom <= y && y <= bottom + 15 && bottom + 15 <= top && top <= high - 2);
    let column = sampled_column(&g, top, 0);
    let part = plain::part(&g, [bottom, bottom + 15], &column);
    let inside = bottom < start && stop <= bottom + 15 && id != base;
    kani::cover!(
        inside && stop == start + 1 && column.exposed,
        "thin bed below a bare cliff"
    );
    if inside {
        assert!(part.is_none(), "plain fill erased an interior bed");
    }
    if let Some((fill, _)) = part {
        let expected = if start <= y && y < stop { id } else { base };
        assert!(fill == Filling::Rock(expected), "wrong bed in plain fill");
    }
    if start == bottom && stop == bottom + 16 && top >= bottom + 19 {
        kani::cover!(id != base, "a whole bed between chunk borders");
        assert!(part == Some((Filling::Rock(id), top)), "missed a whole bed");
    }
    std::mem::forget(g);
}

/// Compare the real fill and full lookup in any column, including chunks
/// that cross the roof of the underworld. Carvers and decorations come later.
#[kani::proof]
#[kani::unwind(8)]
fn plain_rock_agrees_with_every_layer() {
    let mut g = any_generator(vec![]);
    let (min, max, p) = any_place(&g);
    let column = any_column(&g);
    let (bands, n) = bands::ordered::<6>();
    let mut table = Vec::from(bands);
    table.truncate(n);
    g.settings.biomes[column.land].bands = table;
    if let Some((Filling::Rock(id), _)) = plain::part(&g, [min[1], max[1]], &column) {
        let layers = g.layers(&column);
        kani::cover!(
            n == 6
                && min[1] > layers.roof
                && max[1] <= layers.rock_top()
                && id != layers.ground.rock,
            "a whole bed"
        );
        kani::cover!(
            min[1] <= layers.roof && layers.roof < max[1] && n > 0,
            "a bed continues across the roof"
        );
        assert!(
            g.layer(p[1], &column).is_some_and(|(block, _)| block == id),
            "a place in a plain chunk holds another block"
        );
    }
    std::mem::forget((g, column));
}

/// `rock_away_from_caves_is_never_covered` shows that it is one of these.
fn known_near(_: &Generator) -> i32 {
    GHOST.near.get()
}

/// What `rock_away_from_caves_is_never_covered` shows, and nothing else.
fn known_covered(_: &Generator, p: [i32; 3], rock: u16, column: &Column) -> u16 {
    let [min, max] = GHOST.chunk.get();
    let (top, _, may_carve) = GHOST.carving.get();
    let inside = (0..3).all(|i| min[i] <= p[i] && p[i] <= max[i]);
    let clear = GHOST.clear.get() || p[1] > column.height;
    let clear = clear && column.trail_at(p[1]).is_none();
    if clear && !may_carve && inside && column.height <= top {
        rock
    } else {
        kani::any()
    }
}

/// Covers look no further than `cover_depth` says, so rock stays rock if nothing is open
/// that near and no trail runs through it. Nothing covers an island, which lies above the
/// underworld. Two covers of any depth in each biome, and a trail at any other height.
#[kani::proof]
#[kani::unwind(8)]
#[kani::stub(Generator::opened, known_opened)]
#[kani::stub(noise::sample, any_cover_noise)]
fn rock_away_from_caves_is_never_covered() {
    let mut g = any_generator(vec![]);
    for biome in &mut g.settings.biomes {
        let covers = [any_cover(), any_cover()];
        kani::assume(covers.iter().all(is_thin));
        if kani::any() {
            biome.cover = Vec::from(covers);
        }
    }
    let near = g.cover_depth();
    assert!(near >= 0 && near <= 4, "a cover beyond the proofs");
    let (_, _, p) = any_place(&g);
    let mut column = whole_ground(any_height());
    column.underworld = kani::any::<bool>().then(|| (any_height(), any_biome()));
    // As in `any_column`.
    kani::assume(
        column
            .underworld
            .is_none_or(|(roof, _)| roof < column.height),
    );
    column.trail = any_trail();
    kani::assume(column.trail_at(p[1]).is_none());
    let (top, rock) = (any_height(), kani::any());
    kani::assume(column.height <= top);
    let clear = kani::any();
    kani::assume(clear || p[1] > column.height);
    GHOST.clear.set(clear);
    GHOST.carving.set((top, near, false));
    let deep = column.underworld.is_some_and(|(roof, _)| p[1] <= roof);
    kani::cover!(deep && near == 4, "rock below a deep cover");
    kani::cover!(!clear, "an island close above an opening");
    assert!(
        g.covered(p, rock, &column) == rock,
        "covered without a cave"
    );
    std::mem::forget((g, column));
}

// The test point is outside the box. Even entering the shard calculation is a bug.
fn no_cluster<'a>(_: &features::Instance<'a>, _: [i32; 3]) -> u16
where
    'a: 'a,
{
    unreachable!("computed a crystal outside its box")
}

/// Every place in a plain chunk holds its block, whichever column it is in, whatever rooms
/// open in it, whatever covers their rock and wherever trails run.
#[kani::proof]
#[kani::unwind(26)]
#[kani::stub(plain::may_carve, known_carving)]
#[kani::stub(Generator::opened, known_opened)]
#[kani::stub(Generator::covered, known_covered)]
#[kani::stub(Generator::cover_depth, known_near)]
#[kani::stub(features::Instance::sampled_block, any_feature_block)]
#[kani::stub(trees::Tree::root_at, any_root)]
#[kani::stub(trees::Tree::canopy, any_canopy)]
#[kani::stub(structures::Instance::touches, known_touch)]
fn a_plain_chunk_holds_one_block_everywhere() {
    let g = any_generator(vec![]);
    let (min, max, p) = any_place(&g);
    let feature = any_feature();
    GHOST.structure_touches.set(kani::any());
    // Until `may_carve` is asked, anything may be carved.
    GHOST.carving.set((0, 0, true));
    let area = Area {
        columns: vec![],
        features: vec![any_instance(&feature, g.settings.sea_level)],
        // `known_touch` answers for it, so it needs no parts.
        structures: vec![structure_without_parts()],
    };
    let column = any_column(&g);
    let near: i32 = kani::any();
    kani::assume(near >= 0 && near <= 4);
    GHOST.near.set(near);
    GHOST.clear.set(is_clear(&column, [min, max], near));
    // `Columns.all_count` in Lean gives these two for each column.
    let top = any_height();
    if let Some((filling, own_top)) = plain::part(&g, [min[1], max[1]], &column)
        && own_top <= top
    {
        let decision = plain::decide(&g, min, max, &area, filling, top);
        let plant = &area.features[0];
        if matches!(filling, Filling::Open(water) if water != 0) && plant.kelp.is_some() {
            let [x, y, z] = plant.anchor;
            let reaches = plant.touches(min, max);
            let clear = !GHOST.structure_touches.get();
            kani::cover!(
                clear && reaches && y < min[1] && y + feature.height > max[1] + 1,
                "water halfway up a stem"
            );
            kani::cover!(
                clear
                    && reaches
                    && x + feature.radius == min[0]
                    && z + feature.radius == min[2]
                    && y + feature.height - 1 == min[1],
                "one corner of a crown"
            );
            assert!(
                !reaches || decision.is_none(),
                "plain water may hide a plant"
            );
            kani::cover!(decision.is_some(), "plain sea beside a plant");
        }
        let Some(id) = decision else {
            std::mem::forget((g, area));
            return;
        };
        kani::cover!(id == 0, "air");
        kani::cover!(id > 0 && p[1] > column.height, "water or an island");
        kani::cover!(id > 0 && p[1] < column.height, "rock");
        let deep = column.underworld.is_some_and(|(roof, _)| p[1] <= roof);
        kani::cover!(deep, "rock of the underworld");
        kani::cover!(
            deep && column.trail[0].0 == max[1] + 1,
            "rock below a trail"
        );
        let [low, high] = column.openings[0];
        kani::cover!(deep && low <= high && low > max[1], "rock below a room");
        kani::cover!(id == 0 && high == column.height, "air above a chasm");
        kani::cover!(
            area.features[0].in_water() && Some(id) == column.sea,
            "an ocean"
        );
        assert!(!GHOST.structure_touches.get(), "a structure is missing");
        let near = &area.features[0];
        if matches!(filling, Filling::Rock(_)) && feature.root != 0 {
            kani::cover!(near.realm == Realm::Surface, "plain rock beyond the roots");
            kani::cover!(
                near.realm == Realm::Skies && p[1] > column.height,
                "plain rock of an island beyond the roots"
            );
            assert!(!near.touches(min, max), "plain rock may hide a buried root");
        }
        let real = if near.touches(min, max) {
            g.natural_block(p, &column, &[near])
        } else {
            g.natural_block(p, &column, &[])
        };
        assert!(real == id, "a place in a plain chunk holds another block");
    }
    std::mem::forget((g, area));
}

/// If `may_open` says no, the carver opens no place in the box, below any ground that is
/// not higher than `may_open` was told.
fn no_place_is_opened(carver: Carver) {
    let g = any_generator(vec![carver]);
    let c = &g.settings.carvers[0];
    let (min, max, p) = any_box(&g);
    let (surface, top) = (any_height(), any_height());
    kani::assume(surface <= top);
    if !plain::may_open(&g, c, min, max, top) {
        kani::cover!(GHOST.boxes.get()[0].known, "a carver near the box");
        assert!(!g.opens(c, p, surface), "a cave is missed");
    }
    std::mem::forget(g);
}

#[kani::proof]
#[kani::unwind(26)]
#[kani::stub(noise::limits, any_limits)]
#[kani::stub(noise::sample, any_sample)]
fn no_cave_is_missed() {
    no_place_is_opened(Carver {
        kind: 0,
        ..any_carver(0)
    });
}

fn known_width(_: &Carver) -> f64 {
    GHOST.rift_width.get()
}

/// All that `no_rift_is_missed` needs to know about the width.
fn may_be_width(width: f64) -> bool {
    width >= 0.0 && width <= 0.05
}

#[kani::proof]
fn rifts_are_narrow() {
    let carver = any_carver(0);
    kani::assume(carver.threshold >= 0.5 && carver.threshold <= 0.95);
    assert!(may_be_width(carver.rift_width()));
}

#[kani::proof]
#[kani::unwind(5)]
#[kani::stub(noise::limits, any_limits)]
#[kani::stub(noise::sample, any_sample)]
#[kani::stub(settings::Carver::rift_width, known_width)]
fn no_rift_is_missed() {
    let width = kani::any();
    kani::assume(may_be_width(width));
    GHOST.rift_width.set(width);
    let carver = any_carver(0);
    kani::assume(carver.kind != 0);
    no_place_is_opened(carver);
}

fn known_opening(_: &Generator, c: &Carver, min: [i32; 3], max: [i32; 3], top: i32) -> bool {
    assert!([min, max] == GHOST.chunk.get(), "asked for another chunk");
    assert!(top == GHOST.top.get(), "asked for another height");
    GHOST.may_open.get()[c.field.salt as usize]
}

/// What the two proofs above promise, and nothing else.
fn known_open(_: &Generator, c: &Carver, p: [i32; 3], surface: i32) -> bool {
    let [min, max] = GHOST.chunk.get();
    let inside = (0..3).all(|i| min[i] <= p[i] && p[i] <= max[i]);
    let may_open = GHOST.may_open.get()[c.field.salt as usize];
    (may_open || !inside || surface > GHOST.top.get()) && kani::any()
}

/// If `may_carve` says no, `carved` says no, with the most carvers that a world can have.
#[kani::proof]
#[kani::unwind(26)]
#[kani::stub(plain::may_open, known_opening)]
#[kani::stub(Generator::opens, known_open)]
fn no_carver_is_forgotten() {
    let g = any_generator((0..4).map(any_carver).collect());
    let (min, max, p) = any_box(&g);
    let (surface, top) = (any_height(), any_height());
    kani::assume(surface <= top);
    GHOST.top.set(top);
    GHOST.may_open.set(kani::any());
    if !plain::may_carve(&g, min, max, top) {
        kani::cover!(true, "no carver near the box");
        assert!(!g.carved(p, surface), "a carver is forgotten");
    }
    std::mem::forget(g);
}

/// A structure that does not touch a chunk leaves it alone.
#[kani::proof]
#[kani::unwind(26)]
#[kani::stub(structures::Instance::touches, known_touch)]
fn far_structures_change_nothing() {
    let g = usual_generator();
    let key: [i32; 3] = kani::any();
    kani::assume(check_keys(&[key]).is_ok());
    let (min, max) = corners(key);
    GHOST.chunk.set([min, max]);
    let instances = [structure_without_parts()];
    let before: [u8; 8] = kani::any();
    let mut bytes = before;
    assert!(structures::chunk(&instances, min).is_none());
    g.add_structures(&mut bytes, &instances, min);
    assert!(bytes == before, "a structure changed a chunk far away");
    std::mem::forget((g, instances));
}

/// Whether an offset from the anchor lies in the box around a feature.
fn in_its_box(f: &Feature, [x, y, z]: [i32; 3]) -> bool {
    y >= 0 && y < f.height && x >= -f.radius && x <= f.radius && z >= -f.radius && z <= f.radius
}

/// Any shape in its box, and nothing outside.
fn any_shape<'a>(instance: &features::Instance<'a>, offset: [i32; 3], _: i32) -> u16
where
    'a: 'a,
{
    if in_its_box(instance.feature, offset) {
        kani::any()
    } else {
        0
    }
}

/// So `any_shape` allows all that the real shapes do.
#[kani::proof]
#[kani::stub(features::Instance::cluster, no_cluster)]
fn a_feature_stays_in_its_box() {
    let feature = any_feature();
    let instance = any_instance(&feature, kani::any());
    let offset: [i32; 3] = kani::any();
    kani::assume(offset.iter().all(|v| *v >= -5_000_000 && *v <= 5_000_000));
    kani::assume(!in_its_box(&feature, offset));
    let cell = kani::any();
    kani::assume(cell >= 1 && cell <= 32);
    assert!(instance.shape(offset, cell) == 0, "outside its box");
}

/// Any water at all, in its box and outside. The harnesses in `waterfalls.rs` are about
/// the real one.
fn any_water_block(_: &waterfalls::Water, _: &Feature, _: [i32; 3], _: &Column, _: i32) -> u16 {
    kani::any()
}

/// Outside its reach a feature has no blocks, so `touches` may skip it. This holds for
/// the water of an island too, whatever its brook and its fall are like.
#[kani::proof]
#[kani::stub(features::Instance::shape, any_shape)]
#[kani::stub(waterfalls::Water::block, any_water_block)]
#[kani::stub(trees::Tree::root_at, any_root)]
#[kani::stub(trees::Tree::canopy, any_canopy)]
fn a_feature_stays_within_its_reach() {
    let feature = any_feature();
    let instance = any_instance(&feature, kani::any());
    let (min, max): ([i32; 3], [i32; 3]) = kani::any();
    let p: [i32; 3] = kani::any();
    kani::assume((0..3).all(|i| min[i] <= p[i] && p[i] <= max[i]));
    kani::assume((0..3).all(|i| min[i] >= -2_000_000 && max[i] <= 2_000_000));
    let column = sample_column();
    if !instance.touches(min, max) {
        kani::cover!(true, "a place beyond its reach");
        kani::cover!(instance.water.is_some(), "a waterfall beyond its reach");
        kani::cover!(instance.tree.is_some(), "a tree beyond its reach");
        kani::cover!(
            instance.kelp.is_some() && p[1] == instance.anchor[1] + 63 && feature.height == 64,
            "beside the highest crown"
        );
        let (id, cell): (u16, i32) = kani::any();
        kani::assume((1..=32).contains(&cell));
        assert!(
            instance.grown(id, p, &column, cell) == id,
            "beyond its reach"
        );
        if instance.tree.is_none() {
            assert!(
                instance.sampled_block(p, &column, 1) == 0,
                "outside the shape"
            );
        }
    }
}

// Not from `any_column`: a whole world would keep the solver busy for nothing.
fn sample_column() -> Column {
    Column {
        height: any_height(),
        exposed: kani::any(),
        climate: [0.0; 6],
        land: kani::any(),
        sea: kani::any(),
        underworld: kani::any(),
        island: kani::any::<bool>().then(|| (any_height(), any_height())),
        skies: kani::any(),
        openings: vec![],
        sealed: vec![],
        trail: vec![],
        stand: None,
        profile: None,
        water: Default::default(),
        strata: None,
    }
}

/// Check the result against the declared box independently of touches. Shapes
/// and root membership are arbitrary, including false positives out of bounds.
/// So even a root that would come out below its island replaces nothing there.
#[kani::proof]
#[kani::stub(features::Instance::sampled_block, any_feature_block)]
#[kani::stub(trees::Tree::root_at, any_root)]
#[kani::stub(trees::Tree::canopy, any_canopy)]
fn only_a_root_inside_its_tree_can_replace_ground() {
    let f = any_feature();
    let instance = any_instance(&f, any_height());
    let column = sample_column();
    let p: [i32; 3] = kani::any();
    kani::assume(p.iter().all(|v| (-2_000_000..=2_000_000).contains(v)));
    let (id, cell): (u16, i32) = kani::any();
    kani::assume((1..=32).contains(&cell));
    let new = instance.grown(id, p, &column, cell);
    let [x, y, z] = std::array::from_fn(|i| p[i] - instance.anchor[i]);
    if new != id && f.root != 0 {
        assert!(
            x.abs() <= f.radius && z.abs() <= f.radius && y >= -f.support_depth && y < f.height,
            "tree changed a block outside its box"
        );
        kani::cover!(cell == 16, "distant tree");
    }
    // The ground of the land or an island, and not water that a plant may fill.
    if id != 0 && (p[1] <= column.height || column.sea != Some(id)) {
        let allowed = features::may_grow(id, p, &column);
        let is_soil = |top: i32| p[1] <= top && top - p[1] <= 4;
        let on_island = column.island.is_some_and(|(_, top)| is_soil(top));
        assert!(allowed == (is_soil(column.height) || on_island));
        kani::cover!(
            allowed && f.root == 0 && instance.in_water(),
            "ocean plant at ground"
        );
        kani::cover!(
            allowed && new != id && column.height - p[1] == 4,
            "deepest root"
        );
        kani::cover!(
            allowed
                && new != id
                && instance.realm == Realm::Skies
                && column.island.is_some_and(|(_, top)| top - p[1] == 4),
            "deepest root in an island"
        );
        if new != id {
            // Check the catalog independently of valid_limbs. Both the original
            // tree and the seven grove forms can put their own roots in soil.
            assert!(
                matches!(f.kind, 0 | 7..=13)
                    && f.root != 0
                    && f.branch != 0
                    && new == f.root
                    && cell == 1,
                "non-root replaced ground"
            );
            if allowed && instance.realm == Realm::Surface {
                kani::cover!(f.kind == 0, "original tree root in soil");
                kani::cover!(f.kind == 7, "spreading tree root in soil");
                kani::cover!(f.kind == 8, "slender tree root in soil");
                kani::cover!(f.kind == 9, "stool tree root in soil");
                kani::cover!(f.kind == 10, "tiered tree root in soil");
                kani::cover!(f.kind == 11, "weeping tree root in soil");
                kani::cover!(f.kind == 12, "paired tree root in soil");
                kani::cover!(f.kind == 13, "vase tree root in soil");
            }
            // Its own ground: the land, or the island that the column belongs to.
            assert!(
                match instance.realm {
                    Realm::Surface => p[1] <= column.height,
                    Realm::Skies => column
                        .island
                        .is_some_and(|(bottom, top)| bottom <= p[1] && p[1] <= top),
                    _ => false,
                },
                "a root replaced the ground of another realm"
            );
        }
    }
}

/// `Noise.Unit` in Lean: the random numbers lie between 0 and 1.
#[kani::proof]
fn random_numbers_lie_between_0_and_1() {
    let number = noise::unit(kani::any());
    assert!(number >= 0.0 && number < 1.0);
}
