# Keep development tools out of release builds

This decision and ADRs 0003–0007 describe the target design for [agent play and development tools](https://github.com/nahharris/wyram/issues/151). The issue tracks implementation and acceptance.

Wyram requires new gameplay features and plugins to support control, inspection and tracing during development. Release builds must exclude the development tools and incur zero runtime cost from them. A runtime switch is insufficient because it can leave work on every input, simulation step or frame even when nobody connects.

This applies to the engine, native code, public plugin contracts and shipped plugins. Development-only controls, trace collection, debugging, time control, replay and hot reload must leave no release hooks, branches, extra state, messages or background work. Ordinary gameplay and player-facing features remain independent of the development tools.

Development and optimized performance builds include these capabilities at compile time. Both release clients share the gameplay implementation and omit the development capabilities at compile time. The ordinary client also excludes the agent integration, so it pays no cost for agent play. The [agent-enabled release client](0005-agents-can-play-shipped-wyram.md) exposes only player capabilities, with no route to activate development tools.

CI must examine both packaged variants and their protocols, exercise releases with development settings requested, and compare performance against uninstrumented baselines. Timing comparisons alone cannot establish absence. This requirement also covers existing developer diagnostics, including the privileged automation socket and renderer capture.

New engine subsystems and plugin features must declare their operations, inspection schemas, trace events and profiling support, plus replay and reload contracts where applicable. Missing integration fails review and verification. The public plugin API must support this without private engine access or a requirement to ship development code in a plugin.
