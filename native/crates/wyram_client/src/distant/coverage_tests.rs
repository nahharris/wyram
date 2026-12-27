use super::*;
use std::slice::from_ref;

const CENTER: [i32; 2] = [0, 0];

fn mark_column(coverage: &mut Coverage, x: i32, z: i32) {
    for y in -1..=1 {
        coverage.mark([x, y, z]);
    }
}

/// Takes a tile away at once, as if the player were far from it.
fn take_tile(coverage: &mut Coverage, key: TileKey) {
    coverage.leave_tile(key);
    assert_eq!(coverage.release([9_999, 0], 0).tiles, [key]);
}

#[test]
fn distant_terrain_gives_way_to_single_chunks() {
    let mut coverage = Coverage::new(3, 2);
    assert_eq!(coverage.owner([-1, -1]), NOBODY);
    coverage.add_tile([4, -1, -1], &[]);
    assert_eq!(coverage.owner([-1, -1]), 2);
    coverage.add_tile([2, -1, -1], &[]);
    assert_eq!(coverage.owner([-1, -1]), 1);
    assert_eq!(coverage.owner([-5, -1]), 2);

    coverage.mark([-1, -1, -1]);
    coverage.mark([-1, -1, -1]);
    assert!(coverage.is_marked([-1, -1, -1]));
    for place in [[-1, 0, -1], [-1, 1, -1], [-2, -1, -1], [-1, -1, -2]] {
        assert!(!coverage.is_marked(place), "{place:?}");
    }
    // The rest of the column still shows the finest tile.
    assert_eq!(coverage.owner([-1, -1]), 1);
}

#[test]
fn a_dropped_chunk_is_drawn_until_distant_terrain_is_ready() {
    let mut coverage = Coverage::new(3, 1);
    coverage.mark([1, 0, 1]);
    coverage.mark([5, 0, 1]);
    coverage.leave([1, 0, 1]);
    assert!(coverage.release(CENTER, 22).is_empty());
    assert!(coverage.is_marked([1, 0, 1]));
    coverage.add_tile([2, 0, 0], &[]);
    assert_eq!(coverage.release(CENTER, 22).chunks, [[1, 0, 1]]);
    assert!(!coverage.is_marked([1, 0, 1]));
    assert!(coverage.release(CENTER, 22).is_empty());
    // The other one was never dropped.
    assert!(coverage.is_marked([5, 0, 1]));
}

#[test]
fn dropped_chunks_do_not_wait_out_of_view() {
    let mut coverage = Coverage::new(3, 1);
    coverage.mark([5, 0, 0]);
    coverage.leave([5, 0, 0]);
    assert!(coverage.release([-17, 0], 22).is_empty());
    assert_eq!(coverage.release([-18, 0], 22).chunks, [[5, 0, 0]]);
    // A chunk that was never drawn has nothing to wait for.
    coverage.leave([1, 0, 0]);
    assert!(coverage.release([-90, 0], 22).is_empty());
}

#[test]
fn a_chunk_that_returns_stays() {
    let mut coverage = Coverage::new(3, 1);
    coverage.mark([1, 0, 1]);
    coverage.leave([1, 0, 1]);
    coverage.mark([1, 0, 1]);
    coverage.add_tile([2, 0, 0], &[]);
    assert!(coverage.release(CENTER, 22).is_empty());
    assert!(coverage.is_marked([1, 0, 1]));
}

/// Draws like the client: chunks from `mark` until `release` names them, and in the places
/// without a mark the tile that owns the column. A mark needs a chunk, and an owner a tile.
struct Client {
    coverage: Coverage,
    chunks: HashSet<[i32; 3]>,
    tiles: HashSet<TileKey>,
}

#[derive(Clone, Copy, Debug)]
enum Event {
    Mark([i32; 3]),
    Leave([i32; 3]),
    AddTile(TileKey),
    LeaveTile(TileKey),
}

impl Client {
    fn new(layers: u32) -> Self {
        Self {
            coverage: Coverage::new(layers, 2),
            chunks: HashSet::new(),
            tiles: HashSet::new(),
        }
    }

    /// One event, then the next frame.
    fn step(&mut self, event: Event, center: [i32; 2], last: i32) {
        self.apply(event);
        self.release(center, last);
    }

