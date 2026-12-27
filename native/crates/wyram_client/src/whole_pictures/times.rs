//! Compares how long the graphics card takes for each pass when it draws a scene in different ways.
//!
//! Other programs may use the card meanwhile. So all ways take turns within one process, forward and
//! then backward, and each frame of a way is compared with the same frame of the usual way. The usual
//! way also takes part a second time. What differs between those two is noise.
use std::collections::{BTreeMap, HashMap};
use std::hash::{Hash, RandomState};

use glam::Quat;

use super::*;
use crate::gpu::ledger::{FrameReport, INTERFACE};

/// The size of the window on the reference laptop.
const SIZE: [usize; 2] = [2240, 1260];
/// Seconds between two frames at the frame rate that we aim for.
pub(super) const STEP: f32 = 1.0 / 120.0;
/// As in the engine, a day lasts 24 minutes.
const HOURS_PER_SECOND: f32 = 1.0 / 60.0;
/// Frames before the first turn of each camera. All shadow maps are drawn by then.
const WARM: usize = 30;
const TURNS: usize = 12;
/// Frames of one turn that count. The larger shadow maps take turns too, and each comes up.
const FRAMES: usize = 8;
/// Everything but the interface, with the gaps between passes.
const ALL: &str = "All passes";
/// What the processor does to choose and record the draws of a frame. Its draw calls stand where
/// the other rows count their passes.
const PROCESSOR: &str = "Draws, processor";
/// The part of it that looks for hidden chunks.
const SEARCH: &str = "(search)";

/// How many passes of one name there were, and what they took together in milliseconds.
#[derive(Clone, Copy, Debug, Default, PartialEq)]
struct Cost {
    passes: f64,
    ms: f64,
}

/// What a frame took, by the names of its passes.
type Times = BTreeMap<String, Cost>;

/// The times of the frame that was just drawn. None if the card did not measure all of it.
fn times(report: &FrameReport) -> Option<Times> {
    let own = |result: &&_| -> bool {
        let result: &crate::gpu_timer::TimingResult = result;
        result.frame_id == report.frame_id && result.status == "ready"
    };
    let result = report.timing_results.iter().find(own)?;
    let ms = result.render_ms?;
    let mut times = Times::from([(ALL.into(), Cost { passes: 1.0, ms })]);
    for pass in &result.passes {
        if pass.name.as_str() != INTERFACE {
            let cost = times.entry(pass.name.as_str().into()).or_default();
            cost.passes += 1.0;
            cost.ms += pass.ms?;
        }
    }
    Some(times)
}

/// What a pass took on average in the frames that all ways have times of. None if there are too few.
/// A pass that a frame did not draw took no time there.
fn averages(turn: &[Vec<Option<Times>>], pass: &str) -> Option<Vec<Cost>> {
    let whole = |frame: &usize| turn.iter().all(|way| way[*frame].is_some());
    let frames: Vec<_> = (0..turn[0].len()).filter(whole).collect();
    if frames.len() * 2 < turn[0].len() {
        return None;
    }
    let average = |way: &Vec<Option<Times>>| {
        let times = frames.iter().flat_map(|frame| &way[*frame]);
        let sum = times
            .filter_map(|times| times.get(pass))
            .fold(Cost::default(), |a, b| Cost {
                passes: a.passes + b.passes,
                ms: a.ms + b.ms,
            });
        let frames = frames.len() as f64;
        Cost {
            passes: sum.passes / frames,
            ms: sum.ms / frames,
        }
    };
    Some(turn.iter().map(average).collect())
}

/// The median of some values, and between which values it lies with 95% confidence.
#[derive(Clone, Copy, Debug, PartialEq)]
struct Middle {
    low: f64,
    median: f64,
    high: f64,
}

