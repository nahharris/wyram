defmodule Wyram.Engine.Collision do
  @moduledoc "One packed collision query batch over immutable region-owned chunk snapshots."
  alias Wyram.Character.State
  alias Wyram.Engine.{Native, PluginManager, World}

  @near 1.0e-6

  @spec sweep([State.query()]) :: {:ok, [State.result()]} | {:error, term()}
  def sweep(queries) do
    keys = queries |> Enum.flat_map(&chunk_keys/1) |> Enum.uniq()

    if length(keys) <= 4096 and length(queries) <= 256 do
      {noncolliding, surfaces} = PluginManager.collision()
      Native.sweep_bodies(World.get_chunks(keys), queries, noncolliding, surfaces)
    else
      {:error, :oversized_character_batch}
    end
  catch
    :exit, _ -> {:error, :terrain_unavailable}
  end

  # A line can enter the block that it ends at, which is in the next chunk when it ends right between
  # two chunks.
  defp chunk_keys({:ray, {x, y, z}, by}),
    do: chunk_keys({{x, y - @near, z}, by, @near, 2 * @near})

  defp chunk_keys({position, delta, radius, height}) do
    p = Tuple.to_list(position)
    d = Tuple.to_list(delta)
    lower = [-radius, 0.0, -radius]
    upper = [radius, height, radius]

    ranges =
      Enum.zip([p, d, lower, upper])
      |> Enum.map(fn {at, change, low, high} ->
        first = floor((min(at, at + change) + low) / 16)
        last = floor((max(at, at + change) + high) / 16)
        first..last
      end)

    [xs, ys, zs] = ranges
    for x <- xs, y <- ys, z <- zs, do: {x, y, z}
  end
end
