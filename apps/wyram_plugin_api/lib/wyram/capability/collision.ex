defmodule Wyram.Capability.Collision do
  @moduledoc """
  Collision geometry; `:none` leaves the block visible and selectable. A cube takes the size of
  the block's own geometry, such as the height of a `Wyram.Shape.Layer`.
  """
  @type t :: %__MODULE__{shape: Wyram.Shape.Cube.t() | :none}
  defstruct [:shape]
end
