//! Pictures of the finished frame for a development session.
use std::io::{self, Write};
use std::path::Path;

/// A frame on its way back from the graphics card.
pub struct Readback {
    buffer: crate::gpu::Buffer,
    size: [u32; 2],
    row: u32,
    /// Whether blue comes first.
    blue: bool,
}

impl Readback {
    /// Copies the frame at the end of its commands. Not every surface allows that.
    pub fn new(
        device: &crate::gpu::Device,
        encoder: &mut crate::gpu::CommandEncoder,
        texture: &wgpu::Texture,
    ) -> Result<Self, String> {
        let blue = match texture.format().remove_srgb_suffix() {
            wgpu::TextureFormat::Rgba8Unorm => false,
            wgpu::TextureFormat::Bgra8Unorm => true,
            format => return Err(format!("cannot read a frame in {format:?}")),
        };
        if !texture.usage().contains(wgpu::TextureUsages::COPY_SRC) {
            return Err("the window does not let its frames be read".into());
        }
        let extent = texture.size();
        let row = (extent.width * 4).next_multiple_of(wgpu::COPY_BYTES_PER_ROW_ALIGNMENT);
        let buffer = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("Picture"),
            size: u64::from(row) * u64::from(extent.height),
            usage: wgpu::BufferUsages::COPY_DST | wgpu::BufferUsages::MAP_READ,
            mapped_at_creation: false,
        });
        encoder.copy_texture_to_buffer(
            texture.as_image_copy(),
            wgpu::TexelCopyBufferInfo {
                buffer: &buffer,
                layout: wgpu::TexelCopyBufferLayout {
                    offset: 0,
                    bytes_per_row: Some(row),
                    rows_per_image: None,
                },
            },
            extent,
        );
        Ok(Self {
            buffer,
            size: [extent.width, extent.height],
            row,
            blue,
        })
    }

    /// Waits for the submitted frame and writes it. This holds up one frame of a development build.
    pub fn save(self, device: &crate::gpu::Device, path: &Path) -> Result<[u32; 2], String> {
        self.buffer.slice(..).map_async(wgpu::MapMode::Read, |_| {});
        device
            .poll(wgpu::PollType::wait_indefinitely())
            .map_err(|error| error.to_string())?;
        let bytes = self
            .buffer
            .slice(..)
            .get_mapped_range()
            .map_err(|error| error.to_string())?;
        let [width, height] = self.size;
        let mut pixels = Vec::with_capacity((width * height * 3) as usize);
        for row in bytes.chunks_exact(self.row as usize) {
            for pixel in row[..(width * 4) as usize].as_chunks::<4>().0 {
                let [r, b] = if self.blue { [2, 0] } else { [0, 2] };
                pixels.extend([pixel[r], pixel[1], pixel[b]]);
            }
        }
        let write = || -> io::Result<()> {
            if let Some(directory) = path.parent() {
                std::fs::create_dir_all(directory)?;
            }
            let mut file = io::BufWriter::new(std::fs::File::create(path)?);
            png(&mut file, self.size, &pixels)?;
            file.flush()
        };
        write().map_err(|error| error.to_string())?;
        Ok(self.size)
    }
}

/// Writes red, green and blue bytes as a PNG without compression, so that this needs no library.
fn png(out: &mut impl Write, [width, height]: [u32; 2], pixels: &[u8]) -> io::Result<()> {
    out.write_all(b"\x89PNG\r\n\x1a\n")?;
    let mut header = Vec::new();
    header.extend(width.to_be_bytes());
    header.extend(height.to_be_bytes());
    // Eight bits of red, green and blue.
    header.extend([8, 2, 0, 0, 0]);
    chunk(out, *b"IHDR", &header)?;

    let mut rows = Vec::with_capacity(pixels.len() + height as usize);
    for row in pixels.chunks_exact((width * 3) as usize) {
        rows.push(0);
        rows.extend(row);
    }
    let mut data = vec![0x78, 0x01];
    let mut blocks = rows.chunks(usize::from(u16::MAX)).peekable();
    while let Some(block) = blocks.next() {
        let length = block.len() as u16;
        data.push(blocks.peek().is_none().into());
        data.extend(length.to_le_bytes());
        data.extend((!length).to_le_bytes());
        data.extend(block);
    }
    let (mut a, mut b) = (1u32, 0u32);
    for &byte in &rows {
        a = (a + u32::from(byte)) % 65_521;
        b = (b + a) % 65_521;
    }
    data.extend((b << 16 | a).to_be_bytes());
    chunk(out, *b"IDAT", &data)?;
    chunk(out, *b"IEND", &[])
}

fn chunk(out: &mut impl Write, kind: [u8; 4], data: &[u8]) -> io::Result<()> {
    let table: [u32; 256] = std::array::from_fn(|index| {
        (0..8).fold(index as u32, |sum, _| {
            sum >> 1 ^ if sum & 1 == 1 { 0xEDB8_8320 } else { 0 }
        })
    });
    let sum = kind.iter().chain(data).fold(!0u32, |sum, &byte| {
        sum >> 8 ^ table[usize::from(sum as u8 ^ byte)]
    });
    out.write_all(&(data.len() as u32).to_be_bytes())?;
    out.write_all(&kind)?;
    out.write_all(data)?;
    out.write_all(&(!sum).to_be_bytes())
}

#[cfg(test)]
mod tests {
    #[test]
    fn another_reader_gets_the_same_pixels_back() {
        // More than one block, and a size that is no power of two.
        let size = [211, 131];
        let pixels: Vec<u8> = (0..size[0] * size[1] * 3)
            .map(|i| (i * 7 % 251) as u8)
            .collect();
        let mut file = Vec::new();
        super::png(&mut file, size, &pixels).unwrap();
        let image = ico::IconImage::read_png(std::io::Cursor::new(file)).unwrap();
        assert_eq!([image.width(), image.height()], size);
        let (found, _) = image.rgba_data().as_chunks::<4>();
        let (expected, _) = pixels.as_chunks::<3>();
        assert!(
            found
                .iter()
                .zip(expected)
                .all(|(f, e)| f[..3] == *e && f[3] == 255)
        );
    }
}
