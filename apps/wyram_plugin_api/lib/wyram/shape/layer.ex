defmodule Wyram.Shape.Layer do
  @moduledoc """
  A layer that covers the whole floor of its place up to `height`, from 1 to 7 eighths of a block.

      capability %Wyram.Capability.Geometry{shape: %Wyram.Shape.Layer{height: 7}}

  It is solid, and the default collision of a cube takes the height of the layer.
  """
  @type t :: %__MODULE__{height: 1..7}
  defstruct [:height]
end
