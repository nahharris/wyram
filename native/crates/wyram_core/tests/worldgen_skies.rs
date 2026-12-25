//! The islands of the skies and the water that falls from them.
mod worlds;
use std::collections::{HashMap, HashSet};
use worlds::{BRANCH, FALL, MIST, ROOT, waterfall};
use wyram_core::{
    ChunkData,
    worldgen::{Brook, Feature, Generator, Isle, Realm, Settings, TILE_CELLS, TileColumns},
};

const SEED: u64 = 2026;
const GRASS: u16 = 1;
const ROCK: u16 = 3;
/// Where the clouds of the usual world will lie.
const CLOUDS: [i32; 3] = [600, 750, 950];

/// The usual world, with water in every brook.
fn wet() -> Settings {
    worlds::with(Settings::default(), Realm::Skies, |b| {
        b.features = vec![waterfall()];
    })
}

fn isles(g: &Generator, reach: i32) -> Vec<Isle> {
    let islands = g.settings().islands.as_ref().unwrap();
    islands.isles(SEED, [-reach; 2], [reach; 2])
}

/// Every brook within `reach` of the middle of the world, with its island.
fn brooks(g: &Generator, reach: i32) -> Vec<(Isle, Brook)> {
    let brooks = |isle: Isle| isle.brooks().map(move |brook| (isle, brook));
    isles(g, reach).into_iter().flat_map(brooks).collect()
}

/// The lowest corner of the two by two columns in which a brook falls.
fn fall(isle: &Isle, brook: &Brook) -> [i32; 2] {
    isle.fall(brook)
}

#[test]
fn islands_lie_below_between_and_above_the_clouds() {
    let g = Generator::new(SEED, Settings::default()).unwrap();
    let layers = g.settings().islands.as_ref().unwrap().layers.clone();
    let mut met = vec![0; layers.len()];
    for (x, z) in (-96..96).flat_map(|x| (-96..96).map(move |z| (x * 24, z * 24))) {
        let Some((bottom, top)) = g.column(x, z).island else {
            continue;
        };
        assert!(bottom <= top);
        let layer = layers.iter().position(|l| l[0] <= bottom && top <= l[1]);
        met[layer.unwrap_or_else(|| panic!("{x} {z}: {bottom} to {top} is in no layer"))] += 1;
        assert!(CLOUDS.iter().all(|y| !(bottom - 8..=top + 8).contains(y)));
    }
    assert!(met.iter().all(|count| *count > 100), "{met:?}");
    assert!(layers[0][1] < CLOUDS[0] && layers[3][0] > CLOUDS[2]);
}

#[test]
fn islands_are_thin_and_differ_in_size() {
    let g = Generator::new(SEED, Settings::default()).unwrap();
    let isles = isles(&g, 3000);
    let (mut small, mut large) = (0, 0);
    for isle in &isles {
        let [cx, cz] = isle.center.map(|v| v.round() as i32);
        let reach = (isle.radius * 1.4) as i32;
        let (mut widest, mut thickest) = (0, 0);
        for x in (-reach..=reach).step_by(3) {
            let mut row = 0;
            for z in -reach..=reach {
                if let Some((bottom, top)) = isle.column([cx + x, cz + z]) {
                    row += 1;
                    thickest = thickest.max(top - bottom + 1);
                }
            }
            widest = widest.max(row);
        }
        assert!(widest >= 8, "an island of {widest} blocks");
        assert!(
            thickest * 2 <= widest + 8,
            "{widest} wide, {thickest} thick"
        );
        small += usize::from(widest < 60);
        large += usize::from(widest > 180);
    }
    assert!(
        small > 20 && large > 5,
        "{small} {large} of {}",
        isles.len()
    );
}

#[test]
fn an_island_has_grass_on_top_and_bare_rock_below() {
    let g = Generator::new(SEED, Settings::default()).unwrap();
    let mut thick = 0;
    for isle in isles(&g, 1500).into_iter().take(40) {
        let [cx, cz] = isle.center.map(|v| v.round() as i32);
        let (bottom, top) = g.column(cx, cz).island.unwrap();
        assert_eq!(g.voxel([cx, top, cz]), GRASS);
        assert_eq!(g.voxel([cx, bottom - 1, cz]), 0);
        if top - bottom >= 6 {
            thick += 1;
            assert_eq!(g.voxel([cx, bottom, cz]), ROCK);
        }
    }
    assert!(thick > 20, "{thick}");
}

