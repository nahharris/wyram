defmodule Wyram.WorldGen.Sealed do
  @moduledoc """
  Sealed caverns: `rooms` of an underworld biome with rock on every side, in any world. No
  passage, ramp, chasm or carver opens a way to them, so one has to dig. The larger a room, the
  more often it is sealed.

  - `distance`: about how far one of them is from the next in blocks, 128 to 1024. The grid of
    `Wyram.WorldGen.Caverns` and the `density` of the rooms limit how close they can be.
  - `trail`: the block that leads there, or `nil` for no trail. Veins of it run through the rock
    of the underworld. They become more frequent and thicker toward the cavern, from every side,
    and each one leads into it without a gap. Choose a solid block that looks unlike `cover`.
  - `reach`: how far from the cavern the trail begins, 24 to 96 blocks.
  - `salt`: gives other caverns and veins in the same world.
  - `features`: up to 4 features that grow only in sealed caverns, before those of the biome,
    but no waterfalls.
  """
  alias Wyram.WorldGen.{Feature, Schema}

  defstruct distance: 160, trail: nil, reach: 60, salt: 601, features: []

  @type t :: %__MODULE__{}

  def new!(attrs), do: Schema.new!(__MODULE__, attrs)

  def validate(value), do: Schema.result(problem(value) == nil)

  def references(nil), do: []

  def references(value),
    do:
      Enum.reject([value.trail], &is_nil/1) ++
        Enum.flat_map(value.features, &[&1.block, &1.accent])

  @doc false
  def problem(value) do
    cond do
      not Schema.complete?(value, __MODULE__) ->
        "fields are missing or unknown"

      not Schema.integer?(value.distance, 128, 1024) ->
        "distance: takes whole numbers from 128 to 1024"

      not (is_nil(value.trail) or Schema.ref?(value.trail)) ->
        "trail: is not a block"

      not Schema.integer?(value.reach, 24, 96) ->
        "reach: takes whole numbers from 24 to 96"

      not Schema.integer?(value.salt, 0, 4_294_967_295) ->
        "salt: takes whole numbers from 0 to 4294967295"

      not features?(value.features) ->
        "features: takes up to 4 valid features, each with a salt of its own, without support_depth or waterfalls"

      true ->
        nil
    end
  end

  defp features?(features) when is_list(features) and length(features) <= 4 do
    Enum.all?(features, &feature?/1) and
      length(Enum.uniq_by(features, & &1.salt)) == length(features)
  end

  defp features?(_), do: false

  # Only islands have waterfalls.
  defp feature?(feature) do
    Feature.validate(feature) == :ok and feature.support_depth == 0 and feature.kind != :waterfall
  end
end
