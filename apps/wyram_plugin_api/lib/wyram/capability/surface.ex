defmodule Wyram.Capability.Surface do
  @moduledoc """
  How a block feels to a character that touches it, and to its hook.

  - `slipperiness` goes from 0.0, full grip, to 1.0, no grip at all.
  - `bounciness` is the part of its impact speed that a side gives back, from 0.0 to 0.9. A bounce
    always returns less than it received, so a character comes to rest.

  Each is one number for the whole block or a map with a number for each side:

      %Surface{slipperiness: 0.8}
      %Surface{slipperiness: %{top: 0.8, side: 0.4}}
      %Surface{bounciness: %{top: 0.75}}

  The sides are `top`, `bottom`, `north`, `south`, `east` and `west`. `side` stands for the four
  upright ones, and a single one of them wins over it. Sides that the map leaves out have the
  default. North is where a character with a yaw of 0 looks, toward -z, and east is toward +x.

  `hooks` says whether a grappling hook holds on to the block. It is true or false for the whole
  block, and true if it isn't given:

      %Surface{hooks: false}

  `slowing` is the part of its walking speed that a character loses on the block, from 0.0 to 0.9. It
  is one number for the whole block. A solid block slows a character that stands on it, like mud. A
  block without collision slows one that passes through it, like a thicket:

      %Surface{slowing: 0.3}

  Liquids slow a body by their `thickness` instead; see `Wyram.Capability.Liquid`.

  A block without this capability has the defaults: full grip and no bounce on every side, hooks
  hold, and nothing slows.
  """
  @typedoc "One value for every side, or one for each side."
  @type per_side(value) :: value | %{optional(side() | :side) => value}
  @type side :: :top | :bottom | :north | :south | :east | :west
  @type t :: %__MODULE__{
          slipperiness: per_side(number()),
          bounciness: per_side(number()),
          hooks: boolean(),
          slowing: number()
        }

  defstruct slipperiness: 0.0, bounciness: 0.0, hooks: true, slowing: 0.0
end