#[test]
fn water_falls_from_some_islands_and_ends_in_mist_far_above_the_land() {
    let mut settings = wet();
    settings.biomes[3].features[0].density = 0.5;
    let g = Generator::new(SEED, settings).unwrap();
    let (mut wet, mut dry) = (0, 0);
    for (isle, brook) in brooks(&g, 2500) {
        let [x, z] = fall(&isle, &brook);
        let block = |y: i32| g.voxel([x, y, z]);
        if block(brook.level) == 0 {
            dry += 1;
            let [px, pz] = brook.column(0.0);
            assert_eq!(g.voxel([px, brook.level, pz]), 0, "a pond without a fall");
            continue;
        }
        wet += 1;
        // The land, or the sea above it.
        let ground = g.column(x, z).height.max(0);
        let end = (ground + 1..=brook.level).find(|y| block(*y) > 0).unwrap();
        // It falls as water and ends as mist, in the air.
        assert!((0..8).all(|below| block(brook.level - below) == FALL));
        assert_eq!(block(end), MIST, "{x} {z}");
        assert!(
            brook.level - end < 40 && end > ground + 200,
            "{end} above {ground}"
        );
        assert!((ground + 1..end).all(|y| block(y) == 0));
        // The pond that feeds it, and the brook on its way.
        for along in [0.0, isle.exit(&brook) * 0.5, isle.exit(&brook) - 1.5] {
            let [bx, bz] = brook.column(along);
            assert_eq!(
                g.voxel([bx, brook.level, bz]),
                FALL,
                "no water {along} along"
            );
            assert_eq!(g.voxel([bx, brook.level + 1, bz]), 0);
        }
    }
    assert!(wet > 10 && dry > 10, "{wet} {dry}");
}

#[test]
fn water_on_an_island_never_stands_above_its_banks() {
    let g = Generator::new(SEED, wet()).unwrap();
    let mut water = 0;
    for (isle, brook) in brooks(&g, 1200) {
        let exit = isle.exit(&brook);
        let [fx, fz] = fall(&isle, &brook);
        for along in (0..=exit as i32).step_by(3) {
            let [x, z] = brook.column(f64::from(along));
            for (x, z) in (-3..=3).flat_map(|dx| (-3..=3).map(move |dz| (x + dx, z + dz))) {
                let y = brook.level;
                // Only beds lie below the water.
                let Some((bottom, top)) = isle.column([x, z]).filter(|(_, top)| *top < y) else {
                    continue;
                };
                if g.voxel([x, y, z]) != FALL {
                    continue;
                }
                water += 1;
                assert!(top < y && g.voxel([x, top + 1, z]) == FALL);
                assert_eq!(g.voxel([x, bottom - 1, z]), 0, "water below the island");
                for (nx, nz) in [(x + 1, z), (x - 1, z), (x, z + 1), (x, z - 1)] {
                    let beside = g.voxel([nx, y, nz]);
                    let falls = (0..=1).contains(&(nx - fx)) && (0..=1).contains(&(nz - fz));
                    // Only the air beyond the edge of the island is open to it.
                    let open = isle.column([nx, nz]).is_none();
                    assert!(beside > 0 || open, "water at {x} {y} {z} lies open");
                    assert!(beside != 0 || !falls, "no fall at {nx} {nz}");
                }
            }
        }
    }
    assert!(water > 1000, "{water}");
}

/// The block of a run-length column at `y`, or air above its last run.
fn at(runs: &[(i32, u16)], y: i32) -> u16 {
    runs.iter()
        .find(|(top, _)| y <= *top)
        .map_or(0, |(_, id)| *id)
}

#[test]
fn chunks_hold_the_same_waterfalls_as_single_places() {
    let g = Generator::new(SEED, wet()).unwrap();
    let mut seen = [0; 2];
    for (isle, brook) in brooks(&g, 700).into_iter().take(6) {
        let [x, z] = fall(&isle, &brook);
        let [cx, cz] = [x, z].map(|v| v.div_euclid(16));
        let keys: Vec<_> = (brook.level - 48..=brook.level + 16)
            .step_by(16)
            .map(|y| [cx, y.div_euclid(16), cz])
            .collect();
        for (key, bytes) in keys.iter().zip(g.chunks(&keys).unwrap()) {
            let blocks = ChunkData::parse(&bytes).unwrap().to_vec();
            for (i, id) in blocks.as_chunks::<2>().0.iter().enumerate() {
                let id = u16::from_le_bytes(*id);
                let local = [i % 16, i / 256, i / 16 % 16];
                let p = std::array::from_fn(|axis| key[axis] * 16 + local[axis] as i32);
                assert_eq!(id, g.voxel(p), "{p:?}");
                seen[0] += usize::from(id == FALL);
                seen[1] += usize::from(id == MIST);
            }
        }
    }
    assert!(seen[0] > 300 && seen[1] > 20, "{seen:?}");
}

