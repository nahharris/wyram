//! A column of blocks from the bottom to the top of the world, kept as runs of equal
//! blocks. Its cost follows from what is in the column, not from how tall the world is.
#[derive(Default)]
pub struct Runs {
    low: i32,
    /// Top and block of each run from the bottom up. Neighbors always differ.
    runs: Vec<(i32, u16)>,
    /// The runs before a change. Kept to reuse its memory.
    old: Vec<(i32, u16)>,
}

impl Runs {
    /// Starts an empty column, to be filled with `push`.
    pub fn restart(&mut self, low: i32) {
        self.low = low;
        self.runs.clear();
    }

    /// Adds blocks from the end of the column up to `top`.
    pub fn push(&mut self, top: i32, id: u16) {
        push(&mut self.runs, top, id);
    }

    /// The lowest and highest height.
    pub fn bounds(&self) -> (i32, i32) {
        (self.low, self.runs.last().map_or(self.low, |(top, _)| *top))
    }

    /// Top and block of each run from the bottom up.
    pub fn tops(&self) -> &[(i32, u16)] {
        &self.runs
    }

    /// First and last height and block of each run from the bottom up.
    pub fn spans(&self) -> impl DoubleEndedIterator<Item = (i32, i32, u16)> {
        self.runs.iter().enumerate().map(|(i, &(top, id))| {
            let first = i.checked_sub(1).map_or(self.low, |i| self.runs[i].0 + 1);
            (first, top, id)
        })
    }

    /// Asks `block` for each block between two heights, given its height and what is
    /// there now. Heights outside the column are left out.
    pub fn change(&mut self, from: i32, to: i32, mut block: impl FnMut(i32, u16) -> u16) {
        let from = from.max(self.low);
        if from > to || self.runs.last().is_none_or(|(top, _)| from > *top) {
            return;
        }
        std::mem::swap(&mut self.runs, &mut self.old);
        self.runs.clear();
        let mut first = self.low;
        for &(top, id) in &self.old {
            if first < from {
                push(&mut self.runs, top.min(from - 1), id);
            }
            for y in first.max(from)..=top.min(to) {
                push(&mut self.runs, y, block(y, id));
            }
            if top > to {
                push(&mut self.runs, top, id);
            }
            first = top + 1;
        }
    }
}

fn push(runs: &mut Vec<(i32, u16)>, top: i32, id: u16) {
    match runs.last_mut() {
        Some(last) if last.1 == id => last.0 = top,
        _ => runs.push((top, id)),
    }
}
