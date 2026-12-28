//! The liquid around a submerged block is drawn as if the liquid stood there alone. These run
//! the client's own `chunk_mesh.rs` on a small catalog where everything else is arbitrary.
use crate::chunk_mesh::{FACES, filling, hidden, visible};
use crate::descriptors::{Descriptors, RenderDescriptor};
use wyram_core::shape::Shapes;

const LIQUID: u16 = 1;
const THIN: u16 = 2;
const SUBMERGED: u16 = 3;
/// Any other block: solid, clear, flowing, of another liquid, submerged itself, or unknown.
const OTHER: u16 = 4;
const LAST: u16 = 5;

fn block() -> u16 {
    let id = kani::any();
    kani::assume(id <= LAST);
    id
}

fn descriptor() -> RenderDescriptor {
    let height: f32 = kani::any();
    kani::assume((0.0..=1.0).contains(&height));
    RenderDescriptor {
        opacity: kani::any(),
        emissive: kani::any(),
        height,
        liquid: block(),
        block: 0,
    }
}

/// What `BlockRegistry.tables/2` sends: a source fills its place, and a submerged block has the
/// descriptor of the source, with the thin block added. A liquid is never thin. The highest
/// number comes first, so that the tables grow only once.
fn catalog(connects: bool) -> Descriptors {
    let source = RenderDescriptor {
        height: 1.0,
        liquid: LIQUID,
        ..descriptor()
    };
    let thin = RenderDescriptor {
        height: 1.0,
        liquid: 0,
        ..descriptor()
    };
    let submerged = RenderDescriptor {
        block: THIN,
        ..source
    };
    let other = RenderDescriptor {
        block: block(),
        ..descriptor()
    };
    let entries = [
        (OTHER, other),
        (SUBMERGED, submerged),
        (THIN, thin),
        (LIQUID, source),
    ];
    let mut catalog = Descriptors::new(entries.into_iter());
    // The mesher asks for the shape of one block at a time, so two that connect are enough.
    let shapes = if connects {
        vec![(OTHER, 4, vec![]), (SUBMERGED, 4, vec![])]
    } else {
        vec![(SUBMERGED, 4, vec![]), (THIN, 4, vec![])]
    };
    catalog.shapes = Shapes::new(shapes).unwrap();
    catalog
}

/// Seen from any block, on any side, a submerged place is the source alone. The mesher draws
/// what fills the place, so the same holds for the faces of the liquid itself.
fn faces(connects: bool) {
    let catalog = catalog(connects);
    let (id, beside, partial) = (block(), block(), kani::any());
    let side: usize = kani::any();
    kani::assume(side < 6);
    let offset = FACES[side].0;

    let seen = visible(&catalog, id, SUBMERGED, offset, partial);
    let alone = visible(&catalog, id, LIQUID, offset, partial);
    assert_eq!(seen, alone, "a face towards the submerged place differs");

    let around = filling(&catalog, SUBMERGED);
    assert_eq!(around, LIQUID, "a pocket without liquid around the block");
    let own = visible(&catalog, around, beside, offset, partial);
    let source = visible(&catalog, LIQUID, beside, offset, partial);
    assert_eq!(own, source, "a face of the liquid around the block differs");

    // Within the liquid nothing is drawn, so no face doubles.
    let within = visible(&catalog, LIQUID, SUBMERGED, offset, partial);
    assert_eq!(within, None, "a face inside the liquid");

    kani::cover!(alone.is_some_and(|lower| lower == 0.0), "a whole face");
    kani::cover!(
        alone.is_none() && id == OTHER,
        "a hidden face of another block"
    );
    kani::cover!(
        source.is_some_and(|lower| lower > 0.0),
        "a face above a lower liquid"
    );
}

#[kani::proof]
#[kani::unwind(8)]
fn the_liquid_around_a_block_has_the_faces_of_the_source() {
    faces(false);
}

#[kani::proof]
#[kani::unwind(8)]
fn the_same_beside_another_connecting_block() {
    faces(true);
}

/// A whole chunk is skipped beside submerged blocks exactly when it is beside the source, and
/// a chunk full of submerged blocks is never skipped.
fn chunks(connects: bool) {
    let catalog = catalog(connects);
    let id = block();
    let neighbors: [u16; 6] = std::array::from_fn(|_| block());
    let bare = neighbors.map(|n| if n == SUBMERGED { LIQUID } else { n });
    if id != SUBMERGED {
        assert_eq!(
            hidden(&catalog, id, neighbors),
            hidden(&catalog, id, bare),
            "skipped beside the wrong neighbors"
        );
    }
    assert!(
        !hidden(&catalog, SUBMERGED, neighbors),
        "a thin block is lost"
    );
    kani::cover!(
        neighbors.contains(&SUBMERGED) && hidden(&catalog, id, bare),
        "skipped"
    );
}

#[kani::proof]
#[kani::unwind(8)]
fn chunks_are_skipped_as_beside_the_source() {
    chunks(false);
}

#[kani::proof]
#[kani::unwind(8)]
fn chunks_are_skipped_the_same_with_another_connecting_block() {
    chunks(true);
}

/// Chunks are skipped only behind blocks that fill their place and show nothing behind them. The
/// mesher draws no face towards such a block either.
#[kani::proof]
#[kani::unwind(8)]
fn only_whole_opaque_blocks_hide() {
    let catalog = catalog(false);
    let (id, beside) = (block(), block());
    let place = catalog.get(id);
    // The engine marks only liquids as places with a block inside.
    kani::assume(place.block == 0 || place.liquid != 0);
    let side: usize = kani::any();
    kani::assume(side < 6);
    if catalog.hides(id) {
        assert!(
            id != 0 && id != LIQUID && id != SUBMERGED,
            "one can see through"
        );
        assert!(place.opacity == 255 && place.height == 1.0, "a gap");
        assert!(catalog.shapes.get(id).is_none(), "a partial block");
        let face = visible(&catalog, beside, id, FACES[side].0, true);
        assert_eq!(face, None, "a face towards a block that hides it");
    }
    kani::cover!(catalog.hides(id) && beside == LIQUID);
    kani::cover!(!catalog.hides(id) && id == OTHER);
}
