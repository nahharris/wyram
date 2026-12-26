//! One population in one cell. The query can see any subset of its attempts.
//! The attempt number names the entire (position, site, structure) record.
//! Noise gives the pose hash. Biome, density and terrain decide suitability.
use super::*;
use std::cell::Cell;

#[path = "structures/layers.rs"]
mod layers;
#[path = "structures/wear.rs"]
mod wear;

// The tallest solid endpoint is at most (256 + 64) * 2 above the bed.
#[kani::proof]
fn burial_covers_the_top_without_lifting_deeper_parts() {
    let (offset, top, cover): (i32, i32, i32) = kani::any();
    kani::assume((-256..=256).contains(&offset));
    kani::assume((-512..=640).contains(&top));
    kani::assume((1..=256).contains(&cover));
    let placed = burial_offset(offset, top, cover);
    assert!(placed <= offset && placed + top <= -cover);
    assert!(placed == offset || placed + top == -cover);
    kani::cover!(placed == offset && placed + top < -cover);
    kani::cover!(placed < offset && top == 640);
}

// Accept every possible output of the choice draw. Keep the actual
// iterator over the first form and alternatives, including their order.
fn draw(value: u64, x: i32, y: i32, z: i32) -> u64 {
    assert!(x == 7 && y == 0 && z == 0);
    value
}

#[kani::proof]
#[kani::unwind(8)]
#[kani::stub(noise::hash, draw)]
fn five_forms_have_five_slots() {
    let marker = |block| {
        vec![super::super::StructurePart {
            from: [0.0; 3],
            to: [0.0; 3],
            radius: [1.0; 2],
            block,
        }]
    };
    let tree = Structure {
        parts: marker(1),
        alternatives: vec![marker(2), marker(3), marker(4), marker(5)],
        salt: 511,
        spacing: 2030,
        density: 1.0,
        offset: 0,
        scale: [1.68, 2.0],
        max_slope: 0.3,
        wear: 0.04,
        search: true,
        follow_ground: true,
        hall: None,
        burial: None,
        water_depth: None,
        overgrowth: (0.0, 0),
    };
    let hash: u64 = kani::any();
    let form = tree.form(hash);
    assert!(form.len() == 1 && form[0].block == 1 + (hash % 5) as u16);
    kani::cover!(form[0].block == 4, "last living branch");
    kani::cover!(form[0].block == 5, "last alternative");
    std::mem::forget(tree);
}

#[kani::proof]
#[kani::unwind(33)]
fn one_winner_per_cell() {
    let search: bool = kani::any();
    let visible: u32 = kani::any();
    let suitable = kani::any::<u32>() & if search { u32::MAX } else { 1 };
    let hashes: [u64; 32] = kani::any();
    let calls = std::cell::Cell::new(0);
    let chosen = winner(
        search,
        |i| ([i, !i], hashes[i as usize]),
        |[i, _]| visible & (1 << i) != 0,
        |[i, z], hash| {
            assert!(i == calls.get() && z == !i && hash == hashes[i as usize]);
            calls.set(i + 1);
            (suitable & (1 << i) != 0).then_some(i)
        },
    );
    let first = suitable.trailing_zeros();
    let expected = if first < 32 && visible & (1 << first) != 0 {
        Some((first as i32, hashes[first as usize]))
    } else {
        None
    };
    kani::cover!(
        search && suitable == 3 && visible == 2,
        "earlier winner outside"
    );
    kani::cover!(
        first == 31 && chosen.is_some(),
        "last attempt reaches query"
    );
    kani::cover!(!search && chosen.is_some(), "single attempt");
    if calls.get() == 0 {
        assert!(
            visible & if search { u32::MAX } else { 1 } == 0,
            "skipped a reachable cell"
        );
    }
    assert!(chosen == expected, "query changed the winning site or pose");
}

fn coordinate() -> i32 {
    let v = kani::any();
    kani::assume((-1_010_000..=1_010_000).contains(&v));
    v
}

#[kani::proof]
fn a_reachable_anchor_passes_clipping() {
    let min = [coordinate(), coordinate()];
    let max = [coordinate(), coordinate()];
    let anchor = [coordinate(), coordinate()];
    let m = kani::any::<i32>();
    kani::assume((0..=257).contains(&m));
    for i in 0..2 {
        let at = coordinate();
        kani::assume(min[i] <= at && at <= max[i] && (at - anchor[i]).abs() <= m);
    }
    kani::cover!(anchor[0] < min[0] && anchor[1] > max[1]);
    assert!(near(anchor, min, max, m), "reachable anchor clipped");
}