    fn apply(&mut self, event: Event) {
        match event {
            Event::Mark(key) => {
                self.chunks.insert(key);
                self.coverage.mark(key);
            }
            Event::Leave(key) => self.coverage.leave(key),
            Event::AddTile(key) => {
                self.tiles.insert(key);
                self.coverage.add_tile(key, &[]);
            }
            Event::LeaveTile(key) => self.coverage.leave_tile(key),
        }
    }

    fn release(&mut self, center: [i32; 2], last: i32) {
        let released = self.coverage.release(center, last);
        released
            .chunks
            .iter()
            .for_each(|key| assert!(self.chunks.remove(key)));
        released
            .tiles
            .iter()
            .for_each(|key| assert!(self.tiles.remove(key)));
    }

    fn draws(&self, key: [i32; 3]) -> bool {
        let column = [key[0], key[2]];
        let owner = self.coverage.owner(column);
        let near = self.chunks.contains(&key);
        assert_eq!(near, self.coverage.is_marked(key), "{key:?}");
        if owner != NOBODY {
            assert!(self.tiles.contains(&tile(owner, column)), "{key:?}");
        }
        near || owner != NOBODY
    }
}

#[test]
fn every_place_is_drawn_once_in_any_order() {
    let mut random = 11u64;
    let mut pick = |count: usize| {
        random = random.wrapping_mul(6364136223846793005).wrapping_add(1);
        (random >> 33) as usize % count
    };
    let places: Vec<_> = (-4..4)
        .flat_map(|x| (-1..=1).flat_map(move |y| (-4..4).map(move |z| [x, y, z])))
        .collect();
    let tiles: Vec<_> = [1, 2, 4]
        .into_iter()
        .flat_map(|cell| (-1..1).flat_map(move |x| (-1..1).map(move |z| [cell, x, z])))
        .collect();
    let [mut chunks_gone, mut tiles_gone] = [0, 0];
    for _ in 0..20 {
        let mut client = Client::new(3);
        let mut before = HashSet::new();
        for _ in 0..1_000 {
            let place = places[pick(places.len())];
            let tile = tiles[pick(tiles.len())];
            let event = match pick(12) {
                0..=5 => Event::Mark(place),
                6..=9 => Event::Leave(place),
                10 => Event::AddTile(tile),
                _ => Event::LeaveTile(tile),
            };
            let [chunks, tiles] = [client.chunks.len(), client.tiles.len()];
            client.step(event, CENTER, 22);
            chunks_gone += chunks.saturating_sub(client.chunks.len());
            tiles_gone += tiles.saturating_sub(client.tiles.len());
            let drawn: HashSet<_> = places.iter().filter(|key| client.draws(**key)).collect();
            assert!(before.is_subset(&drawn), "{event:?}");
            before = drawn;
        }
    }
    assert!(chunks_gone > 100 && tiles_gone > 10);
}

