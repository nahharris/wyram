# Lighting

Light is only presentation. The engine never stores or spreads light levels, and no game rule depends on them.

## Shadow maps

`light.rs` draws the solid parts of the land once more for each of five maps of 2048 by 2048 texels:

| Map | Half width in blocks | Drawn |
| --- | ---: | --- |
| Seen from the sun | 24 | every frame |
| Seen from the sun | 90 | every frame |
| Seen from the sun | 350 | when its content or place changes |
| Seen from the sun | 1,600 | when its content or place changes |
| Seen from straight above | 160 | when its content or place changes |

The last three take turns, so a frame draws at most three maps. Characters only appear in the first two. In first person the player still throws a shadow.

A pixel uses the finest map from the sun that covers it. Within 40 blocks, shadows fall in the same 8 by 8 squares that the blocks are drawn in.

The map from above tells how much of the sky a place sees: the shader looks at 16 places above and around it. This makes caves dark. It starts 96 blocks above the eye, and undersides near that height dissolve, because light still reaches the land below a floating island from the sides.

## Surfaces

`light.wgsl` adds up three parts and multiplies them with the color from `paint.wgsl`: the sun or the moon, the light of the sky and the ground as far as the place sees the sky, and a little light that reaches every place. Emissive blocks ignore all of them and are brighter than white. They do not light their surroundings yet.

The top of a clear liquid mirrors the sky more the flatter one looks at it. The ripples are 4 by 4 squares per block and calm down with distance.

## Sky

The engine owns the time and the weather; see [world generation](world-generation.md#weather) for how biomes choose it. An hour of the game lasts a minute. `Wyram.Engine.Sky` holds the time and saves it in `time.json` beside a world that has edits. The client gets the hour, the weather and the speed of time once a second.

`sky.rs` keeps both moving in between. Small differences to the engine's clock disappear unnoticed, and skipped time sweeps forward. From the hour and the clouds it makes a `Mood`: all colors of the light and the sky, the directions of the sun and the moon, and how much the eye adapts to the dark. The light that casts shadows turns in steps of 0.2 degrees, because each step draws every shadow map again.

`sky.wgsl` draws stars, a square sun and moon, and clouds wherever nothing else is. The clouds lie in a plane at Y=420, drift, and shade the land and the islands below them. Distant terrain fades into the color of the air behind it.

The pause menu shows the time and the weather. A click lets three hours pass, or takes the next weather and keeps it until the game ends. The [control socket](automation.md) can do the same.

## Film

The world is drawn into a picture that can hold light brighter than white. `film.rs` turns it into screen colors before the interface is drawn. At night it exposes longer and takes some color out, as eyes do.

## Cost

`gpu_render_ms` covers the shadow maps, the world and the film. With three rings at 2240 by 1260 on an RTX 4050 laptop, a frame went from about 0.4 to 2.2 ms on the graphics card, and preparing it from about 0.8 to 1.6 ms on the processor. The card lowers its clock when it has little to do, which doubles such numbers, so compare only captures taken in the same way.

## Tests

The shaders are checked without a graphics card. One more test draws a floor below a roof and reads the light there. It needs a card, so run it by hand after changing the shaders:

```powershell
mise exec -- cargo test --manifest-path native/Cargo.toml -p wyram_client a_roof_throws_a_shadow --locked -- --ignored
```
