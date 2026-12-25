//! Columns of distant tiles. Each harness runs the production code and compares what it
//! says about one arbitrary height with what visiting that single block gives.
//! `Runs.lean` proves the same rules for any number of runs and blocks.
use wyram_core::worldgen::{
    Carver, Field, Ground, Layers, Run, Runs, change, cover, solid_below, thicken,
};

/// No world reaches further, see `Settings::valid`.
const FAR: i32 = 4096;

#[path = "bands.rs"]
mod bands;

fn between(low: i32, high: i32) -> i32 {
    let value = kani::any();
    kani::assume(low <= value && value <= high);
    value
}

/// Solid ground of any biome, up to a height.
fn any_ground(top: i32) -> Ground {
    Ground {
        top,
        surface: kani::any(),
        soil: kani::any(),
        rock: kani::any(),
    }
}

/// What a client finds at a height.
fn at(runs: &[Run], y: i32) -> Option<u16> {
    let mut i = 0;
    while i < runs.len() {
        if y <= runs[i].0 {
            return Some(runs[i].1);
        }
        i += 1;
    }
    None
}

/// Reads one height from runs as they are pushed. `pushes_become_runs` shows that the
/// finished column holds the same.
struct Reader {
    y: i32,
    end: i32,
    found: Option<u16>,
}
impl Reader {
    fn new(low: i32, y: i32) -> Self {
        Self {
            y,
            end: low - 1,
            found: None,
        }
    }
    fn push(&mut self, top: i32, id: u16) {
        assert!(top > self.end, "runs do not rise");
        self.end = top;
        if self.found.is_none() && self.y <= top {
            self.found = Some(id);
        }
    }
}

/// `N` runs with arbitrary heights and blocks, as `Runs` keeps them.
fn column<const N: usize>(low: i32, longest: i32) -> [Run; N] {
    let mut runs = [(0, 0); N];
    let mut end = low - 1;
    let mut i = 0;
    while i < N {
        end += between(1, longest);
        runs[i] = (end, kani::any());
        kani::assume(i == 0 || runs[i].1 != runs[i - 1].1);
        i += 1;
    }
    runs
}

/// `Runs` holds what was pushed, joins equal neighbors and never loses the end.
#[kani::proof]
#[kani::unwind(5)]
fn pushes_become_runs() {
    const PUSHES: usize = 3;
    let low = between(-FAR, FAR);
    let y = between(low, 4 * FAR);
    let mut reader = Reader::new(low, y);
    let mut column = Runs::default();
    column.restart(low);
    for _ in 0..PUSHES {
        let (top, id) = (reader.end + between(1, FAR), kani::any());
        column.push(top, id);
        reader.push(top, id);
    }
    let runs = column.runs();
    assert!(at(runs, y) == reader.found, "wrong block");
    assert!(runs[runs.len() - 1].0 == reader.end, "another height");
    for i in 1..runs.len() {
        assert!(runs[i - 1].0 < runs[i].0, "runs do not rise");
        assert!(runs[i - 1].1 != runs[i].1, "equal neighbors");
    }
}

/// One step of `Layers::runs`: the block it asks for stands for all blocks since the last
/// one. `borders_are_visited` in Lean follows the steps up to the top of any world.
#[kani::proof]
#[kani::unwind(14)]
fn layers_change_only_at_their_borders() {
    let low = between(-FAR, FAR - 64);
    let high = between(low + 63, FAR - 1);
    let ground = between(low + 4, high - 2);
    let island = kani::any::<bool>().then(|| {
        let top = between(low + 1, high);
        (between(low, top - 1), top)
    });
    let (entries, n) = bands::ordered::<6>();
    let layers = Layers {
        bounds: (low, high),
        sea_level: between(low, high),
        // Any place below the top of the ground, or none in this world.
        roof: between(low - 1, ground - 1),
        deep: kani::any(),
        ground: any_ground(ground),
        bands: &entries[..n],
        exposed: kani::any(),
        island: island.map(|(bottom, top)| (bottom, any_ground(top))),
        water: kani::any(),
    };
    // Any depth to which carvers open the ground and the island.
    let ground_floor = between(low, ground);
    let island_floor = match island {
        Some((bottom, top)) if top > ground => between(bottom.max(ground + 1) - 1, top),
        _ => ground,
    };
    let floors = [ground_floor, island_floor];

    let last = between(low - 1, high - 1);
    let next = layers.next_top(floors, last);
    assert!(last < next && next <= high, "no progress");
    let y = between(last + 1, next);
    let open = if y <= ground {
        y > ground_floor
    } else {
        island.is_some_and(|(bottom, top)| bottom <= y && y <= top) && y > island_floor
    };
    let visited = match layers.block(y) {
        Some((id, _)) if !open => id,
        _ => 0,
    };
    kani::cover!(open && y <= ground, "opened ground");
    kani::cover!(open && y > ground, "opened island");
    kani::cover!(next - last > 1000, "many blocks at once");
    kani::cover!(
        n == 6 && last == layers.roof && next == entries[1].0 - 1 && next < ground - 4,
        "bed above roof"
    );
    kani::cover!(
        n > 0 && layers.exposed && next == ground && entries[0].0 == ground && !open,
        "bare cliff top"
    );
    assert!(layers.carved_block(floors, y) == visited, "wrong block");
    assert!(
        layers.carved_block(floors, next) == visited,
        "border missing"
    );
}

