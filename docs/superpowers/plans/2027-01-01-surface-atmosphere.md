# Surface atmosphere · Implementation and field notes

1 January 2027 · [#411](https://github.com/nahharris/wyram/issues/411) · [Specification](../specs/2027-01-01-surface-atmosphere.md) · [Atlas plates II.14–20](../../atlas/surface/atmosphere.md#snow-on-the-dark-ledge) · [Product revision c4f96f56](https://github.com/nahharris/wyram/tree/c4f96f5694201a94b81a46358c06cf3e4ab69dc4)

## What travels

A weather sample is a function of the seed, immutable terrain, world seconds and position. Local obstacles modify exposure. The clock and saved blocks survive a restart. A front has no saved moving parts. A regional query can skip a day or a thousand days for the same work. Selecting a weather control fixes the atmospheric source. The vertical profile still decides what reaches a surface.

| Obligation before implementation | Counterexample or risk | Decision and check |
| --- | --- | --- |
| Two distant places can experience one crossing at different times | The old sky test returned rain 0.5979714512825012 at X 0 and 2400 at the same instant | Advect the clock in each direction. Test both locations, reversed order, skipped time and a reopened clock in `sky_test.exs`. |
| Bound atmospheric work independently of elapsed time and distance to water | Following a current to the sea or recursively growing a new cell can escape a fixed budget | Use nine terrain taps per site, bounded concurrent birth windows and a world-aligned grid. A grid query leaves the region count unchanged. |
| Water is counted once | Adding interception to all the liquid and snow double counts a roof | Resolve the first receiving block and record its water equivalent. Check evaporation, the nine phases and the ten-unit example in `atmosphere_test.exs`. |
| Only active exposure can change terrain | A saved collector can fill under a new roof, or a missed tick can be replayed after sleep | Sample 16 columns per connected tick. Check owner revisions before applying a chunk batch. Test a stale read, a pair of collectors, an excavation and two puddles across a boundary, then restart the game. |
| Earlier deposits depend on their own age | Using today's salt flat to infer former drought rewrites the past | Reconstruct five earlier plate locations and a present site. The age IV lens and the historical query share a moisture calculation. Move the current coastline and compare all five old records in `worldgen_groves.rs`. |

## Crossing the divide

[Packaged survey](../../../scripts/survey-atmosphere.exs) · Windows · Balanced seed 2026 · Z −96. The underlying travelling band passes the three stations at seconds 2804, 3020 and 3172. It travels at six blocks per second. Once local relief and island delay are included, the same warm front produces the following observations. A warm front can still bring snow here.

| X | Ground | First eastbound gust above 0.93 | First fall after gust | Warning |
| ---: | ---: | ---: | --- | ---: |
| −9074 | 526 | 2844 | Snow at 2871 | 27 s |
| −7776 | 456 | 3052 | Snow at 3200 | 148 s |
| −6864 | 70 | 3176 | Dry through 3280 | — |

This is a clock survey of changing weather. The photographs use a separate controlled visit. The dry stop is one observation window. A reversal can still wet that side.

## First contact

`Weathering.contacts/0` exposes the last accepted batch for the next chapter. Each reading gives the receiving block, position, interval in world seconds, profile, thermal conditions, strike and water account. Values use the same relative water equivalent per sampled interval. The aggregate fall splits into airborne loss and delivered liquid or frozen water. Contact separates rain, snow and freezing contact. Captured fog and dew contribute independently. A geographic sample can partition interception at an island. An actual roof or canopy reading reports the received portion in `retained` as a subset of delivery. Never sum that subset again. A reading supersedes the preceding tick. No query replays a missed interval.

A region reads only resident chunks and rejects stale columns. Downward search covers 32 blocks below the generated top and stops at unknown terrain. Each altered chunk gets one comparison batch, revision and publication. In the survey the lower collector at (−7800, 520, −96) stays empty while the exposed one two blocks higher fills. After a restart both keep their contents through a 24-hour skip. A thawing layer needs a later warm visit to clear. Placed layers have permanent handles.

## Cost

Windows performance client, GeForce RTX 4050 Laptop GPU, Vulkan, 2240 × 1260, VSync, near distance 6 and two rings. Each sample uses the 360 frames from capture frame minus 420 through minus 61. GPU times use the issuing frame ID. Four visits share one camera. The sky control and running clock varied. VSync caps the observations. These figures describe the whole frame on one machine.

| Frame | Condition | Median frame | 95th percentile | Median GPU render |
| ---: | --- | ---: | ---: | ---: |
| 1820 | Clear | 8.33 ms | 8.37 ms | 4.26 ms |
| 3441 | Snow | 8.33 ms | 8.37 ms | 4.11 ms |
| 5091 | Fog | 8.33 ms | 8.38 ms | 4.43 ms |
| 7020 | Clearing | 8.33 ms | 8.39 ms | 4.75 ms |

The grid has 8 × 8 sites at 96-block intervals. Each packet uses 576 terrain columns plus nine at the eye, roughly once a second. A headless Windows run took 2.36–2.67 ms per grid across the three stops, X 999999 and a clock advanced by 86,400,000 seconds, using the median of 21 queries at each site. Survey packets were under 4.3 KiB. The packaged smoke test checks 64 sites, an 8 KiB packet ceiling and no added region owners. An exploratory 36-tick sample with a partially resident pass took 26 ms for the median active sweep on its own worker. Budget the grid and active sweep separately.

## Verification

**Updated.** A historical divide must never create water. A flat or descending path preserves all supply. A rise with a positive supply must lose moisture while leaving at least half rounded down. The Kani harness [rain_shadow_retains_moisture_without_creating_it](../../../verification/kani/geology.rs) calls [across_divide](../../../native/crates/wyram_core/src/worldgen/geology.rs) with arbitrary signed 16-bit ridge and basin heights and integer supplies 0 through 1000. The height difference is widened before subtraction. Saturating the rise at 500 enforces the half-supply floor.

- [Hosted mutation bdebdee7](https://github.com/nahharris/wyram/actions/runs/53155195106/job/164603182896) changed the numerator from `1000 - rise` to `1000 + rise`. Both the noncreation and strict uphill loss assertions failed.
- [Hosted restoration 1983e2fb](https://github.com/nahharris/wyram/actions/runs/53155195236/job/164603175550) passed. The production regression checks five explicit heights. The shoreline test also finds a wetter earlier habitat in drier modern country.
- The [PR verification job](https://github.com/nahharris/wyram/pull/418/checks) tracks the complete revision separately. Earlier sky harnesses cover the reference layers and weather attenuation. The new proof covers the integer transfer alone. It excludes the historical reconstruction, current weather, graphics, gameplay, timing and end-to-end conservation.

## Standards

The review identified per-column publication and missing evidence for the production function. The owner now checks revisions and publishes one update per changed chunk. The regression, hosted runs and coverage row record the proof boundary. Review also flagged a duplicate atmospheric profile, positional age fields and ambiguous upwind samples. A single ground-anchored profile, a named climate record and distance-labelled fetch points address those concerns.

## Spec

The review found seam-sensitive heat and puddles, false shelter in excavations, incorrect receiver temperature and location, rain above the deck and observer-dependent cloud motion. The implementation now batches neighbours across owners, evaluates the fall at the actual top, clips the curtain and anchors cloud travel to world time. The remaining findings concerned wind cues and shelter, terrain delays and leading gusts, immediate thaw, and historical independence. The implementation adds local shelter, spray movement, delayed fronts, a separate thawing layer and a shifted-coast test.

The survey covers one flight and one graphics configuration. Thunder playback uses a Windows worker. Direction and muffling still need listening tests. Wind and lift are available to future movement and machinery systems. Regional banks, material heat and rain shadows are sampled approximations. Full water storage, runoff and persistent glaze belong to [#412](https://github.com/nahharris/wyram/issues/412). The ancient climate records supply evidence for the later ecology and lineage chapters.

The review found five standards concerns, led by repeated publication, and nine specification concerns, led by first contact on edited terrain.
