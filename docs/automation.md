# Development sessions

For live process, collision, ability, packet, edit, frame and stack requests,
see [Engine inspection and matched runs](engine-profiling.md).

Run `mise run setup` once. Start a disposable game with `mise run dev:agent` or use
`mise run dev:agent:perf` for optimized graphics with diagnostics. Both run a
development engine. The launcher prints the experiment directory. Worlds, plugins,
client settings and the endpoint live there. The default launch copies your settings
and starts with no saved worlds or installed add-ons.

```powershell
mise run dev:agent -- -CopySave mountains -Persist
mise run dev:agent:sessions
.\scripts\control.ps1 -Json '{"op":"session"}'
.\scripts\control.ps1 -Json '{"op":"inspect","radius":2}'
.\scripts\control.ps1 -Json '{"op":"teleport","x":32.5,"y":75,"z":-7.5}'
.\scripts\control.ps1 -Json '{"op":"set_block","x":32,"y":74,"z":-8,"block":"wyram:wood","actor":"builder"}'
.\scripts\control.ps1 -Json '{"op":"hit","creature":"dummy_light","part":"head","kind":"cut","harm":0.4,"push":[0,2,-6]}'
```

Run the queries in a second PowerShell terminal. Without `-DataDir` the CLI and
MCP require exactly one running agent session. A starting session counts. Use
`-DataDir <printed-directory>` to select one explicitly. `WYRAM_DATA_DIR` selects
the **source** for copies, defaulting to `%LOCALAPPDATA%\Wyram`. Keep the source
game closed during a save copy. The launcher reads on-disk files without taking
a snapshot of concurrent writes.

* `-CopySave <name>` copies that world and the installed plugin archives.
* `-Persist` keeps the experiment. Passing `-DataDir <directory>` to the launcher
  creates or continues a kept experiment. Use `-World <name>` to reopen a named world.
* `-DataDir <directory> -Reset` deletes the marked experiment and creates a new
  one. Add `-CopySave <name>` to start again from the source. A missing save stops
  the launch before reset.
* `WYRAM_EXPERIMENT_ROOT` overrides the worktree's `.tools\agent-experiments`.
  Give launchers and adapters the same root. Exit removes disposable data. The next
  launch also tries to clear disposable directories left by a killed launcher.

## Local protocol and MCP

The opt-in development socket binds to `127.0.0.1`. Keep its `control.json` private.
Send one UTF-8 JSON line with a per-run `token` per connection. The maximum request
is 16 KiB. The reply is one JSON line. The CLI accepts `-RequestFile path.json`
or `-Json`, adds the token, prints the reply and exits 1 on refusal. A timeout
leaves the result unknown. Check the trace before repeating an edit.

For stdio MCP, configure the client to launch `powershell.exe` with
`-NoProfile -NonInteractive -ExecutionPolicy Bypass -File <absolute-path-to-scripts\mcp-server.ps1>`.
Optionally append `-DataDir <directory>`. Call `wyram_session` first. It reports
the engine build, client profile (unknown for an override), connection mode,
plugin versions and available operations. Pass the same command object as the
CLI to `wyram_control`. An engine refusal sets `isError`.

