//! Many generated bodies and lines against simple rules that work another way than the code.
use crate::collision::{LIMIT, sweep};
use crate::immersion::Fills;
use crate::span::Span;
use crate::*;

struct Luck(u64);
impl Luck {
    fn next(&mut self, sides: u64) -> i64 {
        self.0 ^= self.0 << 13;
        self.0 ^= self.0 >> 7;
        self.0 ^= self.0 << 17;
        (self.0 % sides) as i64
    }
    fn between(&mut self, low: f64, high: f64) -> f64 {
        low + (high - low) * self.next(1 << 53) as f64 / (1_u64 << 53) as f64
    }
}

/// Endless terrain: one of `odds` cells holds a block from 1 to 5.
fn terrain(odds: u32, cell: [i32; 3]) -> u16 {
    let mixed = cell.iter().fold(odds, |sum, v| {
        (sum ^ *v as u32).wrapping_mul(0x9e37_79b1).rotate_left(15)
    });
    if mixed % odds == 0 {
        (mixed / odds % 5) as u16 + 1
    } else {
        0
    }
}

fn cells_around(low: [i32; 3], high: [i32; 3]) -> impl Iterator<Item = [i32; 3]> {
    (low[0]..=high[0]).flat_map(move |x| {
        (low[1]..=high[1]).flat_map(move |y| (low[2]..=high[2]).map(move |z| [x, y, z]))
    })
}

/// When a line is in a cell: from and to, as fractions with positive denominators. All lengths are
/// whole numbers of parts, `PARTS` to a block, so this is exact.
fn stay(from: [i64; 3], by: [i64; 3], cell: [i64; 3]) -> Option<([i64; 2], [i64; 2])> {
    let (mut enter, mut leave) = ([0, 1], [1, 1]);
    for i in 0..3 {
        let sides = [cell[i] * PARTS - from[i], (cell[i] + 1) * PARTS - from[i]];
        if by[i] == 0 {
            if sides[0] > 0 || sides[1] < 0 {
                return None;
            }
            continue;
        }
        let [near, far] = if by[i] > 0 {
            sides.map(|side| [side, by[i]])
        } else {
            [sides[1], sides[0]].map(|side| [-side, -by[i]])
        };
        enter = if before(enter, near) { near } else { enter };
        leave = if before(far, leave) { far } else { leave };
    }
    (!before(leave, enter)).then_some((enter, leave))
}
fn before(a: [i64; 2], b: [i64; 2]) -> bool {
    a[0] * b[1] < b[0] * a[1]
}
const PARTS: i64 = 1024;

#[test]
fn a_ray_meets_the_first_block_that_exact_geometry_finds() {
    let mut luck = Luck(11);
    let mut met = 0;
    for round in 0..12_000 {
        // Quarters of a block make many lines that go exactly through edges and corners.
        let part = if round % 2 == 0 { 256 } else { 1 };
        let base = [0, 999_980, -999_985][round % 3];
        let from = [0; 3].map(|_| luck.next(8 * 1024 / part) * part as i64 - 4096);
        let by = [0; 3].map(|_| (luck.next(16 * 1024 / part + 1) * part as i64) - 8192);
        let real = |v: i64| v as f64 / PARTS as f64;
        let start = from.map(|v| f64::from(base) + real(v));
        let solid = |cell: [i32; 3]| terrain(50, cell);
        let ray = ray(start, by.map(real), |cell| Some(solid(cell)));

        let near = |cell: [i32; 3]| cell.map(|v| i64::from(v - base));
        let span = |end: fn(i64, i64) -> i64, more| {
            std::array::from_fn(|i| {
                base + more + end(from[i], from[i] + by[i]).div_euclid(PARTS) as i32
            })
        };
        // The blocks that the line goes through, and not only along a side or an edge.
        let first = cells_around(span(i64::min, 0), span(i64::max, 0))
            .filter(|cell| solid(*cell) != 0)
            .filter_map(|cell| stay(from, by, near(cell)))
            .filter(|(enter, leave)| before(*enter, *leave))
            .map(|(enter, _)| enter)
            .reduce(|a, b| if before(b, a) { b } else { a });
        let Some(hit) = ray.hit else {
            assert_eq!(first, None, "{start:?} {by:?} went through a block");
            assert_eq!(
                ray.position,
                std::array::from_fn(|i| start[i] + real(by[i]))
            );
            continue;
        };
        met += 1;
        assert_eq!(hit.block, solid(hit.cell));
        let (enter, _) = stay(from, by, near(hit.cell)).expect("the line never comes there");
        assert!(
            first.is_none_or(|first| !before(first, enter)),
            "not the first"
        );
        for i in 0..3 {
            let there = start[i] + real(by[i]) * enter[0] as f64 / enter[1] as f64;
            assert!((ray.position[i] - there).abs() < 1e-9);
        }
        // It is on the side that it names, and comes from outside.
        if let Some(side) = hit.side {
            let (axis, forward) = match side {
                Side::West => (0, true),
                Side::East => (0, false),
                Side::Bottom => (1, true),
                Side::Top => (1, false),
                Side::North => (2, true),
                Side::South => (2, false),
            };
            let face = f64::from(hit.cell[axis] + i32::from(!forward));
            assert_eq!(ray.position[axis], face);
            assert!(if forward { by[axis] > 0 } else { by[axis] < 0 });
        } else {
            assert_eq!(ray.position, start);
        }
    }
    assert!((2_000..11_000).contains(&met), "{met} blocks met");
}

