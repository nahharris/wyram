# Temporal rendering and player-controlled graphics

## Problem Statement

At high display resolutions, a player who wants smoother motion may have to
give up distant scenery or atmosphere. Lowering the resolution of the entire
window also softens text. Temporal processing can recover detail across frames,
but old pixels can linger where a block was removed or smear a moving tool.
Players need to control those tradeoffs and always be able to recover the
original image.

## Solution

Keep Wyram's authored look as the starting point on every machine. Let players
change how the world image is drawn independently of the interface, choose a
graphics preset or combine individual options, and see what is actually running.
Keep the original native image available throughout.

## User Stories

1. As a new player, I want the Wyram preset on any GPU so I see the intended atmosphere.
2. As a returning player, I want my saved view and graphics choices preserved so an update does not undo my tuning.
3. As a laptop player, I want Low and Medium so I can trade detail for smoother motion myself.
4. As a player with spare GPU capacity, I want High and Ultra so I can increase detail without tuning every effect.
5. As a player, I want to customize any preset so I can keep distant terrain while reducing shadow cost.
6. As a player, I want the original native image with temporal effects off so I can avoid temporal softness.
7. As a player, I want native TAA so I can reduce shimmer without lowering the internal resolution.
8. As a player on a supported GPU, I want FSR so I can reduce rendering cost across vendors.
9. As an RTX player, I want DLSS quality choices so I can balance motion clarity and cost.
10. As an RTX player, I want DLAA so I can use NVIDIA anti-aliasing at native resolution.
11. As a player, I want the actual internal and display sizes shown so I can tell how much reconstruction is happening.
12. As a player, I want sharp menus and text even at the lowest supported internal scale.
13. As a player changing GPUs, I want an explanation of fallback so I can recover my preferred setting.
14. As a player, I want to choose a minimum scale and target FPS so I control how far dynamic resolution can go.
15. As a builder, I want edits to appear immediately so I can trust the blocks I see.
16. As an explorer, I want stable foliage, water and distant terrain in motion so I can read the landscape.
17. As a player, I want weather and darkness to limit visibility consistently so reducing effects gives no unfair advantage.
18. As a browser player, I want to keep playing without desktop GPU dependencies.

## Implementation Decisions

### Settings and presets

Follow #271. Recheck #289, #294 and #302 at implementation time. Adopt the
accepted view defaults and measured effect costs. Reuse existing categories,
migration and controls. Add missing graphics controls in the existing settings
experience. Leave unrelated categories to #302. Credit equivalent completed work
against these requirements before opening implementation branches.

- First launch and explicit graphics reset select Wyram with volumetric fog.
  Restore saved choices on subsequent launches. No hardware recommendations,
  startup benchmark, automatic downgrade or silent change on a slow frame.
- Low prioritizes playability, Medium balances detail and cost, Wyram preserves
  the authored look, High increases detail and Ultra uses the highest available
  detail. Record the actual values and comparative captures for each after
  the view measurements. Never force a vendor mode or dynamic scaling.
- Applying a preset sets its graphics values together. A changed preset value
  selects Custom and leaves unrelated values alone. Display, controls and
  interface preferences survive preset changes. Preserve valid older choices
  through load, save and reopen, including custom view distances.
- Allow every technically valid combination. Explain restrictions next to the
  affected option. For example, Ultra distance, Low shadows, volumetrics off
  and DLSS Performance can coexist on supporting hardware.
- A cheaper atmosphere must still conceal distant terrain during a storm.
  Preserve underground darkness, recognizable solid foliage and collectibles,
  traversal, hooking and harvest at every quality.

### Image and capability contract

Choose one reconstruction mode at a time. Do not stack a second temporal filter.

| Mode | Internal image | Availability |
| --- | --- | --- |
| Native, AA off | Display size, original renderer | Always |
| TAA | Display size | Native client with temporal support |
| FSR | Supported quality sizes | Compatible adapters across vendors |
| DLSS Super Resolution | Supported quality sizes | Compatible NVIDIA adapters |
| DLAA | Display size | Compatible NVIDIA adapters |

Use the active device, backend and runtime capabilities to populate valid
quality choices. Show requested and active mode, any fallback reason and actual
internal and display sizes. Missing libraries, unsupported modes or failed
initialization must leave a playable native image. Preserve the saved request
unless the player changes it. Never require a vendor library to start.

Keep temporal work in native presentation. Reconstruct the scene once using
consistent color, exposure, depth, motion, jitter and history. Keep the HUD
and menus at display resolution. Handle independent character and tool motion,
water, particles and transparency. Invalidate incompatible history on camera
cuts, world changes, mode switches and incompatible resizes. Reject stale
samples on edits, disocclusion and terrain detail changes. Preserve the
original off path without temporal passes, history allocations, jitter or
per-frame motion work. Retire old resources safely after in-flight frames.

Dynamic resolution is off by default. Offer it only where the active provider
supports varying scale. The player sets a positive target FPS and a minimum
within the supported range. Only use valid sizes at or above that floor and
within the chosen quality ceiling. Explain an impossible range. Under sustained
GPU load reduce scale toward the floor, hold there if the target is unreachable
and recover toward the ceiling with sustained headroom. Avoid oscillation at
the target. Never adjust the display, preset, view distance or effects. Native
modes remain native. Preserve preferences while a control is inactive.

## Testing Decisions

Test the player-visible result at two boundaries. Prefer existing settings
round trips, whole-picture comparisons, GPU transparency tests and matched
benchmark runs. Extend capture to repeatable sequences where stills miss motion.

1. **Settings through restart.** Exercise presets, a single override, migration
   twice, repair of invalid values, unavailable providers and recovery. Check
   the active image and explanation as well as persistence. Replay slow, fast
   and alternating frame sequences to check bounds and unchanged preferences.
2. **Presented frames through real play.** Compare the same fresh world, path,
   weather, lighting, view and output size with native off. Include odd sizes,
   resize, mode changes, save/reopen, teleports, chunk arrivals, block placement
   and removal, hands, moving characters, foliage, clouds, rain, fog and water.
   Inspect HUD sharpness, ghost trails, disocclusion, shimmer and pixel detail.
   Confirm storm and cave visibility and unchanged interactions on Low and Ultra.

Use hosted proof checks for discrete obligations such as legal mode selection,
scale bounds and stale history rejection. For each implementation slice state
the obligation first, seek a failing mutation and record bounds and gaps.
Models cannot establish image quality, driver compatibility or frame time.

Compare frame-time distributions and GPU memory at matched settings, including
off before and after enabling a provider. Check release packaging with and
without optional runtimes and smoke-test the browser. Use the RTX 4050 at
1080p and 1800p and Intel Arc for fallback and cross-vendor coverage. The
RTX 4070 at 1440p is optional. Record actual adapters and unsupported cases.

Supply side-by-side stills and moving footage for owner review before accepting
visible compromises. Native TAA becomes the Wyram default only on explicit
visual approval. Until then keep the original default. A rejected comparison
leaves that default unchanged and the findings open.

## Out of Scope

Ray tracing, ray reconstruction, frame generation, browser temporal rendering,
an automatic optimizer, a guaranteed FPS, replacing the whole settings system,
and unrelated gameplay or simulation changes.

## Further Notes

The backend, SDK versions and precise preset values depend on the state of the
renderer when work starts. Verify compatibility, redistribution requirements
and packaged fallback before shipping either vendor integration.
