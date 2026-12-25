//! Measures how long the graphics card takes for each pass.
//!
//! Results arrive some frames later, so each readback keeps the frame that it was issued for.
//! Nothing here waits for the card: a frame that finds all readbacks under way is not measured.
use std::sync::Arc;
use std::sync::atomic::{AtomicU8, Ordering};

use serde::Serialize;

use crate::gpu::ledger::{INTERFACE, MAX_PASSES, Name};

/// Readbacks that can be under way at once.
const SLOTS: usize = 4;
const STAMPS: usize = MAX_PASSES * 2;

const WAITING: u8 = 0;
const MAPPED: u8 = 1;
const FAILED: u8 = 2;

fn elapsed_ms(start: u64, end: u64, period: f32) -> Option<f64> {
    // Some drivers leave both at zero when they did not write them. That is no short pass.
    if !period.is_finite() || period <= 0.0 || (start, end) == (0, 0) {
        return None;
    }
    Some(end.checked_sub(start)? as f64 * f64::from(period) / 1_000_000.0)
}

#[derive(Debug, PartialEq, Serialize)]
pub struct PassTime {
    /// The number and name that the record of the measured frame has for it.
    pub pass: u32,
    pub name: Name,
    /// Null if the card returned no usable time.
    pub ms: Option<f64>,
}

#[derive(Debug, PartialEq, Serialize)]
pub struct TimingResult {
    /// The frame that was measured, not the one whose record holds this.
    pub frame_id: u64,
    pub frames_late: u64,
    /// `ready`, `partial` if some passes have no time, or `missing`.
    pub status: &'static str,
    pub reason: Option<&'static str>,
    /// From the start of the first pass to the end of the last one before the interface. Null
    /// unless all of them were measured.
    pub render_ms: Option<f64>,
    pub passes: Vec<PassTime>,
}

/// What a readback was issued for.
struct Issue {
    frame: u64,
    passes: Vec<(u32, Name)>,
    /// Some pass found no room for its times.
    cut: bool,
}

#[derive(Default)]
enum State {
    #[default]
    Free,
    Recording(Issue),
    Finished(Issue),
    Submitted(Issue),
}

/// Which frame each readback belongs to.
#[derive(Default)]
struct Table([State; SLOTS]);

impl Table {
    /// Takes a free readback, if there is one. Work of earlier frames that never reached the card
    /// gives its readback back, and is reported.
    fn start(&mut self, frame: u64) -> (Option<usize>, Vec<TimingResult>) {
        let mut abandoned = Vec::new();
        for state in &mut self.0 {
            if let State::Recording(issue) | State::Finished(issue) = state
                && issue.frame < frame
            {
                if !issue.passes.is_empty() {
                    abandoned.push(missing(issue.frame, frame, "not_submitted"));
                }
                *state = State::Free;
            }
        }
        let slot = self.0.iter().position(|s| matches!(s, State::Free));
        if let Some(slot) = slot {
            self.0[slot] = State::Recording(Issue {
                frame,
                passes: Vec::new(),
                cut: false,
            });
        }
        (slot, abandoned)
    }

    /// The place of a pass among those that this readback measures.
    fn pass(&mut self, slot: usize, pass: Option<(u32, Name)>) -> Option<u32> {
        let State::Recording(issue) = &mut self.0[slot] else {
            return None;
        };
        match pass {
            Some(pass) if issue.passes.len() < MAX_PASSES => {
                issue.passes.push(pass);
                Some(issue.passes.len() as u32 - 1)
            }
            _ => {
                issue.cut = true;
                None
            }
        }
    }

    /// Ends recording. Returns how many passes there are times of.
    fn finish(&mut self, slot: usize) -> usize {
        match std::mem::take(&mut self.0[slot]) {
            State::Recording(issue) if !issue.passes.is_empty() => {
                let passes = issue.passes.len();
                self.0[slot] = State::Finished(issue);
                passes
            }
            State::Recording(_) => 0,
            other => {
                self.0[slot] = other;
                0
            }
        }
    }

    /// Notes that the card has all finished work now. Returns the readbacks to ask for.
    fn submit(&mut self) -> Vec<usize> {
        let mut sent = Vec::new();
        for (slot, state) in self.0.iter_mut().enumerate() {
            *state = match std::mem::take(state) {
                State::Finished(issue) => {
                    sent.push(slot);
                    State::Submitted(issue)
                }
                other => other,
            };
        }
        sent
    }

