defmodule Wyram.Ability.Side do
  @moduledoc """
  Which way something goes, as the creature sees it: `:forward`, `:back`, `:left` or `:right`. This
  is a helper for abilities, not an ability itself. Use it to choose between poses:

      Side.of({x, z}, turn.input.yaw)
  """

  @type t :: :forward | :back | :left | :right

  # How much of the way must still go to the side it had before.
  @same 0.5

  @doc """
  The side that a direction on the ground points to, for a creature that looks along `yaw`.

  Pass the side from the step before to keep it on a diagonal, instead of changing back and forth.
  """
  @spec of({number(), number()}, number(), t() | nil) :: t()
  def of({x, z}, yaw, before \\ nil) do
    {sin, cos} = {:math.sin(yaw), :math.cos(yaw)}
    {ahead, right} = {sin * x - cos * z, cos * x + sin * z}
    sides = [forward: ahead, back: -ahead, left: -right, right: right]

    if before && sides[before] >= @same * :math.sqrt(x * x + z * z),
      do: before,
      else: sides |> Enum.max_by(&elem(&1, 1)) |> elem(0)
  end
end
