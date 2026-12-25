defmodule Wyram.WorldGen.Hall do
  @moduledoc """
  How a structure of the underworld lies in the rock. Set it as the `hall` of a
  `Wyram.WorldGen.Structure`.

  Without a hall, a structure lies at any depth and meets a cave only by chance. With one,
  the rock below it always stays whole, so it rests on ground, and each structure lies in one
  of three ways:

  - `open`: the chance that a hall opens around all of it.
  - `partly`: the chance that a hall opens around one end, and the rest sticks out of the rock.
  - Otherwise it is buried. No room, passage, ramp or carver opens the rock around it, so one
    has to dig.

  A hall is a cave of its own shape. Its walls stand `margin` blocks from the structure,
  `{least, most}`: nearer in some places and further away in others, so a wide range gives deep
  bays. Its ceiling is `headroom` blocks above the highest part in the middle, somewhere between
  `{least, most}`, and comes down toward the walls. The floor is level where the structure
  lies and rises toward the walls. Both take 4 to 48 blocks.

  Where the biome has `rooms`, a structure with a hall lies on the floor of a room near it, if
  there is one, and its hall opens into that room. So most halls can be reached on foot. What
  grows in the caves of the biome grows in a hall too.

  A hall ends below the roof of the underworld and at the rock around a sealed cavern, and it
  never opens the lowest layer of the world.
  """
  alias Wyram.WorldGen.Schema

  defstruct open: 0.6, partly: 0.25, margin: {8, 32}, headroom: {6, 16}

  @type t :: %__MODULE__{}

  def new!(attrs), do: Schema.new!(__MODULE__, attrs)

  def validate(value), do: Schema.result(problem(value) == nil)

  @doc false
  def problem(value) do
    cond do
      not Schema.complete?(value, __MODULE__) ->
        "fields are missing or unknown"

      not (Schema.number?(value.open, 0, 1) and Schema.number?(value.partly, 0, 1)) ->
        "open: and partly: take numbers from 0 to 1"

      value.open + value.partly > 1 ->
        "open: and partly: are chances of the same structure, so together at most 1"

      not range?(value.margin) ->
        "margin: takes {least, most} in whole blocks from 4 to 48"

      not range?(value.headroom) ->
        "headroom: takes {least, most} in whole blocks from 4 to 48"

      true ->
        nil
    end
  end

  defp range?({least, most}),
    do: Schema.integer?(least, 4, 48) and Schema.integer?(most, least, 48)

  defp range?(_), do: false
end
