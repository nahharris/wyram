//! When frames start. They follow the screen, a limit that the player chose, or nothing.
//!
//! Windows 11 can run a screen at its full refresh rate and still give ordinary programs
//! only half of it, which it calls a dynamic refresh rate. A game has to ask for the rest,
//! and has to follow the clock of the desktop, because the vertical sync of graphics
//! drivers stays at the lower rate.
use std::ffi::c_void;
use std::time::{Duration, Instant};

use wgpu::PresentMode;

type Boost = unsafe extern "system" fn(i32) -> i32;
type Wait = unsafe extern "system" fn(u32, *const *const c_void, u32) -> u32;

/// The clock that the desktop is drawn by.
struct Clock {
    full: bool,
    boost: Boost,
    wait: Wait,
}

impl Clock {
    /// Older systems do not offer this clock.
    #[cfg(windows)]
    fn find() -> Option<Self> {
        use std::ffi::{CStr, c_char};

        #[link(name = "kernel32")]
        unsafe extern "system" {
            fn LoadLibraryExW(name: *const u16, file: *mut c_void, flags: u32) -> *mut c_void;
            fn GetProcAddress(library: *mut c_void, name: *const c_char) -> *const c_void;
        }
        /// Looks only in the system directory.
        const SYSTEM: u32 = 0x800;

        let name: Vec<u16> = "dcomp.dll\0".encode_utf16().collect();
        // SAFETY: the name ends with a zero.
        let library = unsafe { LoadLibraryExW(name.as_ptr(), std::ptr::null_mut(), SYSTEM) };
        if library.is_null() {
            return None;
        }
        let find = |name: &CStr| {
            // SAFETY: the library was found and is never unloaded.
            let function = unsafe { GetProcAddress(library, name.as_ptr()) };
            (!function.is_null()).then_some(function)
        };
        let boost = find(c"DCompositionBoostCompositorClock")?;
        let wait = find(c"DCompositionWaitForCompositorClock")?;
        // SAFETY: these are the signatures in the documentation of both functions.
        Some(unsafe {
            Self {
                full: false,
                boost: std::mem::transmute::<*const c_void, Boost>(boost),
                wait: std::mem::transmute::<*const c_void, Wait>(wait),
            }
        })
    }

    #[cfg(not(windows))]
    fn find() -> Option<Self> {
        None
    }

    /// Asks for the full refresh rate or gives it back. The system hears
    /// each request once, because it may count them.
    fn full(&mut self, on: bool) {
        if self.full != on {
            self.full = on;
            // SAFETY: the function takes any truth value and keeps no pointers.
            unsafe { (self.boost)(on.into()) };
        }
    }

    /// Waits until the desktop starts its next picture, but not for long if there is none.
    fn wait(&self) {
        const MILLISECONDS: u32 = 100;
        // SAFETY: there are no handles, so the function does not read the pointer.
        unsafe { (self.wait)(0, std::ptr::null(), MILLISECONDS) };
    }
}

/// What a frame waits for besides the limit.
#[derive(Clone, Copy, Debug, PartialEq)]
enum Sync {
    Clock,
    Driver,
    Nothing,
}

fn choose(vsync: bool, clock: bool, modes: &[PresentMode]) -> (PresentMode, Sync) {
    let has = |mode| modes.contains(&mode);
    if vsync && clock && has(PresentMode::Mailbox) {
        // This mode never tears and leaves the waiting to the clock.
        (PresentMode::Mailbox, Sync::Clock)
    } else if !vsync && has(PresentMode::Immediate) {
        (PresentMode::Immediate, Sync::Nothing)
    } else if !vsync && has(PresentMode::Mailbox) {
        (PresentMode::Mailbox, Sync::Nothing)
    } else {
        // Every system has this one.
        (PresentMode::Fifo, Sync::Driver)
    }
}

/// Spreads frames evenly in time.
#[derive(Default)]
struct Limiter {
    due: Option<Instant>,
}

impl Limiter {
    /// Starts a frame if it is due, at most `early`, or returns how long it has to wait.
    fn start(&mut self, now: Instant, period: Duration, early: Duration) -> Option<Duration> {
        let due = self.due.unwrap_or(now);
        // A due time from a slower limit must not delay the first frame of a faster one.
        let rest = due.saturating_duration_since(now).min(period);
        if rest > early {
            return Some(rest);
        }
        // A late frame moves the next one, but lost frames are not made up for.
        let late = now.saturating_duration_since(due);
        self.due = Some(if late > period { now } else { due } + period);
        None
    }
}

pub struct Pace {
    clock: Option<Clock>,
    limiter: Limiter,
    /// Behind other windows, a lower rate is enough and saves power.
    focused: bool,
    /// Measured frames must not depend on which window is in front.
    #[cfg(diagnostics)]
    measured: bool,
    sync: Sync,
}

