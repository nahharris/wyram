use super::*;

/// Grove, planting slot and mature height range in the shipped palette.
const LOCAL: &[(u8, u8, i32, i32)] = &[
    (1, 12, 8, 13),
    (2, 13, 14, 24),
    (2, 12, 15, 19),
    (2, 10, 12, 15),
    (3, 13, 16, 24),
    (5, 11, 8, 14),
    (6, 13, 14, 22),
    (6, 12, 3, 6),
    (9, 7, 26, 36),
    (9, 8, 10, 16),
    (9, 11, 10, 14),
    (9, 13, 14, 22),
    (10, 9, 7, 12),
    (10, 12, 8, 13),
    (11, 8, 10, 16),
    (11, 9, 4, 6),
    (11, 10, 5, 9),
    (11, 11, 8, 14),
    (11, 12, 8, 13),
    (12, 9, 3, 6),
    (13, 7, 16, 22),
    (13, 8, 6, 12),
    (13, 12, 8, 13),
    (14, 7, 12, 19),
    (14, 10, 12, 15),
    (14, 12, 15, 19),
    (14, 13, 14, 24),
    (15, 8, 4, 8),
    (15, 9, 3, 6),
    (15, 10, 8, 14),
    (15, 13, 14, 24),
    (16, 12, 8, 13),
    (18, 7, 4, 7),
    (18, 9, 2, 4),
    (19, 7, 9, 15),
    (19, 8, 10, 16),
    (19, 9, 2, 4),
    (19, 10, 12, 15),
    (19, 13, 10, 18),
];

fn planted_slot(profile: u8, kind: u8) -> Feature {
    match (profile, kind) {
        (9, 7) => feature(7, 36, 9),
        (9 | 6, 13) => feature(13, 24, 11),
        (10, 9) => feature(9, 12, 4),
        _ => slot(kind),
    }
}

// Short stool woods break in place instead of falling.
fn stages(kind: u8) -> impl Iterator<Item = Age> {
    [Age::Whole, Age::Young, Age::Broken, Age::Fallen]
        .into_iter()
        .filter(move |stage| kind != 9 || *stage != Age::Fallen)
}

fn slot(kind: u8) -> Feature {
    let (_, h, r) = SHIPPED[usize::from(kind - 7)];
    let mut f = feature(kind, h, r);
    f.spacing = 17;
    f
}

#[test]
fn shared_woods_keep_their_woodland_shapes() {
    for (kind, ..) in SHIPPED {
        let f = slot(kind);
        for seed in aged(&f, Age::Whole, 3) {
            let original = cells(&fringed(&f, seed), &f);
            for profile in 0..=6 {
                if LOCAL.iter().any(|&(p, k, ..)| (p, k) == (profile, kind)) {
                    continue;
                }
                let mut tree = Tree::for_profile(&f, seed, true, profile);
                tree.set_fringe(SPRAY);
                assert_eq!(cells(&tree, &f), original, "{profile}/{kind}, {seed}");
            }
        }
    }
}

#[test]
fn a_short_ladder_fig_starts_every_arm_on_its_shaft() {
    // In the shortest planting box this young fig has only three shaft blocks.
    // An arm starting one level higher detached five blocks of wood.
    let seed = 5_233_507_761_917_319_249;
    for radius in [4, 16] {
        let f = feature(13, 10, radius);
        let tree = Tree::for_profile(&f, seed, true, 6);
        assert!(tree.has_shaft(2) && !tree.has_shaft(3));
        let arms = tree.branches.iter().filter(|b| b.part == Part::Arm);
        let mut count = 0;
        for arm in arms {
            assert!(tree.has_shaft(arm.span.low));
            count += 1;
        }
        assert!(count >= 4);
        connected(&tree, &f, "short ladder fig");
    }
}