/// Lines that end within a few floats of the side of a block. Rounding decides whether they meet it,
/// and then the ray ends exactly at that side, which can lie a trace past the end of the line.
#[test]
fn a_ray_ends_no_further_than_rounding_past_its_line() {
    let mut luck = Luck(3);
    let (mut met, mut past) = (0, 0.0_f64);
    for round in 0..200_000 {
        let base = [0., LIMIT - 20., 20. - LIMIT][round % 3];
        // Counted from zero, so that the finest floats come up too.
        let from = [0; 3].map(|_| base + [4., -4.][luck.next(2) as usize] * luck.between(0., 1.));
        let axis = round % 7 % 3;
        let side = from[axis].floor() + luck.next(12) as f64 - 5.;
        let mut by = [0; 3].map(|_| luck.between(-7., 7.));
        by[axis] = side - from[axis];
        for _ in 0..luck.next(4) {
            by[axis] = if round % 2 == 0 {
                by[axis].next_up()
            } else {
                by[axis].next_down()
            };
        }
        let ray = ray(from, by, |cell| {
            Some(u16::from(
                cell[axis] == side as i32 - i32::from(by[axis] < 0.),
            ))
        });
        met += usize::from(ray.hit.is_some());
        for i in 0..3 {
            let end = from[i] + by[i];
            let (low, high) = (from[i].min(end), from[i].max(end));
            past = past.max(low - ray.position[i]).max(ray.position[i] - high);
        }
    }
    assert!((20_000..180_000).contains(&met), "{met} blocks met");
    assert!(0. < past && past < 1e-9, "{past} blocks past the end");
}

