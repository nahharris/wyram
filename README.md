# Wyram

Wyram is an experimental local voxel game built around an Elixir actor simulation and a Rust graphics and computation layer. The default creative game is a compiled plugin using the same API available to other trusted plugins. All artwork and world generation in this repository are original placeholders.

The intended game is a sandbox about dwarves inhabiting a dangerous fantasy world left by populations of mythic colossi. Their remains shape landscapes and supply the highest-tier natural materials. Branching resource progression inspires building, combat, engineering and magic across connected surface, underground, ocean and sky frontiers. See the [game design](docs/game-design/README.md), [world vision](docs/game-design/world-vision.md), [resource principles](docs/game-design/resources-and-creation.md) and [delivery roadmap](docs/game-design/roadmap.md) for the agreed direction and staged work; these systems extend beyond the current prototype.

The current slice supports procedural terrain, walking/running, sneaking, crawling, jumping, scrambling up walls, hanging from edges, floor/wall sliding, rolling, swimming, bouncing, swinging on a grappling hook, original animated characters and external cameras, alongside block editing and save/load. Water and lava have persistent sources, falling and horizontal flow, and source-removal drainage. Water is transparent; lava is emissive and flows more slowly. It is Windows-first. Lava hurts in Survival. Liquid mixing and the full benchmark targets remain upcoming work.

Wyram's generation foundation uses a 2,048-block world from Y=-1,024 to 1,023 with ocean level Y=0. Continuous terrain and climate fields drive continents, mountains, caves and floating islands. The surface, the ocean, the underworld and the skies each pick their own biomes, which plugins declare with `defbiome`. New worlds have [Woodland and its six neighbors](docs/world-generation.md#surface-families), with fifteen ordinary tree species, grass that matches the soil, and outcrops of local rock. In the other realms, the sea has open water and kelp forests, the underworld is the crystal dark, and the skies are high meadows. [A walk through the realms](docs/world-generation.md#a-walk-through-the-realms) visits them. See [world generation](docs/world-generation.md) for authoring, bounds and save compatibility. Saved worlds keep the terrain settings they were created with. Run `mise run dev -- -World <name>` to play another world, optionally with `-Seed <number>`.

## Windows development

