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
  alias Wyram.Character.Body

  # How much speed a body that is all under loses in water, per second, as a part of what it has. It
  # has a quarter of a second of drive left when nothing pushes it.
  @drag 4.0

  @enforce_keys [:liquid, :depth, :part, :thickness, :buoyancy]
  defstruct @enforce_keys

  @type t :: %__MODULE__{
          liquid: String.t(),
          depth: float(),
          part: float(),
          thickness: number(),
          buoyancy: number()
        }

  @doc """
  The part of its speed that a body keeps for `dt` seconds. The engine takes the rest away.

  An ability that drives a creature through a liquid makes up for it. This leads to the velocity
  `wanted`, as gradually as the liquid slows the creature down:

      push = 1 - Immersion.kept(immersion, turn.dt)
      Turn.move(turn, velocity: {x + wanted_x * push, y + wanted_y * push, z + wanted_z * push})
  """
  @spec kept(t(), number()) :: float()
  def kept(%__MODULE__{thickness: thickness, part: part}, dt),
    do: :math.exp(-@drag * thickness * part * dt)

  @doc """
  How much of its weight the liquid carries. At 1.0 the body hovers, below it sinks and above it rises.

  What counts is the depth compared with the standing height, in any posture. A creature that ducks or
  lies down in shallow liquid so stays on the ground.
  """
  @spec lift(t(), Body.t()) :: float()
  def lift(%__MODULE__{buoyancy: buoyancy, depth: depth}, %Body{} = body) do
    {height, _} = body.postures.stand
    buoyancy * body.buoyancy * min(1.0, depth / height)
  end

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
