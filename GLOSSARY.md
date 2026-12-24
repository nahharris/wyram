# Wyram

The language of Wyram's world and of how characters move through it.

## Movement

**Ability**:
One way a creature can move, such as jumping or swimming, with its own settings. A creature is a body plus its abilities.
_Avoid_: Mechanic, skill, capability (capabilities belong to blocks)

**Action**:
An **Ability** in progress, such as a roll that has not finished.
_Avoid_: Move

**Hop**:
The low jump produced by a brief press.

**Full jump**:
The highest jump a character can make from the ground without help from a wall, a **Bounce** or a **Grappling hook**.

**Scramble**:
A few quick kicks up a wall that carry a character from a **Full jump** to an edge that is otherwise out of reach.
_Avoid_: Wall run, wall climb

**Hang**:
Holding an edge by the hands, until the character pulls up, drops or leaps away.
_Avoid_: Ledge grab, attach

**Heavy landing**:
A landing hard enough to cost the character its speed.
_Avoid_: Hard landing, crash

**Rolling landing**:
A roll timed on impact that keeps the speed a **Heavy landing** would have cost.

## Grappling hook

**Grappling hook**:
A hook on a rope that a character shoots at the terrain. Attaching it does not move the character; a **Swing** or a **Reel** does.
_Avoid_: Grapple, graplin

**Anchor**:
The block an attached **Grappling hook** holds on to.

**Swing**:
Hanging from an attached **Grappling hook** in the air, with the rope turning a fall into sideways speed.

**Reel**:
Shortening the rope of an attached **Grappling hook** to pull the character toward its **Anchor**, on its own or during a **Swing**.
_Avoid_: Pull, zip

## Surfaces

**Slipperiness**:
How little grip a side of a block gives to a character touching it, whether standing on it or against it.
_Avoid_: Friction (as an authored property)

**Bounciness**:
How much of a character's impact speed a side of a block gives back. Each side of a block can differ, as on a trampoline that is solid from the side.
_Avoid_: Elasticity, restitution

**Bounce**:
Being thrown back by a side of a block that has **Bounciness**.

## Water

**Swimming**:
Moving through a liquid at its surface or under it.

**Diving**:
**Swimming** under the surface, in whatever direction the character looks.

**Turbidity**:
How quickly water hides what is farther away. Like the water's color, it belongs to the biome and mixes across borders.
_Avoid_: Turbidness, murkiness, visibility

**Buoyancy**:
How a liquid moves a body that does nothing: up, down or not at all. It depends on both the liquid and the creature.
