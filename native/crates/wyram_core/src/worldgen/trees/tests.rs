use super::forms::{Age, Wood, age, facing, windfall};
use super::*;
use crate::worldgen::Settings;
use std::collections::{HashMap, HashSet};

mod surface;

type Cells = HashMap<[i32; 3], u16>;
const LOG: u16 = 1;
const LEAF: u16 = 2;
const ROOT: u16 = 3;
const BRANCH: u16 = 4;
const SPRAY: u16 = 5;
const SHIPPED: [(u8, i32, i32); 7] = [
    (7, 22, 9),
    (8, 17, 5),
    (9, 6, 4),
    (10, 15, 6),
    (11, 14, 7),
    (12, 19, 7),
    (13, 24, 8),
];

fn feature(kind: u8, height: i32, radius: i32) -> Feature {
    Feature {
        kind,
        block: LOG,
        accent: LEAF,
        root: ROOT,
        branch: BRANCH,
        spacing: 24,
        density: 1.0,
        radius,
        height,
        salt: 1,
        support_depth: 8,
        hangs: false,
    }
}

fn seeds(n: u64) -> impl Iterator<Item = u64> {
    (0..n).map(|i| noise::hash(i, 5, 5, 5))
}

fn aged(f: &Feature, wanted: Age, n: u64) -> impl Iterator<Item = u64> {
    let wood = Wood::of(f.kind).unwrap();
    seeds(u64::MAX)
        .filter(move |&seed| age(wood, seed) == wanted)
        .take(n as usize)
}

fn fringed(f: &Feature, seed: u64) -> Tree {
    let mut tree = Tree::new(f, seed, true);
    tree.set_fringe(SPRAY);
    tree
}

/// All that a tree adds on level ground, looking three blocks past its box.
fn cells(tree: &Tree, f: &Feature) -> Cells {
    let (r, mut found) = (f.radius + 3, Cells::new());
    for y in 0..f.height + 3 {
        for z in -r..=r {
            for x in -r..=r {
                let id = tree.grown(f, [x, y, z], 0, 1, -1);
                if id != 0 {
                    found.insert([x, y, z], id);
                }
            }
        }
    }
    found
}

/// How many places can be reached from the foot, one face at a time.
fn reached(from: [i32; 3], holds: impl Fn([i32; 3]) -> bool) -> HashSet<[i32; 3]> {
    let (mut seen, mut todo) = (HashSet::new(), vec![from]);
    while let Some(p) = todo.pop() {
        if !holds(p) || !seen.insert(p) {
            continue;
        }
        for axis in 0..3 {
            for step in [-1, 1] {
                let mut next = p;
                next[axis] += step;
                todo.push(next);
            }
        }
    }
    seen
}

/// Every place in the box of a tree on flat or sloping ground.
fn digest(f: &Feature, seeds: u64) -> u64 {
    let mut sum = 0u64;
    for seed in 0..seeds {
        for cell in [1, 2, 4, 8, 16, 32] {
            let tree = Tree::new(f, noise::hash(seed, 1, 2, 3), cell == 1);
            for ground in [-1, -4, 1, -12] {
                for y in -f.support_depth..f.height {
                    for z in -f.radius..=f.radius {
                        for x in -f.radius..=f.radius {
                            let id = u16::from(y <= ground) * 9;
                            let block = tree.grown(f, [x, y, z], id, cell, ground);
                            sum = sum.wrapping_mul(0x100_0000_01b3) ^ u64::from(block);
                        }
                    }
                }
            }
        }
    }
    sum
}

/// Recorded from the builder before it knew any grove.
#[test]
fn the_default_tree_is_the_one_in_old_worlds() {
    let sizes = [
        (10, 4, 40),
        (13, 5, 40),
        (16, 6, 30),
        (22, 8, 20),
        (64, 16, 2),
    ];
    let found = sizes.map(|(height, radius, seeds)| digest(&feature(0, height, radius), seeds));
    assert_eq!(
        found,
        [
            7_071_512_507_570_380_834,
            7_773_751_604_701_435_136,
            2_881_845_403_364_202_648,
            15_203_427_552_025_523_376,
            10_798_839_357_490_940_263,
        ]
    );
}

/// Wood holds together without leaves, dense leaves without sprays, and sprays touch leaves.
fn holds_together(f: &Feature, seed: u64) {
    let what = format!("{} of {}/{}, {seed}", f.kind, f.height, f.radius);
    connected(&fringed(f, seed), f, &what);
}

