# Play the browser release

`run.py` opens the built game in a real browser and plays it as a visitor
would. It reads the page, presses keys, moves the mouse and looks at
screenshots. It calls nothing inside the game, and the game has no hooks for
it. A check passes only when the picture on screen shows the promised result.

This is the automated part of the first release boundary of
[#150](https://github.com/nahharris/wyram/issues/150). The packaged Windows
checks are the second boundary and stay with the desktop scripts.

## Run it

Use Python 3.10 or later and an installed Chrome. Playwright is the only
dependency, at the version the [packaging check](../README.md) uses.

```bash
python -m venv web/.tools/browser
web/.tools/browser/Scripts/python -m pip install playwright==1.63.0   # bin/python on Linux
web/.tools/browser/Scripts/python web/acceptance/run.py web/dist --revision "$(git rev-parse HEAD)"
```

The target is a bundle directory or the URL of a deployed game.

- A directory is served under `/wyram/` by a local static server that adds no
  headers, next to a stand-in article at `/`. Pass `web/dist` after
  `web/build.sh`, or the directory an archive was extracted into.
- A URL is played where it is. `python web/acceptance/run.py https://www.harrisonn.dev/wyram/`
  uses the blog's home page as the page outside the game.

Useful options:

| Option | Use |
| --- | --- |
| `--only NAME` | Run one scenario. Repeat it for several. |
| `--revision SHA` | Fail unless the page serves this `REVISION`. |
| `--browser msedge` | Another installed browser. `chromium` is Playwright's own build. |
| `--headed` | Show the window. Headless Chrome on Windows already uses the real GPU. |
| `--browser-arg=SWITCH` | Pass a switch to the browser. Repeat it for several. |
| `--travel 20` | Seconds of flight each way, at 12 blocks a second. |
| `--away 70` | Seconds to stay away from a block left behind. |
| `--startup 300` | Seconds to wait for a world after Play. |
| `--evidence DIR` | Where screenshots and `report.json` go. Default: `evidence/<time>/` here. |

A machine without a GPU needs software Vulkan. On Ubuntu the packaging check
starts Chromium with these switches, and so can this run:

```bash
python web/acceptance/run.py web/dist --browser chromium \
  --browser-arg=--enable-unsafe-webgpu --browser-arg=--enable-features=Vulkan \
  --browser-arg=--use-vulkan=swiftshader --browser-arg=--disable-vulkan-surface \
  --browser-arg=--use-angle=vulkan
```

The exit code is 0 when every scenario passed, 1 when one failed and 2 when
none failed but one could not run or was left out with `--only`. The report
names the browser and the graphics adapter the page was given.

## What each scenario shows

| Scenario | A pass means |
| --- | --- |
| `landing` | A clean profile reaches **Play Wyram** on an isolated page, on the first visit and after a reload. The page says the world is temporary, links to the Windows game and offers no other control. The game's worker covers only the game, and a page outside it loads no game file. |
| `unsupported` | In a browser started without a GPU the page explains what is missing, links to the Windows game and leaves no loader or dead canvas. |
| `lighting` | The morning sky has daylight brightness. After takeoff, resizing from 1280 by 720 to 1281 by 721 keeps the lower-right ground within eight brightness levels on a 0–255 scale. |
| `play` | Play leads to a world that is drawn. Holding W changes the view and releasing it stops. The mouse turns the view. A left click opens a hole under the crosshair and a right click fills it. The game follows a resized window. |
| `focus` | With W held, Escape releases the mouse and the dwarf stops. Play resumes on request, and the key repeats of the W still down move nothing. Another tab in front takes the mouse and stops the dwarf as well. |
| `offline` | After the network is cut the world still takes a dig, flies for `--travel` seconds to a different view and follows the mouse there. |
| `absence` | Crystal blocks are placed and seen from the air. The dwarf flies `--travel` seconds away until they are out of sight, waits `--away` seconds and flies back a few blocks at a time until they are in sight again. The flight out fails if the view stands still for 5 s. |
| `sessions` | A second tab in the same profile starts without the first tab's block. Its own block never shows in the first. A reload and a reopened tab start clean while the other tab keeps its block. Play leaves nothing in site storage and requests only the game's files. |

A failure prints what the page said and the last console errors, and keeps a
screenshot of every open tab. A world that never appears fails on the page's
own message. A canvas of one flat colour fails as empty, even when the page
reports the game ready.

## How it sees

Each screenshot is reduced to 128 by 72 cells. Movement and edits are judged
by the share of cells that change colour, against thresholds measured on the
official world at seed 2026: standing still changes under 3% of the view and a
second of walking over 30%. A change of weather alters the whole picture, so
checks that compare views a minute apart look for the blue crystal instead. It
is the first block of the starting hotbar and it glows, which keeps its colour.

The flights take about a second between looks. A shorter stall goes unseen.

The run assumes the official world: the dwarf starts on open ground at seed
2026 with the blue crystal in hand, and the mouse turns at the default
sensitivity. A creature wanders near the start. If it stands where a block
should go, the game refuses the block and the check fails. Look at the kept
screenshot and run the scenario again.

## What it cannot show

The run ends with this list, and a person still has to do each item.

- Opening from the blog link, a version update with a landing page left open,
  and a rollback.
- The real Escape key and real window switching. An automated tab loses the
  mouse to another tab but never reports itself hidden.
- That a trip crossed the loaded terrain and that the region with the block
  was unloaded meanwhile. Read XYZ on the kept screenshots for the first. Only
  a build whose page store drops writes can prove the second.
- The bridge, hole and water channel of the [session walk](../session/acceptance.md).
- The four realms, remains, sealed caverns and hook courses, and the
  comparison with the Windows package of the same revision.
- Frame times, simulation delays and peak memory over repeated travel.
- Any browser or GPU other than the one in the report.