#[test]
fn every_ring_of_distant_tiles_shows_the_fall_and_its_mist() {
    let g = Generator::new(SEED, wet()).unwrap();
    let (low, high) = g.bounds();
    for (isle, brook) in brooks(&g, 1500).into_iter().take(12) {
        let [x, z] = fall(&isle, &brook);
        for cell in [2, 4, 8, 16] {
            // The cell with the corner of the fall in it. The nearest ring shows every
            // second column, and a fall is two columns wide.
            let [cx, cz] = [x, z].map(|v| v.div_euclid(cell));
            let key = [cx, cz].map(|v| v.div_euclid(TILE_CELLS));
            let tile = TileColumns::decode(&g.distant_tile(cell, key, &[]).unwrap()).unwrap();
            let runs = tile.column(cx.rem_euclid(TILE_CELLS), cz.rem_euclid(TILE_CELLS));
            let (sx, sz) = (cx * cell + cell / 2, cz * cell + cell / 2);
            let ground = g.column(sx, sz).height;
            let falling = (ground..=brook.level).filter(|y| at(runs, *y) == FALL);
            assert!(falling.count() >= 8, "cell {cell} at {sx} {sz}");
            let lowest = (low..=brook.level).find(|y| [FALL, MIST].contains(&at(runs, *y)));
            let high_runs: Vec<_> = runs.iter().filter(|r| r.0 > ground).collect();
            assert!(
                lowest.is_some_and(|y| y > ground + 200 && at(runs, y) == MIST),
                "cell {cell} at {sx} {sz}: {lowest:?} {high_runs:?}"
            );
            if cell > 2 {
                continue;
            }
            for y in ground + 1..=high {
                let (expected, found) = (g.voxel([sx, y, sz]), at(runs, y));
                assert_eq!(
                    expected == 0,
                    found == 0,
                    "{sx} {y} {sz}: {expected} {found}"
                );
                // A tile gives the two blocks below a top the look of that top.
                if y == high || g.voxel([sx, y + 1, sz]) == 0 {
                    assert_eq!(expected, found, "top at {sx} {y} {sz}");
                }
            }
        }
    }
}

/// Islands full of trees with roots and branches, and with water in every brook.
fn grove() -> Settings {
    worlds::with(Settings::default(), Realm::Skies, |b| {
        let tree = Feature {
            density: 1.0,
            spacing: 17,
            height: 13,
            radius: 8,
            ..worlds::forest().biomes[0].features[0].clone()
        };
        b.features = vec![waterfall(), tree];
    })
}

const SIDES: [[i32; 3]; 6] = [
    [1, 0, 0],
    [-1, 0, 0],
    [0, 1, 0],
    [0, -1, 0],
    [0, 0, 1],
    [0, 0, -1],
];

/// The chunks that hold an island and the trees on it.
fn chunks_of(isle: &Isle) -> Vec<[i32; 3]> {
    let reach = isle.reach() as i32 + 8;
    let across = |i: usize| {
        let middle = isle.center[i] as i32;
        (middle - reach).div_euclid(16)..=(middle + reach).div_euclid(16)
    };
    let layer = |x: i32, z: i32| isle.column([x, z]);
    let [cx, cz] = isle.center.map(|v| v.round() as i32);
    let (bottom, top) = layer(cx, cz).unwrap();
    let up = (bottom - 8).div_euclid(16)..=(top + 40).div_euclid(16);
    across(1)
        .flat_map(|z| across(0).map(move |x| (x, z)))
        .flat_map(|(x, z)| up.clone().map(move |y| [x, y, z]))
        .collect()
}