/// Tries every event in every state that a column of two layers and two rings can reach.
/// `Handover.tla` in `verification/tla` describes the same rules.
#[test]
fn every_state_of_a_column_keeps_its_places_drawn() {
    let places = [[0, 0, 0], [0, 1, 0]];
    let tiles = [[2, 0, 0], [4, 0, 0]];
    let events: Vec<_> = places
        .iter()
        .flat_map(|key| [Event::Mark(*key), Event::Leave(*key)])
        .chain(
            tiles
                .iter()
                .flat_map(|key| [Event::AddTile(*key), Event::LeaveTile(*key)]),
        )
        .flat_map(|event| [(event, true), (event, false)])
        .collect();
    let replay = |path: &[(Event, bool)]| {
        let mut client = Client::new(2);
        for (event, in_view) in path {
            // Only the column itself is ever in view.
            client.step(*event, [if *in_view { 0 } else { 9 }, 0], 0);
        }
        client
    };
    let state = |client: &Client| {
        let Coverage {
            leaving,
            leaving_tiles,
            tiles: ready,
            ..
        } = &client.coverage;
        let chunks = places.map(|key| (client.coverage.is_marked(key), leaving.contains(&key)));
        let tiles = tiles.map(|key| (ready.contains_key(&key), leaving_tiles.contains(&key)));
        (chunks, tiles)
    };
    let mut seen = HashSet::from([state(&replay(&[]))]);
    let mut paths = vec![Vec::new()];
    while let Some(path) = paths.pop() {
        let before = places.map(|key| replay(&path).draws(key));
        for event in &events {
            let path = [&path[..], &[*event]].concat();
            let client = replay(&path);
            for (key, before) in places.iter().zip(before) {
                assert!(client.draws(*key) || !before || !event.1, "{path:?}");
            }
            if seen.insert(state(&client)) {
                paths.push(path);
            }
        }
    }
    // Without tiles, each chunk is missing, drawn or leaving. With one or both, none has to
    // wait. A tile only waits while it is the last one and the column is not full.
    assert_eq!(seen.len(), 3 * 3 + 3 * 4 + 2 * 3);
}
#[test]
fn marks_repeat_only_beyond_the_widest_view() {
    let mut coverage = Coverage::new(128, 4);
    coverage.mark([-3, 5, 7]);
    // Four rings around 11 chunks, on both sides, with the tiles kept at their edges.
    let widest = 2 * ((11 << 4) + 32);
    for offset in [[widest, 0, 0], [0, 127, 0], [0, 0, widest]] {
        for sign in [-1, 1] {
            let key: [i32; 3] = std::array::from_fn(|i| [-3, 5, 7][i] + sign * offset[i]);
            assert!(!coverage.is_marked(key), "{key:?}");
        }
    }
}

/// A tile is left out once loaded chunks draw every place where it has a face. The places
/// above and below never need a chunk.
#[test]
fn tiles_hidden_by_loaded_chunks_are_not_drawn() {
    let mut coverage = Coverage::new(8, 1);
    // Ground in layer 0 everywhere, and a hill that reaches layer 1 in one column.
    let mut faces = [bit(0); 16];
    faces[2 * 4 + 3] |= bit(1);
    coverage.add_tile([2, 0, 0], &faces);
    for x in 0..4 {
        for z in 0..4 {
            assert!(coverage.shows(&[2, 0, 0]));
            coverage.mark([x, 0, z]);
        }
    }
    // The top of the hill is not loaded yet.
    assert!(coverage.shows(&[2, 0, 0]));
    coverage.mark([3, 1, 2]);
    assert!(!coverage.shows(&[2, 0, 0]));
    coverage.mark([0, 5, 0]);
    assert!(!coverage.shows(&[2, 0, 0]));
    coverage.leave([3, 0, 3]);
    coverage.release(CENTER, 22);
    assert!(coverage.shows(&[2, 0, 0]));
    assert!(!coverage.shows(&[2, 1, 0]));
}

/// After an edit the engine sends a tile again. Its new faces count from then on.
#[test]
fn a_tile_that_comes_again_is_hidden_by_what_covers_its_new_faces() {
    let mut coverage = Coverage::new(8, 1);
    let ground = [bit(0); 16];
    let mut tower = ground;
    tower[5] |= bit(3);
    for x in 0..4 {
        for z in 0..4 {
            coverage.mark([x, 0, z]);
        }
    }
    coverage.add_tile([2, 0, 0], &ground);
    assert!(!coverage.shows(&[2, 0, 0]));
    coverage.add_tile([2, 0, 0], &tower);
    assert!(coverage.shows(&[2, 0, 0]));
    coverage.mark([1, 3, 1]);
    assert!(!coverage.shows(&[2, 0, 0]));
    coverage.add_tile([2, 0, 0], &ground);
    coverage.leave([1, 3, 1]);
    coverage.release(CENTER, 22);
    assert!(!coverage.shows(&[2, 0, 0]));
}

/// Where a finer tile owns a column, a coarser one is not drawn, whatever is loaded. A tile
/// whose faces are not known counts as having faces everywhere.
#[test]
fn tiles_show_only_in_columns_that_they_own() {
    let mut coverage = Coverage::new(8, 2);
    coverage.add_tile([4, 0, 0], &[]);
    assert!(coverage.shows(&[4, 0, 0]));
    for x in 0..2 {
        for z in 0..2 {
            coverage.add_tile([2, x, z], &[bit(0); 16]);
        }
    }
    assert!(!coverage.shows(&[4, 0, 0]));
    assert!(coverage.shows(&[2, 1, 1]));
    for x in 4..8 {
        for z in 4..8 {
            coverage.mark([x, 0, z]);
        }
    }
    assert!(!coverage.shows(&[2, 1, 1]));
    take_tile(&mut coverage, [2, 1, 1]);
    assert!(coverage.shows(&[4, 0, 0]));
}

