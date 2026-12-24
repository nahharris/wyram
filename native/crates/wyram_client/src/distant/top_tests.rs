use super::*;

const MISSING: [i16; 4] = [i16::MIN; 4];

/// Above the highest ground, the light need not look for a roof. So no height that it can
/// read may be higher: not the ground of a cell, not the ground around it, not what covers
/// it, and not the height that stands for a missing tile.
#[test]
fn no_height_that_the_light_reads_is_above_the_top() {
    assert_eq!(top(&[]), UNKNOWN);
    assert_eq!(top(&[MISSING, MISSING]), UNKNOWN);
    assert_eq!(top(&[[5, 3, 3, i16::MAX], [9, 3, 12, 40]]), 12);
    assert_eq!(top(&[[70, -50, -50, i16::MAX], MISSING]), 70);
    assert_eq!(top(&[[-90, -40, -90, 300]]), -32);
    assert_eq!(top(&[[-90, 44, -90, 300]]), 44);
}

#[test]
fn the_highest_ground_follows_what_is_written_to_the_texture() {
    let mut tops: Tops = Tops::default();
    // A new texture holds ground at height 0 everywhere.
    assert_eq!(tops.highest(), 0);
    tops.write(7, &[[5, 3, 12, 40]]);
    tops.write(255, &[[70, -50, -50, i16::MAX]]);
    assert_eq!(tops.highest(), 70);
    // The tile comes again after someone took the peak away.
    tops.write(255, &[[-50, -50, -50, i16::MAX]]);
    assert_eq!(tops.highest(), 12);
    (0..SLOTS).for_each(|slot| tops.write(slot, &[MISSING]));
    assert_eq!(tops.highest(), UNKNOWN);
    tops.write(0, &[[-100, -100, -100, i16::MAX]]);
    assert_eq!(tops.highest(), UNKNOWN);
}
