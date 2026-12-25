//! What a session has to give back when it ends, such as its WebGPU device.
//!
//! The browser frees a device only when it is destroyed. Dropping the handle
//! does nothing there. A session can end at any moment: before the device
//! exists, while the renderer is still being built around it, or in a panic
//! that leaves the event loop unable to run again. So the device is kept here
//! from the moment it exists, and the one who ends the session destroys what
//! comes back, without waiting for an event.

pub struct Lease<D> {
    ended: bool,
    held: Option<D>,
}

impl<D> Default for Lease<D> {
    fn default() -> Self {
        Self::new()
    }
}

impl<D> Lease<D> {
    pub const fn new() -> Self {
        Self {
            ended: false,
            held: None,
        }
    }

    /// The session got a device. Returns what the caller must destroy now:
    /// this device if the session has already ended, or one it held before.
    #[must_use]
    pub fn keep(&mut self, device: D) -> Option<D> {
        if self.ended {
            Some(device)
        } else {
            self.held.replace(device)
        }
    }

    /// The session ends. Returns the device to destroy, once, however often
    /// and from wherever this is called.
    #[must_use]
    pub fn end(&mut self) -> Option<D> {
        self.ended = true;
        self.held.take()
    }
}

#[cfg(test)]
mod tests {
    use super::Lease;

    #[test]
    fn ending_hands_the_device_back_once() {
        let mut lease = Lease::new();
        assert_eq!(lease.keep("device"), None);
        assert_eq!(lease.end(), Some("device"));
        // A failure, the page's stop and a lost device can all end it again.
        assert_eq!(lease.end(), None);
        assert_eq!(lease.end(), None);
    }

    #[test]
    fn a_device_that_arrives_after_the_session_ended_comes_straight_back() {
        // Stop came while the browser was still creating the device.
        let mut lease = Lease::new();
        assert_eq!(lease.end(), None);
        assert_eq!(lease.keep("late"), Some("late"));
        assert_eq!(lease.end(), None);
    }

    #[test]
    fn a_session_keeps_its_device_until_it_ends() {
        // Losing focus, hiding the page and a menu end nothing.
        let mut lease = Lease::new();
        assert_eq!(lease.keep("device"), None);
        assert_eq!(lease.keep("replacement"), Some("device"));
        assert_eq!(lease.end(), Some("replacement"));
    }
}
