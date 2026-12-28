use super::*;
use crate::world::RenderDescriptor;

const RED: [u8; 3] = [200, 10, 20];
const BLUE: [u8; 3] = [10, 20, 200];

fn encoded(pixel: impl Fn(usize) -> [u8; 3]) -> String {
    let bytes: Vec<u8> = (0..PIXELS).flat_map(pixel).collect();
    base64::engine::general_purpose::STANDARD.encode(bytes)
}

fn texture(top: Face, side: Face) -> Texture {
    Texture {
        upright: true,
        motion: 0.5,
        bottom: top.clone(),
        top,
        side,
        afterglow: vec![],
    }
}

/// Block 2 has a red top and a mostly blue side, 3 the same top, and 4 glows in one color.
fn palette(limit: usize) -> Palette {
    let colors = HashMap::from([(2, [1, 2, 3]), (3, [4, 5, 6]), (4, [7, 8, 9])]);
    let side = vec![(3, encoded(|_| BLUE)), (1, encoded(|_| RED))];
    let top = vec![(1, encoded(|_| RED))];
    let textures = HashMap::from([
        (2, texture(top.clone(), side)),
        (3, texture(top.clone(), top)),
    ]);
    let glow = RenderDescriptor {
        emissive: true,
        opacity: 90,
        liquid: 4,
        ..Default::default()
    };
    let descriptors = Descriptors::new([(4, glow)].into_iter());
    Palette::new(&colors, &descriptors, &textures, limit)
}

/// The drawings that a face picks from.
fn picks(palette: &Palette, id: usize, kind: usize) -> Vec<Pixels> {
    let look = palette.surfaces[id * 3 + kind][1];
    let first = (look & 0xffff) as usize;
    let count = (look >> 16 & 0x7f) as usize;
    palette.picks[first..first + count]
        .iter()
        .map(|layer| palette.drawings[*layer as usize])
        .collect()
}

#[test]
fn faces_pick_their_drawings_by_weight_and_share_equal_ones() {
    let palette = palette(256);
    assert_eq!(palette.surfaces.len(), 5 * 3);
    assert_eq!(palette.drawings.len(), 2);
    let [red, blue] = [RED, BLUE].map(|color| [color; PIXELS]);
    assert_eq!(picks(&palette, 2, 0), [red]);
    assert_eq!(picks(&palette, 2, 1), [blue, blue, blue, red]);
    assert_eq!(palette.surfaces[2 * 3], palette.surfaces[3 * 3]);
    assert_eq!(palette.surfaces[2 * 3][1] & UPRIGHT, UPRIGHT);
    assert_eq!(palette.surfaces[2 * 3][1] >> MOTION, 4);
    assert_eq!(picks(&palette, 4, 1), [] as [Pixels; 0]);
}

/// The mark belongs to one block, also if another one has the same drawing.
#[test]
fn only_marked_colors_of_a_block_hold_sunlight() {
    let half = encoded(|i| if i < PIXELS / 2 { RED } else { BLUE });
    let faces = || vec![(2, half.clone()), (1, encoded(|_| BLUE))];
    let top = vec![(1, encoded(|_| BLUE))];
    let bark = Texture {
        afterglow: vec![RED],
        ..texture(top.clone(), faces())
    };
    let textures = HashMap::from([(1, bark), (2, texture(top, faces()))]);
    let colors = HashMap::from([(1, RED), (2, RED)]);
    let palette = Palette::new(&colors, &Descriptors::default(), &textures, 256);
    assert!(palette.has_afterglow());
    let look = |id: usize, kind: usize| palette.surfaces[id * 3 + kind][1];
    assert_eq!(
        [0, 1, 2].map(|kind| look(1, kind) & LASTING),
        [0, LASTING, 0]
    );
    assert_eq!([0, 1, 2].map(|kind| look(2, kind) & LASTING), [0; 3]);
    assert_eq!(picks(&palette, 1, 1), picks(&palette, 2, 1));

    let held = |id| {
        let first = (look(id, 1) & 0xffff) as usize;
        [0, 2].map(|pick| palette.lasting[palette.picks[first + pick] as usize])
    };
    assert_eq!(held(1), [Some(u64::from(u32::MAX)), Some(0)]);
    assert_eq!(held(2), [None; 2]);
    let alphas = |held| {
        let bytes = mips(&[RED; PIXELS], false, held);
        [0, PIXELS - 1, 64 + 16 + 4].map(|pixel| bytes[pixel * 4 + 3])
    };
    assert_eq!(alphas(held(1)[0]), [255, 0, 128]);
    assert_eq!(alphas(None), [255; 3]);
}

#[test]
fn textures_of_older_engines_hold_no_sunlight() {
    let text = r#"{"upright":true,"motion":0,"top":[],"side":[],"bottom":[]"#;
    let old: Texture = serde_json::from_str(&format!("{text}}}")).unwrap();
    assert!(old.afterglow.is_empty());
    let new: Texture = serde_json::from_str(&format!("{text},\"afterglow\":[[1,2,3]]}}")).unwrap();
    assert_eq!(new.afterglow, [[1, 2, 3]]);
}

