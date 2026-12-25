//! A column of blocks from the bottom to the top of the world, kept as runs of equal
//! blocks. Its cost follows from what is in the column, not from how tall the world is.
//!
//! The functions at the end decide what a new column holds and hand its runs to `push`.
//! They keep nothing themselves, which lets `verification/` prove them.

/// The highest block of a run, and the kind of all its blocks.
pub type Run = (i32, u16);

#[derive(Default)]
pub struct Runs {
    low: i32,
    /// From the bottom up. Neighbors always differ.
    runs: Vec<Run>,
    /// The runs before a change. Kept to reuse its memory.
    old: Vec<Run>,
}

impl Runs {
    /// Starts an empty column, to be filled with `push`.
    pub fn restart(&mut self, low: i32) {
        self.low = low;
        self.runs.clear();
    }

    /// Makes this a column of air from the bottom to the top of another one.
    pub fn clear_like(&mut self, other: &Runs) {
        self.restart(other.low);
        if let Some((top, _)) = other.runs.last() {
            self.push(*top, 0);
        }
    }

    /// Adds blocks from the end of the column up to `top`.
    pub fn push(&mut self, top: i32, id: u16) {
        match self.runs.last_mut() {
            Some(last) if last.1 == id => last.0 = top,
            _ => self.runs.push((top, id)),
        }
    }

    /// The lowest height.
    pub fn low(&self) -> i32 {
        self.low
    }

    /// The runs from the bottom up.
    pub fn runs(&self) -> &[Run] {
        &self.runs
    }

    /// See `change`.
    pub fn change(&mut self, from: i32, to: i32, block: impl FnMut(i32, u16) -> u16) {
        let old = self.take();
        change(&old, self.low, [from, to], block, |top, id| {
            self.push(top, id)
        });
        self.old = old;
    }

    /// Gives every block another kind.
    pub fn replace(&mut self, kind: impl Fn(u16) -> u16) {
        let old = self.take();
        for &(top, id) in &old {
            self.push(top, kind(id));
        }
        self.old = old;
    }

    /// See `cover`.
    pub fn cover(&mut self, above: &Runs) {
        let old = self.take();
        cover(&old, &above.runs, |top, id| self.push(top, id));
        self.old = old;
    }

    /// See `thicken`.
    pub fn thicken(&mut self, cell: i32, keep: i32, open: impl Fn(u16) -> bool) {
        let old = self.take();
        thicken(&old, self.low, cell, keep, open, |top, id| {
            self.push(top, id)
        });
        self.old = old;
    }

    /// Empties the column and returns its runs.
    fn take(&mut self) -> Vec<Run> {
        let empty = std::mem::take(&mut self.old);
        let runs = std::mem::replace(&mut self.runs, empty);
        self.runs.clear();
        runs
    }
}

/// Asks `block` for each block between two heights, given its height and what is there
/// now. Heights outside the column are left out.
pub fn change(
    runs: &[Run],
    low: i32,
    [from, to]: [i32; 2],
    mut block: impl FnMut(i32, u16) -> u16,
    mut push: impl FnMut(i32, u16),
) {
    let mut first = low;
    for &(top, id) in runs {
        if first < from {
            push(top.min(from - 1), id);
        }
        for y in first.max(from)..=top.min(to) {
            push(y, block(y, id));
        }
        if top > to && top >= from {
            push(top, id);
        }
        first = top + 1;
    }
}

/// Replaces blocks with those of another column of the same height, except where that
/// one has air.
pub fn cover(runs: &[Run], above: &[Run], mut push: impl FnMut(i32, u16)) {
    let (mut i, mut j) = (0, 0);
    while i < runs.len() && j < above.len() {
        let ((end, id), (own_end, own)) = (runs[i], above[j]);
        let top = end.min(own_end);
        push(top, if own > 0 { own } else { id });
        i += usize::from(end == top);
        j += usize::from(own_end == top);
    }
}

/// Gives the uppermost `cell` blocks of each solid part the kind of its top. Steps
/// between coarse cells are taller than between blocks. Without this, the soil under the
/// surface would show on every gentle slope. Leave heights through `keep` untouched
/// so that the surface never paints over a band of exposed rock.
pub fn thicken(
    runs: &[Run],
    low: i32,
    cell: i32,
    keep: i32,
    open: impl Fn(u16) -> bool,
    mut push: impl FnMut(i32, u16),
) {
    let mut first = low;
    for part in runs.chunk_by(|a, b| open(a.1) == open(b.1)) {
        let (top, surface) = part[part.len() - 1];
        let kept = if open(surface) {
            top
        } else {
            (top - cell).max(keep).min(top)
        };
        for &(end, id) in part {
            if first <= kept {
                push(end.min(kept), id);
                first = end + 1;
            }
        }
        if kept < top {
            push(top, surface);
        }
        first = top + 1;
    }
}
