//! Windows prefers the program whose window is active, and the engine has none. While other programs
//! keep every core busy, its 20 ms steps came up to a second apart, and a client behind another window
//! lost frames as well.
#[rustler::nif]
fn prefer_process(pid: u32) -> Result<(), String> {
    #[cfg(windows)]
    {
        use std::os::windows::io::{AsRawHandle, FromRawHandle, OwnedHandle};
        use windows_sys::Win32::System::Threading::{
            ABOVE_NORMAL_PRIORITY_CLASS, OpenProcess, PROCESS_SET_INFORMATION, SetPriorityClass,
        };
        // SAFETY: OpenProcess uses a scalar PID, requests only the right to change the process, and
        // returns a newly owned handle. Null is rejected before taking ownership.
        let handle = unsafe { OpenProcess(PROCESS_SET_INFORMATION, 0, pid) };
        if handle.is_null() {
            return Err(std::io::Error::last_os_error().to_string());
        }
        // SAFETY: this unique handle is closed exactly once by OwnedHandle.
        let handle = unsafe { OwnedHandle::from_raw_handle(handle) };
        // One step up is enough. The classes above it could hold back Windows itself.
        // SAFETY: the handle stays open throughout the call, which takes only scalars besides it.
        if unsafe { SetPriorityClass(handle.as_raw_handle(), ABOVE_NORMAL_PRIORITY_CLASS) } == 0 {
            return Err(std::io::Error::last_os_error().to_string());
        }
        Ok(())
    }
    #[cfg(not(windows))]
    {
        let _ = pid;
        Err("process priorities are only changed on Windows".to_owned())
    }
}