/// One axis. Floor division by positive spacing is monotone. If a cell
/// were omitted, some boundary would separate the anchor from the range.
/// Check every possible boundary, even those on irregular grids.
#[kani::proof]
fn a_reachable_cell_is_searched() {
    let (lo, hi, at) = (coordinate(), coordinate(), coordinate());
    let boundary = kani::any::<i32>();
    let index = |v: i32| i32::from(v >= boundary);
    let m = kani::any::<i32>();
    kani::assume((0..=257).contains(&m));
    kani::assume(lo <= hi && lo <= at + m && hi >= at - m);
    kani::cover!(at < 0 && hi < at);
    assert!(cells(lo, hi, m, index).contains(&index(at)));
}

// Validated reach is 256 including radii. Allow a whole extra block in either
// direction on each axis after scaling and rotation, even at the four corners.
fn displacement() -> f64 {
    let v = kani::any();
    kani::assume((-257.0..=257.0).contains(&v));
    v
}

#[kani::proof]
fn ground_grid_covers_rounded_endpoints() {
    let (dx, dz) = (displacement(), displacement());
    Ground::corners(dx, dz, |i, j| {
        assert!(i < GRID && j < GRID, "ground sample outside grid");
        0.0
    });
    kani::cover!(dx > 256.0 && dz < -256.0, "rounding beyond both ends");
}

#[kani::proof]
fn ground_cache_returns_the_same_corner() {
    let terrain: i16 = kani::any();
    let mut slot = if kani::any() { terrain } else { i16::MIN };
    let a = Ground::cached(&mut slot, || terrain);
    let b = Ground::cached(&mut slot, || terrain);
    assert!(slot == terrain && a == f64::from(terrain) && a.to_bits() == b.to_bits());
}

#[kani::proof]
fn ground_shared_joints_use_identical_heights() {
    let (dx, dz) = (displacement(), displacement());
    let heights: [i16; 4] = kani::any();
    // Arbitrary previously sampled subset of these same four corners.
    let mask: u8 = kani::any();
    let read = |cached: u8| {
        let mut n = 0;
        let mut addresses = [[0; 2]; 4];
        let (weights, samples) = Ground::corners(dx, dz, |i, j| {
            addresses[n] = [i, j];
            let value = heights[n];
            let mut slot = if cached & (1 << n) == 0 {
                i16::MIN
            } else {
                value
            };
            n += 1;
            Ground::cached(&mut slot, || value)
        });
        assert!(n == 4);
        // Identical coordinates and bit-identical operands for the two
        // rows and final interpolation, including either sign of zero.
        (
            addresses,
            weights.map(f64::to_bits),
            samples.map(f64::to_bits),
        )
    };
    kani::cover!(dx == 256.0 && dz == -256.0 && mask == 5);
    assert!(read(mask) == read(15), "joint changed after caching");
}

/// Slice through an unobstructed upright on a block center. A radius of zero
/// leaves the sample entirely dependent on the widening in add_column.
/// Check the span handed to Runs::change and its predicate at this slice.
#[kani::proof]
fn distant_upright_survives_the_corner() {
    let upright = Placed {
        from: [0.5, -7.5, 0.5],
        along: [0.0, 16.0, 0.0],
        length_squared: 256.0,
        radius: [0.0; 2],
        block: 7,
        bounds: Bounds {
            low: [0.5, -7.5, 0.5],
            high: [0.5, 8.5, 0.5],
        },
    };
    let (x, z) = (i32::from(kani::any::<i8>()), i32::from(kani::any::<i8>()));
    let cell = i32::from(kani::any::<u8>());
    kani::assume(matches!(cell, 2 | 4 | 8 | 16 | 32));
    kani::assume((-cell / 2..=cell / 2).contains(&x) && (-cell / 2..=cell / 2).contains(&z));
    kani::cover!(cell == 32 && x == 16 && z == 16);
    kani::cover!(cell == 16 && x == 8 && z == 8);
    kani::cover!(cell == 2 && x == 1 && z == 1);
    let (lo, hi, grow) = upright
        .span(x, z, -1, minimum_radius(cell))
        .expect("upright clipped");
    assert!(lo <= 0 && 0 <= hi);
    assert!(
        upright.reaches([x, 0, z], grow, Wear::default()),
        "thin upright vanished"
    );
}

fn found(hash: u64) -> Found {
    Found {
        member: kani::any(),
        site: Site {
            realm: Realm::Surface,
            anchor: kani::any(),
            slope: [0.0; 2],
            lying: None,
        },
        hash,
    }
}

