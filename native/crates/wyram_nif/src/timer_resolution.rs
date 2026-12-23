use rustler::ResourceArc;

/// Windows wakes sleeping threads on a 15.6 ms clock by default, which turns an
/// even 20 ms simulation step into alternating 15 and 31 ms gaps.
pub struct TimerResolution {
    #[cfg(windows)]
    raised: bool,
}
#[rustler::resource_impl]
impl rustler::Resource for TimerResolution {}

#[cfg(windows)]
const PERIOD_MS: u32 = 1;

#[rustler::nif]
fn raise_timer_resolution() -> ResourceArc<TimerResolution> {
    ResourceArc::new(TimerResolution {
        // SAFETY: takes a scalar and only changes this process's timer request.
        // A refusal leaves the default clock, which stays correct on average.
        #[cfg(windows)]
        raised: unsafe { windows_sys::Win32::Media::timeBeginPeriod(PERIOD_MS) } == 0,
    })
}

#[cfg(windows)]
impl Drop for TimerResolution {
    fn drop(&mut self) {
        if self.raised {
            // SAFETY: pairs exactly once with the successful request above.
            unsafe { windows_sys::Win32::Media::timeEndPeriod(PERIOD_MS) };
        }
    }
}
