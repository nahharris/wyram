# Creatures are bodies plus abilities

Movement was one flat profile of numbers and a fixed set of moves dispatched by name in the engine, so a plugin could tune a move but not add one. We decided that a creature is a body plus a list of abilities, each with its own settings, and that plugins can write new abilities against the same public contract as the built-in ones. An ability only proposes motion; the engine still owns collision, batching and the final position, so a plugin cannot move a creature through terrain.

## Considered Options

- **Keep the flat profile and add fields**: least work now, but every new move needs an engine change, and a fish would carry settings for climbing.
- **Plugins only configure built-in abilities**: simpler to validate, but it leaves plugin creatures limited to the moves we thought of.