fn connected(tree: &Tree, f: &Feature, what: &str) {
    let all = cells(tree, f);
    for p @ [x, y, z] in all.keys() {
        let inside = x.abs() <= f.radius && z.abs() <= f.radius && *y < f.height;
        assert!(inside, "{what} leaves its box at {p:?}");
    }
    let layers: [&[u16]; 3] = [
        &[LOG, BRANCH, ROOT],
        &[LOG, BRANCH, ROOT, LEAF],
        &[LOG, BRANCH, ROOT, LEAF, SPRAY],
    ];
    for layer in layers {
        let holds = |p| all.get(&p).is_some_and(|id| layer.contains(id));
        let whole = all.values().filter(|id| layer.contains(id)).count();
        assert_eq!(
            reached([0; 3], holds).len(),
            whole,
            "{what} floats {layer:?}"
        );
    }
    assert_eq!(all.get(&[0; 3]), Some(&LOG), "{what} has no foot");
}

#[test]
fn nothing_floats_or_leaves_the_box_of_a_shipped_tree() {
    std::thread::scope(|scope| {
        for (kind, height, radius) in SHIPPED {
            let f = feature(kind, height, radius);
            scope.spawn(move || seeds(120).for_each(|seed| holds_together(&f, seed)));
        }
    });
}

#[test]
fn nothing_floats_at_the_limits_of_the_settings() {
    std::thread::scope(|scope| {
        for (kind, ..) in SHIPPED {
            scope.spawn(move || {
                let low = if kind == 9 { 4 } else { 10 };
                for (height, radius) in [(low, 4), (low, 16), (18, 8), (64, 4)] {
                    let f = feature(kind, height, radius);
                    seeds(24).for_each(|seed| holds_together(&f, seed));
                }
                let f = feature(kind, 64, 16);
                seeds(3).for_each(|seed| holds_together(&f, seed));
            });
        }
    });
}

#[test]
fn mature_trees_keep_to_their_heights_and_every_age_grows() {
    for (kind, height, radius) in SHIPPED {
        let f = feature(kind, height, radius);
        let wood = Wood::of(kind).unwrap();
        let [low, high] = wood.heights();
        let mut found = HashSet::new();
        for seed in aged(&f, Age::Whole, 80) {
            let all = cells(&Tree::new(&f, seed, true), &f);
            let top = all.keys().map(|p| p[1] + 1).max().unwrap();
            assert!((low..=high).contains(&top), "{wood:?} is {top} high");
            found.insert(top);
        }
        assert_eq!(found.len() as i32, high - low + 1, "{wood:?} {found:?}");
        let mut ages = HashMap::new();
        for seed in seeds(3200) {
            *ages.entry(format!("{:?}", age(wood, seed))).or_insert(0) += 1;
        }
        assert!((2200..2600).contains(&ages["Whole"]), "{ages:?}");
        assert!((300..500).contains(&ages["Young"]), "{ages:?}");
        assert!(ages["Broken"] > 200, "{ages:?}");
        assert_eq!(ages.contains_key("Fallen"), wood != Wood::Hazel);
    }
}

#[test]
fn sprays_only_fill_air_and_only_when_they_have_a_block() {
    for (kind, height, radius) in SHIPPED {
        let f = feature(kind, height, radius);
        let mut sprays = 0;
        for seed in seeds(30) {
            let bare = cells(&Tree::new(&f, seed, true), &f);
            let mut all = cells(&fringed(&f, seed), &f);
            let before = all.len();
            all.retain(|_, id| *id != SPRAY);
            sprays += before - all.len();
            assert_eq!(all, bare);
        }
        assert!(sprays > 100, "{kind} has {sprays} sprays");
    }
    let old = feature(0, 13, 5);
    for seed in seeds(10) {
        let bare = cells(&Tree::new(&old, seed, true), &old);
        assert_eq!(cells(&fringed(&old, seed), &old), bare);
    }
}

