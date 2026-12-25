mod worlds;
use wyram_core::worldgen::{Feature, Generator};

#[test]
fn cacti_grow_upright_with_raised_arms_and_shorter_neighbors() {
    let mut settings = worlds::mesas();
    settings.biomes[0].features.push(Feature {
        kind: 3,
        block: 33,
        accent: 34,
        spacing: 16,
        density: 1.0,
        radius: 2,
        height: 8,
        salt: 209,
        support_depth: 0,
        root: 0,
        branch: 0,
        hangs: false,
    });
    let g = Generator::new(2026, settings).unwrap();
    let mut heights = std::collections::BTreeSet::new();
    let mut arms = 0;
    for z in 768..896 {
        for x in 768..896 {
            let y = g.column(x, z).height + 1;
            if g.voxel([x, y, z]) != 33 {
                continue;
            }
            let height = (0..=8).find(|i| g.voxel([x, y + i, z]) == 0).unwrap();
            heights.insert(height);
            for (dx, dz) in [(0, 1), (0, -1), (1, 0), (-1, 0)] {
                let arm = |d, i| g.voxel([x + dx * d, y + i, z + dz * d]) == 33;
                if (1..height).any(|i| arm(1, i) && arm(2, i) && arm(2, i + 1)) {
                    arms += 1;
                }
            }
        }
    }
    assert!(heights.len() >= 3 && arms >= 5, "{heights:?}, {arms} arms");
}

#[test]
fn the_wall_is_bare_rock_between_sandy_ledges() {
    let mut settings = worlds::mesas();
    settings.carvers.clear();
    let mut usual = settings.clone();
    usual.biomes[0].mesas = None;
    let before = Generator::new(2026, usual).unwrap();
    let g = Generator::new(2026, settings).unwrap();
    let mut exposed = 0;
    for z in (512..1024).step_by(16) {
        for x in 512..1024 {
            let top = g.column(x, z).height;
            let old = before.column(x, z).height;
            if top > old && (66..96).contains(&top) {
                let id = if top >= 89 { 32 } else { 30 };
                assert_eq!(g.voxel([x, top, z]), id, "{x} {top} {z}");
                exposed += 1;
            }
        }
    }
    assert!(exposed > 100);
}

#[test]
fn plateaus_have_level_rims_above_steep_walls_and_share_the_same_beds() {
    let mut settings = worlds::mesas();
    settings.carvers.clear();
    let g = Generator::new(2026, settings).unwrap();
    let mut mesas = 0;
    for z in (512..1024).step_by(64) {
        let mut level = 0;
        let mut cliff = false;
        let mut last = 0;
        for x in 512..1536 {
            let top = g.column(x, z).height;
            if top < 50 {
                cliff = false;
            }
            cliff |= top - last >= 10;
            last = top;
            level = if top == 96 { level + 1 } else { 0 };
            if level == 16 && cliff {
                mesas += 1;
                for (y, block) in [(31, 3), (32, 30), (44, 30), (45, 31), (50, 30)] {
                    assert_eq!(g.voxel([x, y, z]), block, "{x} {y} {z}");
                }
                cliff = false;
            }
        }
    }
    assert!(mesas >= 3, "found {mesas} mesas");
}

#[test]
fn a_mesa_never_lowers_land_above_its_ledge() {
    let mut settings = worlds::mesas();
    // The ledge lies at 20, below much of the old land.
    let (field, _) = settings.biomes[0].mesas.unwrap();
    settings.biomes[0].mesas = Some((field, 30));
    let mut usual = settings.clone();
    usual.biomes[0].mesas = None;
    let before = Generator::new(2026, usual).unwrap();
    let g = Generator::new(2026, settings).unwrap();
    let (mut raised, mut above_ledge) = (0, 0);
    for z in (512..1536).step_by(8) {
        for x in (512..1536).step_by(8) {
            let (old, top) = (before.column(x, z).height, g.column(x, z).height);
            assert!(top >= old, "{x} {z}: {top} below {old}");
            raised += i32::from(top > old);
            above_ledge += i32::from((21..30).contains(&old));
        }
    }
    assert!(raised > 100 && above_ledge > 100, "{raised}, {above_ledge}");
}
