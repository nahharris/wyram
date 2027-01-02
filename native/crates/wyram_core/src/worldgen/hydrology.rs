//! A district has an ocean moat. Resolve the catchment there once, before
//! sampling individual beds. No read depends on which neighbour loaded first.
use super::{Generator, noise::hash, terrain::smooth};
use std::{
    cmp::Reverse,
    collections::{BinaryHeap, VecDeque},
    sync::{Arc, OnceLock, RwLock},
};

const SIDE: usize = 100;
const STEP: i32 = 200;
const SPAN: i32 = STEP * SIDE as i32;
type Key = [i32; 2];
type Maps = VecDeque<(Key, Arc<OnceLock<Drainage>>)>;

#[derive(Default)]
pub(super) struct Cache {
    maps: RwLock<Maps>,
    pub(super) surface: super::spillways::Cache,
}

#[derive(Debug, Clone, Copy, Default)]
pub struct Water {
    /// Absolute source elevation, absent on a dry bank.
    pub level: Option<i32>,
    pub supply: u32,
    pub depth: i32,
    pub lake: bool,
    pub fall: bool,
    pub marsh: bool,
    pub glacial: bool,
    pub closed: bool,
    pub ancient: bool,
    pub downstream: Option<Key>,
    pub bed: i32,
    pub aquifer: Option<i32>,
    pub underground: Option<i32>,
    pub estuary: bool,
    pub delta: bool,
    pub trunk: Option<[i32; 2]>,
    pub abandoned: bool,
    pub glacier: bool,
    pub sediment: Option<u16>,
    pub influence: f64,
}

#[derive(Clone, Copy)]
struct Node {
    p: Key,
    height: i32,
    level: i32,
    next: usize,
    flux: u32,
    key: u64,
    closed: bool,
    cold: bool,
    wet: bool,
    pond: bool,
}

struct Drainage {
    nodes: Vec<Node>,
    reaches: Vec<Vec<usize>>,
    remnants: bool,
}

fn district(x: i32) -> i32 {
    (x + SPAN / 2).div_euclid(SPAN)
}
fn center(i: usize) -> Key {
    [i as i32 % SIDE as i32, i as i32 / SIDE as i32]
}
fn index([x, z]: Key) -> usize {
    z as usize * SIDE + x as usize
}

// A nearby depression behind a divide belongs to a different lake. Check
// the uncut relief along the connecting transect at the valley scale.
fn connected(from: Key, to: Key, level: i32, mut elevation: impl FnMut(Key) -> i32) -> bool {
    let span = (to[0] - from[0]).abs().max((to[1] - from[1]).abs());
    let n = (span + 11) / 12;
    (1..n).all(|i| {
        let p = std::array::from_fn(|axis| from[axis] + (to[axis] - from[axis]) * i / n);
        let h = elevation(p);
        h > 0 && h < level
    })
}

fn meander(t: f64, key: u64, length: f64) -> f64 {
    (t * std::f64::consts::PI).sin()
        * (t * std::f64::consts::TAU + ((key >> 12) % 7) as f64).sin()
        * (length * 0.12).min(32.)
}

#[derive(Clone, Copy)]
struct Trunk {
    mid: i32,
    radius: i32,
    half_length: i32,
}
impl Trunk {
    fn crosses(self, axis: f64, bed: i32) -> bool {
        axis.abs() < f64::from(self.half_length) && (bed - self.mid).abs() < self.radius
    }
    fn section(self, offset: f64, lateral: f64) -> Option<[i32; 2]> {
        let r = f64::from(self.radius);
        if offset.abs() >= r || lateral.abs() >= f64::from(self.half_length) {
            return None;
        }
        let half = (r * r - offset * offset).sqrt().round() as i32;
        (half > 0).then_some([self.mid - half, self.mid + half])
    }
}