#[test]
fn trees_on_islands_hold_on_with_roots_that_stay_inside() {
    let g = Generator::new(SEED, grove()).unwrap();
    // Below an island there is air, so a root that comes out would hang in the open.
    let (mut lying, mut buried, mut branches, mut beside_water) = (0, 0, 0, 0);
    // Mostly those with a brook, because a root must stop at its bed.
    let (wet, dry): (Vec<_>, Vec<_>) = isles(&g, 2500)
        .into_iter()
        .filter(|isle| isle.radius < 50.0)
        .partition(|isle| isle.brooks().next().is_some());
    for isle in wet.into_iter().take(24).chain(dry.into_iter().take(6)) {
        let level = isle.brooks().next().map(|brook| brook.level);
        let mut wood = HashMap::new();
        for keys in chunks_of(&isle).chunks(32) {
            for (key, bytes) in keys.iter().zip(g.chunks(keys).unwrap()) {
                let chunk = ChunkData::parse(&bytes).unwrap();
                for (i, id) in chunk.blocks().enumerate() {
                    if [ROOT, BRANCH, 5, 6].contains(&id) {
                        let i = i as i32;
                        let local = [i % 16, i / 256, i / 16 % 16];
                        let p: [i32; 3] = std::array::from_fn(|a| key[a] * 16 + local[a]);
                        wood.insert(p, id);
                    }
                }
            }
        }
        for (&p, &id) in &wood {
            if id == 6 || id == BRANCH {
                branches += usize::from(id == BRANCH);
                continue;
            }
            let [x, y, z] = p;
            let (bottom, top) = isle
                .column([x, z])
                .unwrap_or_else(|| panic!("{id} beside the island at {p:?}"));
            assert!(
                level.is_none_or(|level| top > level),
                "{id} in a bed at {p:?}"
            );
            if id != ROOT {
                continue;
            }
            assert!(top - bottom > 4, "in an island too thin for it at {p:?}");
            assert!(y > bottom, "comes out below at {p:?}");
            let below = g.voxel([x, y - 1, z]);
            assert!([1, 2, 3, ROOT].contains(&below), "{below} below {p:?}");
            if y > top {
                lying += 1;
            } else {
                buried += 1;
            }
            let near = |[dx, _, dz]: &[i32; 3]| isle.column([x + dx, z + dz]);
            let wet = |side: &[i32; 3]| near(side).is_some_and(|c| Some(c.1) < level);
            beside_water += usize::from(level.is_some() && SIDES.iter().any(wet));
        }
        // Every root and every branch hangs together with a trunk. The leaves of a tree may
        // hide a piece of its neighbor's branch.
        let mut seen: HashSet<[i32; 3]> = HashSet::new();
        let mut todo: Vec<_> = wood.iter().filter(|w| *w.1 == 5).map(|w| *w.0).collect();
        while let Some(p) = todo.pop() {
            if seen.insert(p) {
                let next = SIDES.map(|side| std::array::from_fn(|i| p[i] + side[i]));
                todo.extend(next.iter().filter(|p| wood.contains_key(*p)));
            }
        }
        let loose = wood.iter().find(|(p, id)| **id != 6 && !seen.contains(*p));
        assert_eq!(loose, None);
    }
    let counts = [lying, buried, branches, beside_water];
    assert!(counts.iter().all(|n| *n > 0), "{counts:?}");
}

#[test]
fn chunks_and_single_places_hold_the_same_trees_on_islands() {
    let g = Generator::new(SEED, grove()).unwrap();
    let mut seen = [0; 2];
    for isle in isles(&g, 900).into_iter().take(3) {
        let keys = chunks_of(&isle);
        for keys in keys.chunks(32) {
            let chunks = g.chunks(keys).unwrap();
            let mut reverse = keys.to_vec();
            reverse.reverse();
            assert!(g.chunks(&reverse).unwrap().iter().rev().eq(&chunks));
            for (key, bytes) in keys.iter().zip(&chunks) {
                let chunk = ChunkData::parse(bytes).unwrap();
                assert!(chunk.to_vec() == g.computed_chunk(*key).unwrap(), "{key:?}");
                for (i, id) in chunk.blocks().enumerate() {
                    // All wood, and every tenth of the other places.
                    if ![ROOT, BRANCH].contains(&id) && i % 11 != 0 {
                        continue;
                    }
                    let i = i as i32;
                    let local = [i % 16, i / 256, i / 16 % 16];
                    let p: [i32; 3] = std::array::from_fn(|a| key[a] * 16 + local[a]);
                    assert_eq!(id, g.voxel(p), "{p:?}");
                    seen[0] += usize::from(id == ROOT);
                    seen[1] += usize::from(id == BRANCH);
                }
            }
        }
    }
    assert!(seen.iter().all(|n| *n > 50), "{seen:?}");
}

