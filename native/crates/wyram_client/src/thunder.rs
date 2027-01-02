//! A single bounded Windows audio worker for lightning and cracking ice
//! from the engine. Never wait for a device on the render thread.
use glam::Vec3;
use std::sync::{
    OnceLock,
    mpsc::{SyncSender, sync_channel},
};
use std::time::{Duration, Instant};

#[link(name = "winmm")]
unsafe extern "system" {
    fn PlaySoundW(sound: *const u16, module: *mut std::ffi::c_void, flags: u32) -> i32;
}

struct Roll {
    at: Instant,
    pan: f32,
    gain: f32,
    muffled: bool,
    ice: bool,
}

pub fn roll(delta: Vec3, yaw: f32, muffled: bool) {
    enqueue(delta, yaw, muffled, false)
}

pub fn ice(delta: Vec3, yaw: f32) {
    enqueue(delta, yaw, false, true)
}

fn enqueue(delta: Vec3, yaw: f32, muffled: bool, ice: bool) {
    static AUDIO: OnceLock<SyncSender<Roll>> = OnceLock::new();
    let audio = AUDIO.get_or_init(|| {
        let (tx, rx) = sync_channel::<Roll>(2);
        std::thread::spawn(move || {
            for event in rx {
                let bytes = rumble(&event);
                std::thread::sleep(event.at.saturating_duration_since(Instant::now()));
                // SAFETY: SND_MEMORY | SND_NODEFAULT, synchronous. The complete
                // RIFF buffer remains live and immutable until playback returns.
                unsafe {
                    PlaySoundW(bytes.as_ptr().cast(), std::ptr::null_mut(), 6);
                }
            }
        });
        tx
    });
    let distance = delta.length().min(1024.);
    let _ = audio.try_send(Roll {
        at: Instant::now() + Duration::from_secs_f32(distance / 340.),
        pan: delta
            .normalize_or_zero()
            .dot(Vec3::new(yaw.cos(), 0., yaw.sin())),
        gain: 0.58 / (1. + distance / 125.),
        muffled,
        ice,
    });
}

fn rumble(event: &Roll) -> Vec<u8> {
    const RATE: u32 = 22050;
    let size = if event.ice { RATE * 2 } else { RATE * 3 * 4 };
    let mut out = Vec::with_capacity((44 + size) as usize);
    out.extend(b"RIFF");
    out.extend((36 + size).to_le_bytes());
    out.extend(b"WAVEfmt ");
    for n in [16, 0x00020001, RATE, RATE * 4, 0x00100004] {
        out.extend(n.to_le_bytes());
    }
    out.extend(b"data");
    out.extend(size.to_le_bytes());
    let mut state = 1729u32;
    let mut low = 0.;
    let mut body = 0.;
    let gain = event.gain * if event.muffled { 0.32 } else { 1. };
    for i in 0..size / 4 {
        let t = i as f32 / RATE as f32;
        state = state.wrapping_mul(1664525).wrapping_add(1013904223);
        let noise = state as i32 as f32 / i32::MAX as f32;
        low += (noise - low) * 0.068;
        body += (low - body) * 0.038;
        let crack = if event.muffled {
            0.
        } else {
            (noise - body) * 0.38 * (-19. * t).exp()
        };
        let bounce = (-7. * (t - 0.45).abs()).exp() + 0.55 * (-5. * (t - 1.17).abs()).exp();
        let sample = if event.ice {
            let snap = (-55. * t).exp() + 0.55 * (-75. * (t - 0.095).abs()).exp();
            (noise - low + 0.4 * (t * 3200.).sin()) * snap * gain * 0.64
        } else {
            (crack + 2.5 * body * ((-2. * t).exp() + bounce)) * gain
        };
        for channel in [-0.5, 0.5] {
            let v = (sample * (1. + channel * event.pan) * 32767.) as i16;
            out.extend(v.to_le_bytes());
        }
    }
    out
}
