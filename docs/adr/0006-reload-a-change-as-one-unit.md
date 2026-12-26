# Reload a change as one unit

A movement change and its plugin definitions can depend on one another. A partial reload could leave the running game in a combination the author never intended. Validate the whole change, prepare replacements and migrate compatible state before making the change visible as a unit. On failure, keep the last working version usable and expose the failure through development MCP.

Tuning, Elixir gameplay code, plugin definitions, visual assets and shaders should update live. Native client changes can rebuild and reconnect the client, and native engine changes can use a coordinated rebuild and restoration. Preserve the world, character, camera and debugging context wherever compatible. Incompatible changes require explicit migration or a controlled restart.