impl Middle {
    fn of(mut values: Vec<f64>) -> Option<Self> {
        values.sort_by(f64::total_cmp);
        let count = values.len();
        // As many values may lie below the true median as heads in that many throws of a coin.
        let mut chance = 0.5_f64.powi(count as i32);
        let mut total = 0.0;
        let mut cut = None;
        for heads in 0..count {
            total += chance;
            if total * 2.0 > 0.05 {
                break;
            }
            cut = Some(heads);
            chance *= (count - heads) as f64 / (heads + 1) as f64;
        }
        let cut = cut?;
        Some(Self {
            low: values[cut],
            median: (values[(count - 1) / 2] + values[count / 2]) / 2.0,
            high: values[count - 1 - cut],
        })
    }

    /// How far from zero it may be.
    fn most(self) -> f64 {
        self.low.abs().max(self.high.abs())
    }

    /// Whether all of it is further from zero than the noise can be.
    fn exceeds(self, noise: f64) -> bool {
        self.low > noise || self.high < -noise
    }
}

/// One pass of one way next to the usual way, over all turns.
#[derive(Debug)]
struct Compared {
    pass: String,
    usual: f64,
    way: f64,
    difference: Middle,
    noise: f64,
    /// How many there are per frame in the usual way and in this one.
    passes: [f64; 2],
}

impl Compared {
    fn real(&self) -> bool {
        self.difference.exceeds(self.noise)
    }
}

/// Compares one way with the first in all passes, the slowest first. The second one is the first
/// again. None if too many frames have no times.
fn compare(turns: &[Vec<Vec<Option<Times>>>], way: usize) -> Option<Vec<Compared>> {
    let frames = turns.iter().flatten().flatten().flatten();
    let passes: std::collections::BTreeSet<_> = frames.flat_map(BTreeMap::keys).collect();
    let mut compared = Vec::new();
    for pass in passes {
        let averages: Vec<_> = turns
            .iter()
            .filter_map(|turn| averages(turn, pass))
            .collect();
        let beside =
            |way: usize| Middle::of(averages.iter().map(|a| a[way].ms - a[0].ms).collect());
        let often = |way: usize| {
            let passes: f64 = averages.iter().map(|a| a[way].passes).sum();
            passes / averages.len() as f64
        };
        let median = |way: usize| Middle::of(averages.iter().map(|a| a[way].ms).collect());
        compared.push(Compared {
            pass: pass.clone(),
            usual: median(0)?.median,
            way: median(way)?.median,
            difference: beside(way)?,
            noise: beside(1)?.most(),
            passes: [often(0), often(way)],
        });
    }
    compared.sort_by(|a, b| b.usual.max(b.way).total_cmp(&a.usual.max(a.way)));
    (!compared.is_empty()).then_some(compared)
}

/// One way with everything that it needs to draw frames in turns with the others.
struct Runner<'a> {
    stage: Stage<'a>,
    /// Where the camera was and which way it looked.
    start: [Vec3; 2],
    frame: usize,
}

impl<'a> Runner<'a> {
    fn new(scene: &'a Scene, change: fn(&mut Game)) -> Self {
        let mut stage = Stage::on(timed(), scene, change);
        let mut sky: Value = serde_json::from_slice(&scene.packets(false)[1]).unwrap();
        assert_eq!(sky["type"], "sky");
        sky["hours_per_second"] = HOURS_PER_SECOND.into();
        receive(&mut stage.game, &serde_json::to_vec(&sky).unwrap());
        let view = &stage.shot.view;
        let start = [view.position, view.direction];
        // Loading was not measured.
        stage.game.graphics.as_ref().unwrap().device.take_frame();
        Self {
            stage,
            start,
            frame: 0,
        }
    }

    /// Draws the next frame while time passes as in the game. The moving camera walks in a small
    /// circle and looks from side to side, so it stays in the smallest cave.
    fn draw(&mut self, moving: bool) -> Option<Times> {
        self.frame += 1;
        self.stage.game.sky.advance(STEP);
        if moving {
            walk(&mut self.stage.shot.view, self.start, self.frame);
        }
        self.stage.frame();
        let graphics = self.stage.game.graphics.as_ref().unwrap();
        let mut times = times(&graphics.device.take_frame().unwrap())?;
        let sample = &graphics.sample;
        let search = sample.sight_cpu_ms;
        let draws = (sample.opaque_draws + sample.distant_draws) as f64;
        let all = search + sample.render_encode_cpu_ms;
        for (name, passes, ms) in [(PROCESSOR, draws, all), (SEARCH, 1.0, search)] {
            times.insert(name.into(), Cost { passes, ms });
        }
        Some(times)
    }

