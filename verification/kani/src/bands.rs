//! The prefix of any length of a valid table. There is no requirement that
//! adjacent beds have different materials, or start inside the current world.
pub fn ordered<const N: usize>() -> ([(i32, u16); N], usize) {
    let entries: [(i32, u16); N] = kani::any();
    let count: usize = kani::any();
    kani::assume(count <= N);
    for i in 0..count {
        let (start, block) = entries[i];
        kani::assume((-4096..=4095).contains(&start) && block > 0);
        kani::assume(i == 0 || entries[i - 1].0 < start);
    }
    (entries, count)
}