#[test]
fn a_single_fine_tile_never_claims_its_unready_neighbors() {
    let mut coverage = Coverage::new(128, 5);
    coverage.add_tile([2, -1, -1], &[]);
    coverage.add_tile([1, -2, -2], &[]);
    for x in -4..0 {
        for z in -4..0 {
            assert_eq!(coverage.owner([x, z]), u8::from(x >= -2 || z >= -2));
        }
    }
    coverage.leave_tile([1, -2, -2]);
    assert_eq!(coverage.release(CENTER, 22).tiles, [[1, -2, -2]]);
    assert_eq!(coverage.owner([-4, -4]), 1);
}

#[test]
fn all_six_rings_hand_the_column_back_to_the_next_ready_tile() {
    let mut coverage = Coverage::new(128, 5);
    let column = [-257, 7];
    for ring in (0..=5).rev() {
        coverage.add_tile(tile(ring, column), &[]);
        assert_eq!(coverage.owner(column), ring);
    }
    for ring in 0..=5 {
        let key = tile(ring, column);
        coverage.leave_tile(key);
        let released = coverage.release(CENTER, 352);
        if ring < 5 {
            assert_eq!(released.tiles, [key]);
            assert_eq!(coverage.owner(column), ring + 1);
        } else {
            assert!(released.is_empty());
            assert_eq!(coverage.owner(column), 5);
        }
    }
    assert_eq!(coverage.release(CENTER, 176).tiles, [tile(5, column)]);
}

#[test]
fn opposite_fifth_ring_columns_keep_distinct_owners_and_marks() {
    let mut coverage = Coverage::new(128, 5);
    coverage.add_tile(tile(5, [-256, 0]), &[]);
    coverage.mark([256, 1, 0]);
    assert_eq!(coverage.owner([-256, 0]), 5);
    assert_eq!(coverage.owner([256, 0]), NOBODY);
    assert!(!coverage.is_marked([-256, 1, 0]));
    assert!(coverage.is_marked([256, 1, 0]));
}

#[test]
fn changes_report_the_rows_to_upload_once() {
    let mut coverage = Coverage::new(3, 1);
    assert_eq!(coverage.take_changes(), from_ref(&(0..1024)));
    assert!(coverage.take_changes().is_empty());
    coverage.add_tile([2, 0, 2], &[]);
    assert_eq!(coverage.take_changes(), from_ref(&(8..12)));
    let (owners, marks) = coverage.rows(8..12);
    assert_eq!((owners.len(), marks.len()), (4 * 1024, 4 * 1024));
    assert_eq!(owners[..5], [1, 1, 1, 1, NOBODY]);
    coverage.add_tile([2, 0, 2], &[]);
    assert!(coverage.take_changes().is_empty());

    // Rows on both sides of zero lie at the two ends.
    coverage.mark([1, -1, 0]);
    coverage.mark([1, 1, -1]);
    assert_eq!(coverage.take_changes(), [0..1, 1023..1024]);
    assert_eq!(coverage.rows(0..1).1[..3], [0, 1 << 127, 0]);
    assert_eq!(coverage.rows(1023..1024).1[1], 2);
}

#[test]
fn the_frontier_is_the_nearest_gap() {
    let mut coverage = Coverage::new(3, 1);
    assert_eq!(coverage.frontier([0, 0], 22), 0.0);
    for x in -6..6 {
        for z in -6..6 {
            coverage.add_tile([2, x, z], &[]);
        }
    }
    assert_eq!(coverage.frontier([0, 0], 22), 22.0);
    take_tile(&mut coverage, [2, 2, 0]);
    assert_eq!(coverage.frontier([0, 0], 22), 8.0);
    // Fog never hides a chunk that is drawn.
    coverage.mark([8, 0, 0]);
    assert!(coverage.frontier([0, 0], 22) > 8.0);
}