    fn waits(&self, slot: usize) -> bool {
        matches!(self.0[slot], State::Submitted(_))
    }

    /// Frees a readback that has arrived during `now`, or failed if there are no times.
    fn complete(
        &mut self,
        slot: usize,
        now: u64,
        times: Option<&[u64]>,
        period: f32,
    ) -> Option<TimingResult> {
        if !self.waits(slot) {
            return None;
        }
        let State::Submitted(issue) = std::mem::take(&mut self.0[slot]) else {
            return None;
        };
        let Some(times) = times else {
            return Some(missing(issue.frame, now, "readback_failed"));
        };
        let mut span: Option<[u64; 2]> = None;
        let mut whole = !issue.cut;
        let passes: Vec<_> = issue
            .passes
            .into_iter()
            .enumerate()
            .map(|(at, (pass, name))| {
                let pair = times.get(at * 2..at * 2 + 2).map(|t| [t[0], t[1]]);
                let ms = pair.and_then(|[start, end]| elapsed_ms(start, end, period));
                if name.as_str() != INTERFACE {
                    whole &= ms.is_some();
                    if let (Some([start, end]), Some(_)) = (pair, ms) {
                        let [first, last] = span.unwrap_or([start, end]);
                        span = Some([first.min(start), last.max(end)]);
                    }
                }
                PassTime { pass, name, ms }
            })
            .collect();
        let measured = passes.iter().filter(|pass| pass.ms.is_some()).count();
        if measured == 0 {
            return Some(missing(issue.frame, now, "invalid_times"));
        }
        let ready = measured == passes.len() && !issue.cut;
        Some(TimingResult {
            frame_id: issue.frame,
            frames_late: now - issue.frame,
            status: if ready { "ready" } else { "partial" },
            reason: match (ready, issue.cut) {
                (true, _) => None,
                (false, true) => Some("too_many_passes"),
                (false, false) => Some("invalid_times"),
            },
            render_ms: span
                .filter(|_| whole)
                .and_then(|[start, end]| elapsed_ms(start, end, period)),
            passes,
        })
    }
}

fn missing(frame: u64, now: u64, reason: &'static str) -> TimingResult {
    TimingResult {
        frame_id: frame,
        frames_late: now - frame,
        status: "missing",
        reason: Some(reason),
        render_ms: None,
        passes: Vec::new(),
    }
}

struct Readback {
    queries: wgpu::QuerySet,
    resolve: wgpu::Buffer,
    copy: wgpu::Buffer,
    /// How the map of `copy` went, which the card tells while the device is polled.
    outcome: Arc<AtomicU8>,
}

pub struct GpuTimer {
    table: Table,
    readbacks: Vec<Readback>,
    period: f32,
}

impl GpuTimer {
    /// The device must have `TIMESTAMP_QUERY`.
    pub fn new(device: &wgpu::Device, queue: &wgpu::Queue) -> Self {
        let buffer = |label, usage| {
            device.create_buffer(&wgpu::BufferDescriptor {
                label: Some(label),
                size: (STAMPS * size_of::<u64>()) as u64,
                usage,
                mapped_at_creation: false,
            })
        };
        let readback = || Readback {
            queries: device.create_query_set(&wgpu::QuerySetDescriptor {
                label: Some("Pass timestamps"),
                ty: wgpu::QueryType::Timestamp,
                count: STAMPS as u32,
            }),
            resolve: buffer(
                "GPU timestamp resolve",
                wgpu::BufferUsages::QUERY_RESOLVE | wgpu::BufferUsages::COPY_SRC,
            ),
            copy: buffer(
                "GPU timestamp readback",
                wgpu::BufferUsages::MAP_READ | wgpu::BufferUsages::COPY_DST,
            ),
            outcome: Arc::default(),
        };
        Self {
            table: Table::default(),
            readbacks: std::iter::repeat_with(readback).take(SLOTS).collect(),
            period: queue.get_timestamp_period(),
        }
    }

    pub fn start(&mut self, frame: u64) -> (Option<usize>, Vec<TimingResult>) {
        self.table.start(frame)
    }

