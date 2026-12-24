defmodule Wyram.Character.Immersion do
  @moduledoc """
  How deep a body is in a liquid. A `Wyram.Character.Contact` has one when the body is wet.

  - `liquid` is the name of the liquid block, such as `"wyram:water"`.
  - `depth` is how much of the body's height is in the liquid, in blocks. It is never more than the
    height. Below a body that stands over a step in the surface it is the average.
  - `part` is the same as a part of the height, from 0 to 1. At 1 the body is all under.
  - `thickness` and `buoyancy` are those of the liquid; see `Wyram.Capability.Liquid`.

  A body in two liquids at once gets the names and settings of the one that covers more of it.
  `depth` counts both.
  """
  @enforce_keys [:liquid, :depth, :part, :thickness, :buoyancy]
  defstruct @enforce_keys

  @type t :: %__MODULE__{
          liquid: String.t(),
          depth: float(),
          part: float(),
          thickness: number(),
          buoyancy: number()
        }

  @doc false
  # `kind` holds the name and the settings of the liquid, `height` is that of the body.
  def new(%{liquid: liquid, thickness: thickness, buoyancy: buoyancy}, depth, height) do
    %__MODULE__{
      liquid: liquid,
      depth: depth,
      part: min(1.0, depth / height),
      thickness: thickness,
      buoyancy: buoyancy
    }
  end
end
