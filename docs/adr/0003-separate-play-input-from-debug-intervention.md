# Separate play input from debug intervention

An agent can place a block directly to set up a test, but that tells us nothing about whether a player can reach it. Human developers and coding agents can use both play input and privileged debug interventions in one development session. Play input follows the same rules as human play, including movement, aiming, abilities, inventory and menus, and the play trace identifies every intervention.

Developers must be able to follow a request through acceptance or rejection, simulation, replication and rendering. Structured inspection, screenshots and overlays let them compare what the game decided with what the player saw. The Wyram game supplies its own development support through the same public plugin contracts available to other authors.

Development sessions retain a bounded rolling history with selectable detail and visible gaps. Watches and conditional breakpoints can capture events before and after a trigger. The trace attributes operations to their initiators and distinguishes screenshots, structured player observations and privileged inspection.

Explicit development interfaces can change internal state, inject failures and deliberately violate invariants where supported. A fault such as a delayed region reply must be scoped, reproducible, recorded alongside ordinary events and cleaned up automatically. These interventions must remain isolated from normal saves.

The optional visual debugger and coding agents use the same [engine inspection contracts](0007-trace-gameplay-and-engine-work-together.md). Human developers can use the timeline, world and character inspectors, trace explorer, performance graphs, breakpoints and live console without an AI model.