#[test]
fn columns_are_unfinished_until_terrain_of_the_right_detail_draws_them() {
    let count = |undrawn, waiting, near| Unfinished {
        undrawn,
        waiting,
        near,
    };
    let columns = |coverage: &mut Coverage, x| {
        let view = View {
            center: [x, 0, 0],
            near: 2,
            detail: 2,
            ball: false,
            rings: 1,
            layers: [-1, 1],
        };
        coverage.unfinished(view, |_| false)
    };
    // Around the center, 13 columns lie within 2 chunks and 49 within 4.
    let mut coverage = Coverage::new(3, 2);
    assert_eq!(columns(&mut coverage, 0), count(49, 49, 13));
    // One missing place is enough to leave a hole.
    coverage.mark([0, -1, 0]);
    coverage.mark([0, 0, 0]);
    assert_eq!(columns(&mut coverage, 0), count(49, 49, 13));
    coverage.mark([0, 1, 0]);
    assert_eq!(columns(&mut coverage, 0), count(48, 48, 12));
    for x in -1..=0 {
        for z in -1..=0 {
            coverage.add_tile([4, x, z], &[]);
        }
    }
    assert_eq!(columns(&mut coverage, 0), count(0, 48, 12));
    for x in -2..2 {
        for z in -2..2 {
            coverage.add_tile([2, x, z], &[]);
        }
    }
    assert_eq!(columns(&mut coverage, 0), count(0, 12, 12));
    for x in -2..=2 {
        for z in -2..=2 {
            mark_column(&mut coverage, x, z);
        }
    }
    assert_eq!(columns(&mut coverage, 0), count(0, 0, 0));
    coverage.leave([0, 0, 0]);
    coverage.release([0, 0], 4);
    assert_eq!(columns(&mut coverage, 0), count(0, 1, 1));
    // Only the column at [4, 0] of this tile is near enough to matter.
    take_tile(&mut coverage, [2, 1, 0]);
    assert_eq!(columns(&mut coverage, 0), count(0, 2, 1));
    take_tile(&mut coverage, [4, 0, 0]);
    assert_eq!(columns(&mut coverage, 0), count(1, 2, 1));
    assert_eq!(columns(&mut coverage, -64), count(49, 49, 13));
}

#[test]
fn a_dropped_tile_is_drawn_until_others_draw_its_places() {
    let mut coverage = Coverage::new(3, 2);
    coverage.add_tile([2, 0, 0], &[]);
    coverage.leave_tile([2, 0, 0]);
    assert_eq!(coverage.release(CENTER, 22), Released::default());
    assert_eq!(coverage.owner([1, 1]), 1);
    // A coarser one takes over.
    coverage.add_tile([4, 0, 0], &[]);
    let released = coverage.release(CENTER, 22);
    assert_eq!(
        (released.chunks.len(), released.tiles),
        (0, vec![[2, 0, 0]])
    );
    assert_eq!(coverage.owner([1, 1]), 2);
    // So do full columns of loaded chunks, but not before the last chunk.
    coverage.leave_tile([4, 0, 0]);
    for x in 0..8 {
        for z in 0..8 {
            assert!(coverage.release(CENTER, 22).tiles.is_empty());
            mark_column(&mut coverage, x, z);
        }
    }
    assert_eq!(coverage.release(CENTER, 22).tiles, [[4, 0, 0]]);
    // Nothing waits out of view, and a tile that returns stays.
    coverage.add_tile([2, 5, 0], &[]);
    coverage.leave_tile([2, 5, 0]);
    coverage.add_tile([2, 5, 0], &[]);
    assert!(coverage.release([99, 0], 22).tiles.is_empty());
    coverage.leave_tile([2, 5, 0]);
    assert_eq!(coverage.release([99, 0], 22).tiles, [[2, 5, 0]]);
}

