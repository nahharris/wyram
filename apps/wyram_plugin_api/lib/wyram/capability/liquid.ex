defmodule Wyram.Capability.Liquid do
  @moduledoc """
  Makes a block a liquid: how it flows from its source, and how it treats what moves through it.
  Requires explicitly noncolliding cube geometry.

  - `flow_ms` is the time it takes to flow on by one block, and `max_level` how many blocks far.
  - `thickness` is how strongly it slows whatever moves through it. Water has 1.0, and a liquid of 3.0
    slows three times as much.
  - `buoyancy` is how much it carries. Water has 1.0. More lets more creatures float, and in 0.0
    everything sinks. How a creature moves also depends on the `buoyancy` of its
    `Wyram.Character.Body`.
  """
  @type t :: %__MODULE__{
          flow_ms: pos_integer(),
          max_level: 1..7,
          thickness: number(),
          buoyancy: number()
        }
  defstruct flow_ms: 200, max_level: 7, thickness: 1.0, buoyancy: 1.0
end
