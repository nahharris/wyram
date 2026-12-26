# Temporal rendering and graphics presets

Design decisions for the first advanced rendering milestone. The settings and
view-distance work may land first. At implementation time, check the outcomes of
[the view work](https://github.com/nahharris/wyram/issues/271),
[the default view decision](https://github.com/nahharris/wyram/issues/289) and
[the settings revamp](https://github.com/nahharris/wyram/issues/302).
Reuse the categories, controls and defaults already in place. Add only missing
controls needed for this milestone. Preserve existing players' saved choices
through migration.

## What a player sees

The [preset decision](adr/0014-players-choose-graphics-tradeoffs.md) applies on
every machine. Low favors playability, Medium balances cost and detail, Wyram
preserves the intended atmosphere, High adds detail and Ultra offers the highest
available quality. Changing a preset setting selects Custom. For example, a
player can keep Ultra terrain distance, Low shadows and volumetric fog off while
using DLSS Performance on a compatible GPU.

The Wyram preset renders at native resolution with volumetric fog. Native TAA
becomes its default anti-aliasing only after visual approval. Until then, keep
the existing native image as the default and reference.

| Player choice | Result |
| --- | --- |
| Native, anti-aliasing off | Original rendering without temporal processing |
| Native TAA | Temporal anti-aliasing at display resolution |
| DLAA | NVIDIA anti-aliasing at display resolution |
| FSR or DLSS Super Resolution | Reconstruct the display image from a lower internal resolution using a supported quality mode |

Keep vendor modes opt-in. Explain unavailable choices and incompatible
combinations in place. If a saved mode becomes unavailable, keep the game
playable with native rendering and show which mode is active and why.
Keep the interface at display resolution throughout.

Dynamic resolution starts off. When enabled with a compatible mode, it can
adjust only internal resolution between the player's minimum scale and the
mode's upper limit. The player chooses the target FPS. If the target remains
out of reach at the minimum, hold that floor. Never change the preset, terrain
distance, effects or display resolution to compensate.

## Rendering boundaries

Keep the work in native presentation. Share scene color, depth, motion,
camera jitter, exposure and history management across temporal modes. Account
for moving objects and transparent surfaces. Reject stale history when the
camera jumps, blocks change, terrain detail switches or the rendering mode
changes. Preserve the native path without temporal passes, history allocations
or mandatory vendor libraries when temporal processing is off.

Keep gameplay identical across modes, including
[foliage contact](adr/0012-foliage-keeps-its-contact-at-every-quality.md) and
weather visibility. Preserve the browser's existing rendering path. Ray
tracing and frame generation belong to later milestones.

## Visual approval

Compare the same world, camera path, weather and lighting side by side against
the native reference. Include stills and moving footage. Check fine pixel
patterns and foliage for blur or shimmer, distant terrain for trails during
detail changes, and water, rain and volumetric fog for smearing. Place and
break blocks while moving so old silhouettes are easy to spot. Check that
the HUD stays sharp as render scale changes.

Present visible artistic compromises to the game owner for approval before
acceptance. A performance improvement alone cannot approve a visual change.

Use the RTX 4050 laptop at 1080p and 1800p for initial comparisons and its
Intel Arc adapter for cross-vendor fallback. The RTX 4070 desktop at 1440p
is available for additional validation if needed. Record frame times and
memory use separately from visual judgments. These are development checks,
not an in-game benchmark or a promised frame rate.