#[test]
fn custom_boxes_contain_the_unclipped_plans() {
    for &(profile, kind, low, high) in LOCAL {
        // Short custom boxes can end below the normal range of a mature tree.
        let low_box = if kind == 9 { 4 } else { 10 };
        for height in (low_box..=24).chain([64]) {
            for radius in [4, 5, 8, 16] {
                let f = feature(kind, height, radius);
                for stage in stages(kind) {
                    for seed in aged(&f, stage, 5) {
                        let tree = Tree::for_profile(&f, seed, true, profile);
                        let ceiling = high.min(height);
                        let mut tallest = 0;
                        for leaves in &tree.crowns {
                            let Crown {
                                center: [x, y, z],
                                width,
                                rise,
                                depth,
                            } = leaves.crown;
                            // Leave one block on each side for the fringe.
                            assert!(width >= 0 && x.abs() + width < radius);
                            assert!(depth >= 0 && z.abs() + depth < radius);
                            assert!(rise >= 0 && y >= rise && y + rise < ceiling);
                            tallest = tallest.max(y + rise + 1);
                        }
                        for Limb { span, .. } in &tree.branches {
                            assert!(span.at.iter().all(|v| v.abs() <= radius));
                            assert!(span.low >= 0 && span.low <= span.high && span.high < ceiling);
                        }
                        if stage == Age::Whole {
                            assert!(
                                (low.min(height)..=ceiling).contains(&tallest),
                                "{profile}/{kind} in {height} by {radius} reaches {tallest}"
                            );
                        }
                    }
                }
            }
        }
    }
}

