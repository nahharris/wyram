defmodule Wyram.Shape.GroundCover do
  @moduledoc """
  A single horizontal cutout at the foot of the cell, for fallen leaves and similar loose cover.

      capability %Wyram.Capability.Geometry{shape: %Wyram.Shape.GroundCover{}}
      capability %Wyram.Capability.Collision{shape: :none}

  It shows the `top` drawing. Pixels of color `{255, 0, 255}` are empty and reveal the block
  below. Like a spray it needs an opaque or emissive material and casts no shadow.

  Aim down at the footprint to lift the cover. Bodies, hooks and the camera pass through it.
  """
  @type t :: %__MODULE__{}
  defstruct []
end
