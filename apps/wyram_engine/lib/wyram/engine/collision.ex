defmodule Wyram.Engine.Collision do
  @moduledoc "One packed collision query batch over immutable region-owned chunk snapshots."
  alias Wyram.Character.{Immersion, State}
  alias Wyram.Engine.CollisionProbe, warn: false
  alias Wyram.Engine.{Native, PluginManager, Surfaces}
  alias Wyram.Engine.World, warn: false

  @typedoc "What the handles of blocks mean for a body; see `BlockRegistry.tables/2`."
  @type blocks :: %{
          required(:noncolliding) => [pos_integer()],
          optional(:connecting) => [{pos_integer(), pos_integer(), [pos_integer()]}],
          required(:surfaces) => Surfaces.table(),
          optional(:passages) => Surfaces.passages(),
          required(:immersion) => %{fills: [tuple()], kinds: %{pos_integer() => map()}},
          optional(atom()) => term()
        }

  @near 1.0e-6

  defmacrop run_sweep(keys, queries, blocks) do
    if Mix.env() == :prod do
      quote do
        sweep(World.get_chunks(unquote(keys)), unquote(queries), unquote(blocks))
      end
    else
      quote do
        CollisionProbe.sweep(unquote(keys), unquote(queries), unquote(blocks))
      end
    end
  end

  if Mix.env() != :prod do
    def keys(queries, blocks) do
      border = if Map.get(blocks, :connecting, []) == [], do: 0, else: 1
      queries |> Enum.flat_map(&chunk_keys(&1, border)) |> Enum.uniq()
    end
  end

  @spec sweep([State.query()]) :: {:ok, [State.result()]} | {:error, term()}
  def sweep(queries) do
    blocks = PluginManager.collision()
    border = if Map.get(blocks, :connecting, []) == [], do: 0, else: 1
    keys = queries |> Enum.flat_map(&chunk_keys(&1, border)) |> Enum.uniq()

    if length(keys) <= 4096 and length(queries) <= 256 do
      run_sweep(keys, queries, blocks)
    else
      {:error, :oversized_character_batch}
    end
  catch
    :exit, _ -> {:error, :terrain_unavailable}
  end

  @doc """
  Sweeps bodies and looks along lines through these chunks. The result of a sweep comes with a
  `Wyram.Character.Immersion`, as `{result, immersion}`, where the body ends up in a liquid. Where
  it ends up in a block that slows it, the slowing comes around all that, as `{result, slowing}`.
  """
  @spec sweep([{{integer(), integer(), integer()}, binary()}], [State.query()], blocks()) ::
          {:ok, [State.result()]} | {:error, term()}
  def sweep(chunks, queries, %{immersion: immersion} = blocks) do
    with {:ok, results} <-
           Native.sweep_bodies(
             chunks,
             queries,
             blocks.noncolliding,
             blocks.surfaces,
             Map.get(blocks, :connecting, [])
           ),
         {:ok, immersed} <- immerse(results, chunks, queries, immersion),
         do: slow(immersed, results, chunks, queries, Map.get(blocks, :passages))
  end

  defp immerse(results, _chunks, _queries, %{fills: []}), do: {:ok, results}

  defp immerse(results, chunks, queries, %{fills: fills, kinds: kinds}) do
    with {:ok, depths} <- Native.immerse_bodies(chunks, bodies(results, queries), fills),
         do: {:ok, immersed(results, queries, depths, kinds)}
  end

  defp immersed([], [], [], _kinds), do: []

  defp immersed([result | results], [{:ray, _, _} | queries], depths, kinds),
    do: [result | immersed(results, queries, depths, kinds)]

  defp immersed([result | results], [_ | queries], [nil | depths], kinds),
    do: [result | immersed(results, queries, depths, kinds)]

  defp immersed([result | results], [{_, _, _, height} | queries], [depth | depths], kinds) do
    {liquid, depth} = depth
    result = {result, Immersion.new(kinds[liquid], depth, height)}
    [result | immersed(results, queries, depths, kinds)]
  end

  # Blocks that slow a body are found like liquids, in the same chunks.
  defp slow(immersed, _results, _chunks, _queries, passages)
       when passages == nil or passages.fills == [],
       do: {:ok, immersed}

  defp slow(immersed, results, chunks, queries, %{fills: fills, slowing: slowing}) do
    with {:ok, depths} <- Native.immerse_bodies(chunks, bodies(results, queries), fills),
         do: {:ok, slowed(immersed, queries, depths, slowing)}
  end

  defp slowed([], [], [], _slowing), do: []

  defp slowed([result | results], [{:ray, _, _} | queries], depths, slowing),
    do: [result | slowed(results, queries, depths, slowing)]

  defp slowed([result | results], [_ | queries], [nil | depths], slowing),
    do: [result | slowed(results, queries, depths, slowing)]

  # One block of a body, or all of a lower one, has to be in there for the full effect. So it begins
  # and ends gradually at the sides, and more of the same block above changes nothing.
  defp slowed([result | results], [{_, _, _, height} | queries], [{id, depth} | depths], slowing) do
    part = min(1.0, depth / min(1.0, height))
    [{result, slowing[id] * part} | slowed(results, queries, depths, slowing)]
  end

  # Where the bodies ended up. Lines have no depth.
  defp bodies(results, queries) do
    for {result, {_, _, radius, height}} <- Enum.zip(results, queries),
        do: {elem(result, 0), radius, height}
  end

  # A line can enter the block that it ends at, which is in the next chunk when it ends right between
  # two chunks.
  defp chunk_keys({:ray, {x, y, z}, by}, border),
    do: chunk_keys({{x, y - @near, z}, by, @near, 2 * @near}, border)

  defp chunk_keys({position, delta, radius, height}, border) do
    p = Tuple.to_list(position)
    d = Tuple.to_list(delta)
    lower = [-radius, 0.0, -radius]
    upper = [radius, height, radius]

    ranges =
      Enum.zip([p, d, lower, upper])
      |> Enum.map(fn {at, change, low, high} ->
        first = floor((min(at, at + change) + low - border) / 16)
        last = floor((max(at, at + change) + high + border) / 16)
        first..last
      end)

    [xs, ys, zs] = ranges
    for x <- xs, y <- ys, z <- zs, do: {x, y, z}
  end
end
