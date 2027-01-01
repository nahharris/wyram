[Atlas](../README.md) / [II. Atmosphere and climate](atmosphere.md) / The High Ranges

# Above the pass

*1 January 2027 · Field photographs and a study for [#411](https://github.com/nahharris/wyram/issues/411)*

Three landmarks make this a useful lookout. Find the green ridge at the lower left, the snow on the right and the dark underside of the island above it. Watch which one disappears first.

## Four visits from the same height

| II.7 · Clear morning | II.8 · Fog |
| --- | --- |
| [![A green ridge and a snow face beneath the dark underside of an island.](plates/pass-clear.png)](plates/pass-clear.png) | [![A pale veil leaves only a trace of the green ridge.](plates/pass-fog.png)](plates/pass-fog.png) |
| The snow catches light down to individual ledges. | The ridge almost vanishes. The island and cliff both lose contrast. |
| **II.9 · Storm** | **II.10 · Late light** |
| [![Lightning at the left edge of the picture and a low grey sky above the ridge.](plates/pass-storm.png)](plates/pass-storm.png) | [![A dark cliff rises beside a peach sky and a mauve snow cap.](plates/pass-dusk.png)](plates/pass-dusk.png) |
| The island is lost in grey. The lower ridge is still easy to find. | The cliff falls into shade. The gap between the two ridges is bright enough to follow. |

**In the game.** Windows performance client on the [geology build](https://github.com/nahharris/wyram/tree/ca9dfccb5d7f655a17136e8e922c7bc15d548420), Balanced, seed 2026. In flight at X −7696.5, Y 432.9712, Z −115.5, yaw 3.57, pitch 0.22 radians. Each photograph opens at 2240 × 1260. The first three visits set the clock to 08:00, the last to 17:39 with clear weather. Time continued to run. Weather was selected for each exposure. Frames 11676, 13117, 14107 and 22366 record separate conditions at one camera position.

The [three cloud layers](../../lighting.md#clouds) begin at Y 600, 750 and 950 in this world. The nearby [measured section](atmosphere.md#one-ridge-three-skies) tops out at Y 540. Even the tallest point on that line falls 60 blocks short of the rain deck. The game already draws low mist, moving cloud shadows, light shafts and the crossing from rain into cloud and out above it.

## The hollow stays white

![After a proposed storm, sunlight reaches the pass while a low bank gathers in the hollow.](plates/front-after.svg)

*Return to II.3 · Illustrated weather over measured land.*

At sunrise you can see the opposite summit. The path down to the saddle has gone white. A row of petrified branches sticks out of the fog like the tops of drowned trees. From below, the same branches disappear overhead. On the climb out, the island returns before the valley floor does.

**Agreed design · [Weather travels across biomes](../../adr/0009-weather-travels-across-biomes.md).** The photographs record the starting point. These are the decisions for the new atmosphere.

1. **Cloud height.** Keep the drifting heaps and high veils. Let moist air rising against a ridge form a lower bank that wraps around its shoulders. A passing storm can build a tall column reaching above a low island. The world settings still describe the usual sky.
2. **Fog.** Give a cloud bank a position, a top and an edge. A walker touches fog where a glider sees cloud. Cold air can collect in a hollow overnight. Sea fog rolls through gaps in the cliffs. A spring raises a small plume in cold air. The local source determines where each one clears first.
3. **Visibility.** Follow the air between eye and landmark. Lose fine detail and colour, then contrast, then the silhouette. A line across the top of a bank can be clear even when a much shorter path through it is opaque. A nearby lantern should mark a turn in the trail and leave the far wall hidden.
4. **Danger.** Reserve the loss of even nearby landmarks for exceptional weather. Show a snow squall erasing a ridge or grit running across a pass before the traveller loses the trail. Give a dust storm, a blizzard and a wet fog distinct light, motion and sound.
5. **Light.** Move the shadow with the cloud. A break in the deck can light a thin strip of valley. Under heavy cover soften shadows and cool the snow. At dusk let low sun reach beneath the deck and catch the underside. Allow moonlight to pick out an edge of cloud on a clear night.
6. **Reading the sky.** High streaks can precede a front. Towers suggest a growing storm. A dark curtain reaching the ground shows where rain is falling. Let wind tear some of those curtains apart before the rain reaches the ground. A traveller can judge the odds and still be surprised.

**Seven cloud forms.** High veils and fair-weather heaps give way to low blankets. Mountain caps cling to summits. Cloud waterfalls spill over a divide and dissolve in the lee. Storm towers rise above the ordinary decks. Island wakes trail downwind of floating land.

**Seven kinds of fog and mist.** Let valley fog drain into hollows, sea fog push through gaps in sea cliffs and forest mist linger beneath the canopy. A walker can climb into mountain fog. Geothermal mist marks a hot spring, spray mist a waterfall or breaking surf. Ice fog catches the light in bitter cold.

**Optical phenomena.** Allow rainbows when sun, falling droplets and viewer align, halos around the sun or moon in high ice cloud, luminous mist and shafts of light through breaks in the clouds. These depend on the observer's position and conditions along the view.

**Proposed method.** Use the [regional weather samples](atmosphere.md#how-far-back-must-we-follow-the-wind) for cloud base, cover and local fog. Let the existing fog pass look up the density along the view. Start with simple layers of varying depth and a few local sources. Keep the position of a bank and the essential warning signs consistent across graphics settings. Rendered brightness never decides whether water freezes or a plant grows.

**Return visit.** In a future build, observe one bank from the trail, from inside it and from above. Repeat at the same world time on another client. Check the far summit, the next bend and a lamp at the bend separately. The photographs above establish the current view. The proposed local bank and its cost remain to be tested.
