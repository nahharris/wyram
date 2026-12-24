defmodule Wyram.Engine.Collision do
  @moduledoc "One packed collision query batch over immutable region-owned chunk snapshots."
  alias Wyram.Character.{Immersion, State}
  alias Wyram.Engine.{Native, PluginManager, Surfaces, World}

  @typedoc "What the handles of blocks mean for a body; see `BlockRegistry.tables/2`."
  @type blocks :: %{
          required(:noncolliding) => [pos_integer()],
          required(:surfaces) => Surfaces.table(),
          required(:immersion) => %{fills: [tuple()], kinds: %{pos_integer() => map()}},
          optional(atom()) => term()
        }

  @spec sweep([State.query()]) :: {:ok, [State.result()]} | {:error, term()}
  def sweep(queries) do
    keys = queries |> Enum.flat_map(&chunk_keys/1) |> Enum.uniq()

    if length(keys) <= 4096 and length(queries) <= 256 do
      sweep(World.get_chunks(keys), queries, PluginManager.collision())
    else
      {:error, :oversized_character_batch}
    end
  catch
    :exit, _ -> {:error, :terrain_unavailable}
  end

  @doc """
  Sweeps bodies through these chunks. A result comes with a `Wyram.Character.Immersion`, as
  `{result, immersion}`, where the body ends up in a liquid.
  """
  @spec sweep([{{integer(), integer(), integer()}, binary()}], [State.query()], blocks()) ::
          {:ok, [State.result()]} | {:error, term()}
  def sweep(chunks, queries, %{immersion: immersion} = blocks) do
    with {:ok, results} <-
           Native.sweep_bodies(chunks, queries, blocks.noncolliding, blocks.surfaces),
         do: immerse(results, chunks, queries, immersion)
  end

  defp immerse(results, _chunks, _queries, %{fills: []}), do: {:ok, results}

  defp immerse(results, chunks, queries, %{fills: fills, kinds: kinds}) do
    bodies =
      Enum.zip_with(results, queries, fn result, {_, _, radius, height} ->
        {elem(result, 0), radius, height}
      end)

    with {:ok, depths} <- Native.immerse_bodies(chunks, bodies, fills) do
      {:ok,
       Enum.zip_with([results, bodies, depths], fn
         [result, _, nil] ->
           result

         [result, {_, _, height}, {liquid, depth}] ->
           {result, Immersion.new(kinds[liquid], depth, height)}
       end)}
    end
  end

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
