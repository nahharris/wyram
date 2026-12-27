# Lighting

Light is only presentation. The engine never stores or spreads light levels, and no game rule depends on them.

## Shadow maps

`light.rs` draws the solid parts of the land once more for each of six maps of 2048 by 2048 texels:

| Map | Half width in blocks | Drawn |
| --- | ---: | --- |
| Seen from the sun | 24 | land when it changes, the map moves a step or the light turns. Moving things every frame |
| Seen from the sun | 90 | the same |
| Seen from the sun | 350 | when its content or place changes |
| Seen from the sun | 1,600 | when its content or place changes |
| Seen from straight above | 160 | when its content or place changes |
| Seen from the [last sun of the day](#afterglow) | 128 | at dusk, when its content or place changes |

Whenever the map from above is drawn, a second one of 1024 by 1024 texels records the height and the color of the topmost [water](#water).

The last two of the sun and the one from above take turns, so a frame draws the land of at most one of them. Characters only appear in the first two. In first person the player still throws a shadow.

The first two keep their land in a layer of their own. The map that pixels read starts as a copy of it. In every frame it gets the kept land back in the patch where characters were drawn the last time, and then they are drawn again. A scissor holds both inside their patch, so no texel can keep an old shadow. With a still camera, light and land, no land is drawn at all. This took the shadow passes from between 0.22 and 0.75 ms to 0.01 ms at rest, and made them 0.15 to 0.78 ms shorter while the camera walks and turns, in every [scene that is timed](testing.md#times).

These two maps move in steps of 32 texels, so their land can rest while the player walks: 0.75 blocks for the first and 2.8 for the second. The part of a map that pixels use still moves texel by texel inside it and ends 30 texels before its edge. So the picture never reaches past a map that waits for its next step, shadows change from one map to the next where they always did, and their edges stay still.

A change of land marks only the maps that hold it. A chunk is known by its box. Chunks of only air or buried rock have no faces and mark nothing. Distant terrain is known by the boxes of its tiles and by the columns in which it gives way to chunks, in the layers where a face came or went. A mountain towards a low sun still marks the nearest maps, because its shadow reaches them. `light/plan.rs` decides which maps draw what, and [Kani checks it](../verification/README.md#coverage-and-scheduling). A frame that is planned and then not drawn, as when the window gives no picture, marks every map.

A map that stays in place draws only the squares in which its land has changed. Each map has 32 by 32 of them. The frame empties these squares and then draws all land whose box can fall on them. The other squares already show that land. Drawing it there again changes nothing, because a map keeps the nearest depth whatever the order. So all texels are the same as if everything had been drawn. This matters while the player walks and new land loads at the edge of the view: with 16 loaded chunks and four rings, each turn of a large map took about 4,000 draws, and now takes about 1,400. The map for water is still drawn whole.

Land enters each map from near to far as the light sees it, so the graphics card can skip what lies in the shade of something nearer. This made the shadow passes 0.02 to 0.22 ms shorter in every [scene that is timed](testing.md#times).

A pixel uses the finest map from the sun that covers it. Within 40 blocks, shadows fall in the same 8 by 8 squares that the blocks are drawn in.

The map from above tells how much of the sky a place sees: the shader looks at 16 places above and around it. This makes caves dark. It starts 96 blocks above the eye, and undersides near that height dissolve, because light still reaches the land below a floating island from the sides. It ends 1,200 blocks below the eye. Farther down, the [height of the ground](#underground) alone decides: open land is lit, and caves are dark.

## Underground

Shadow maps only know land that is loaded and not too far above the eye. Deeper down, the height of the ground decides. The worker thread of the [distant terrain](distant-terrain.md) measures it for each cell of the finest tiles, and `distant/ground.rs` keeps it in a texture that repeats every 1,024 blocks. A new tile replaces the heights about a second after somebody digs.

The finest ring may be wider than that texture. So the texture holds only a window of 16 by 16 tiles, 1,024 blocks each way, which follows the eye in steps of a tile. Every place up to 480 blocks from the eye lies in it, and each part of the texture belongs to exactly one of its tiles. The shaders read heights up to 448 blocks from the eye, or to the end of the finest ring if that is nearer, which it is at every view of today. Farther places count as open land. `distant/grounds.rs` keeps the heights of all finest tiles, 8 KiB each. A loaded tile gets no new packet when the window reaches it, so its heights are written from there in that same frame. Heights of a tile that the window has left are cleared, unless another tile has taken their place.

A roof counts as ground if there is at least as much rock as air above the solid ground up to its top. So the rock over a tunnel covers it, while an island or a bridge does not cover the land below. Water never counts. Each cell takes the lowest value around it, so that trunks and the faces of cliffs stay lit.

`underground.wgsl` holds the rules, which the surfaces, the fog and the rain share:

- **Light.** The sky fades out between 64 and 96 blocks below the ground. It also ends where the ground reaches near the start of the map from above or higher, because the map misses the rock there. The sun fades out from 64 blocks on, or earlier if it stands so low that it could shine in below the end of the land. Below 24 blocks, the little light that reaches every place slowly becomes the same at any time of day.
- **Looking.** For each line of sight, the fog pass goes from chunk to chunk. If the line enters a chunk that is not drawn, more than 4 blocks below the ground, everything behind is black. This hides the end of the loaded chunks, and chunks that still load. Before that, darkness closes in: it begins at 70% of the near distance and is complete half a chunk before its end. It only counts places in the ground or well below its top, so the way out of a cave nearby stays bright, and so does the land under an overhang.

The client also tells the shaders the highest ground of all tiles, and how far around the eye every chunk is drawn. No place above that height is covered. A line of sight that stays above it, or that ends before the darkness begins, meets nothing. There the shaders skip the search, which changes no result.

A tunnel that players dug shows in the distant terrain if it is at least two blocks wide, so it is not black while its chunks load. A shaft of one block is dark from 64 blocks on, because no tile shows it.

Until the first tiles arrive, the ground counts as 32 blocks below the sea. A game that starts deep down is therefore dark from the first moment. Places beyond the end of the map from above count as open until then, because whoever is that far above them looks from outside. Games without distant terrain load full columns and don't use any of this.

## Surfaces

`light.wgsl` adds up three parts and multiplies them with the color from `paint.wgsl`: the sun or the moon, the light of the sky and the ground as far as the place sees the sky, and a little light that reaches every place. Emissive blocks ignore all of them and are brighter than white.

The top of a clear liquid mirrors the sky more the flatter one looks at it. The ripples are 4 by 4 squares per block and calm down with distance. They are slow on still water and faster where it flows.

## Light from blocks

Emissive blocks such as lava light what is up to 15 blocks away. `glow.rs` works this out on two threads for the 8 by 8 by 8 chunks around the player. It groups glowing faces that lie close together into sources. From every open block it follows a straight line to each source, so walls keep the light out. This gives one color and one direction for each block, which the shaders look up in a small volume. Fog shines in it too.

A chunk is worked out again when it, or a chunk next to it, changes near something that glows. Light therefore follows blocks and flowing lava a moment later. Places without glowing blocks nearby cost nothing. The chunk above a lake that fills the whole view takes 15 ms of a thread; most chunks take far less.

A block shines in the average color that the plugin gives it, only paler. When the eye has adapted to the dark, glowing blocks are drawn less bright, so that lava keeps its color at night.

## Afterglow

Some [drawings](plugins.md#textures) have pixels that give back the last sunlight of the day, as the furrows of Lantern Bark do. Only those pixels get brighter. They are no source for `glow.rs`, so the ground before them stays dark.

Nothing remembers the light of a face. While it glows, one more shadow map shows the land from where the sun stood at 17:00, and a face glows as far as that sun reaches it. So a block keeps this wherever it is placed, a new roof takes it away, and it makes no difference whether anybody was there in the afternoon. Later the sun stands so low that hardly any place still sees it.

`sky.rs` decides how strong it is. It comes up while the sun fades, holds until 18:45 and is gone at 20:00. The client keeps one value for the weather while the sun was last up, so a storm at night changes nothing. A client that joins at night takes the weather that it finds. Clouds count with their average share, because they drift on.

The map reaches 128 blocks around the eye, and the glow fades out before its end. Without a block that has such pixels, or outside these hours, the map is never drawn.

## Water

Water takes some colors out of the light that crosses it. Each block of clear liquid multiplies light with a power of the liquid's average color, and takes away another 3%. Shallow ground therefore only gets a tint, and deep ground gets dark and blue.

- **Light from above.** `water.wgsl` draws clear liquids into a map of their own. Its height tells the shaders how much water lies above a place, and its color what the water does to the light. Sunlight falls at a slant and crosses more of it. The map holds a color for every place, so water may look different from place to place.
- **Light from blocks.** The lines that `glow.rs` follows collect the color of the water between a place and a source.
- **Inside water.** Fog takes the liquid's average color. The same shadow and water maps that light the ground also light the fog. Water gets darker with depth and stays dark at night and under a roof.

A [thin block in a liquid](plugins.md#blocks-in-liquids) changes none of this. The liquid is drawn and lit as if it stood there alone. Only the thin part itself stops light, and it can glow in clear liquid.

A place more than 12 blocks below the ground of a lake counts as dry. This keeps caves, and the land under a floating lake, in their natural colors. A rock that hangs in the water looks like the ground of a lake from above, so a face that lies in a liquid never counts as dry. The mesh says which faces do: a face of a solid block against a clear liquid carries a mark, and so does a thin block in one. The two kinds of faces don't join into one quad. A distant face knows the liquid against it in the same way. Fog seen from inside a liquid is in it too.

A rock that rises out of the water hides the surface from the map. A face in the water below it takes the surface beside the rock, up to 12 blocks away. Fog takes the surface over the eye.

One case is still wrong. Where water lies below other water with air between them, as in a pond under a floating lake that is less than 96 blocks above the eye, the lower water counts the depth from the upper surface and gets too dark. Before, its bed was lit as if it were dry.

The client checks the block at the camera once per frame. It uses the height of the drawn surface, including the lower levels of flowing liquids. An external camera can enter the water while the character stays dry, or the other way around.

In water, about 5% of the light from 24 blocks away reaches the camera. The fog pass takes 12 steps up to the first surface or 48 blocks, whichever comes first. In lava, less than 1% gets through three blocks. Lava gives off its own light, so the shader can draw its glow in one step even in a sealed pool.

## Sky

The engine owns the time and the weather; see [world generation](world-generation.md#weather) for how biomes choose it. An hour of the game lasts a minute. `Wyram.Engine.Sky` holds the time and saves it in `time.json` beside a world that has edits. The client gets the hour, the weather, the [air](world-generation.md#air) and the speed of time once a second. All of them belong to the place of the player, including the height. The haze of the air thickens the fog in the distance, and its color tints the sky and everything that fades into it. Lights keep their color.

`sky.rs` keeps both moving in between. Small differences to the engine's clock disappear unnoticed, and skipped time sweeps forward. From the hour and the clouds it makes a `Mood`: all colors of the light and the sky, the directions of the sun and the moon, and how much the eye adapts to the dark. The light that casts shadows turns in steps of 0.2 degrees, because each step draws every shadow map again.

`sky.wgsl` draws stars and a square sun and moon wherever nothing else is. Distant terrain fades into the color of the air behind it.

### Clouds

Clouds drift in three layers, and the higher ones are faster. Their heights are [settings of the world](world-generation.md#clouds), and the [weather](world-generation.md#weather) decides how much of the sky each one covers:

| Layer | Begins at | Looks like |
| --- | ---: | --- |
| Rain clouds | Y=600 | a wide floor of boxes, up to 64 blocks thick |
| Scattered clouds | Y=750 | single heaps, up to 34 blocks thick |
| Veils | Y=950 | thin, flat stripes |

`clouds.rs` holds the rules and paints one small picture for all layers. Each pixel is one square of cloud. The squares with the highest values are filled first, so a layer that should cover a third of the sky covers exactly that, and it grows and shrinks at its edges. `clouds.wgsl` follows each line of sight from square to square through the boxes. Tops catch the sun and throw shadows on their neighbors, and hollows stay dark.

Everything that depends on the rain clouds changes as the eye moves through them:

- **Below.** They shade the land and the islands, hide the sky, and rain falls.
- **Inside.** There is only mist. Boxes dissolve between 60 and 12 blocks from the eye, and mist takes their place, so no edge shows.
- **Above.** Nothing is wet or dark, and the sky stays bright in any weather. The clouds lie over the land like a sea. The layers above still throw shadows on it.

The sky draws the layers that lie above the eye and hide nothing but the sky. The [fog pass](#fog) draws all others, because it knows how far away each pixel is. A line of sight always meets the nearest layer first. The [film](#film) puts these clouds before the fog when the eye is above the base of the rain clouds, and behind it otherwise.

The pause menu shows the time and the weather. A click lets three hours pass, or takes the next weather and keeps it until the game ends. The [control socket](automation.md) can do the same.

## Fog

`fog.wgsl` runs once the world is drawn, because both of its jobs only need to know how far away each pixel is. It works at half the size of the picture.

- **Fog.** In air it walks 24 steps along each line of sight, up to 420 blocks or to the [darkness underground](#underground), and asks the shadow maps at every step whether the sun and the sky reach that place. This gives shafts of light between trees and keeps fog in caves dark. Fog lies low and drifts in wisps. None lies above the base of the rain clouds, so from up there the walk begins at that height, and one sees fog in the valleys from any height. Every biome has a little of it, which grows at dawn and in the rain.
- **Shade in corners.** Twelve tries around each surface tell how much stands close to it. This stops at 160 blocks.

A ray above the rain clouds that ends before entering fog skips the walk. Every step would have zero length. The clouds, lightning, shade in corners and darkness at the edge still apply. In water the sky and the surface of the water share a projection from above, each with its own margin.

Nearby steps often sample the same square of noise. Each half-size pixel remembers the four random numbers at the corners of one square in each of the two layers, after shifting the coordinates for that layer. It keeps the 24-bit integers because storing the converted floats changed a few pixels. Each step still interpolates at its own position. Nothing carries over between pixels or frames.

The film scales both up again. It only mixes values from about the same distance, so that fog does not leak over edges.

Each half-size pixel uses the depth and the viewing ray of the same full-size pixel at the top left of its group. A final unpaired row or column gets its own sample. Using a ray through the middle of the group instead tilts the estimated surface normal and shades flat ground, especially at odd window sizes.

## Rain and lightning

`rain.wgsl` moves 6,000 drops and 1,500 splashes without any data from the processor. The drops fill a box of 36 blocks around the eye. The map from above says what is under a roof and how high the ground is, and the [depth](#underground) says the rest, so rain stays out of caves and houses. All of it comes from the base of the rain clouds, and none falls above it. Wet ground is darker and mirrors some of the sky.

In a storm, lightning may strike every 8 seconds. The bolt appears in the sky, and its light reaches the clouds, the fog and everything that sees the sky. The flash is adjusted to how much the eye has adapted, so that it does not blind at night.

From above, a storm flickers inside its clouds every few seconds. About one flicker in seven sends a bolt up out of them. Both are only for the eye and make no difference in the world.

## Film

The world is drawn into a picture that can hold light brighter than white. `film.rs` turns it into screen colors before the interface is drawn. At night it exposes longer and takes some color out of dark places, as eyes do.

The film writes linear colors. Windows uses an sRGB surface. WebGPU uses an sRGB view of its UNORM canvas so that the same conversion happens on the way to the screen. The interface renderer uses the same view format.

## Cost

The desktop default keeps blocks in full detail to 352 blocks and reaches 2,816 blocks. On the RTX 4050 Laptop at 2240 by 1260, the highest median GPU time in two runs across nine scenes was 8.284 ms in moving Woodland. The other run measured 7.819 ms there. These are offscreen graphics times with land ready. See [the comparison](benchmarking.md#desktop-view-comparison) for the other scenes.

The historical `gpu_render_ms` measurement (now `timing_results[].render_ms` for the issuing frame) covers the shadow maps, the world, the fog, the rain and the film. Measured with three rings at 2240 by 1260 on an RTX 4050 laptop:

| | Frame | Graphics card |
| --- | ---: | ---: |
| Clear, no limit | 4.7 ms | 4.9 ms |
| Storm, no limit | 5.4 ms | 5.2 ms |
| Either, following a 120 Hz screen | 8.3 ms | 4.3 ms |
| Above a deep lake, no limit | 5.8 ms | 5.9 ms |
| Under its water, no limit | 4.9 ms | 5.0 ms |

The last two rows are from one session, four times 3 seconds each by turns, 12 blocks below the surface and 5 above it, with the same look. The water hides what is far away, so the view inside costs less than the one outside. Compare them with each other rather than with the rows before.

The three layers of clouds take 0.3 ms more of the card than the flat clouds before them, both from the ground in a storm and above it. That was measured while following a 120 Hz screen.

The card lowers its clock when it has little to do, which can double such numbers, so compare only captures taken in the same way. A window behind others always follows the screen, even without a limit, so keep it in front while measuring.

## Tests

The shaders are checked without a graphics card. Three tests need a card. One looks at a wall of bark at dusk behind a post. One reads the light on a floor below a roof and below water. The other measures the contrast of a wall through water and lava, and checks the view at depth, at night and under a roof. Run them by hand after changing the shaders.

```powershell
mise exec -- cargo test --manifest-path native/Cargo.toml -p wyram_client --locked -- --ignored a_roof_throws_a_shadow the_view_inside_liquids bark_gives_back
```

Six tests in `distant/underground_tests.rs` and six in `distant/height_tests.rs` need a card too. They look and measure light in a world without any loaded cover, deep in the ground and far above it. The drops of rain themselves have no test:

```powershell
mise exec -- cargo test --manifest-path native/Cargo.toml -p wyram_client --locked -- --ignored underground height_tests
```