#[test]
fn local_woods_stay_connected_and_keep_their_crowns_at_a_distance() {
    for &(profile, kind, ..) in LOCAL {
        let low_box = if kind == 9 { 4 } else { 10 };
        for f in [
            planted_slot(profile, kind),
            feature(kind, low_box, 4),
            feature(kind, low_box, 16),
        ] {
            for stage in stages(kind) {
                for seed in aged(&f, stage, 5) {
                    let what = format!("{profile}/{kind}, {stage:?}, {seed}");
                    let mut near = Tree::for_profile(&f, seed, true, profile);
                    near.set_fringe(SPRAY);
                    connected(&near, &f, &what);
                    let far = Tree::for_profile(&f, seed, false, profile);
                    assert!(
                        far.branches
                            .iter()
                            .all(|b| matches!(b.part, Part::Shaft | Part::Arm))
                    );
                    for cell in [2, 4, 8, 16, 32] {
                        for y in -2..f.height {
                            for x in -f.radius..=f.radius {
                                for z in [0, x] {
                                    let p = [x, y, z];
                                    let id = far.grown(&f, p, 0, cell, -3);
                                    assert_eq!(
                                        id,
                                        near.grown(&f, p, 0, cell, -3),
                                        "{what} at {p:?}"
                                    );
                                    assert!([0, LOG, LEAF].contains(&id));
                                    if near.crowns.iter().any(|c| c.contains(p)) && y >= 0 {
                                        assert_ne!(id, 0, "{what} lost its crown");
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

#[test]
fn mature_woods_have_distinct_silhouettes_in_the_same_slots() {
    for &(profile, kind, low, high) in LOCAL {
        let f = planted_slot(profile, kind);
        let mut heights = HashSet::new();
        for seed in aged(&f, Age::Whole, 16) {
            let tree = Tree::for_profile(&f, seed, true, profile);
            let all = cells(&tree, &f);
            let top = all.keys().map(|p| p[1] + 1).max().unwrap();
            assert!(
                (low..=high).contains(&top),
                "{profile}/{kind} reaches {top}"
            );
            heights.insert(top);
            let crowns = &tree.crowns;
            match (profile, kind) {
                (1 | 10 | 11 | 13 | 16, 12) => {
                    assert!([4, 6].contains(&crowns.len()));
                    assert!(crowns.iter().all(|c| c.crown.rise == 0));
                    assert_eq!(tree.grown(&f, [0, top - 2, 0], 0, 8, -1), LOG);
                }
                (2 | 14 | 15, 13) => {
                    assert!(tree.has_shaft(top - 3));
                    assert!(crowns.iter().all(|c| {
                        let [x, _, z] = c.crown.center;
                        x == 0 && z == 0
                    }));
                    assert!(crowns[1].crown.width > crowns.last().unwrap().crown.width);
                }
                (2 | 14, 12) => {
                    assert!(tree.has_shaft(top - 2));
                    let leaves = heights_of(&all, LEAF);
                    assert!(leaves.contains(&3) && !leaves.contains(&5) && leaves.contains(&7));
                }
                (2 | 14 | 19, 10) => {
                    let [dx, dz] = turn(facing(seed), 1, 0);
                    for (&[x, y, z], &block) in &all {
                        if block == LEAF {
                            assert!(x * dx + z * dz >= 0 && y >= top / 2);
                        }
                    }
                }
                (3, 13) => {
                    assert!(tree.has_shaft(top - 3));
                    assert!(crowns.iter().skip(1).all(|c| c.crown.rise == 1));
                }
                (5 | 11, 11) | (6 | 9, 13) => {
                    let pillars = all.iter().filter(|(p, id)| p[1] == 0 && **id == ROOT);
                    assert_eq!(pillars.count(), 2);
                    assert_eq!(tree.has_shaft(10), kind == 13 || top >= 12);
                    let braces = heights_of(&all, BRANCH);
                    assert_eq!(braces.contains(&3), kind == 13);
                }
                (6, 12) => {
                    assert!(all.keys().all(|[x, _, z]| x.abs() <= 3 && z.abs() <= 3));
                }
                (9 | 13, 7) => {
                    assert!(tree.has_shaft(top - 3));
                    assert!(
                        all.iter()
                            .filter(|(p, id)| p[1] == 0 && **id == ROOT)
                            .count()
                            >= 8
                    );
                }
                (9 | 19, 8) => {
                    assert!(tree.has_shaft(top - 3));
                    assert!(crowns.iter().all(|c| c.crown.center[1] >= top - 5));
                }
                (10, 9) => {
                    let waist = all.iter().filter(|(p, id)| p[1] == 1 && **id == LOG);
                    assert_eq!(waist.count(), 5);
                }
                (18 | 19, 9) => {
                    assert!(crowns.iter().all(|c| c.crown.rise == 0));
                    assert!(crowns.len() >= 4);
                }
                (19, 13) => {
                    assert!(
                        all.iter()
                            .filter(|(p, id)| p[1] == 0 && **id == ROOT)
                            .count()
                            >= 3
                    );
                }
                (9, 11)
                | (11, 8..=10)
                | (12, 9)
                | (13, 8)
                | (14, 7)
                | (15, 8..=10)
                | (18 | 19, 7) => {
                    assert!(crowns.len() > 1);
                }
                _ => unreachable!(),
            }
        }
        assert!(heights.len() > 1);
    }
}

#[test]
fn cypress_knees_grow_only_on_accepted_root_landings() {
    let f = slot(13);
    for seed in aged(&f, Age::Whole, 12) {
        let knees = |profile, limit| {
            let mut tree = Tree::for_profile(&f, seed, true, profile);
            tree.roots_on(&f, seed, profile, |[x, z], _| {
                (x.abs() + z.abs() <= limit).then_some(-1)
            });
            tree.roots
                .iter()
                .filter(|root| {
                    let [x, z] = root.at;
                    assert!(x.abs() + z.abs() <= limit);
                    assert!(root.low >= -f.support_depth && root.high <= SHOULDER);
                    x.abs() + z.abs() >= 3 && tree.grown(&f, [x, 2, z], 0, 1, -1) == ROOT
                })
                .count()
        };
        assert_eq!(knees(3, REACH), 4);
        assert_eq!(knees(3, 2), 0);
        assert_eq!(knees(0, REACH), 0);
    }
}

#[test]
fn fig_pillars_stop_at_ground_or_above_a_deep_drop() {
    for (profile, kind) in [(5, 11), (6, 13)] {
        let f = slot(kind);
        for seed in aged(&f, Age::Whole, 4) {
            let tree = Tree::for_profile(&f, seed, true, profile);
            let pillar = tree
                .branches
                .iter()
                .find(|b| b.part == Part::AerialRoot)
                .unwrap();
            let [x, z] = pillar.span.at;
            let bottom = -f.support_depth;
            let block = |y, id, ground| tree.grown(&f, [x, y, z], id, 1, ground);
            assert_eq!(block(bottom, 0, bottom - 1), ROOT);
            assert_eq!(block(bottom, 0, bottom - 2), 0);
            assert_eq!(block(0, 9, 0), 9);
            assert_eq!(block(0, 9, -1), 9);
        }
    }
    let f = slot(13);
    for stage in [Age::Young, Age::Fallen] {
        for seed in aged(&f, stage, 8) {
            assert!(!Tree::for_profile(&f, seed, true, 6).has_shaft(10));
        }
    }
}