#[test]
fn liquid_that_stands_still_only_churns_slowly() {
    let [source, flowing, slow] = [1, 2, 3];
    let colors = HashMap::from([source, flowing, slow].map(|id| (id, RED)));
    let face = vec![(1, encoded(|_| RED))];
    let moving = |motion| Texture {
        motion,
        ..texture(face.clone(), face.clone())
    };
    let textures = HashMap::from([
        (source, moving(1.5)),
        (flowing, moving(1.5)),
        (slow, moving(0.125)),
    ]);
    let liquid = |liquid| RenderDescriptor {
        liquid,
        ..Default::default()
    };
    let kinds = [(source, source), (flowing, source), (slow, slow)];
    let descriptors = Descriptors::new(kinds.map(|(id, of)| (id, liquid(of))).into_iter());
    let palette = Palette::new(&colors, &descriptors, &textures, 256);
    let speeds =
        |id: u16| [0, 1, 2].map(|kind| palette.surfaces[usize::from(id) * 3 + kind][1] >> MOTION);
    // The top, the sides and the bottom, in eighths.
    assert_eq!(speeds(source), [2, 12, 2]);
    assert_eq!(speeds(flowing), [12, 12, 12]);
    assert_eq!(speeds(slow), [1, 1, 1], "nothing that moves stops");
}

#[test]
fn surfaces_average_the_light_of_their_drawings() {
    let palette = palette(256);
    let color = |id: usize, kind: usize| palette.surfaces[id * 3 + kind][0].to_le_bytes();
    assert_eq!(color(2, 0), [200, 10, 20, 255]);
    let mixed = [0, 1, 2].map(|i| (light(BLUE[i]) * 3.0 + light(RED[i])) / 4.0);
    assert_eq!(color(2, 1)[..3], super::color(mixed));
    // A block without drawings keeps its color, and unknown blocks stand out.
    assert_eq!(color(4, 1), [7, 8, 9, 90]);
    assert_eq!(palette.surfaces[4 * 3][1], EMISSIVE | LIQUID);
    assert_eq!(color(1, 1)[..3], MISSING);
    assert_eq!(palette.icon(2), Icon::enlarged(&[BLUE; PIXELS]));
    assert_eq!(palette.icon(4), Icon::enlarged(&[[7, 8, 9]; PIXELS]));
}

#[test]
fn drawings_beyond_the_limit_or_damaged_ones_leave_a_plain_color() {
    let limited = palette(1);
    assert_eq!(limited.drawings.len(), 1);
    assert_eq!(picks(&limited, 2, 0), [[RED; PIXELS]]);
    assert!(picks(&limited, 2, 1).is_empty());
    assert!(limited.surfaces[2 * 3 + 1][0].to_le_bytes()[2] > 150);

    for bad in [
        vec![],
        vec![(1, "?".into())],
        vec![(1, "AAAA".into())],
        vec![(0, encoded(|_| RED))],
        vec![(17, encoded(|_| RED))],
    ] {
        assert!(decode(&bad).is_none());
    }
}

#[test]
fn smaller_versions_keep_the_light_of_the_drawing() {
    let mut pixels = [[0; 3]; PIXELS];
    // The left half is white.
    for (i, pixel) in pixels.iter_mut().enumerate() {
        if i % SIDE < 4 {
            *pixel = [255; 3];
        }
    }
    let bytes = mips(&pixels, false, None);
    assert_eq!(bytes.len(), (64 + 16 + 4 + 1) * 4);
    let level = |first: usize| bytes[first * 4..].iter().step_by(4).copied();
    assert_eq!(level(64).take(4).collect::<Vec<_>>(), [255, 255, 0, 0]);
    assert_eq!(level(80).take(4).collect::<Vec<_>>(), [255, 0, 255, 0]);
    assert_eq!(level(84).collect::<Vec<_>>(), [188]);
}

#[test]
fn paint_names_blocks_and_plain_colors_apart() {
    let water = Paint::block(65_535, 5, true);
    assert_eq!((water.id(), water.face()), (65_535, 5));
    assert!(water.is_clear());
    assert!(!Paint::block(65_535, 5, false).is_clear());
    // This green sets the bit that marks clear blocks.
    let plain = Paint::plain([255; 3]);
    assert!(!plain.is_clear());
    assert_ne!(plain, Paint::plain([254; 3]));
}