/// Plants, edits and parts of structures change exactly the blocks they ask for.
#[kani::proof]
#[kani::unwind(5)]
fn change_visits_only_its_reach() {
    const REACH: i32 = 3;
    let low = between(-FAR, FAR);
    let runs = column::<3>(low, FAR);
    let high = runs[2].0;
    let y = between(low, high);
    let before = at(&runs, y).unwrap();
    // The range may start below the column, end above it, or be empty.
    let from = between(-3 * FAR, 5 * FAR);
    let to = between(-3 * FAR, from + REACH - 1);
    let mut answer = None;
    let mut reader = Reader::new(low, y);
    let block = |at, id| {
        let new = kani::any();
        if at == y {
            assert!(id == before && answer.is_none(), "asked wrongly");
            answer = Some(new);
        }
        new
    };
    change(&runs, low, [from, to], block, |top, id| {
        reader.push(top, id)
    });
    let inside = from <= y && y <= to;
    kani::cover!(inside && answer != Some(before), "changed");
    assert!(answer.is_some() == inside, "another reach");
    assert!(
        reader.found == Some(answer.unwrap_or(before)),
        "wrong block"
    );
    assert!(reader.end == high, "another height");
}

/// Structures replace blocks except where they have air.
#[kani::proof]
#[kani::unwind(9)]
fn cover_replaces_all_but_air() {
    let low = between(-FAR, FAR);
    let ground = column::<4>(low, FAR);
    let mut structure = column::<4>(low, FAR);
    let high = ground[3].0;
    kani::assume(structure[2].0 < high);
    structure[3].0 = high;
    let y = between(low, high);
    let mut reader = Reader::new(low, y);
    cover(&ground, &structure, |top, id| reader.push(top, id));
    let visited = match at(&structure, y).unwrap() {
        0 => at(&ground, y).unwrap(),
        id => id,
    };
    assert!(reader.found == Some(visited), "wrong block");
    assert!(reader.end == high, "another height");
}

/// The top of each solid part covers a whole cell, whatever lies between the parts.
#[kani::proof]
#[kani::unwind(6)]
fn thicken_shows_the_surface() {
    const RUNS: usize = 5;
    let low = between(-FAR, FAR);
    let runs = column::<RUNS>(low, FAR);
    let high = runs[RUNS - 1].0;
    let water: u16 = kani::any();
    let open = |id| id == 0 || id == water;
    let cell = between(1, 16);
    let keep = between(low - 1, high);
    let y = between(low, high);
    let own = at(&runs, y).unwrap();
    let mut visited = own;
    if !open(own) {
        // The top of the solid part around `y`. There is always exactly one: no open block
        // lies between, and the next one is open or beyond the world.
        let surface = between(y, high);
        kani::assume(at(&runs, surface + 1).is_none_or(open));
        for i in 0..RUNS {
            let first = if i == 0 { low } else { runs[i - 1].0 + 1 };
            kani::assume(!open(runs[i].1) || runs[i].0 < y || first > surface);
        }
        if y > keep && surface - y < cell {
            visited = at(&runs, surface).unwrap();
        }
    }
    let mut reader = Reader::new(low, y);
    thicken(&runs, low, cell, keep, open, |top, id| reader.push(top, id));
    kani::cover!(
        y == keep && !open(own) && visited == own && cell == 16,
        "protected rim"
    );
    if y <= keep {
        assert!(reader.found == Some(own), "painted over a protected band");
    }
    kani::cover!(visited != own, "thicker surface");
    assert!(reader.found == Some(visited), "wrong block");
    assert!(reader.end == high, "another height");
}

/// The first block that stays, although rifts let the search skip open heights.
#[kani::proof]
#[kani::unwind(10)]
fn search_stops_at_the_first_solid_block() {
    const DEPTH: i32 = 8;
    let bottom = between(-FAR, FAR);
    let top = bottom + between(-1, DEPTH - 1);
    // Any height, and whether carvers open it. Nothing is known about the others.
    let (y, is_open) = (between(bottom, bottom + DEPTH - 1), kani::any::<bool>());
    let floor = solid_below(top, bottom, |at| {
        assert!(bottom <= at && at <= top, "asked outside");
        let lowest = kani::any::<bool>().then(|| between(bottom, at));
        kani::assume(at != y || lowest.is_some() == is_open);
        // What `rifts_open_everything_below` guarantees.
        kani::assume(is_open || !lowest.is_some_and(|lowest| lowest <= y && y <= at));
        lowest
    });
    assert!(bottom - 1 <= floor && floor <= top.max(bottom - 1));
    assert!(y > top || y <= floor || is_open, "closed block opened");
    assert!(y != floor || !is_open, "open block kept");
}

/// A carver that opens a height may open every height down to the one it names. Its
/// noise is the only other input, and `open_down_to` skips only where that has no height.
#[kani::proof]
fn rifts_open_everything_below() {
    let carver = Carver {
        kind: kani::any(),
        field: Field {
            scale: 48.0,
            octaves: 2,
            salt: 0,
        },
        threshold: 0.68,
        min_y: between(-FAR, FAR),
        max_y: between(-FAR, FAR),
        surface_buffer: between(0, 32),
    };
    let (surface, y) = (between(-FAR, FAR), between(-FAR, FAR));
    kani::assume(carver.reaches(y, surface));
    let lowest = carver.open_down_to(y);
    assert!(lowest <= y, "no progress");
    let below = between(lowest, y);
    assert!(carver.reaches(below, surface), "skips a closed height");
}