/// Random packets go through the real parts of the client in the order of a frame: packets,
/// then finished meshes, then the release. `Handover.tla` allows the same steps.
#[test]
fn loading_editing_and_dropping_chunks_never_uncovers_a_place() {
    use crate::meshing::MeshPipeline;
    use crate::world::{RenderDescriptor, VoxelWorld};

    let mut random = 7u64;
    let mut pick = |count: usize| {
        random = random.wrapping_mul(6364136223846793005).wrapping_add(1);
        (random >> 33) as usize % count
    };
    let mut world = VoxelWorld::default();
    let water = RenderDescriptor {
        opacity: 160,
        emissive: false,
        height: 0.875,
        liquid: 1,
        block: 0,
    };
    world.set_descriptors(HashMap::from([("2".into(), water)]), vec![2]);
    world.set_top(1);
    let places: Vec<_> = (0..4)
        .flat_map(|x| (-1..=1).flat_map(move |y| (0..4).map(move |z| [x, y, z])))
        .collect();
    let tiles = [[2, 0, 0], [4, 0, 0]];
    let mut meshing = MeshPipeline::new();
    let mut client = Client::new(3);
    let mut before = HashSet::new();
    let mut revision = 0;
    let mut frame = |client: &mut Client, world: &mut VoxelWorld, before: &mut HashSet<_>| {
        let mut finished = Vec::new();
        meshing.update(world, [0, 0, 0], |key, _, _| finished.push(key));
        for key in finished {
            client.chunks.insert(key);
            client.coverage.mark(key);
        }
        client.release(CENTER, 22);
        let drawn: HashSet<_> = places.iter().filter(|key| client.draws(**key)).collect();
        assert!(before.is_subset(&drawn));
        // What the engine has dropped is on its way out.
        for key in &client.chunks {
            let loaded = world.chunk(*key).is_some();
            assert!(
                loaded || client.coverage.leaving.contains(key),
                "{key:?} stays"
            );
        }
        *before = drawn;
        meshing.in_flight()
    };
    for _ in 0..3_000 {
        for _ in 0..pick(6) {
            let key = places[pick(places.len())];
            match pick(20) {
                0..=10 => {
                    revision += 1;
                    let [ground, sea] = [pick(3) as u16, 2];
                    let data = match pick(3) {
                        0 => ground.to_le_bytes().to_vec(),
                        1 => (0..4096u16)
                            .flat_map(|i| if i < 2048 { ground } else { 0 }.to_le_bytes())
                            .collect(),
                        _ => (0..4096u16)
                            .flat_map(|i| if i < 1024 { ground } else { sea }.to_le_bytes())
                            .collect(),
                    };
                    assert!(world.receive_packed(key, revision, data));
                }
                11..=17 => {
                    world.forget(key);
                    client.coverage.leave(key);
                }
                18 => client.apply(Event::AddTile(tiles[pick(2)])),
                _ => client.apply(Event::LeaveTile(tiles[pick(2)])),
            }
        }
        frame(&mut client, &mut world, &mut before);
    }
    // Once everything has arrived, chunks draw all places. The fine tile covers no others, so
    // it goes. The coarse one may stay for columns that have no chunks.
    for key in &places {
        revision += 1;
        world.receive_packed(*key, revision, vec![1, 0]);
    }
    for key in tiles {
        client.apply(Event::LeaveTile(key));
    }
    while frame(&mut client, &mut world, &mut before) > 0 {
        std::thread::yield_now();
    }
    assert!(places.iter().all(|key| client.chunks.contains(key)));
    assert!(client.coverage.leaving.is_empty() && !client.tiles.contains(&tiles[0]));
}

#[test]
fn a_kept_count_is_the_same_as_a_new_one() {
    let mut random = 5u64;
    let mut pick = |count: usize| {
        random = random.wrapping_mul(6364136223846793005).wrapping_add(1);
        (random >> 33) as usize % count
    };
    let view = |x, detail| View {
        center: [x, 0, 0],
        near: 1,
        detail,
        ball: false,
        rings: 2,
        layers: [-1, 1],
    };
    let mut coverage = Coverage::new(3, 2);
    let (mut center, mut detail) = (0, 1);
    let mut counts = HashSet::new();
    for step in 0..20_000 {
        if step % 200 == 0 {
            coverage = Coverage::new(3, 2);
        }
        if step % 90 == 0 {
            center = pick(5) as i32 - 2;
            detail = 1 + pick(2) as i32;
        }
        coverage.unfinished(view(center, detail), |_| false);
        let place = |v: usize| v as i32 - 5;
        let key = [place(pick(10)), pick(3) as i32 - 1, place(pick(10))];
        let cell = [1, 2, 4][pick(3)];
        let tile = [cell, pick(4) as i32 - 2, pick(4) as i32 - 2];
        match pick(20) {
            0..=9 => coverage.mark(key),
            10..=15 => coverage.leave(key),
            16 | 17 => coverage.add_tile(tile, &[]),
            18 => coverage.leave_tile(tile),
            _ => drop(coverage.release([center, 0], 4)),
        }
        let (counted, kept) = coverage.unfinished.unwrap();
        assert_eq!(kept, coverage.unfinished_rings(counted), "step {step}");
        counts.insert((kept.undrawn, kept.waiting));
    }
    assert!(counts.len() > 50, "only {} counts", counts.len());

    // A column far away takes the place of one in view.
    let mut coverage = Coverage::new(3, 2);
    let before = coverage.unfinished(view(0, 1), |_| false);
    mark_column(&mut coverage, 3 - SIDE, 0);
    let (counted, kept) = coverage.unfinished.unwrap();
    assert_eq!(kept, coverage.unfinished_rings(counted));
    assert_eq!(kept.undrawn, before.undrawn - 6);
}

