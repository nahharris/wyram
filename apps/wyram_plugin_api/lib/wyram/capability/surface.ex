defmodule Wyram.Capability.Surface do
  @moduledoc """
  How the sides of a block feel to a character that touches them.

  `slipperiness` goes from 0.0, full grip, to 1.0, no grip at all. It is one number for the whole
  block or a map with a number for each side:

      %Surface{slipperiness: 0.8}
      %Surface{slipperiness: %{top: 0.8, side: 0.4}}

  The sides are `top`, `bottom`, `north`, `south`, `east` and `west`. `side` stands for the four
  upright ones, and a single one of them wins over it. Sides that the map leaves out have the
  default. North is where a character with a yaw of 0 looks, toward -z, and east is toward +x.

  A block without this capability has the defaults on every side.
  """
  @typedoc "One value for every side, or one for each side."
  @type per_side(value) :: value | %{optional(side() | :side) => value}
  @type side :: :top | :bottom | :north | :south | :east | :west
  @type t :: %__MODULE__{slipperiness: per_side(number())}

  defstruct slipperiness: 0.0
end
