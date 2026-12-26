use std::collections::HashMap;

use super::*;

/// Stands for the texture: what was written last at each place, or `None` once cleared.
type Texture = HashMap<[i32; 2], Option<i16>>;

fn heights(version: i16) -> Vec<Heights> {
    vec![[version; 4]]
}

fn frame(grounds: &mut Grounds, texture: &mut Texture, eye: [i32; 2]) {
    grounds.frame(eye, |place, heights| {
        texture.insert(place, heights.map(|heights| heights[0][0]));
    });
}

fn keep(grounds: &mut Grounds, texture: &mut Texture, key: TileKey, version: i16) {
    grounds.keep(key, heights(version), |place, heights| {
        texture.insert(place, Some(heights[0][0]));
    });
}

/// A tile lies in the window if any of its blocks is at most 480 blocks from the eye along
/// both axes. The light reads no further than 448.
fn in_window([cell, x, z]: TileKey, eye: [i32; 2]) -> bool {
    let near = |tile: i32, eye: i32| tile * 64 <= eye + 480 && tile * 64 + 63 >= eye - 480;
    cell == 2 && near(x, eye[0]) && near(z, eye[1])
}

/// Where the shader looks for the first cell of a tile.
fn place([_, x, z]: TileKey) -> [i32; 2] {
    [x, z].map(|tile| (tile * 32) & 511)
}

#[test]
fn a_tile_that_is_already_loaded_shows_when_the_window_reaches_it() {
    let (mut grounds, mut texture) = (Grounds::default(), Texture::new());
    let (near, far) = ([2, 0, 0], [2, 16, 0]);
    frame(&mut grounds, &mut texture, [8, 8]);
    assert_eq!(texture.len(), 256);
    assert!(texture.values().all(Option::is_none));
    // A ring wider than the texture holds both. Only the one around the eye is written.
    keep(&mut grounds, &mut texture, far, 7);
    assert_eq!(texture[&place(far)], None);
    keep(&mut grounds, &mut texture, near, 3);
    keep(&mut grounds, &mut texture, [4, 0, 0], 9);
    assert_eq!(texture[&place(near)], Some(3));
    // The last block of the tile is 480 blocks away, then 481.
    frame(&mut grounds, &mut texture, [8 + 535, 8]);
    assert_eq!(texture[&place(near)], Some(3));
    frame(&mut grounds, &mut texture, [8 + 536, 8]);
    assert_eq!(texture[&place(far)], Some(7));
    // A jump back and one far away, where no tile is loaded.
    frame(&mut grounds, &mut texture, [8, 8]);
    assert_eq!(texture[&place(near)], Some(3));
    frame(&mut grounds, &mut texture, [-900_000, 70_000]);
    assert!(texture.values().all(Option::is_none));
}

#[test]
fn a_tile_made_again_or_dropped_outside_the_window_changes_nothing_inside() {
    let (mut grounds, mut texture) = (Grounds::default(), Texture::new());
    let (near, far) = ([2, 0, 0], [2, 16, 0]);
    frame(&mut grounds, &mut texture, [8, 8]);
    keep(&mut grounds, &mut texture, near, 3);
    keep(&mut grounds, &mut texture, far, 7);
    // Somebody digs far away.
    keep(&mut grounds, &mut texture, far, 8);
    assert_eq!(texture[&place(near)], Some(3));
    frame(&mut grounds, &mut texture, [1032, 8]);
    assert_eq!(texture[&place(far)], Some(8));
    grounds.forget(near);
    frame(&mut grounds, &mut texture, [1032, 8]);
    assert_eq!(texture[&place(far)], Some(8));
    // The window leaves one tile and reaches a dropped one in the same frame.
    frame(&mut grounds, &mut texture, [8, 8]);
    assert_eq!(texture[&place(near)], None);
    grounds.forget(far);
    frame(&mut grounds, &mut texture, [1032, 8]);
    assert_eq!(texture[&place(far)], None);
}

/// Every order of packets, steps, jumps and finished tiles that 10,000 random frames find,
/// in a ring three times as wide as the texture. After each frame every place of the texture
/// holds the newest heights of the one tile of the window that belongs there, or nothing.
#[test]
fn the_texture_shows_the_tiles_around_the_eye_in_any_order() {
    let mut random = 5u64;
    let mut pick = |from: i32, to: i32| {
        random = random.wrapping_mul(6364136223846793005).wrapping_add(1);
        from + ((random >> 33) % (to - from) as u64) as i32
    };
    let (mut grounds, mut texture) = (Grounds::default(), Texture::new());
    // Heights of another world.
    for x in 0..16 {
        for z in 0..16 {
            texture.insert([x * 32, z * 32], Some(-1));
        }
    }
    let mut kept: HashMap<TileKey, i16> = HashMap::new();
    let mut eye = [0, 0];
    let mut version = 0;
    let mut seen = [0; 4];
    for _ in 0..10_000 {
        // Packets come between two frames.
        for _ in 0..pick(0, 3) {
            let key = [
                [2, 2, 2, 4][pick(0, 4) as usize],
                pick(-24, 24),
                pick(-24, 24),
            ];
            grounds.forget(key);
            kept.remove(&key);
        }
        eye = match pick(0, 8) {
            0 => [pick(-1600, 1600), pick(-1600, 1600)],
            1..4 => eye,
            _ => [eye[0] + pick(-70, 71), eye[1] + pick(-70, 71)],
        };
        frame(&mut grounds, &mut texture, eye);
        for _ in 0..pick(0, 4) {
            let key = [
                [2, 2, 2, 4][pick(0, 4) as usize],
                pick(-24, 24),
                pick(-24, 24),
            ];
            // Far more versions than tiles, so an old one is never taken for the newest.
            version = version % 30_000 + 1;
            keep(&mut grounds, &mut texture, key, version);
            if key[0] == 2 {
                kept.insert(key, version);
            }
        }
        // Around the eye, a little further than the light reads.
        let around = |eye: i32| (eye - 544).div_euclid(64)..=(eye + 544).div_euclid(64);
        let mut expected = Texture::new();
        for key in around(eye[0]).flat_map(|x| around(eye[1]).map(move |z| [2, x, z])) {
            if in_window(key, eye) {
                let first = expected.insert(place(key), kept.get(&key).copied());
                assert!(first.is_none(), "two tiles of the window share {key:?}");
                seen[0] += u32::from(kept.contains_key(&key));
            }
        }
        seen[1] += u32::from(kept.keys().any(|key| !in_window(*key, eye)));
        let outside = kept.keys().filter(|key| !in_window(**key, eye));
        let outside: Vec<_> = outside.map(|key| place(*key)).collect();
        seen[2] += u32::from(outside.iter().any(|place| expected[place].is_some()));
        seen[3] += u32::from(outside.iter().any(|place| expected[place].is_none()));
        assert_eq!(texture, expected, "{eye:?}");
    }
    // Tiles were shown, waited outside, shared a place with a shown one, and left their
    // place empty while the window held a tile that was not loaded.
    assert!(seen.iter().all(|times| *times > 100), "{seen:?}");
}