#[test]
fn a_finished_ball_needs_no_chunks_above_and_below() {
    let count = |undrawn, waiting, near| Unfinished {
        undrawn,
        waiting,
        near,
    };
    let view = View {
        center: [0, 1, 0],
        near: 2,
        detail: 2,
        ball: true,
        rings: 1,
        layers: [-8, 7],
    };
    let none = |_| false;
    let mut coverage = Coverage::new(16, 2);
    assert_eq!(coverage.unfinished(view, none), count(49, 49, 13));
    let around: Vec<[i32; 3]> = (-2..=2)
        .flat_map(|x| (-2..=2).flat_map(move |y| (-2..=2).map(move |z| [x, y, z])))
        .filter(|[x, y, z]| x * x + y * y + z * z <= 4)
        .collect();
    assert_eq!(around.len(), 33);
    for [x, y, z] in &around {
        coverage.mark([*x, y + 1, *z]);
    }
    // All chunks are there, but the land above and below them is not.
    assert_eq!(coverage.unfinished(view, none), count(49, 49, 0));
    for x in -1..=0 {
        for z in -1..=0 {
            coverage.add_tile([4, x, z], &[]);
        }
    }
    // Coarse land stands in where finer land is wanted.
    assert_eq!(coverage.unfinished(view, none), count(0, 49, 0));
    for x in -2..2 {
        for z in -2..2 {
            coverage.add_tile([2, x, z], &[]);
        }
    }
    assert_eq!(coverage.unfinished(view, none), count(0, 0, 0));

    // One step up, the upper half of the ball is new: one chunk in each column.
    let mut higher = View {
        center: [0, 2, 0],
        ..view
    };
    assert_eq!(coverage.unfinished(higher, none), count(0, 13, 13));
    // Water at the upper edge waits for a chunk outside the ball, so it is not missing.
    let edge = |[x, y, z]: [i32; 3]| x * x + (y - 2) * (y - 2) + z * z <= 4 && y > 2;
    assert_eq!(coverage.unfinished(higher, edge), count(0, 4, 4));
    // No chunk exists above the world.
    higher.layers = [-8, 1];
    coverage = Coverage::new(10, 2);
    for x in -2..=2i32 {
        for z in -2..=2i32 {
            for y in [0, 1] {
                coverage.mark([x, y, z]);
            }
        }
    }
    assert_eq!(coverage.unfinished(higher, none).near, 0);
}

#[test]
fn the_whole_retained_ball_can_wait_for_replacement_terrain() {
    let mut coverage = Coverage::new(128, 4);
    for x in -18..=18 {
        for z in -18..=18 {
            for y in -18..=18 {
                if x * x + y * y + z * z <= 18 * 18 {
                    coverage.mark([x, y, z]);
                    coverage.leave([x, y, z]);
                }
            }
        }
    }
    // Include one more chunk to check that the bound strictly exceeds the ball.
    coverage.mark([19, 0, 0]);
    coverage.leave([19, 0, 0]);
    assert!(coverage.release(CENTER, 256).chunks.is_empty());
    assert_eq!(coverage.release([512, 0], 256).chunks.len(), 24_406);
}