type Key = ((usize, usize), [i32; 3], u64);

/// The two cells that the proof about a memory asks for, and whether they share a slot.
struct Slots {
    asked: Cell<[i32; 2]>,
    other: Cell<[i32; 2]>,
    shared: Cell<bool>,
}
unsafe impl Sync for Slots {}
static SLOTS: Slots = Slots {
    asked: Cell::new([0; 2]),
    other: Cell::new([0; 2]),
    shared: Cell::new(true),
};

fn any_slot(cell: [i32; 2]) -> usize {
    if cell == SLOTS.asked.get() {
        return 0;
    }
    assert!(cell == SLOTS.other.get(), "the slot of an unknown cell");
    usize::from(!SLOTS.shared.get())
}

fn key(found: Option<Found>) -> Option<Key> {
    found.map(|f| (f.member, f.site.anchor, f.hash))
}

/// Every cell has one of the slots of a new memory, and they are all empty. With that
/// `a_remembered_cell_equals_a_fresh_search` begins. The slots are visited one after the
/// other. Reading the slot of any cell instead took so much memory that the runner stopped.
#[kani::proof]
#[kani::unwind(258)]
fn a_new_memory_has_256_slots_and_knows_nothing() {
    let mut memory = Memory::new();
    assert!(memory.0.len() == 256, "another number of slots");
    let slot = Memory::slot(kani::any());
    assert!(slot < 256, "a cell without a slot");
    kani::cover!(slot == 255, "the last slot");
    for slot in &mut memory.0 {
        let empty = slot.get_mut().unwrap().is_none();
        assert!(empty, "a new memory knows a cell");
    }
    std::mem::forget(memory);
}

/// What a memory answers for a cell is what a search of that cell finds, whatever it was
/// asked before. By induction over all questions: the slot of the cell holds nothing, or the
/// right answer for one of the cells that share it, and that stays so. The question of another
/// thread can only fall between looking up and writing down, as both hold the lock. Here it
/// falls there: the search itself asks for any other cell.
///
/// The two cells have any slots, the same one or not. The solver ran out of memory with the
/// real place of a cell among 256 slots, and nothing here depends on it: two cells touch at
/// most two slots.
#[kani::proof]
#[kani::unwind(16)]
#[kani::stub(Memory::slot, any_slot)]
fn a_remembered_cell_equals_a_fresh_search() {
    let memory = Memory(vec![Mutex::new(None), Mutex::new(None)]);
    let cells: [[i32; 2]; 2] = kani::any();
    let [asked, other] = cells;
    let shared: bool = kani::any();
    kani::assume(shared || asked != other);
    SLOTS.asked.set(asked);
    SLOTS.other.set(other);
    SLOTS.shared.set(shared);
    // The right answers. Equal cells have equal ones.
    let first = kani::any::<bool>().then(|| found(1));
    let second = if asked == other {
        first
    } else {
        kani::any::<bool>().then(|| found(2))
    };
    // Any earlier questions about either cell.
    let before: u8 = kani::any();
    if before & 1 != 0 {
        *memory.0[any_slot(other)].lock().unwrap() = Some((other, second));
    }
    if before & 2 != 0 {
        *memory.0[any_slot(asked)].lock().unwrap() = Some((asked, first));
    }
    let known = before & 2 != 0;
    let meanwhile: bool = kani::any();
    let mut searched = false;
    let answer = memory.recall(asked, || {
        searched = true;
        if meanwhile {
            let answer = memory.recall(other, || second);
            assert!(key(answer) == key(second), "wrong answer meanwhile");
        }
        first
    });
    assert!(key(answer) == key(first), "wrong structure for a cell");
    assert!(searched || known || asked == other, "made an answer up");
    for (cell, right) in [(asked, first), (other, second)] {
        if let Some((at, found)) = *memory.0[any_slot(cell)].lock().unwrap() {
            assert!(at == asked || at == other, "an unknown cell");
            let right = if at == cell {
                right
            } else if at == asked {
                first
            } else {
                second
            };
            assert!(key(found) == key(right), "remembered a wrong answer");
        }
    }
    kani::cover!(!searched, "remembered");
    kani::cover!(
        searched && shared && asked != other && before & 1 != 0,
        "another cell held the slot"
    );
    kani::cover!(
        searched && shared && asked != other && meanwhile,
        "another cell took the slot meanwhile"
    );
    kani::cover!(
        answer.is_none() && !searched,
        "remembered that nothing stands there"
    );
    std::mem::forget(memory);
}
