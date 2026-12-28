use super::*;

/// Numbers that look random, always the same ones.
pub fn dice(seed: u64) -> impl FnMut(u64) -> u64 {
    let mut state = seed.wrapping_mul(0x9e37_79b9_7f4a_7c15) | 1;
    move |sides| {
        state ^= state << 13;
        state ^= state >> 7;
        state ^= state << 17;
        (state >> 16) % sides
    }
}

const SOLID: u16 = 1;

fn passages(blocks: &[u16]) -> Passages {
    Gaps::new(|at| blocks[at], |id| id == SOLID).passages()
}

fn place([x, y, z]: [usize; 3]) -> usize {
    (y * WIDE + z) * WIDE + x
}

/// Sides at which a block lies.
fn at_sides(cell: [usize; 3]) -> Sides {
    (0..3).fold(0, |sides, axis| {
        let high = Sides::from(cell[axis] == WIDE - 1) << (2 * axis);
        sides | high | Sides::from(cell[axis] == 0) << (2 * axis + 1)
    })
}

/// The passages found one block at a time.
fn walked(blocks: &[u16]) -> Passages {
    let mut passages = Passages::CLOSED;
    let mut left: Vec<_> = blocks.iter().map(|id| *id != SOLID).collect();
    for start in 0..blocks.len() {
        let mut sides = 0;
        let mut next = vec![start];
        while let Some(at) = next.pop() {
            if !std::mem::take(&mut left[at]) {
                continue;
            }
            let cell = [at % WIDE, at / ROWS, at / WIDE % WIDE];
            sides |= at_sides(cell);
            for axis in 0..3 {
                for by in [-1, 1] {
                    let mut beside = cell;
                    let Some(to) = cell[axis].checked_add_signed(by).filter(|v| *v < WIDE) else {
                        continue;
                    };
                    beside[axis] = to;
                    next.push(place(beside));
                }
            }
        }
        passages.join(sides);
    }
    passages
}

#[test]
fn passages_are_those_that_one_can_walk() {
    let mut dice = dice(4);
    // Around a third of open blocks, most rooms wind through the chunk.
    for open in [0, 5, 20, 28, 31, 34, 40, 60, 95, 100] {
        for _ in 0..40 {
            let blocks: Vec<_> = (0..16 * ROWS)
                .map(|_| if dice(100) < open { 0 } else { SOLID })
                .collect();
            assert_eq!(passages(&blocks), walked(&blocks), "{open}% open");
        }
    }
}

#[test]
fn a_winding_tunnel_connects_its_two_ends_and_nothing_else() {
    let mut blocks = vec![SOLID; 16 * ROWS];
    // In at -X, up through layers that each cross the chunk, out at +Z.
    let mut path = Vec::new();
    for (turn, z) in (1..15).step_by(2).enumerate() {
        let row = (1..15).map(|x| [if turn % 2 == 0 { x } else { 15 - x }, 5, z]);
        path.extend(row);
        path.push([if turn % 2 == 0 { 14 } else { 1 }, 5, z + 1]);
    }
    path.push([0, 5, 1]);
    path.push([14, 5, 15]);
    path.iter().for_each(|cell| blocks[place(*cell)] = 0);
    let expected = Passages([0, 0b01_0010, 0, 0, 0b01_0010, 0]);
    assert_eq!(passages(&blocks), expected);
    // Every block of it is needed.
    for cell in &path[..path.len() - 2] {
        blocks[place(*cell)] = SOLID;
        assert_eq!(passages(&blocks).from(1 << 1), 1 << 1, "without {cell:?}");
        blocks[place(*cell)] = 0;
    }
}

#[test]
fn open_and_closed_chunks_need_no_search() {
    assert_eq!(passages(&[0; 16 * ROWS]), Passages::OPEN);
    assert_eq!(passages(&[SOLID; 16 * ROWS]), Passages::CLOSED);
    assert_eq!(Passages::OPEN.from(0), 0);
    assert_eq!(Passages::OPEN.from(1), ALL);
}

/// How long it takes for each kind of chunk, next to the mesh of the same chunk.
#[test]
#[ignore = "a measurement for an optimized build"]
fn how_long_passages_take() {
    let mut dice = dice(9);
    let mut noise = |open| -> Vec<u16> {
        let block = |_| if dice(100) < open { 0 } else { SOLID };
        (0..16 * ROWS).map(block).collect()
    };
    let ground = (0..16 * ROWS).map(|at| u16::from(at / ROWS < 8)).collect();
    for (name, blocks) in [
        ("ground", ground),
        ("caves", noise(35)),
        ("specks", noise(20)),
        ("leaves", noise(50)),
    ] {
        let start = std::time::Instant::now();
        for _ in 0..10_000 {
            std::hint::black_box(passages(std::hint::black_box(&blocks)));
        }
        println!("{name}: {:.2} us", start.elapsed().as_secs_f64() * 100.0);
    }
}
