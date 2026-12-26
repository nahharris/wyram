# Preserve the experiment across changes

A developer investigating a missed jump needs to repeat the approach, change one thing and compare the landing with the original. Development sessions support real-time play, pause, stepping, slower and faster play, running until a condition holds, and reproducible replay from checkpoints. Rewinding and trying a different input creates a branch so the original evidence survives.

Pausing only the character would let liquids flow, daylight change and held controls expire during inspection. A development pause freezes gameplay and its timers together while rendering and inspection remain responsive. A step advances simulation time by 20 ms and includes all world work due in that interval.

A checkpoint must resume mid-action. It preserves transient state, pending operations, random state, world changes, camera, inventory and input state. A saved world alone cannot do this.

Replay must reproduce authoritative gameplay given the same checkpoint, inputs, code and relevant external decisions. Record asynchronous and rendering evidence for diagnosis. Pixel identity across GPUs is outside the guarantee. Applying [changed code](0006-reload-a-change-as-one-unit.md) to a checkpoint is a new experiment.

A self-contained recording supports inspection after exit or a crash without the original code. It includes relevant checkpoints, inputs, events, code and plugin versions, selected screenshots and performance data. Exact re-execution requires matching trusted code, plugins and generation settings. Never silently substitute a different version or execute code embedded in an imported recording.

Automated comparisons locate the earliest meaningful divergence in state, decisions, trajectories, images, performance or resource use, then show the consequences. A missing observation leaves a gap in the evidence.

Development uses disposable worlds or copies of saves by default, with explicit persistence. Versionable scenarios can run interactively, with offscreen rendering or in a headless simulation, including in CI where supported. All three use the same authority and report their available capabilities so a headless run cannot claim a visual check passed.