    /// Makes room for the times of a pass, or notes that a pass without a number has none.
    pub fn pass(
        &mut self,
        slot: usize,
        pass: Option<(u32, Name)>,
    ) -> Option<wgpu::RenderPassTimestampWrites<'_>> {
        let at = self.table.pass(slot, pass)?;
        Some(wgpu::RenderPassTimestampWrites {
            query_set: &self.readbacks[slot].queries,
            beginning_of_pass_write_index: Some(at * 2),
            end_of_pass_write_index: Some(at * 2 + 1),
        })
    }

    /// Call this after the last pass.
    pub fn finish(&mut self, slot: usize, encoder: &mut wgpu::CommandEncoder) {
        let stamps = self.table.finish(slot) as u32 * 2;
        if stamps > 0 {
            let readback = &self.readbacks[slot];
            let size = u64::from(stamps) * size_of::<u64>() as u64;
            encoder.resolve_query_set(&readback.queries, 0..stamps, &readback.resolve, 0);
            encoder.copy_buffer_to_buffer(&readback.resolve, 0, &readback.copy, 0, size);
        }
    }

    /// Call this after the work was submitted.
    pub fn submitted(&mut self) {
        for slot in self.table.submit() {
            let readback = &self.readbacks[slot];
            readback.outcome.store(WAITING, Ordering::Release);
            let outcome = readback.outcome.clone();
            readback
                .copy
                .slice(..)
                .map_async(wgpu::MapMode::Read, move |result| {
                    let now = if result.is_ok() { MAPPED } else { FAILED };
                    outcome.store(now, Ordering::Release);
                });
        }
    }

    /// Takes what has arrived. Poll the device before this.
    pub fn collect(&mut self, now: u64) -> Vec<TimingResult> {
        let mut results = Vec::new();
        for (slot, readback) in self.readbacks.iter().enumerate() {
            let outcome = readback.outcome.load(Ordering::Acquire);
            if !self.table.waits(slot) || outcome == WAITING {
                continue;
            }
            let times = (outcome == MAPPED)
                .then(|| {
                    let bytes = readback.copy.slice(..).get_mapped_range().ok()?;
                    let times = bytes.as_chunks::<8>().0.iter().copied();
                    Some(times.map(u64::from_ne_bytes).collect::<Vec<_>>())
                })
                .flatten();
            if outcome == MAPPED {
                readback.copy.unmap();
            }
            results.extend(
                self.table
                    .complete(slot, now, times.as_deref(), self.period),
            );
        }
        // Slots are not in the order of the frames.
        results.sort_by_key(|result| result.frame_id);
        results
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn timestamp_conversion_rejects_reset_counters_and_invalid_periods() {
        assert_eq!(elapsed_ms(100, 2_000_100, 1.0), Some(2.0));
        assert_eq!(elapsed_ms(100, 100, 1.0), Some(0.0));
        assert_eq!(elapsed_ms(100, 99, 1.0), None);
        assert_eq!(elapsed_ms(0, 100, 0.0), None);
        assert_eq!(elapsed_ms(0, 100, f32::NAN), None);
        // Times that were never written are missing, not zero.
        assert_eq!(elapsed_ms(0, 0, 1.0), None);
    }

    fn name(name: &str) -> Name {
        Name::new(Some(name))
    }

    /// Records and submits a frame with these passes. Returns its readback.
    fn issue(table: &mut Table, frame: u64, passes: &[&str]) -> Option<usize> {
        let slot = table.start(frame).0?;
        for (at, pass) in passes.iter().enumerate() {
            let place = table.pass(slot, Some((at as u32, name(pass))));
            assert_eq!(place, Some(at as u32));
        }
        assert_eq!(table.finish(slot), passes.len());
        assert_eq!(table.submit(), [slot]);
        Some(slot)
    }

    #[test]
    fn late_results_name_the_frame_that_issued_them_in_any_order() {
        let mut table = Table::default();
        let first = issue(&mut table, 1, &["World", "Film", INTERFACE]).unwrap();
        let second = issue(&mut table, 2, &["World"]).unwrap();
        let third = issue(&mut table, 3, &["World"]).unwrap();
        let ms = |ms: u64| ms * 1_000_000;
        // The third is back before the first, and both arrive while frame 4 is recorded.
        let times = [ms(5), ms(7)];
        let late = table.complete(third, 4, Some(&times), 1.0).unwrap();
        assert_eq!((late.frame_id, late.frames_late), (3, 1));
        assert_eq!(late.render_ms, Some(2.0));
        let times = [ms(1), ms(2), ms(4), ms(5), ms(5), ms(9)];
        let late = table.complete(first, 4, Some(&times), 1.0).unwrap();
        assert_eq!((late.frame_id, late.frames_late), (1, 3));
        assert_eq!(late.status, "ready");
        // The gap between passes counts and the interface does not.
        assert_eq!(late.render_ms, Some(4.0));
        let passes: Vec<_> = late.passes.iter().map(|p| (p.pass, p.ms)).collect();
        assert_eq!(passes, [(0, Some(1.0)), (1, Some(1.0)), (2, Some(4.0))]);
        // A readback that is used again belongs to its new frame, and gives one result.
        assert_eq!(issue(&mut table, 5, &["World"]), Some(first));
        let times = [ms(3), ms(3)];
        let late = table.complete(first, 9, Some(&times), 1.0).unwrap();
        assert_eq!((late.frame_id, late.render_ms), (5, Some(0.0)));
        assert_eq!(table.complete(first, 9, Some(&times), 1.0), None);
        assert!(table.waits(second));
    }

    #[test]
    fn frames_are_skipped_while_all_readbacks_are_under_way() {
        let mut table = Table::default();
        let slots: Vec<_> = (1..=SLOTS as u64)
            .map(|frame| issue(&mut table, frame, &["World"]).unwrap())
            .collect();
        assert_eq!(table.start(9), (None, vec![]));
        assert!(table.complete(slots[1], 9, None, 1.0).is_some());
        assert_eq!(table.start(10), (Some(slots[1]), vec![]));
    }

    #[test]
    fn missing_times_say_why_and_never_read_as_zero() {
        let mut table = Table::default();
        let slot = issue(&mut table, 1, &["World"]).unwrap();
        let failed = table.complete(slot, 3, None, 1.0).unwrap();
        assert_eq!((failed.frame_id, failed.status), (1, "missing"));
        assert_eq!(failed.reason, Some("readback_failed"));
        assert_eq!(failed.render_ms, None);

        let slot = issue(&mut table, 2, &["World"]).unwrap();
        let unwritten = table.complete(slot, 3, Some(&[0, 0]), 1.0).unwrap();
        assert_eq!(unwritten.reason, Some("invalid_times"));
        assert_eq!(unwritten.render_ms, None);

        // One pass without a time leaves the others, but no sum.
        let slot = issue(&mut table, 3, &["World", "Film"]).unwrap();
        let partial = table.complete(slot, 4, Some(&[10, 20, 9, 8]), 1.0).unwrap();
        assert_eq!((partial.status, partial.render_ms), ("partial", None));
        assert!(partial.passes[0].ms.is_some() && partial.passes[1].ms.is_none());

        // Work that was recorded and then dropped is reported by the next frame.
        let (slot, _) = table.start(4);
        table.pass(slot.unwrap(), Some((0, name("World"))));
        let (_, abandoned) = table.start(5);
        assert_eq!(abandoned.len(), 1);
        assert_eq!(abandoned[0].frame_id, 4);
        assert_eq!(abandoned[0].reason, Some("not_submitted"));
    }

    #[test]
    fn a_frame_with_too_many_passes_has_no_sum() {
        let mut table = Table::default();
        let slot = table.start(1).0.unwrap();
        for pass in 0..MAX_PASSES as u32 {
            assert!(table.pass(slot, Some((pass, name("World")))).is_some());
        }
        assert_eq!(table.pass(slot, None), None);
        assert_eq!(table.finish(slot), MAX_PASSES);
        table.submit();
        let times: Vec<u64> = (1..=STAMPS as u64).collect();
        let result = table.complete(slot, 2, Some(&times), 1.0).unwrap();
        assert_eq!(result.passes.len(), MAX_PASSES);
        assert_eq!((result.status, result.render_ms), ("partial", None));
        assert_eq!(result.reason, Some("too_many_passes"));
    }
}
