# Things that move share one entity base

Until now only creatures moved. Arrows, dropped items, carts and falling things will move too, and each could bring its own physics. We decided that everything in the world that moves and is not a block is an entity: plain data with a place, a speed, gravity, drag, bounce and an age, advanced by one law of motion in fixed steps. Projectiles are the first to use it.

- One owner steps all entities together with the creatures, after they moved, so a shot meets a body where the body really is. Their questions about terrain go out in one batch. No entity has a process, as no block has one.
- A plugin declares what an entity is like and an ability asks for a shot. The engine owns the flight, what it meets and how long it lasts, as it owns the movement of creatures ([ADR 0001](0001-creatures-are-bodies-plus-abilities.md)).
- An entity in flight is a point that follows straight lines within a step. It therefore can't pass through a wall or a creature at any speed. Something with a larger body will need sweeps, which creatures already use. Nothing pushes an entity yet, so it has no weight. The first thing that can be pushed will add one.
- The state is plain data and could be saved. Nothing is saved yet, because ammunition can't be collected.

Creatures keep their own movement for now. Their abilities steer every step, and rewriting approved movement for the sake of one structure would risk its feel. They can move onto the base later.

This takes back two earlier rules: that a projectile is private state of its ability, like the grappling hook, and that a dropped item only falls straight down.

## Considered Options

- **Private state of the ability**: no new part of the engine, but a shot would end when its shooter changes the weapon, and nothing else could use it.
- **One process per entity**: simple to write, but hundreds of arrows would be hundreds of messages in every step.
- **Move creatures onto the base now**: one structure from the start, but a large rewrite before the first arrow flies.
