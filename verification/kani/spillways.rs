use super::Sheet;

/// The packed, point and tile overlay must supply every air cell of a
/// discovered drop and preserve every occupied cell, including sources.
#[kani::proof]
fn a_spillway_fills_its_entire_drop_only_in_air() {
    let sheet = Sheet {
        bottom: kani::any(),
        top: kani::any(),
        lip: kani::any(),
        falling: kani::any(),
    };
    kani::assume(sheet.bottom <= sheet.top);
    kani::assume(sheet.lip != 0 && sheet.falling != 0 && sheet.lip != sheet.falling);
    let y: i32 = kani::any();
    let old: u16 = kani::any();
    let result = sheet.block(y, old);
    if old != 0 || !(sheet.bottom..=sheet.top).contains(&y) {
        assert_eq!(result, old);
    } else {
        assert_ne!(result, 0);
        assert_eq!(result == sheet.lip, y == sheet.top);
        assert_eq!(result == sheet.falling, y < sheet.top);
    }
    kani::cover!(result == sheet.falling && old == 0 && y == sheet.bottom);
    kani::cover!(result == sheet.lip && old == 0 && sheet.bottom == sheet.top);
}
