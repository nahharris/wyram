use super::Field;
pub fn hash(seed: u64, x: i32, y: i32, z: i32) -> u64 {
    let mut v = seed
        ^ (x as u32 as u64).wrapping_mul(0x9e3779b97f4a7c15)
        ^ (y as u32 as u64).wrapping_mul(0xd6e8feb86659fd93)
        ^ (z as u32 as u64).wrapping_mul(0xbf58476d1ce4e5b9);
    v ^= v >> 30;
    v = v.wrapping_mul(0xbf58476d1ce4e5b9);
    v ^= v >> 27;
    v = v.wrapping_mul(0x94d049bb133111eb);
    v ^ (v >> 31)
}
pub fn unit(v: u64) -> f64 {
    (v >> 11) as f64 / ((1u64 << 53) as f64)
}
fn fade(v: f64) -> f64 {
    v * v * v * (v * (v * 6.0 - 15.0) + 10.0)
}
fn mix(a: f64, b: f64, t: f64) -> f64 {
    a + (b - a) * t
}
fn value(seed: u64, p: [f64; 3]) -> f64 {
    let q = p.map(|v| v.floor() as i32);
    let t = std::array::from_fn::<_, 3, _>(|i| fade(p[i] - f64::from(q[i])));
    let corner = |x, y, z| unit(hash(seed, q[0] + x, q[1] + y, q[2] + z));
    let plane = |y| {
        mix(
            mix(corner(0, y, 0), corner(1, y, 0), t[0]),
            mix(corner(0, y, 1), corner(1, y, 1), t[0]),
            t[2],
        )
    };
    // Most terrain fields are sampled at y = 0. On a lattice plane the
    // upper corners have zero weight and cannot affect the interpolation.
    let lower = plane(0);
    if t[1] == 0.0 {
        lower
    } else {
        mix(lower, plane(1), t[1])
    }
}
struct Octave {
    seed: u64,
    scale: f64,
    amplitude: f64,
}
fn octaves(seed: u64, field: Field) -> impl Iterator<Item = Octave> {
    let mut scale = field.scale;
    let mut amplitude = 1.0;
    (0..field.octaves).map(move |octave| {
        let next = Octave {
            seed: seed ^ field.salt ^ u64::from(octave).wrapping_mul(0x517cc1b727220a95),
            scale,
            amplitude,
        };
        scale *= 0.5;
        amplitude *= 0.5;
        next
    })
}
pub fn sample(seed: u64, field: Field, p: [f64; 3]) -> f64 {
    let mut sum = 0.0;
    let mut total = 0.0;
    for octave in octaves(seed, field) {
        sum += value(octave.seed, p.map(|v| v / octave.scale)) * octave.amplitude;
        total += octave.amplitude;
    }
    sum / total
}
/// Numbers that `sample` stays between within a box. Between two planes of its lattice,
/// noise only rises or falls along each axis, so its extremes lie where the box or a
/// plane has a corner.
pub fn limits(seed: u64, field: Field, low: [f64; 3], high: [f64; 3]) -> (f64, f64) {
    // A lattice this fine reaches nearly every value, and looking would take long.
    const MOST_CORNERS: usize = 512;
    let mut limits = (0.0, 0.0);
    let mut total = 0.0;
    for octave in octaves(seed, field) {
        let axes: [Vec<f64>; 3] = std::array::from_fn(|i| {
            let (from, to) = (low[i] / octave.scale, high[i] / octave.scale);
            let planes = (from.floor() as i32 + 1..).map(f64::from);
            let inside = planes.take_while(|plane| *plane < to);
            let end = (to > from).then_some(to);
            std::iter::once(from).chain(inside).chain(end).collect()
        });
        let (mut least, mut most) = (0.0, 1.0);
        if axes.iter().map(Vec::len).product::<usize>() <= MOST_CORNERS {
            (least, most) = (1.0, 0.0);
            for &x in &axes[0] {
                for &y in &axes[1] {
                    for &z in &axes[2] {
                        let value = value(octave.seed, [x, y, z]);
                        least = value.min(least);
                        most = value.max(most);
                    }
                }
            }
        }
        limits.0 += least * octave.amplitude;
        limits.1 += most * octave.amplitude;
        total += octave.amplitude;
    }
    (limits.0 / total, limits.1 / total)
}