impl Pace {
    pub fn new() -> Self {
        #[cfg(diagnostics)]
        let measured = std::env::var_os("WYRAM_CLIENT_METRICS").is_some();
        Self {
            clock: Clock::find(),
            limiter: Limiter::default(),
            #[cfg(diagnostics)]
            focused: measured,
            #[cfg(not(diagnostics))]
            focused: false,
            #[cfg(diagnostics)]
            measured,
            sync: Sync::Driver,
        }
    }

    pub fn focus(&mut self, on: bool) {
        #[cfg(diagnostics)]
        let on = on || self.measured;
        self.focused = on;
        if let Some(clock) = &mut self.clock {
            clock.full(self.focused);
        }
    }

    /// The way in which the surface has to show frames.
    pub fn mode(&mut self, vsync: bool, modes: &[PresentMode]) -> PresentMode {
        let (mode, sync) = choose(vsync, self.clock.is_some(), modes);
        self.sync = sync;
        mode
    }

    /// Returns when the next frame should start.
    pub fn wait(&mut self, limit: Option<u16>) {
        const CLOSE: Duration = Duration::from_millis(2);
        /// Sleeping longer than this could miss the time.
        const PRECISE: Duration = Duration::from_millis(1);
        let clock = self
            .clock
            .as_ref()
            .filter(|_| self.sync == Sync::Clock || (self.sync == Sync::Nothing && !self.focused));
        let period = limit.map(|limit| Duration::from_secs(1) / u32::from(limit.max(1)));
        loop {
            if let Some(clock) = clock {
                clock.wait();
            }
            let Some(period) = period else { return };
            // The clock only ticks now and then, so the nearest tick has to do.
            let early = clock.map_or(Duration::ZERO, |_| CLOSE);
            let Some(rest) = self.limiter.start(Instant::now(), period, early) else {
                return;
            };
            if clock.is_none() {
                match rest.checked_sub(PRECISE) {
                    Some(rest) => std::thread::sleep(rest),
                    None => std::thread::yield_now(),
                }
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn waiting_always_ends_whether_or_not_there_is_a_screen() {
        let mut pace = Pace::new();
        for on in [true, true, false, false] {
            pace.focus(on);
            for sync in [Sync::Clock, Sync::Nothing] {
                pace.sync = sync;
                let start = Instant::now();
                pace.wait(None);
                assert!(start.elapsed() < Duration::from_secs(1));
            }
        }
    }

    #[test]
    fn the_mode_follows_the_choice_and_what_the_system_offers() {
        use PresentMode::{Fifo, Immediate, Mailbox};
        let all = [Fifo, Mailbox, Immediate];
        assert_eq!(choose(true, true, &all), (Mailbox, Sync::Clock));
        assert_eq!(choose(true, false, &all), (Fifo, Sync::Driver));
        assert_eq!(choose(true, true, &[Fifo]), (Fifo, Sync::Driver));
        assert_eq!(choose(false, true, &all), (Immediate, Sync::Nothing));
        assert_eq!(
            choose(false, true, &[Fifo, Mailbox]),
            (Mailbox, Sync::Nothing)
        );
        assert_eq!(choose(false, true, &[Fifo]), (Fifo, Sync::Driver));
    }

    /// Runs frames that take `work` with polls every `tick`, and counts those started.
    fn frames(milliseconds: u32, period: Duration, tick: Duration, early: Duration) -> u32 {
        let begin = Instant::now();
        let mut limiter = Limiter::default();
        let ticks = Duration::from_millis(milliseconds.into()).as_nanos() / tick.as_nanos();
        (0..ticks as u32)
            .filter(|i| limiter.start(begin + tick * *i, period, early).is_none())
            .count() as u32
    }

    #[test]
    fn limits_hold_on_average_even_between_the_ticks_of_a_screen() {
        let period = |rate: u32| Duration::from_secs(1) / rate;
        let close = Duration::from_millis(2);
        for limit in [30, 60, 90, 100] {
            let count = frames(2000, period(limit), period(120), close);
            assert!(count.abs_diff(limit * 2) <= 2, "{limit}: {count}");
        }
        // A limit above the rate of the screen changes nothing.
        assert_eq!(frames(1000, period(240), period(120), close), 120);
        let precise = frames(1000, period(144), Duration::from_micros(50), Duration::ZERO);
        assert!(precise.abs_diff(144) <= 1, "{precise}");
    }

    #[test]
    fn a_long_stop_is_not_followed_by_a_burst() {
        let begin = Instant::now();
        let period = Duration::from_millis(10);
        let mut limiter = Limiter::default();
        assert_eq!(limiter.start(begin, period, Duration::ZERO), None);
        let later = begin + Duration::from_secs(3);
        assert_eq!(limiter.start(later, period, Duration::ZERO), None);
        assert_eq!(limiter.start(later, period, Duration::ZERO), Some(period));
        // A faster limit does not wait for the old one.
        let short = Duration::from_millis(4);
        assert_eq!(limiter.start(later, short, Duration::ZERO), Some(short));
    }
}