impl Drainage {
    fn build(g: &Generator, origin: Key) -> Self {
        let count = SIDE * SIDE;
        let mut queue = BinaryHeap::new();
        let mut nodes: Vec<_> = (0..count)
            .map(|i| {
                let [x, z] = center(i);
                let key = hash(g.seed, origin[0] + x, 0x57415452, origin[1] + z);
                let p = [
                    origin[0] + x * STEP + 40 + (key % 121) as i32,
                    origin[1] + z * STEP + 40 + ((key >> 8) % 121) as i32,
                ];
                let land = g.land([p[0] as f64, 0., p[1] as f64]);
                let height = if land.shaped <= 0. {
                    0
                } else {
                    let top = g.ground(
                        land.climate,
                        land.shaped,
                        land.detail,
                        [p[0] as f64, 0., p[1] as f64],
                    );
                    (top.height - g.settings.sea_level).max(1)
                };
                let [heat, rain, ..] = land.climate;
                let closed = height > 10
                    && (rain < 0.31 && key.is_multiple_of(17) || key.is_multiple_of(317));
                let outlet = height == 0 || closed;
                if outlet {
                    queue.push(Reverse((height, key, i)));
                }
                Node {
                    p,
                    height,
                    level: if outlet { height } else { i32::MAX },
                    next: i,
                    flux: (rain * rain * 24.).round() as u32,
                    key,
                    closed,
                    cold: heat < 0.25 || height > 355,
                    wet: rain > 0.42,
                    pond: false,
                }
            })
            .collect();
        // Priority flood from the sea and terminal depressions. An assigned
        // parent has already left the queue, including on flat lake surfaces.
        let mut order = Vec::new();
        while let Some(Reverse((_, _, i))) = queue.pop() {
            order.push(i);
            let [x, z] = center(i);
            for [u, v] in [
                [x - 1, z],
                [x + 1, z],
                [x, z - 1],
                [x, z + 1],
                [x - 1, z - 1],
                [x + 1, z + 1],
                [x - 1, z + 1],
                [x + 1, z - 1],
            ] {
                if !(0..SIDE as i32).contains(&u) || !(0..SIDE as i32).contains(&v) {
                    continue;
                }
                let j = index([u, v]);
                if nodes[j].level != i32::MAX {
                    continue;
                }
                let level = super::geology::spill(nodes[j].height, nodes[i].level);
                nodes[j].level = level;
                nodes[j].closed = nodes[i].closed;
                nodes[j].next = i;
                queue.push(Reverse((level, nodes[j].key, j)));
            }
        }
        let mut reaches = vec![Vec::new(); count];
        for i in order.into_iter().rev() {
            // A small isolated pool needs sustained recharge. Its excess
            // travels through the ground, leaving no channel above it.
            nodes[i].pond = nodes[i].wet
                && nodes[i].key.is_multiple_of(19)
                && nodes[i].flux < 32
                && nodes[i].level == nodes[i].height;
            let a = nodes[i];
            if a.next != i {
                let loss = if !a.wet && a.flux > 48 {
                    a.flux / 16
                } else {
                    0
                };
                nodes[a.next].flux += a.flux - loss;
            }
            if a.height == 0 || (!a.pond && a.flux < 32 && !(a.next == i && a.wet)) {
                continue;
            }
            let [x, z] = center(i);
            let [u, v] = center(a.next);
            for b in (z.min(v) - 1).max(0)..=(z.max(v) + 1).min(SIDE as i32 - 1) {
                for c in (x.min(u) - 1).max(0)..=(x.max(u) + 1).min(SIDE as i32 - 1) {
                    reaches[index([c, b])].push(i);
                }
            }
        }
        Self {
            nodes,
            reaches,
            remnants: g.settings.geology.len() >= 148,
        }
    }

