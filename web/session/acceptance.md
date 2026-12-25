# One world per page

Use the static game URL in a clean desktop browser profile and the packaged
Windows game from the same source revision. Start both at seed 2026 with the
official plugin. Record the revision, browser, GPU, view distance and starting
coordinates. Use keyboard and mouse throughout.

## Leave a bridge and come back

1. In tab A, find open air across a region boundary (X divisible by 64).
   Record the coordinates. Use E to change a hotbar slot and right click to
   build a broad stone bridge across the boundary. Give it a tall, wide pier
   on one side so the silhouette is clear even in coarse terrain. Walk over
   it and take a picture.
2. Use V to fly horizontally well beyond the horizon into untouched terrain.
   Stay away for at least 70 seconds of active play after travel and liquid
   flow have settled. This allows two 30-second idle checks. Keep the page
   foregrounded. Return with the pier in view and stop outside the near view
   distance plus its two-chunk margin, within the first visible distant ring.
   Check that the pier is visible before the near chunks appear.
3. Land on the bridge and cross it. Left click to cut a hole through the
   span. Check that you can fall through. Repeat the trip and check that the
   hole remains open and the rest of the bridge still holds you.

## Carry water across the same boundary

Follow the sealed channel in `scripts/test-liquids.exs`. Use a clear elevation
and move the whole channel by a multiple of 64 along X if necessary.

1. Build a stone floor at Y=79 from X=60 through 67 and Z=499 through 501.
   Raise the perimeter through Y=83. Keep the six interior columns empty.
   Place water at (63, 83, 500). Watch it fall and cross X=64 on the floor.
2. Leave as it flows. Repeat the trip above, come back and check both sides.
   Remove the source, leave immediately and return again. The six columns
   should drain, including the side across the boundary. Compare the result
   with the same actions on Windows.

## Check isolation and reset

1. Open the same URL in tab B in the same profile. Expect the initial spawn
   and hotbar. At the recorded coordinates check for untouched terrain. Build
   a different marker there. Switch back to A and check for the bridge, its
   hole and the empty channel, with no marker from B.
2. Reload A. Check the spawn, hotbar and terrain again. B must still have
   its own marker. Close B and open the game again. Expect a fresh world.
   Check for any restore, import or extra plugin option and fail if present.
   Inspect site storage and network traffic for resumable world data. Cached
   versioned game assets are expected.
3. On Windows, quit and reopen the edited world. Check that the bridge, hole
   and channel are still there. Confirm the package contains no browser
   runtime and that an existing world with another plugin still opens.

On a separate run, travel through successive stretches of untouched terrain
with the same view distance and idle intervals. Record peak and settled memory
for each leg. Investigate growth with the number of regions visited. A Wasm
heap can retain capacity after freeing objects, so check whether subsequent
trips reuse it. Capture the browser and Windows outcomes separately.
