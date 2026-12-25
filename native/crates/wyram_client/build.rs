use std::fs::File;
use std::path::{Path, PathBuf};

use ico::{IconDir, IconDirEntry, IconImage, ResourceType};

fn main() {
    let output = PathBuf::from(std::env::var_os("OUT_DIR").expect("Cargo supplies OUT_DIR"));
    let profile = output
        .ancestors()
        .nth(3)
        .and_then(|p| p.file_name())
        .and_then(|name| name.to_str())
        .expect("Cargo output contains profile directory");
    println!("cargo:rustc-env=WYRAM_NATIVE_PROFILE={profile}");
    // `cfg(diagnostics)` keeps the developer tools of the client. Only these profiles have them, so a
    // release or a new profile goes without. Cargo's own PROFILE calls the perf profile a release too.
    println!("cargo:rustc-check-cfg=cfg(diagnostics)");
    // The proofs compile some of these files as well.
    println!("cargo:rustc-check-cfg=cfg(kani)");
    if matches!(profile, "debug" | "perf") {
        println!("cargo:rustc-cfg=diagnostics");
    }
    println!(
        "cargo:rustc-env=WYRAM_OPT_LEVEL={}",
        std::env::var("OPT_LEVEL").expect("Cargo supplies OPT_LEVEL")
    );
    println!("cargo:rerun-if-changed=build.rs");
    println!("cargo:rerun-if-changed=assets/sixpeak.txt");
    build_icon(&output).expect("build the Sixpeak icon");
}

fn build_icon(output: &Path) -> std::io::Result<()> {
    // Pad above and below the 72x48 sprite so Windows never stretches it.
    let mut square = [[0u8; 4]; 72 * 72];
    let rows = include_str!("assets/sixpeak.txt").lines();
    assert_eq!(rows.clone().count(), 48);
    for (y, row) in rows.enumerate() {
        assert_eq!(row.len(), 72);
        for (x, pixel) in row.bytes().enumerate() {
            square[(y + 12) * 72 + x] = match pixel {
                b'.' => [0, 0, 0, 0],
                b'K' => [46, 20, 20, 255],
                b'L' => [255, 227, 184, 255],
                b'M' => [227, 168, 110, 255],
                b'D' => [180, 95, 56, 255],
                b'A' => [255, 183, 53, 255],
                b'O' => [204, 107, 8, 255],
                _ => panic!("unknown Sixpeak pixel at {x},{y}"),
            };
        }
    }
    IconImage::from_rgba_data(72, 48, square[12 * 72..60 * 72].as_flattened().to_vec())
        .write_png(File::create(output.join("wyram.png"))?)?;
    std::fs::write(output.join("wyram.rgba"), square.as_flattened())?;

    // Sample pixel centers with nearest-neighbor scaling at each shell size.
    let mut icons = IconDir::new(ResourceType::Icon);
    for size in [16usize, 20, 24, 32, 40, 48, 64, 72, 96, 128, 256] {
        let mut pixels = Vec::with_capacity(size * size * 4);
        let source = |i: usize| (2 * i + 1) * 72 / (2 * size);
        for y in 0..size {
            for x in 0..size {
                pixels.extend(square[source(y) * 72 + source(x)]);
            }
        }
        let frame = IconImage::from_rgba_data(size as u32, size as u32, pixels);
        icons.add_entry(IconDirEntry::encode(&frame)?);
    }
    let path = output.join("wyram.ico");
    icons.write(File::create(&path)?)?;
    if std::env::var_os("CARGO_CFG_WINDOWS").is_some() {
        winresource::WindowsResource::new()
            .set_icon(path.to_str().expect("UTF-8 icon path"))
            .compile()?;
    }
    Ok(())
}
