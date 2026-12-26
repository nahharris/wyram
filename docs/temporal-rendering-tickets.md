# Temporal rendering tickets

Published under [#311](https://github.com/nahharris/wyram/issues/311) from the [spec](temporal-rendering-spec.md).
Start after [the view work](https://github.com/nahharris/wyram/issues/271).
Reconcile [settings](https://github.com/nahharris/wyram/issues/302) first.
Drop satisfied slices and redirect dependencies to the delivered behavior.
Only direct blockers are listed. Each slice includes its own regression tests
and the spec's evidence requirements for the behavior it changes.

## [#312](https://github.com/nahharris/wyram/issues/312) · 01 · Preserve the native image at independent render sizes

Blocked by #271.

- [ ] Capture the same scene at native and a smaller fixed internal size through the existing development picture workflow. Show actual dimensions and keep HUD and menu pixels at display size.
- [ ] Test odd dimensions, resize and return to native. Match the original native image and frame costs within measured run variation. Keep test controls out of release builds.

## [#313](https://github.com/nahharris/wyram/issues/313) · 02 · Apply and customize graphics presets

Blocked by #271.

- [ ] Apply Low, Medium, Wyram, High and Ultra to available settings. Document the measured choices, retaining the approved view and volumetric fog on Wyram.
- [ ] Change one value, see Custom, restart, then reset. Preserve unrelated settings and legacy view choices across two load/save cycles. No hardware selection or automatic downgrade.

## [#314](https://github.com/nahharris/wyram/issues/314) · 03 · Mix atmosphere, shadows and distance safely

Blocked by 02.

- [ ] Set Ultra distance, Low shadows and volumetric fog off together. Restore the preset in one action. Reuse controls already delivered by #302.
- [ ] Compare a storm, cave and dense crown at both extremes. Preserve obscuration, contacts and recognizable collectibles. Submit any visible compromise for review.

## [#315](https://github.com/nahharris/wyram/issues/315) · 04 · Select native TAA and return to the original image

Blocked by 01.

- [ ] Offer opt-in TAA and native off at display size. Restore the choice on restart. Show the active mode and explain unavailable support. Compare stationary and panning views of textured terrain.
- [ ] Switch modes, resize, teleport and change worlds without carrying an old frame across the transition. Verify no temporal work or retained history after off drains.

## [#316](https://github.com/nahharris/wyram/issues/316) · 05 · Keep edited and streaming terrain current

Blocked by 04.

- [ ] Capture placement, removal, rapid repeated edits, newly revealed terrain and near/far replacement during motion. No old silhouette survives on revealed pixels.
- [ ] Repeat after save/reopen and compare detailed foliage against native. Record how invalid history is rejected.

## [#317](https://github.com/nahharris/wyram/issues/317) · 06 · Keep moving characters and held tools clear

Blocked by 04.

- [ ] Compare independent character movement, tool swings and camera turns against native footage. Check newly uncovered backgrounds and first-person edges for trails.
- [ ] Repeat with different camera fields of view and confirm the interface stays sharp.

## [#318](https://github.com/nahharris/wyram/issues/318) · 07 · Preserve water and weather in motion

Blocked by 04.

- [ ] Compare shoreline motion, transparent surfaces, cloud drift, rain and fog transitions against native in stills and footage.
- [ ] Verify silhouettes, cloud detail and atmospheric visibility survive history rejection. Check entry to and exit from dark areas.

## [#319](https://github.com/nahharris/wyram/issues/319) · 08 · Play with FSR across vendors

Blocked by 04.

- [ ] Select FSR quality, display actual sizes, resize, restart and return to native. Exercise the RTX 4050 and Intel Arc, recording detected support.
- [ ] Verify packaged startup without the provider, visible fallback and saved preference recovery. Record redistribution requirements and image, timing and memory comparisons.

## [#320](https://github.com/nahharris/wyram/issues/320) · 09 · Play with DLSS Super Resolution

Blocked by 04.

- [ ] Choose supported DLSS quality levels on the RTX 4050, verify actual output, resize, restart and return to native.
- [ ] Exercise Intel Arc and a package missing the runtime. Show fallback, recover the saved request and verify release notices, image, timing and memory evidence.

## [#321](https://github.com/nahharris/wyram/issues/321) · 10 · Select DLAA at native resolution

Blocked by 09.

- [ ] Switch between DLSS, DLAA and off without stale history or double filtering. Verify DLAA input equals display size.
- [ ] Explain unavailable controls and test saved DLAA on a device without support.

## [#322](https://github.com/nahharris/wyram/issues/322) · 11 · Opt into bounded dynamic resolution

Blocked by 08.

- [ ] Exercise the first compatible upscaler with an explicit FPS target and minimum scale. Show actual size during load, recovery and an unreachable target.
- [ ] Test impossible ranges, alternating timings, resize, restart and incompatible modes. Preserve every other choice. If DLSS lands first and supports varying scale, use 09 instead of 08 as the sole provider prerequisite.

## [#323](https://github.com/nahharris/wyram/issues/323) · 12 · Review the native TAA default

Blocked by 02, 05, 06, 07.

- [ ] Present matched stills and moving footage for owner review, including pixel detail, storms, foliage, edits and tools. Report frame times and memory on the laptop.
- [ ] Record the verdict. Only on approval change fresh Wyram defaults and explicit reset to TAA. Preserve existing saved choices. Keep the native default and unresolved findings on rejection.

## [#324](https://github.com/nahharris/wyram/issues/324) · 13 · Verify combined choices in the packaged game

Blocked by 03, 08, 10, 11, 12.

- [ ] Exercise supported dynamic ranges across providers, mixed preset overrides, repeated switching, missing runtimes and recovery. Capture the full motion suite with each mode, including vendor modes after 05–07.
- [ ] Compare release off costs and memory after switching, verify the browser still plays, and record Windows and hosted verification evidence. Leave unapproved visible compromises open.
