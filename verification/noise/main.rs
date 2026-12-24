//! Prints what the generator's noise gives for many arbitrary boxes and places, for
//! `verification/lean/NoiseCheck.lean`. Numbers with a fraction are printed as bits.
//! Each line: seed, salt, octaves, scale, three times low, high and place, then the
//! value at the place and both limits.
#[derive(Clone, Copy)]
pub struct Field {
    pub scale: f64,
    pub octaves: u32,
    pub salt: u64,
}

#[path = "../../native/crates/wyram_core/src/worldgen/noise.rs"]
mod noise;

fn main() {
    let mut state = 1u64;
    let mut next = move |count: u64| {
        state = state.wrapping_add(1);
        noise::hash(state, 0, 0, 0) % count
    };
    for case in 0..2000 {
        let field = Field {
            scale: match next(3) {
                0 => 16.0,
                1 => [32.0, 48.0, 64.0, 1536.0][next(4) as usize],
                _ => 16.0 + 8176.0 * noise::unit(next(u64::MAX)),
            },
            octaves: 1 + next(5) as u32,
            salt: next(1 << 32),
        };
        let seed = next(u64::MAX);
        let flat = case % 4 == 0;
        let mut boxes = [[0i64; 3]; 3];
        for (axis, [low, high, place]) in boxes.iter_mut().enumerate() {
            if flat && axis == 1 {
                continue;
            }
            // Near the origin as well as at the edge of the world.
            let far = [40, 5_000, 999_000][next(3) as usize];
            *low = next(2 * far) as i64 - far as i64;
            *high = *low + next(16) as i64;
            *place = *low + next((*high - *low + 1) as u64) as i64;
        }
        let corner = |which: usize| boxes.map(|axis| axis[which] as f64);
        let (least, most) = noise::limits(seed, field, corner(0), corner(1));
        let value = noise::sample(seed, field, corner(2));
        print!(
            "{seed} {} {} {}",
            field.salt,
            field.octaves,
            field.scale.to_bits()
        );
        for number in boxes.as_flattened() {
            print!(" {number}");
        }
        println!(
            " {} {} {}",
            value.to_bits(),
            least.to_bits(),
            most.to_bits()
        );
    }
}