These commands grant trusted local development access to hidden state and world
edits. The Windows release excludes this service. Player-facing MCP for ordinary
play in releases is a separate later phase of [#151](https://github.com/nahharris/wyram/issues/151).

## Trace a jump or edit

```powershell
.\scripts\control.ps1 -Json '{"op":"capture","focus":"jump"}'
# Tap jump in the game.
.\scripts\control.ps1 -Json '{"op":"trace","kind":"jump"}'
# Replace 12 with the returned event ID.
.\scripts\control.ps1 -Json '{"op":"trace","cause":12}'
.\scripts\control.ps1 -Json '{"op":"capture","focus":"off"}'
```

* `trace` returns up to 512 events in ID order. Pass the last `cursor` as
  `after` on the next call. `lost` counts overwritten or unavailable IDs before
  filtering, including a writer still publishing when the reader reached its slot.
  `kind` selects one event type. `cause`
  selects an event and its related records. Times are monotonic microseconds
  within this VM. History ends with the session.
* An intervention records the operation, actor, outcome and event ID. Actor
  labels are supplied by trusted local clients, up to 64 bytes. Defaults are
  `cli`, `mcp` and `local`. Authentication failures do not enter history.
  Focus on `set_block`, `set_sky`, `teleport` or `jump` for extra fields on
  future events. Only one focus is active at a time.
* A jump names the consumed counter, input sequence, epoch, resulting snapshot
  and outcome. A buffered press gets a later `jump_result` on takeoff,
  expiry, replacement or epoch change. Query the original ID to see the
  decision and frame together. A `coalesced_input` records replacement
  before a step. An `input_gap` reports skipped sequence numbers without
  guessing why they were skipped. Stale packets yield `rejected_input`.
* A client receipt follows a surface presentation call. It identifies the first
  reported frame and the snapshot used. `coalesced` means a later snapshot
  carried the marker. This evidence ends at the graphics API. Display scanout
  and pixel visibility are unobserved. If a newer jump replaces a marker, a
  receipt ages out or a client disconnects, the earlier frame can be unknown.

## Play like a person

An agent can hold the controls of the player for a while. Its keys, mouse and look go through the same
code as those of a person, so it meets the same rules, menus and delays. It needs a connected client.

```powershell
.\scripts\control.ps1 -Json '{"op":"play","command":"take"}'
# Use the turn from the reply.
.\scripts\control.ps1 -Json '{"op":"play","command":"start","turn":1,"steps":[{"look":[0,0]},{"press":"KeyW"},{"wait":600},{"press":"Space"},{"wait":100},"picture",{"release":"Space"},{"wait":800},{"release":"KeyW"}]}'
.\scripts\control.ps1 -Json '{"op":"play_status","script":2}'
.\scripts\control.ps1 -Json '{"op":"play","command":"leave","turn":1}'
```

| Step | What it does |
| --- | --- |
| `{"wait":600}` | Waits this many milliseconds before the next step |
| `{"press":"KeyW"}`, `{"release":"KeyW"}` | A key by its place on the keyboard, or `MouseLeft` and `MouseRight`. The left button strikes and breaks when it goes down. The right one uses or places when it goes up within 200 milliseconds, and charges a heavy strike when it is held for longer |
| `{"look":[yaw,pitch]}` | Looks in this direction, in radians |
| `{"turn":[yaw,pitch]}` | Turns the look by this much |
| `{"scroll":1}` | Turns the wheel by notches |
| `"picture"` | Saves the next frame as a PNG |

* `start` answers at once with the number of the script. `play_status` says whether it is `running`,
  `finished` or `interrupted` and why, the first and last input it sent, and for each picture its file,
  frame, snapshot, position and look. The last 16 scripts are kept.
* A script has at most 512 actions and 30 seconds. At its end every key is released. The turn goes on.
* A person who presses a key or a button takes the controls back at once, which ends the turn and its script. A
  request with an old turn gets `old_turn`. An agent can take the controls again after the person has
  left them alone for 3 seconds. The title of the window says when an agent plays.
* The trace records who asked under `play` and how a script ended under `play_end`. These aren't
  interventions, because nothing in the world changes except through play.

Releases contain none of this.

## World operations

`status` returns the latest authoritative character snapshot, the hour and weather above it, plugin/block registry, region count, and BEAM process/memory counts. Character snapshots include feet coordinates, body dimensions, velocity, grounding, unavailable-terrain status, sequence, input sequence and teleport/restart epoch; position no longer comes from native pose reports. `inspect` returns non-air blocks, coordinates, IDs, names, and an air count in a cube centered on the player's block; radius defaults to 1 and is limited to 3. In headless mode, supply `"at":[x,y,z]` explicitly. `teleport` validates a destination within one million blocks and rejects occupied or unavailable clearance, then resets authoritative motion and advances its epoch; it returns `accepted`, and `status` observes the corresponding snapshot. Teleport `y` remains the eye coordinate. `set_block` goes through the engine's normal validation and durable edit path. Coordinates for block operations are signed 32-bit integers. `set_block` answers `out_of_world` above and below the world, which reaches from -1,024 to 1,023 in the Wyram game. `hit` gives the `"creature"` with this ID a hit in its next step, with a `"part"` (`head`, `body` or `legs`), a `"kind"` (`cut`, `pierce` or `blunt`), and optionally `"harm"`, `"speed"` and a `"push":[x,y,z]`; see [taking hits](plugins.md#taking-hits). `set_sky` takes an `"hour"` from 0 up to 24, which the world reaches by letting time pass, or a `"weather"`: `clear`, `cloudy`, `fog`, `rain`, `storm`, or `changing` to let the biomes decide again. The control socket is intended for local trusted scripts, not remote clients.