#[test]
fn a_body_never_enters_a_block_and_tells_the_truth_about_what_stopped_it() {
    let mut luck = Luck(5);
    let (mut free, mut stopped, mut missed) = (0, 0, 0);
    for round in 0..12_000 {
        let base = [0., LIMIT - 4., -LIMIT + 4.][round % 3];
        let mut at = [0; 3].map(|_| base + luck.between(-4., 4.));
        if round % 4 == 0 {
            // Right at the sides of blocks, where rounding decides.
            at = at.map(f64::round);
        }
        let speed = luck.between(0., 8.);
        let by = [0; 3].map(|_| luck.between(-speed, speed));
        let (radius, height) = (luck.between(0.1, 0.8), luck.between(0.1, 2.));
        let side = Span {
            low: -radius,
            high: radius,
        };
        let upright = Span {
            low: 0.,
            high: height,
        };
        let body = [side, upright, side];
        let solid = |cell: [i32; 3]| terrain(40, cell);
        let missing = |cell: [i32; 3]| round % 5 == 0 && terrain(200, cell.map(|v| v + 77)) != 0;
        let result = sweep(at, by, body, |cell| (!missing(cell)).then(|| solid(cell))).unwrap();

        // What the body takes up between two places, a hair smaller than it is.
        let share = |from: [f64; 3], to: [f64; 3], cell: [i32; 3]| {
            (0..3).all(|i| {
                from[i].max(to[i]) + body[i].high > f64::from(cell[i]) + 2e-9
                    && from[i].min(to[i]) + body[i].low < f64::from(cell[i]) + 1. - 2e-9
            })
        };
        let reach = |end: fn(f64, f64) -> f64, more: f64| {
            std::array::from_fn(|i| (end(at[i], at[i] + by[i]) + more).floor() as i32)
        };
        let near: Vec<_> = cells_around(reach(f64::min, -3.), reach(f64::max, 3.)).collect();
        if result.unavailable {
            missed += 1;
            assert_eq!(result.position, at);
            assert!(near.iter().any(|c| missing(*c)) || at.iter().any(|v| v.abs() > LIMIT));
            continue;
        }
        if result.blocked == [true; 3] && result.position == at {
            // It stood in a block, or it was held on every side.
            assert_eq!(
                result.touched.map(|t| t.is_some()),
                [result.touched[0].is_some(); 3]
            );
            continue;
        }
        free += 1;
        let mut place = at;
        for axis in [0, 2, 1] {
            let mut next = place;
            next[axis] = result.position[axis];
            let met = near
                .iter()
                .find(|cell| share(place, next, **cell) && (solid(**cell) != 0 || missing(**cell)));
            assert_eq!(met, None, "{at:?} {by:?} {radius} {height}");
            assert!(next[axis].abs() <= LIMIT);
            let Some(touch) = result.touched[axis] else {
                let held = result.blocked[axis] && next[axis].abs() < LIMIT;
                assert!(!held, "nothing stopped it");
                place = next;
                continue;
            };
            stopped += 1;
            let forward = by[axis] > 0.;
            let mut further = next;
            further[axis] += if forward { 1e-8 } else { -1e-8 };
            // How much of the body is over each of the blocks that it would now go into.
            let covered = near.iter().filter(|cell| share(further, further, **cell));
            let areas: Vec<_> = covered
                .map(|cell| {
                    let part = |i: usize| {
                        let end = next[i] + body[i].high;
                        end.min(f64::from(cell[i]) + 1.)
                            - (next[i] + body[i].low).max(f64::from(cell[i]))
                    };
                    let around = (0..3).filter(|i| *i != axis).map(part).product::<f64>();
                    (solid(*cell), around)
                })
                .filter(|(block, _)| *block != 0)
                .collect();
            let most = areas.iter().map(|(_, area)| *area).fold(0., f64::max);
            assert!(most == 0. || touch.area >= most - 2e-6);
            let named = |(block, area): &(u16, f64)| {
                *block == touch.block && (area - touch.area).abs() < 1e-7
            };
            // Slivers of a hair are no block for `share`.
            assert!(
                touch.area < 1e-8 || areas.iter().any(named),
                "{touch:?} {areas:?}"
            );
            place = next;
        }
    }
    assert!(
        free > 5_000 && stopped > 2_000 && missed > 200,
        "{free} {stopped} {missed}"
    );
}

#[test]
fn immersion_is_what_counting_small_cubes_finds() {
    let mut luck = Luck(3);
    // Blocks 1 to 4 fill 2, 4, 6 and 8 eighths of a cell. The last two are another liquid.
    let liquid = |block: u16| if block <= 2 { 1 } else { 3 };
    let fills = Fills::new((1..=4).map(|b| (b, liquid(b), f64::from(b) / 4.))).unwrap();
    let fill = |cell| terrain(2, cell) % 5;
    let mut chunks = Vec::new();
    for key in cells_around([-1; 3], [0; 3]) {
        let cells = cells_around([0; 3], [15; 3]).map(|[y, z, x]| [x, y, z]);
        let at = |cell: [i32; 3]| std::array::from_fn(|i| key[i] * 16 + cell[i]);
        let bytes: Vec<u8> = cells.flat_map(|c| fill(at(c)).to_le_bytes()).collect();
        chunks.push((key, bytes));
    }
    let world = PackedWorld::new(chunks.iter().map(|(key, b)| (*key, b.as_slice()))).unwrap();
    for _ in 0..1500 {
        let at = [0; 3].map(|_| luck.next(128) as i32 - 64);
        let (radius, height) = (luck.next(8) as i32 + 1, luck.next(16) as i32 + 1);
        let low = [at[0] - radius, at[1], at[2] - radius];
        let high = [at[0] + radius - 1, at[1] + height - 1, at[2] + radius - 1];
        let mut wet = [0; 4];
        for cube in cells_around(low, high) {
            let block = fill(cube.map(|v| v.div_euclid(8)));
            if block != 0 && cube[1].rem_euclid(8) < i32::from(block) * 2 {
                wet[usize::from(liquid(block))] += 1;
            }
        }
        let eighths = |v: i32| f64::from(v) / 8.;
        let found = world
            .immersion(&fills, at.map(eighths), eighths(radius), eighths(height))
            .unwrap();
        let depth = eighths(wet[1] + wet[3]) / f64::from(4 * radius * radius);
        let Some((most, deep)) = found else {
            assert_eq!(wet, [0; 4]);
            continue;
        };
        assert!((deep - depth).abs() < 1e-9 && deep <= eighths(height));
        // Of two equal ones it is the one with the lower handle.
        assert_eq!(most, if wet[1] >= wet[3] { 1 } else { 3 });
    }
}