    fn water(&self, g: &Generator, origin: Key, p: Key, base: i32) -> Water {
        let cell = index([(p[0] - origin[0]) / STEP, (p[1] - origin[1]) / STEP]);
        let mut result = Water {
            bed: base,
            ..Water::default()
        };
        let mut best = f64::INFINITY;
        for &i in &self.reaches[cell] {
            let a = self.nodes[i];
            let b = if a.pond { a } else { self.nodes[a.next] };
            let dx = f64::from(b.p[0] - a.p[0]);
            let dz = f64::from(b.p[1] - a.p[1]);
            let x = f64::from(p[0] - a.p[0]);
            let z = f64::from(p[1] - a.p[1]);
            let len2 = (dx * dx + dz * dz).max(1.);
            let t = ((x * dx + z * dz) / len2).clamp(0., 1.);
            let drop = a.level - b.level;
            let large = f64::from(a.flux).sqrt();
            let lake = a.pond || a.level > a.height + 4 || a.next == i;
            let surviving = self.remnants
                && a.key.is_multiple_of(17)
                && drop < 35
                && a.next != i
                && b.height > 10
                && !lake
                && a.flux < 400
                && len2 > 185. * 185.;
            let wood = Trunk {
                mid: a.level - drop / 2 - 9,
                radius: 10,
                half_length: 35,
            };
            let old_depth = (1. + (large * 0.47 * 0.45).min(13.)).round() as i32;
            let ancient = surviving
                && wood.crosses(
                    meander(0.5, a.key, len2.sqrt()),
                    a.level - drop / 2 - old_depth,
                );
            let lake_radius = if a.pond {
                3. + ((a.key >> 16) % 19) as f64
            } else if lake {
                (26. + large * 2. + f64::from(a.level - a.height) * 0.65).min(119.)
            } else {
                0.
            };
            let dist = x.hypot(z);
            let arc = (t * std::f64::consts::PI).sin();
            let bend = if ancient {
                56. * arc * arc
            } else {
                meander(t, a.key, len2.sqrt())
            };
            let lateral = (x * dz - z * dx) / len2.sqrt();
            let along = ((x - t * dx) * dx + (z - t * dz) * dz) / len2.sqrt();
            let axis = if a.pond || a.next == i {
                dist
            } else {
                (lateral - bend).hypot(along)
            };
            let mut width = (large * 0.47).clamp(1.6, 68.);
            let mut distance = axis;
            // Wider mouths spread on a shelf. Gravel islands divide flatter reaches.
            if b.height == 0 && a.flux > 130 {
                let fan = t * t;
                if a.key & 1 == 0 {
                    width += fan * 45.
                } else {
                    distance = distance.min((lateral.abs() - fan * 52.).hypot(along));
                }
            } else if drop < 8 && a.flux > 220 && a.key.is_multiple_of(3) {
                distance = (distance - width * 1.45 * arc).abs();
            }
            // A transverse Archwood core predates this stream. Only a trunk
            // that intersects the old bed can force a detour.
            let offset = (t - 0.5) * len2.sqrt();
            let trunk = if surviving {
                wood.section(offset, lateral)
            } else {
                None
            };
            let old_axis = (lateral - meander(t, a.key, len2.sqrt())).abs();
            let abandoned = ancient && (0.33..0.78).contains(&t) && old_axis < width + 5.;
            if let Some(interval) = trunk {
                result.trunk = Some(interval);
            }
            result.abandoned |= abandoned;
            // Adjacent submerged nodes share one spill level, so deep flooded
            // valleys coalesce into a single lake. Leave high ridges as islands.
            let flooded = a.level - a.height > 4 && !a.pond;
            let terrain = f64::from(base - a.level);
            let basin_edge = if flooded {
                if terrain >= 0.
                    || dist > 241.
                    || !connected(a.p, p, a.level, |[wx, wz]| {
                        let point = [f64::from(wx), 0., f64::from(wz)];
                        let land = g.land(point);
                        g.ground(land.climate, land.shaped, land.detail, point)
                            .height
                            - g.settings.sea_level
                    })
                {
                    f64::INFINITY
                } else {
                    (dist - 205.).max(terrain * 2.)
                }
            } else {
                dist - lake_radius
            };
            let pool = lake && basin_edge < 36.;
            let backwater = ancient && (0.16..0.43).contains(&t);
            if backwater {
                width += 16. * smooth((t - 0.16) / 0.17) * smooth((0.43 - t) / 0.10);
            }
            let d = (distance - width).min(if pool { basin_edge } else { f64::INFINITY });
            let shore = (16. + width * 0.48).min(36.);
            if d >= shore || d >= best {
                if (trunk.is_some() || abandoned) && best > 0. {
                    let former = a.level - (t * f64::from(drop)).round() as i32;
                    result.bed = former + if abandoned { 2 } else { 4 };
                    result.ancient = true;
                    result.influence = 1.;
                }
                continue;
            }
            best = d;
            let fall = !lake && drop > 22 && a.key.is_multiple_of(3);
            let gradient = if a.pond {
                0.
            } else if fall {
                0.25 * t + 0.75 * smooth((t - 0.54) * 45.)
            } else {
                t
            };
            let level = a.level - (f64::from(drop) * gradient).round() as i32;
            let lake_here = pool && basin_edge <= distance - width;
            let level = if lake_here { a.level } else { level };
            let depth = if ancient && (0.72..0.81).contains(&t) {
                1
            } else if lake_here {
                (1. + (-d * if flooded { 0.43 } else { 0.29 }).max(0.)).round() as i32
            } else {
                (1. + (-d * 0.45).clamp(0., 13.)).round() as i32
            };
            let influence = 1. - smooth(d / shore);
            let bed = if d <= 0. {
                level - depth
            } else {
                let bank = level + 1 + (d * 0.32).round() as i32;
                (f64::from(base) + f64::from(bank - base) * influence).round() as i32
            };
            result = Water {
                level: (d <= 0.).then_some(level),
                bed,
                supply: a.flux,
                depth: if d <= 0. { depth } else { 0 },
                lake: lake_here,
                fall: fall && (0.54..0.57).contains(&t),
                glacial: a.cold && a.wet && a.height > 150,
                closed: a.pond || a.closed,
                marsh: backwater || lake_here && depth <= 2 || a.wet && drop < 5 && d < 7.,
                ancient: ancient || result.trunk.is_some() || result.abandoned,
                influence,
                downstream: (!a.pond && a.next != i).then_some(b.p),
                delta: b.height == 0 && a.flux > 130 && a.key & 1 == 1,
                estuary: b.height == 0 && a.flux > 130 && a.key & 1 == 0,
                abandoned: result.abandoned,
                trunk: result.trunk,
                glacier: a.cold
                    && a.wet
                    && a.height > 150
                    && a.flux < 130
                    && t < 0.48
                    && d <= 0.
                    && !lake_here
                    && self.remnants,
                ..Water::default()
            };
        }
        // At a confluence the incoming bed may be wider than the channel
        // below it. A survey follows the graph even when that bed wins.
        let junction = self.nodes[cell];
        if p == junction.p && result.influence > 0. {
            result.downstream =
                (!junction.pond && junction.next != cell).then_some(self.nodes[junction.next].p);
        }
        result
    }
}

