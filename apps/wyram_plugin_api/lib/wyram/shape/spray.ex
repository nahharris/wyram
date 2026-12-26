defmodule Wyram.Shape.Spray do
  @moduledoc """
  Two upright sheets that cross in the middle of the place, for flowers, ferns, reeds and leaves.

      capability %Wyram.Capability.Geometry{shape: %Wyram.Shape.Spray{}}
      capability %Wyram.Capability.Collision{shape: :none}

  Bodies, hooks and the camera pass through a spray, so it needs a collision of `:none`. One aims
  at its middle: half a block wide and three quarters high. What is behind it stays in reach past
  that. A spray casts no shadow.

  Both sheets show the `side` drawings of the material, which must be opaque or emissive. Pixels of
  the color `{255, 0, 255}` are empty there. That color means nothing special in any other shape.
  """
  @type t :: %__MODULE__{}
  defstruct []
end