#[test]
fn the_columns_around_a_player_hold_exactly_the_ball() {
    // `verification/kani/src/near.rs` proves the layers of one column for all numbers.
    for near in 1..=16 {
        for (center, layers) in [([0, 0, 0], [-12, 19]), ([-7, 12, 40], [5, 19])] {
            let view = View {
                center,
                near,
                detail: near,
                ball: true,
                rings: 4,
                layers,
            };
            let mut listed: Vec<[i32; 3]> = columns_around(view, near)
                .flat_map(|([x, z], distance)| {
                    loaded(true, distance, near, center[1], layers).map(move |y| [x, y, z])
                })
                .collect();
            let mut expected: Vec<[i32; 3]> = (-18..=18)
                .flat_map(|x| (-18..=18).flat_map(move |y| (-18..=18).map(move |z| [x, y, z])))
                .filter(|[x, y, z]| x * x + y * y + z * z <= near * near)
                .map(|[x, y, z]| [center[0] + x, center[1] + y, center[2] + z])
                .filter(|[_, y, _]| (layers[0]..=layers[1]).contains(y))
                .collect();
            listed.sort();
            expected.sort();
            assert_eq!(listed, expected);
        }
    }
}

/// The light does not look for the end of the loaded chunks where all of them are drawn.
#[test]
fn the_nearest_place_without_a_drawn_chunk_is_found() {
    let mut coverage = Coverage::new(128, 1);
    let center = [3, -2, 7];
    let near = 4;
    assert_eq!(coverage.drawn_around(center, near), 0.0);
    let steps = || -near..=near;
    for (x, y, z) in
        steps().flat_map(|x| steps().flat_map(move |y| steps().map(move |z| (x, y, z))))
    {
        if x * x + y * y + z * z <= near * near {
            coverage.mark([center[0] + x, center[1] + y, center[2] + z]);
        }
    }
    // Beyond the ball nothing counts as drawn.
    assert_eq!(coverage.drawn_around(center, near), 17f32.sqrt());
    assert_eq!(coverage.drawn_around(center, 2), 5f32.sqrt());
    assert_eq!(coverage.drawn_around([3, -2, 9], near), 5f32.sqrt());
    let mut drop = |x: i32, y: i32, z: i32| {
        coverage.leave([center[0] + x, center[1] + y, center[2] + z]);
        coverage.release([9_999, 0], 0);
        coverage.drawn_around(center, near)
    };
    assert_eq!(drop(-3, 1, 2), 14f32.sqrt());
    assert_eq!(drop(0, -3, 0), 3.0);
    assert_eq!(drop(1, 2, -1), 6f32.sqrt());
    assert_eq!(drop(4, 0, 0), 6f32.sqrt());
    assert_eq!(drop(0, 0, 0), 0.0);
}

/// Shadows are drawn again where this tells. A layer too few leaves an old shadow, and one too many
/// draws land for nothing whenever chunks load.
#[test]
fn a_column_names_the_layers_whose_faces_came_or_went() {
    // Faces of a ring-one tile in all of its columns: in layer 0, and in 0 and 2 of a coarser one.
    let mut coverage = Coverage::new(5, 2);
    coverage.add_tile([4, 0, 0], &[bit(0) | bit(2); 64]);
    let first = coverage.take_columns();
    assert_eq!(first.len(), 64);
    assert!(first.iter().all(|(_, layers)| *layers == bit(0) | bit(2)));

    // Air, and rock below all faces.
    coverage.mark([1, 1, 1]);
    coverage.mark([1, -2, 1]);
    assert_eq!(coverage.take_columns(), []);
    coverage.mark([1, 2, 1]);
    assert_eq!(coverage.take_columns(), [([1, 1], bit(2))]);

    // A finer tile takes over. The mark hides one face of the coarser tile already.
    coverage.add_tile([2, 0, 0], &[bit(0); 16]);
    let mut taken = coverage.take_columns();
    taken.sort_unstable();
    let expected = |column: [i32; 2]| match column {
        [1, 1] => bit(0),
        _ => bit(0) | bit(2),
    };
    let columns = (0..4).flat_map(|x| (0..4).map(move |z| [x, z]));
    let expected: Vec<_> = columns.map(|column| (column, expected(column))).collect();
    assert_eq!(taken, expected);
    // The same place again changes nothing.
    coverage.mark([1, 2, 1]);
    assert_eq!(coverage.take_columns(), []);
}