fn cached(maps: &Maps, key: Key) -> Option<Arc<OnceLock<Drainage>>> {
    maps.iter()
        .rev()
        .find(|(p, _)| *p == key)
        .map(|(_, map)| Arc::clone(map))
}

impl Generator {
    pub(super) fn drainage(&self, p: Key, base: i32) -> Water {
        let origin = p.map(|a| district(a) * SPAN - SPAN / 2);
        let read = self.drainage.maps.read().unwrap();
        let entry = if let Some(found) = cached(&read, origin) {
            found
        } else {
            drop(read);
            let mut write = self.drainage.maps.write().unwrap();
            cached(&write, origin).unwrap_or_else(|| {
                // FIFO keeps a westbound journey from repeatedly evicting
                // its current district in favour of older eastern maps.
                if write.len() == 32 {
                    write.pop_front();
                }
                let map = Arc::new(OnceLock::new());
                write.push_back((origin, Arc::clone(&map)));
                map
            })
        };
        entry
            .get_or_init(|| Drainage::build(self, origin))
            .water(self, origin, p, base)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn the_valley_behind_the_divide_stays_dry() {
        assert!(connected([0, 0], [120, 0], 30, |_| 15));
        assert!(!connected([0, 0], [120, 0], 30, |[x, _]| {
            if (48..=72).contains(&x) { 35 } else { 15 }
        }));
    }

    #[test]
    fn a_trunk_covered_by_intact_rock_cannot_redirect_the_river() {
        let trunk = Trunk {
            mid: 30,
            radius: 10,
            half_length: 35,
        };
        assert!(trunk.crosses(4., 36));
        assert!(!trunk.crosses(4., 45));
        assert!(!trunk.crosses(40., 30));
        assert_eq!(trunk.section(0., 4.), Some([20, 40]));
        assert!(trunk.section(0., 40.).is_none());
    }
}