    /// How many meshes of chunks and their sprays the last frame drew.
    fn chunks(&self) -> usize {
        self.stage
            .game
            .graphics
            .as_ref()
            .unwrap()
            .sample
            .opaque_draws
    }
}

pub(super) fn walk(view: &mut camera::View, [position, direction]: [Vec3; 2], frame: usize) {
    // One block around the middle, at 5 blocks per second.
    let angle = frame as f32 * STEP * 5.0;
    let aside = Vec3::new(angle.sin(), 0.0, angle.cos() - 1.0);
    let turn = Quat::from_rotation_y(angle.sin() * 20_f32.to_radians());
    view.position = position + aside;
    view.direction = turn * direction;
}

/// The renderer in the size of the window, on a device that takes times.
fn timed() -> Graphics {
    let graphics = crate::view_sheets::graphics_with(SIZE, wgpu::Features::TIMESTAMP_QUERY);
    graphics.expect("a graphics card that takes times")
}

/// Without their order from near to far, chunks and distant tiles enter the shadow maps in the order
/// of a hash map, which is another one in each game. It can make these passes a tenth faster or
/// slower, whatever the way. So all games get the same order.
fn draw_in_the_same_order(runners: &mut [Runner]) {
    let order = RandomState::new();
    for runner in runners {
        let graphics = runner.stage.game.graphics.as_mut().unwrap();
        reorder(&mut graphics.meshes, &order);
        graphics.distant.as_mut().unwrap().reorder(&order);
    }
}

/// Two maps with the same keys and the same order go through them in the same way.
pub fn reorder<K: Copy + Ord + Hash, V>(map: &mut HashMap<K, V>, order: &RandomState) {
    let mut entries: Vec<_> = std::mem::take(map).into_iter().collect();
    entries.sort_by_key(|(key, _)| *key);
    *map = HashMap::with_capacity_and_hasher(entries.len(), order.clone());
    map.extend(entries);
}

/// The first frame of a turn follows the work of another way, so it does not count.
fn turn(runner: &mut Runner, moving: bool) -> Vec<Option<Times>> {
    runner.draw(moving);
    (0..FRAMES).map(|_| runner.draw(moving)).collect()
}

fn measure(runners: &mut [Runner], moving: bool) -> Vec<Vec<Vec<Option<Times>>>> {
    for runner in runners.iter_mut() {
        (0..WARM).for_each(|_| drop(runner.draw(moving)));
    }
    let measured = |round: usize| {
        let mut times: Vec<_> = if round.is_multiple_of(2) {
            runners.iter_mut().map(|one| turn(one, moving)).collect()
        } else {
            let backward = runners.iter_mut().rev();
            backward.map(|one| turn(one, moving)).collect()
        };
        if !round.is_multiple_of(2) {
            times.reverse();
        }
        times
    };
    (0..TURNS).map(measured).collect()
}

#[test]
#[ignore = "needs a graphics adapter; run scripts/compare-pictures.ps1 -Time"]
fn how_long_each_way_takes() {
    let scenes = chosen("WYRAM_PICTURE_SCENES", Scene::all(), |scene| &scene.name);
    let mut ways = chosen_ways();
    let usual = ways[0];
    ways.retain(|way| way.name != usual.name);
    ways.splice(0..0, [usual, usual]);
    for scene in &scenes {
        let runners = ways.iter().map(|way| Runner::new(scene, way.change));
        let mut runners: Vec<_> = runners.collect();
        draw_in_the_same_order(&mut runners);
        for (moving, camera) in [(false, "still"), (true, "moving")] {
            let start = Instant::now();
            let turns = measure(&mut runners, moving);
            let missing = turns.iter().flatten().flatten().filter(|t| t.is_none());
            println!(
                "\n{}, {camera} camera: {} of {} frames have no times, {:.1} s",
                scene.name,
                missing.count(),
                TURNS * FRAMES * ways.len(),
                start.elapsed().as_secs_f32()
            );
            for (runner, way) in runners.iter().zip(&ways).skip(1) {
                println!("  {} draws {} chunks", way.name, runner.chunks());
            }
            // Without another way, the usual one is only compared with itself.
            for (at, way) in ways.iter().enumerate().skip(ways.len().min(3) - 1) {
                print(&turns, at, [usual.name, way.name]);
            }
        }
    }
}