#[test]
fn a_distant_tree_has_the_same_crowns_and_never_loses_its_trunk() {
    for (kind, height, radius) in SHIPPED {
        let f = feature(kind, height, radius);
        for seed in seeds(25) {
            let near = fringed(&f, seed);
            let mut far = Tree::new(&f, seed, false);
            far.set_fringe(SPRAY);
            for cell in [2, 4, 8, 16, 32] {
                for y in -3..height {
                    for z in -radius..=radius {
                        for x in -radius..=radius {
                            let p = [x, y, z];
                            let id = far.grown(&f, p, 0, cell, -4);
                            assert_eq!(id, near.grown(&f, p, 0, cell, -4));
                            assert!([0, LOG, LEAF].contains(&id), "thin wood from afar");
                            if near.crowns.iter().any(|c| c.contains(p)) && y >= 0 {
                                assert_ne!(id, 0, "{kind} lost a crown at {p:?}");
                            }
                            let middle = |v: i32| 2 * v > -cell && 2 * v <= cell;
                            if middle(x) && middle(z) && y <= 1 {
                                assert_eq!(id, LOG, "{kind} lost its trunk at {p:?}");
                            }
                        }
                    }
                }
            }
        }
    }
}

/// The cells of whole trees, turned so that the main side of each points along x.
fn whole(kind: u8, n: u64) -> Vec<(u64, Tree, Cells)> {
    let (_, height, radius) = SHIPPED[usize::from(kind) - 7];
    let f = feature(kind, height, radius);
    let turned = |seed| {
        let tree = fringed(&f, seed);
        let back = |[x, y, z]: [i32; 3]| {
            let [x, z] = turn((4 - facing(seed)) % 4, x, z);
            [x, y, z]
        };
        let all = cells(&tree, &f);
        let all = all.into_iter().map(|(p, id)| (back(p), id)).collect();
        (seed, tree, all)
    };
    aged(&f, Age::Whole, n).map(turned).collect()
}

fn heights_of(all: &Cells, wanted: u16) -> HashSet<i32> {
    let found = all.iter().filter(|(_, id)| **id == wanted);
    found.map(|(p, _)| p[1]).collect()
}

#[test]
fn an_oak_has_a_low_elbow_with_sky_above_it() {
    for (_, _, all) in whole(7, 60) {
        let top = all.keys().map(|p| p[1]).max().unwrap();
        let logs = all.iter().filter(|(_, id)| **id == LOG);
        let elbow = logs.map(|(p, _)| *p).max_by_key(|p| p[0]).unwrap();
        assert!(elbow[0] >= 4 && elbow[1] >= 3, "{elbow:?}");
        assert!(elbow[1] <= top / 2, "{elbow:?} below {top}");
        // A lobe closes over the tip. The arm behind it is bare from below.
        assert_eq!(all.get(&[2, 2, 0]), None);
        assert!(!heights_of(&all, LEAF).contains(&2));
        let high = |x: i32| all.keys().filter(|p| p[0] == x).map(|p| p[1]).max();
        assert!(high(elbow[0]) < Some(top), "no lobe of its own");
    }
}

#[test]
fn a_birch_has_small_crowns_in_turn_around_a_visible_shaft() {
    for (_, tree, all) in whole(8, 60) {
        assert!(tree.crowns.len() >= 3);
        assert!(
            tree.crowns
                .iter()
                .all(|c| c.crown.width <= 2 && c.crown.depth <= 2)
        );
        // From one side or another two thirds of the shaft can be seen.
        let shaft = all.iter().filter(|(_, id)| **id == LOG).map(|(p, _)| *p);
        let (mut seen, mut count) = (0, 0);
        for [x, y, z] in shaft {
            let clear = |step: [i32; 2]| {
                (1..=5).all(|n| {
                    let p = [x + n * step[0], y, z + n * step[1]];
                    all.get(&p).is_none_or(|id| *id == SPRAY)
                })
            };
            count += 1;
            seen += i32::from([[1, 0], [-1, 0], [0, 1], [0, -1]].into_iter().any(clear));
        }
        assert!(3 * seen >= 2 * count, "{seen} of {count}");
    }
}

#[test]
fn a_hazel_has_several_stems_on_one_base() {
    for (_, tree, all) in whole(9, 60) {
        let canes = |y: i32| {
            let wood = |id: &u16| *id == LOG || *id == BRANCH;
            all.iter().filter(|(p, id)| p[1] == y && wood(id)).count()
        };
        assert!((3..=7).contains(&tree.crowns.len()));
        assert!(canes(0) >= 3 && canes(1) >= 3, "{} {}", canes(0), canes(1));
        assert!(canes(0) <= 9);
    }
}