#[test]
fn shaders_are_valid_without_a_graphics_card() {
    use wgpu::naga::{front::wgsl, valid};
    let lit = |source| [include_str!("paint.wgsl"), crate::light::SOURCE, source].concat();
    for source in [
        lit(crate::quads::SHADER),
        lit(&[
            crate::distant::COVERAGE,
            include_str!("distant/far.wgsl"),
            crate::distant::LOOSE,
        ]
        .concat()),
        lit(include_str!("backdrop.wgsl")),
        lit(include_str!("rain.wgsl")),
        lit(include_str!("fog.wgsl")),
        [
            include_str!("paint.wgsl"),
            crate::distant::COVERAGE,
            include_str!("water.wgsl"),
            crate::distant::LOOSE,
        ]
        .concat(),
        [
            crate::distant::COVERAGE,
            include_str!("chunk_faces.wgsl"),
            include_str!("shadow.wgsl"),
            crate::distant::LOOSE,
        ]
        .concat(),
        include_str!("film.wgsl").to_owned(),
    ] {
        let module = wgsl::parse_str(&source)
            .unwrap_or_else(|error| panic!("{}", error.emit_to_string(&source)));
        valid::Validator::new(valid::ValidationFlags::all(), valid::Capabilities::all())
            .validate(&module)
            .unwrap_or_else(|error| panic!("{}", error.emit_to_string(&source)));
    }
}

/// A spray, a cube and ground cover share a red left half beside magenta.
fn half_empty() -> Palette {
    use wyram_core::shape::{GROUND_COVER, SPRAY, Shapes};
    let colors = HashMap::from([(1, BLUE), (2, BLUE), (3, BLUE)]);
    let half = encoded(|i| if i % SIDE < 4 { RED } else { EMPTY });
    let look = || texture(vec![(1, half.clone())], vec![(1, half.clone())]);
    let mut descriptors = Descriptors::new(std::iter::empty());
    descriptors.shapes = Shapes::new(vec![(1, SPRAY, vec![]), (3, GROUND_COVER, vec![])]).unwrap();
    let textures = HashMap::from([(1, look()), (2, look()), (3, look())]);
    Palette::new(&colors, &descriptors, &textures, 256)
}

#[test]
fn magenta_is_empty_only_in_cutouts() {
    let palette = half_empty();
    let color = |id: usize| palette.surfaces[id * 3 + 1][0].to_le_bytes();
    assert_eq!(color(1), [200, 10, 20, 255]);
    assert_ne!(color(2)[..3], RED);
    assert_eq!(palette.surfaces[3 * 3][0].to_le_bytes(), color(1));
    // The same drawing takes two layers, as only one of them has holes.
    assert_eq!(palette.drawings.len(), 2);
    assert_eq!(palette.cutouts, [true, false]);
    let shown = |id| palette.icon(id).runs().map(|run| run.3).collect::<Vec<_>>();
    assert_eq!(shown(1), [RED; 16]);
    assert!(shown(2).contains(&EMPTY));
}

#[test]
fn empty_pixels_never_color_the_ones_beside_them() {
    let pixels = half_empty().drawings[0];
    let bytes = mips(&pixels, true, None);
    let pixels: Vec<_> = bytes.as_chunks::<4>().0.iter().collect();
    assert_eq!(pixels.len(), 64 + 16 + 4 + 1);
    assert!(pixels.iter().all(|pixel| pixel[..3] == RED));
    let shown = |at: std::ops::Range<usize>| pixels[at].iter().map(|p| p[3]).collect::<Vec<_>>();
    assert_eq!(shown(0..8), [255, 255, 255, 255, 0, 0, 0, 0]);
    assert_eq!(shown(80..84), [255, 0, 255, 0]);
    assert_eq!(shown(84..85), [128]);
    assert!(
        mips(&[EMPTY; PIXELS], true, None)
            .iter()
            .skip(3)
            .step_by(4)
            .all(|a| *a == 0)
    );
}

#[test]
fn only_blocks_can_be_cut_out() {
    let sheet = Paint::block(65_535, 4, false);
    assert!(!sheet.is_cutout() && sheet.cutout().is_cutout());
    assert_eq!((sheet.cutout().id(), sheet.cutout().face()), (65_535, 4));
    assert!(!sheet.cutout().is_clear());
    // This blue sets the same bit.
    assert!(!Paint::plain([255; 3]).is_cutout());
}

/// Two squares that touch have both corners of that side in common, to the last bit. So the
/// graphics card leaves no hole between them wherever the piece is drawn. A corner in the middle
/// of the side of another square would leave one. This looks at every side of every pixel.
#[test]
fn a_piece_that_is_carried_has_no_holes() {
    // Rows break into runs of one color at different places.
    let face = std::array::from_fn(|i| [(i % SIDE * (i / SIDE) % 3) as u8 * 100; 3]);
    for height in [1.0, 0.5, 0.3, 1.0 / 16.0] {
        let piece = Piece::new([face; 3], height, false);
        let mut sides = HashMap::new();
        for quad in &piece.quads {
            // Zero has two signs.
            let corners = quad.corners.map(|c| (c + 0.0).to_array().map(f32::to_bits));
            for i in 0..4 {
                *sides.entry([corners[i], corners[(i + 1) % 4]]).or_insert(0) += 1;
            }
        }
        assert_eq!(sides.len(), 6 * PIXELS * 4);
        for ([from, to], count) in &sides {
            assert_eq!(*count, 1, "a side is drawn twice");
            assert!(sides.contains_key(&[*to, *from]), "a side has no neighbor");
        }
    }
}