fn print(turns: &[Vec<Vec<Option<Times>>>], way: usize, [usual, name]: [&str; 2]) {
    let Some(compared) = compare(turns, way) else {
        println!("  {name}: too few frames have times");
        return;
    };
    println!(
        "  {:<18}{usual:>12}{name:>12}  difference   noise  passes per frame",
        "ms"
    );
    for one in compared {
        println!(
            "  {:<18}{:>12.3}{:>12.3}{:>+12.3}{:>8.3}{:>10.2}{:>8.2}{}",
            one.pass,
            one.usual,
            one.way,
            one.difference.median,
            one.noise,
            one.passes[0],
            one.passes[1],
            if one.real() { "  real" } else { "" }
        );
    }
}

#[test]
fn a_median_is_only_known_from_enough_values() {
    let values = |count: usize| (0..count).map(|v| v as f64).collect::<Vec<_>>();
    assert_eq!(Middle::of(values(0)), None);
    assert_eq!(Middle::of(values(5)), None);
    let [low, median, high] = [0.0, 2.5, 5.0];
    assert_eq!(Middle::of(values(6)), Some(Middle { low, median, high }));
    let [low, median, high] = [2.0, 5.5, 9.0];
    assert_eq!(Middle::of(values(12)), Some(Middle { low, median, high }));
}

/// A frame with one pass.
fn took(pass: &str, ms: f64) -> Option<Times> {
    Some(Times::from([(pass.into(), Cost { passes: 1.0, ms })]))
}

/// Turns of three ways in which a pass takes some times in all frames.
fn turns(pass: impl Fn(usize, usize) -> f64) -> Vec<Vec<Vec<Option<Times>>>> {
    let frame = |turn, way| took("World", pass(turn, way));
    let ways = |turn| (0..3).map(|way| vec![frame(turn, way); FRAMES]).collect();
    (0..TURNS).map(ways).collect()
}

#[test]
fn only_a_difference_beyond_the_noise_is_real() {
    // Everything gets slower, and the second draw of the usual way strays by up to 0.2 ms.
    let stray = |turn: usize| [0.2, -0.2, 0.1][turn % 3];
    let with = |more: f64| {
        turns(move |turn, way| 5.0 + turn as f64 + [0.0, stray(turn), more + stray(turn)][way])
    };
    for (more, real) in [(0.0, false), (0.3, false), (0.5, true), (-0.5, true)] {
        let found = &compare(&with(more), 2).unwrap()[0];
        assert_eq!(found.real(), real, "{more}: {found:?}");
    }
}

#[test]
fn a_frame_without_times_counts_for_no_way() {
    let mut turns = turns(|_, way| [4.0, 4.0, 6.0][way]);
    for turn in &mut turns {
        // A slow frame whose partner is missing would be compared with others.
        turn[0][3] = None;
        turn[2][3] = took("World", 100.0);
    }
    let found = &compare(&turns, 2).unwrap()[0];
    assert_eq!((found.usual, found.way), (4.0, 6.0));
    turns.iter_mut().for_each(|turn| turn[1].fill(None));
    assert!(compare(&turns, 2).is_none());
}

#[test]
fn a_pass_that_rests_in_a_frame_takes_no_time_there() {
    let mut turn: Vec<_> = turns(|_, _| 2.0).remove(0);
    turn[2][0] = took("Shadow", 8.0);
    let found = averages(&turn, "Shadow").unwrap();
    assert_eq!([found[0], found[1]], [Cost::default(); 2]);
    let part = 1.0 / FRAMES as f64;
    let rare = Cost {
        passes: part,
        ms: 8.0 * part,
    };
    assert_eq!(found[2], rare);
}