#[test]
fn an_alder_shows_daylight_between_its_shelves() {
    for (_, _, all) in whole(10, 60) {
        let leaves = heights_of(&all, LEAF);
        let top = *leaves.iter().max().unwrap();
        let gaps = (3..top).filter(|y| leaves.contains(y) && !leaves.contains(&(y + 1)));
        assert!((1..=2).contains(&gaps.count()), "{leaves:?}");
        assert!(leaves.iter().all(|y| *y >= 3));
    }
}

#[test]
fn a_willow_leans_and_hangs_a_curtain_with_a_way_in() {
    let mut low = 0;
    for (seed, tree, all) in whole(11, 60) {
        let shafts = tree.branches.iter().filter(|limb| limb.part == Part::Shaft);
        let top = shafts.max_by_key(|limb| limb.span.high).unwrap().span.at;
        assert_ne!(top, [0, 0], "stands straight");
        let strands = tree.branches.iter().filter(|limb| limb.part == Part::Spray);
        low += i32::from(strands.clone().any(|limb| limb.span.low <= 2));
        assert!(strands.count() > 3);
        // Nothing firm and no curtain is in the way of a dwarf on at least one side.
        let hung = |p: [i32; 3]| {
            let strands = tree.branches.iter().filter(|limb| limb.part == Part::Spray);
            let [x, z] = turn(facing(seed), p[0], p[2]);
            strands.into_iter().any(|limb| limb.contains([x, p[1], z]))
        };
        let open = |side: i32| {
            (1..=7).all(|n| {
                let [x, z] = turn(side, n, 0);
                let free = |y| all.get(&[x, y, z]) != Some(&LEAF) && !hung([x, y, z]);
                free(1) && free(2)
            })
        };
        assert!((0..4).any(open), "no way in");
    }
    assert!((20..60).contains(&low), "{low} reach the water");
}

#[test]
fn a_maple_opens_a_notch_between_two_wings() {
    for (_, _, all) in whole(12, 60) {
        let top = *heights_of(&all, LEAF).iter().max().unwrap();
        for y in top - 3..=top {
            for z in -7..=7 {
                assert_ne!(all.get(&[0, y, z]), Some(&LEAF), "no notch at {y}");
            }
        }
        let wing = |sign: i32| {
            let leaves = all.iter().filter(|(_, id)| **id == LEAF);
            leaves.filter(|(p, _)| p[0] * sign > 1).count()
        };
        let [a, b] = [wing(1), wing(-1)];
        assert!(2 * a.min(b) > a.max(b), "{a} and {b}");
    }
}

#[test]
fn an_elm_opens_a_high_vase_above_a_bare_waist() {
    for (_, _, all) in whole(13, 60) {
        let top = all.keys().map(|p| p[1]).max().unwrap();
        for y in 0..=top {
            let row: Vec<_> = all.keys().filter(|p| p[1] == y).collect();
            if y < 5 {
                assert_eq!(row, [&[0, y, 0]], "the shaft is not clear");
            }
            if y > top / 2 {
                assert!(!row.contains(&&[0, y, 0]), "closed at {y} of {top}");
            }
        }
        let low = heights_of(&all, LEAF).into_iter().min().unwrap();
        assert!(2 * low >= top, "leaves from {low} of {top}");
    }
}

#[test]
fn a_fallen_trunk_rests_on_the_ground_beside_its_stump() {
    let (mut lying, mut refused) = (0, 0);
    for (kind, height, radius) in SHIPPED {
        let f = feature(kind, height, radius);
        for whole in aged(&f, Age::Whole, 5) {
            assert!(windfall(&f, whole, |_, _| Some(-1)).is_empty());
        }
        if kind == 9 {
            continue;
        }
        for seed in aged(&f, Age::Fallen, 200) {
            // Ground that rises, falls or ends anywhere.
            let (mut grounds, mut step) = (HashMap::new(), 0);
            let logs = windfall(&f, seed, |at, previous| {
                step += 1;
                let hash = noise::hash(seed, step, 1, 2);
                let ground = previous + (hash % 12) as i32 / 3 - 1;
                grounds.insert(at, ground);
                (hash >> 9 & 15 > 0 && ground < SHOULDER).then_some(ground)
            });
            if logs.is_empty() {
                refused += 1;
                continue;
            }
            lying += 1;
            assert!((3..=REACH as usize).contains(&logs.len()));
            let mut last = ([0, 0], 0, 1);
            for Limb { span, part } in &logs {
                let (at, low, high) = last;
                let near = (span.at[0] - at[0]).abs() + (span.at[1] - at[1]).abs();
                assert!(near == 1 && span.low <= high && low <= span.high, "a gap");
                assert_eq!(span.low, grounds[&span.at] + 1, "hangs in the air");
                assert!(span.high <= SHOULDER && *part == Part::Arm);
                last = (span.at, span.low, span.high);
            }
        }
    }
    assert!(lying > 100 && refused > 100, "{lying} and {refused}");
}