/// The deepest tip lies four blocks below the meadow, in the first bed of rock. The chunk
/// that ends there would hold nothing but rock without it.
#[test]
fn a_buried_tip_breaks_an_otherwise_plain_chunk_of_an_island() {
    let mut settings = grove();
    // Thick islands, so that some chunks hold only their rock.
    let islands = settings.islands.as_mut().unwrap();
    islands.thickness = 96;
    islands.relief = 0;
    let mut bare = settings.clone();
    bare.biomes[3].features.clear();
    let [g, bare] = [settings, bare].map(|s| Generator::new(SEED, s).unwrap());
    let mut broken = 0;
    for isle in isles(&g, 3000) {
        let [cx, cz] = isle.center.map(|v| v.round() as i32);
        let Some((_, top)) = isle.column([cx, cz]) else {
            continue;
        };
        if (top - 4).rem_euclid(16) != 15 {
            continue;
        }
        let reach = isle.inner() as i32 / 16;
        let y = (top - 4).div_euclid(16);
        for [x, z] in (-reach..reach).flat_map(|z| (-reach..reach).map(move |x| [x, z])) {
            let key = [cx.div_euclid(16) + x, y, cz.div_euclid(16) + z];
            if ChunkData::parse(&bare.chunk(key).unwrap())
                .unwrap()
                .blocks()
                .any(|id| id != 3)
            {
                continue;
            }
            let data = g.chunk(key).unwrap();
            assert!(data == g.computed_chunk(key).unwrap(), "{key:?}");
            let chunk = ChunkData::parse(&data).unwrap();
            broken += usize::from(chunk.blocks().any(|id| id == ROOT));
        }
    }
    assert!(broken > 0, "no tip in a chunk of rock");
}

#[test]
fn a_crown_on_an_island_has_a_trunk_in_the_distance() {
    let mut settings = grove();
    // Far enough apart that no crown hides the trunk of another tree.
    settings.biomes[3].features[1].spacing = 48;
    let g = Generator::new(SEED, settings).unwrap();
    let mut beside = 0;
    for isle in isles(&g, 900).into_iter().take(14) {
        let mut trunks = HashSet::new();
        for keys in chunks_of(&isle).chunks(32) {
            for (key, bytes) in keys.iter().zip(g.chunks(keys).unwrap()) {
                let chunk = ChunkData::parse(&bytes).unwrap();
                for (i, _) in chunk.blocks().enumerate().filter(|(_, id)| *id == 5) {
                    let i = i as i32;
                    trunks.insert([key[0] * 16 + i % 16, key[2] * 16 + i / 16 % 16]);
                }
            }
        }
        for [x, z] in trunks {
            for cell in [2, 4, 8] {
                let [cx, cz] = [x, z].map(|v| v.div_euclid(cell));
                let key = [cx, cz].map(|v| v.div_euclid(TILE_CELLS));
                let tile = TileColumns::decode(&g.distant_tile(cell, key, &[]).unwrap()).unwrap();
                let runs = tile.column(cx.rem_euclid(TILE_CELLS), cz.rem_euclid(TILE_CELLS));
                let sampled = [cx, cz].map(|v| v * cell + cell / 2);
                assert!(
                    (400..1000).any(|y| at(runs, y) == 5),
                    "no trunk at {x} {z} in a cell of {cell}"
                );
                beside += usize::from(isle.column(sampled).is_none());
            }
        }
    }
    assert!(
        beside > 0,
        "no trunk whose cell is sampled beside its island"
    );
}

#[test]
fn only_dry_land_and_islands_have_trees_with_roots() {
    for realm in Realm::ALL {
        let settings = worlds::with(Settings::default(), realm, |b| {
            let mut tree = worlds::forest().biomes[0].features[0].clone();
            tree.support_depth = 2;
            b.features = vec![tree];
        });
        let allowed = matches!(realm, Realm::Surface | Realm::Skies);
        assert_eq!(Generator::new(SEED, settings).is_ok(), allowed, "{realm:?}");
    }
}
