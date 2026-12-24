mod worlds;
use wyram_core::worldgen::Generator;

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