Install [mise](https://mise.jdx.dev/installing-mise.html), Git, GitHub CLI, and Visual Studio 2022 Build Tools with the C++ workload and Windows SDK. Run these commands in PowerShell or Nushell:

```powershell
mise install
mise run setup
mise run dev
```

Run `setup` once to prepare dependencies and the native client. Both `dev` and `dev:agent` rebuild and temporarily stage the Wyram game plugin before launch. When the game exits, the temporary plugin is removed, or the previously installed package is restored. The mise tasks invoke Windows PowerShell themselves, so they work from either shell.

### Survival and the HUD

Press **Esc** and click **Mode** to switch between Creative and Survival. New worlds start in Creative. Each world remembers its mode and vitals. Creative freezes harm, recovery and needs. In Survival, roll with **Q** before a hard landing, leave lava quickly and surface to refill the cyan breath bar. Death returns you to the world start.

In **Esc → Settings**, choose your main hand, HUD scale and which displays stay visible. Set **Bar** to **Dynamic** to tuck the shortcuts away between changes. Press **1–9** or scroll, then right-click immediately to place the selected piece, even while the bar moves. **Gadgets** does the same for the three slots on the right. In Dynamic mode those appear when a gadget is used. **Shortcuts** hides the keys beside the slots of both bars. When you enter a different biome, its name appears briefly below the map. **Always** keeps the map in the top right. **Dynamic** shows it only during that announcement. **Hidden** turns off both the small map and announcements. **M** opens and closes the centered map even with **Map** set to **Hidden**. A house marks the world start on both maps when in view.

In Survival, right-click nearby water with an empty shortcut selected to drink. To empty a shortcut, press B and drag its stack into an empty inventory slot. The blue drop warns at half thirst in Dynamic mode. With the same empty hand, right-click a Hookberry shrub within three blocks in Woodland to pick and eat it. This consumes the shrub and fills the amber hunger bar. A full dwarf leaves it alone. You can also place Hookberry from the unlimited building palette before emptying your hand.

Running drains both needs faster. Below one third of either need, running and recovery stop. Eating and drinking never heal directly. Even when both needs are empty, they cause only one gradual health loss down to a quarter.

### Movement and building

Click the window to capture the mouse. Use WASD to move, Space to jump (a short press hops), V in Creative to switch flying on and off (Space rises and Left Shift descends; touching down returns to walking), Left Ctrl or a double tap on W to run or fly faster, Left Shift to sneak (or slide while running), E to crawl, Q with WASD to roll (Q alone rolls forward), Space at an edge up to three blocks high to grab it, or W and Space up to four blocks high (then A and D move along it, W or Space pulls up, Left Shift lets go, and Space while looking away leaps off; holding W and Space goes over without stopping), Z, X and C to use the gadgets in the three slots on the right, where you can drop gadgets from the inventory (with the grappling hook a tap shoots up to 32 blocks far, the next tap lets go, and holding the key reels in and pulls you up from the ground as well; in the air you swing on it: WASD speeds the swing up, Left Shift lets out rope, and Space lets go with a small kick upward; with a shield hold the key to block, which stops three quarters of what comes from ahead until a heavy hit knocks it open), the number keys or the mouse wheel to select a hotbar slot, left click to punch or remove a block, a tap on right click to use or place, holding right click to charge a kick that lands when you let go (running, jumping, sliding, rolling and swinging each give a punch and a kick of their own; with a weapon in the selected slot both buttons strike with it, and it breaks and places nothing), B to open the inventory of blocks, weapons and gadgets, and Escape for the menu, settings and list of controls. F1 hides the interface, for example for screenshots, and shows it again. F5 cycles first/third/front-facing views; Ctrl with the mouse wheel adjusts external camera distance. The world keeps running while the inventory or a menu is open. Game data and installed plugins live in `%LOCALAPPDATA%\Wyram`, or the directory specified by `WYRAM_DATA_DIR`.

The inventory has 27 slots besides the hotbar and starts empty. It is always at the bottom of the screen. In Creative there is an item picker above it, with tabs and a search. Left-click a picker item for one piece, or Shift-click for a full stack. Drag it to a slot or click the destination. Drop a stack back on the picker to discard it. Hover to see the item name.

Left-click a carried stack to pick it up, or right-click to take the larger half. Left-click to drop what you hold, or right-click to place one at a time. Shift-click a stack to move it between the pack and the hotbar or equip a gadget. Hover over an inventory slot and press **1–9** to move or swap it with that hotbar slot. Close the inventory to cancel a pickup. Middle-click a block in the world to select it. In Survival this only works for items you already carry. Survival shares the inventory, but offers no items to take, and each block that you place costs one piece. It is saved with the world. Press F3 during play to show or hide diagnostics in the top right corner. Settings remembers whether to include the frame rate and the coordinates of the block you stand in. Each session starts with diagnostics hidden. You can also turn off V-sync and limit the frame rate in Settings. Liquid placement creates a source; internal flow levels are managed by the engine. See [liquid authoring and ownership](docs/plugins.md#liquids). A thin block goes into the still liquid you aim at, and the liquid stays when you take it out. Under water you aim through the water.

Run `mise run check` and `mise run test` before publishing changes. The test layers are described in [docs/testing.md](docs/testing.md). `mise run package` builds a Windows engine release and native client in `dist/windows`. From that directory, run `powershell -ExecutionPolicy Bypass -File run.ps1` to start the packaged game. The launcher installs the bundled Wyram game plugin into the user data directory if it is absent.

The package includes `wyram.ico` for Windows shortcuts and `wyram.png` for the transparent 72×48 Sixpeak sprite. The client embeds its icons at build time. To edit the artwork, change the [pixel grid](native/crates/wyram_client/assets/sixpeak.txt) and its [palette](native/crates/wyram_client/build.rs). Each character represents one pixel and a dot is transparent.

Use `mise run playground` to try movement on a set of courses in a separate flat world. See [the playground](docs/playground.md).

Use `mise run dev:agent` for a disposable game with [development CLI and MCP access](docs/automation.md). Inspect the world, trace a jump or edit a copy of a save. The release package excludes these tools. Use `mise run bench` to record repeatable engine measurements; [benchmarking.md](docs/benchmarking.md) explains the results and comparison tool. Use `mise run bench:world` before and after a change to world loading.

Use `mise run dev:perf` or `mise run dev:agent:perf` for an optimized native client with debug symbols. These use the same plugin staging and cleanup as ordinary development; normal `dev` keeps the client unoptimized. The engine's native library is always built optimized. `mise run bench:mesh` compares greedy meshing against the simple test oracle in the same optimized profile. The [performance issue plan](docs/performance-plan.md) lists the remaining approaches and verification gates.

The game loads a ball with a radius of 11 chunks by default. It keeps chunks up to two chunks farther out so a short trip back needs no reload. Coarser terrain continues to 1,408 blocks. Settings allow a loaded radius of 2 to 16 chunks and up to five rings, with a total reach of at most 5,632 blocks. For development, `WYRAM_NEAR_VIEW_RADIUS` (1 to 16) and `WYRAM_DISTANT_RINGS` (1 to 5) override the saved settings. See [distant terrain](docs/distant-terrain.md). Streaming and mesh uploads use bounded admission to keep movement responsive while new terrain loads.

The [gameplay roadmap](docs/gameplay-plan.md) tracks reusable character movement, models, animations and cameras. Walk/run policy and movement tuning live in each creature's public Elixir abilities; a shared fixed-step Elixir owner now controls position and grounded jumping through batched swept collision, providing the foundation for additional traversal. The game includes two original reusable rigs, state-driven animations, and F5 first/third/front camera switching. External mouse-wheel zoom keeps the character head as the edit origin. Use isolated worktrees and PRs targeting the protected main branch for changes.

## Formal verification

GitHub-hosted runners check Lean proofs, Elixir implementations translated by Lynx, TLA+ models and Rust Kani harnesses. Use the PR's `verification` job or push to a `proofs/**` branch for earlier feedback. See the [proof guide](verification/README.md) and the [verification skill](.agents/skills/verify-wyram/SKILL.md) for the claims checked before shipping.

[Compare CI and Proofs runs](docs/ci-timings.md) to see time to failure, runner waits, Windows phases, Kani timings and runner-minutes.

## Plugins

`plugins/wyram` is the default game. `plugins/example` is a separate package adding an amber block. To build the example, run `mise exec -- powershell -NoProfile -ExecutionPolicy Bypass -File scripts/pack-plugin.ps1 example`, then copy `dist/example.wyrplug` into the game-data `plugins` directory and restart.

Plugins use `Wyram.Plugin` and `defblock` from the public `wyram_plugin_api`. The plugin compiler validates declarations, references, templates, and capabilities and produces compiled catalogs. Packaging binds catalogs to owned BEAM hashes and targets the active OTP major and Elixir minor versions. Loading third-party packages runs their BEAM code with the user's OS permissions. Install only plugins you trust.

The plugin API and engine architecture are described in [docs/architecture.md](docs/architecture.md). The public package format is described in [docs/plugins.md](docs/plugins.md). Elixir 1.20's stable gradual type inference runs during compilation; public boundaries also carry typespecs and Dialyzer is part of `mise run check`. Explicit signature syntax is not used because that part of the type system is still under development.

## License

The original Wyram code is MIT licensed. The interface uses the font Jersey 10 under the [SIL Open Font License](native/crates/wyram_client/fonts/OFL.txt). Minecraft and its assets are not included or required.

Character sizes use an eight-pixel design grid per block. The player is 1\3 (1.375 blocks) tall; see Wyram.Units and the gameplay plan for block/pixel notation.
