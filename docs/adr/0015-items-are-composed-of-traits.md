# Items are composed of traits

The client tells blocks, weapons and gadgets apart as three fixed categories, and the engine knows one food per character. Tools, food, vessels, beds and ammunition would each add another category to both. We decided that a plugin declares an item as an identity, a look, a stack size and a list of traits, such as being placed, wearing out, being a tool of some kinds, being consumed, being filled, being worn as a gadget, striking or being ammunition. The engine and the client know traits and never an item by name, so the next item reuses what is there.

Each trait has one owner and its own settings, as block capabilities and abilities do ([ADR 0001](0001-creatures-are-bodies-plus-abilities.md)). Weapons, gadgets and projectiles keep their own declarations of how they fight, move and fly. An item points to one of them through a trait.

## Considered Options

- **A category per kind of item**: the way until now. Each new kind changes the plugin API, the engine, the wire format and the client.
- **Free code per item**: a plugin could do anything on use, but the client could not show or predict it, and nothing could be proved about what is spent.