/// The real terrain, with its slopes, shores and caves.
#[test]
fn roots_and_fallen_trunks_hold_on_real_ground() {
    let g = Generator::new(2026, Settings::default()).unwrap();
    let mut counts = [0; 2];
    let mut sites = (0..)
        .map(|i| [i * 37 % 1999, i * 91 % 2003])
        .filter(|&[x, z]| {
            let column = g.column(x, z);
            column.height > g.settings.sea_level + 1 && !column.exposed
        });
    for (kind, height, radius) in SHIPPED {
        let mut f = feature(kind, height, radius);
        f.root = 100 + u16::from(kind);
        let mut buried = false;
        let wood = Wood::of(kind).unwrap();
        for seed in seeds(30)
            .chain(aged(&f, Age::Broken, 5))
            .chain(aged(&f, Age::Fallen, 25).take(if kind == 9 { 0 } else { 25 }))
        {
            let [x, z] = sites.next().unwrap();
            let y = g.column(x, z).height + 1;
            let low = [x - radius, y - 8, z - radius];
            let high = [x + radius, y + height, z + radius];
            let nearby = Nearby::new(&g, low, high);
            let mut tree = fringed(&f, seed);
            let biome = g.column(x, z).land;
            tree.roots(&g, &nearby, &f, [x, y, z], seed, biome);
            counts[0] += i32::from(!tree.roots.is_empty());
            let fallen = age(wood, seed) == Age::Fallen;
            counts[1] += i32::from(fallen && tree.branches.len() > 1);
            for Span { at, low, high } in &tree.roots {
                assert!(at[0].abs() + at[1].abs() <= REACH);
                assert!(*low >= -f.support_depth && *high <= SHOULDER);
            }
            let mut all = Cells::new();
            for dz in -radius..=radius {
                for dx in -radius..=radius {
                    let ground = g.column(x + dx, z + dz).height - y;
                    for dy in -8..height {
                        let p = [dx, dy, dz];
                        let before = u16::from(dy <= ground) * 9;
                        let id = tree.grown(&f, p, before, 1, ground);
                        if before != 0 && id != before {
                            assert_eq!(id, f.root, "wrong material under tree {kind} at {p:?}");
                            assert_eq!(tree.grown(&f, p, before, 2, ground), before);
                            buried = true;
                        }
                        if id != 0 {
                            all.insert(p, id);
                        }
                    }
                }
            }
            let whole = reached([0; 3], |p| all.contains_key(&p));
            for (p, id) in &all {
                assert!(
                    *id == 9 || whole.contains(p),
                    "{kind} floats at {p:?}, {seed}"
                );
            }
        }
        assert!(buried, "no root replaced soil for tree {kind}");
    }
    assert!(counts[0] > 200 && counts[1] > 40, "{counts:?}");
}

#[test]
fn each_wood_has_its_own_roots() {
    for (kind, height, radius) in SHIPPED {
        let f = feature(kind, height, radius);
        for seed in aged(&f, Age::Whole, 40) {
            let sides: Vec<i32> = (0..4)
                .filter(|&side| {
                    forms::root(&f, seed, side, noise::hash(seed, side, 23, 0)).is_some()
                })
                .map(|side| (side - facing(seed)).rem_euclid(4))
                .collect();
            let count = sides.len();
            match Wood::of(kind).unwrap() {
                Wood::Oak | Wood::Hazel => assert_eq!(count, 3),
                Wood::Birch => assert!(sides.contains(&1) && sides.contains(&3)),
                Wood::Alder | Wood::Elm => assert_eq!(count, 4),
                Wood::Willow => assert_eq!(count, 3),
                Wood::Maple => assert!(count == 2 && (sides[0] - sides[1]).abs() == 2),
            }
        }
    }
}
