//! A port peer for the public-session smoke test. Drain the real stream, send the
//! test's input packets and save the first tagged character batch for inspection.
use std::io::{self, Read, Write};
use std::path::PathBuf;

fn main() -> io::Result<()> {
    let data = PathBuf::from(std::env::var_os("WYRAM_DATA_DIR").unwrap());
    let mut input = io::stdin().lock();
    let mut output = io::stdout().lock();
    let mut next = 1;
    let mut marked = false;
    while !data.join("exit").exists() {
        let mut prefix = [0; 4];
        input.read_exact(&mut prefix)?;
        let len = u32::from_be_bytes(prefix) as usize;
        assert!(len <= 4 * 1024 * 1024);
        let mut packet = vec![0; len];
        input.read_exact(&mut packet)?;
        if !marked && String::from_utf8_lossy(&packet).contains("\"trace_jump\":") {
            std::fs::write(data.join("batch.tmp"), &packet)?;
            std::fs::rename(data.join("batch.tmp"), data.join("batch.json"))?;
            marked = true;
        }
        if let Ok(bytes) = std::fs::read(data.join(format!("input-{next}.json"))) {
            output.write_all(&(bytes.len() as u32).to_be_bytes())?;
            output.write_all(&bytes)?;
            output.flush()?;
            next += 1;
        }
    }
    Ok(())
}
