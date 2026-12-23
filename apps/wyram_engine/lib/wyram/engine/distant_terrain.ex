defmodule Wyram.Engine.DistantTerrain do
  @moduledoc """
  Plans and requests the coarse terrain that surrounds the loaded chunks.

  Terrain beyond the near view is drawn in rings. Each ring reaches twice as far as the
  one inside it, with cells twice as wide. A tile is 32 cells wide and named by its cell
  size and position in tiles. Tiles come straight from the world generator: they create
  no regions, take no part in simulation and do not show edits.

  Distances are in chunk columns.
  """
  alias Wyram.Engine.{Native, World}

  @default_rings 1
  @batch 4
  # How far past the edges of its ring a tile is prepared or kept, so that it is ready
  # when the player gets there and is not requested again on the way back.
  @prepare 3
  @keep 6

  defstruct rings: [], center: nil, pending: [], sent: MapSet.new(), tasks: %{}, limit: 2

  @type key :: {cell :: pos_integer(), integer(), integer()}
  @type ring :: {cell :: pos_integer(), first :: number(), last :: number()}

  def ring_count(value \\ System.get_env("WYRAM_DISTANT_RINGS")) do
    case Integer.parse(value || "") do
      {count, ""} when count in 0..4 -> count
      _ -> @default_rings
    end
  end

  @spec rings(pos_integer(), 0..4) :: [ring()]
  def rings(near, count),
    do: for(ring <- 1..count//1, do: {2 ** ring, near * 2 ** (ring - 1), near * 2 ** ring})

  def new(near, count), do: %__MODULE__{rings: rings(near, count)}

  @doc "Tiles needed around a chunk column, nearest first."
  @spec keys({integer(), integer()}, [ring()]) :: [key()]
  def keys(center, rings) do
    rings
    |> Enum.flat_map(&ring_keys(&1, center))
    |> Enum.sort_by(&{distance(&1, center), &1})
  end

  @doc "Distance from a chunk column to the nearest part of a tile."
  def distance(key, center), do: key |> extent(center) |> elem(0)

  @doc "Follows the player. Returns the tiles that the client no longer needs."
  def move(%{center: center} = stream, center), do: {stream, []}

  def move(stream, center) do
    wanted = keys(center, stream.rings)

    {kept, forgotten} =
      Enum.split_with(stream.sent, fn {cell, _, _} = key ->
        within?(Enum.find(stream.rings, &(elem(&1, 0) == cell)), extent(key, center), @keep)
      end)

    sent = MapSet.new(kept)
    busy = for {_, %{keys: keys}} <- stream.tasks, key <- keys, into: MapSet.new(), do: key
    pending = Enum.reject(wanted, &(MapSet.member?(sent, &1) or MapSet.member?(busy, &1)))
    {%{stream | center: center, pending: pending, sent: sent}, forgotten}
  end

  @doc "Starts bounded generation tasks for the nearest missing tiles."
  def dispatch(stream, fetch \\ &generate/2)
  def dispatch(%{pending: []} = stream, _), do: stream

  def dispatch(%{tasks: tasks, limit: limit} = stream, _) when map_size(tasks) >= limit,
    do: stream

  def dispatch(%{pending: [{cell, _, _} | _]} = stream, fetch) do
    batch =
      stream.pending
      |> Stream.take_while(&(elem(&1, 0) == cell))
      |> Enum.take(@batch)

    task =
      Task.Supervisor.async_nolink(Wyram.Engine.StreamSupervisor, fn ->
        {:ok, tiles} = fetch.(cell, Enum.map(batch, fn {_, x, z} -> {x, z} end))
        {:distant, Enum.map(tiles, fn {{x, z}, data} -> {{cell, x, z}, data} end)}
      end)

    tasks = Map.put(stream.tasks, task.ref, %{task: task, keys: batch})
    dispatch(%{stream | pending: Enum.drop(stream.pending, length(batch)), tasks: tasks}, fetch)
  end

  @doc "Accepts a finished task. Returns the tiles to send."
  def complete(stream, ref, {:distant, tiles}) do
    case Map.pop(stream.tasks, ref) do
      {nil, _} ->
        {stream, []}

      {_, tasks} ->
        Process.demonitor(ref, [:flush])
        wanted = MapSet.new(keys(stream.center, stream.rings))
        tiles = Enum.filter(tiles, fn {key, _} -> MapSet.member?(wanted, key) end)
        sent = Enum.reduce(tiles, stream.sent, fn {key, _}, sent -> MapSet.put(sent, key) end)
        {%{stream | tasks: tasks, sent: sent}, tiles}
    end
  end

  def cancel(stream) do
    Enum.each(stream.tasks, fn {ref, %{task: task}} ->
      Process.exit(task.pid, :kill)
      Process.demonitor(ref, [:flush])
    end)

    %{stream | tasks: %{}, pending: [], sent: MapSet.new(), center: nil}
  end

  defp generate(cell, keys), do: Native.distant_tiles(World.generation().resource, cell, keys)

  defp ring_keys({cell, _, last} = ring, {cx, cz} = center) do
    width = 2 * cell
    reach = last + @prepare

    for x <- Integer.floor_div(cx - reach, width)..Integer.floor_div(cx + reach, width),
        z <- Integer.floor_div(cz - reach, width)..Integer.floor_div(cz + reach, width),
        key = {cell, x, z},
        within?(ring, extent(key, center), @prepare),
        do: key
  end

  defp within?({_, first, last}, {nearest, farthest}, margin),
    do: farthest >= first - margin and nearest <= last + margin

  # Distances to the nearest and farthest chunk column of a tile.
  defp extent({cell, x, z}, {cx, cz}) do
    width = 2 * cell
    {near_x, far_x} = offsets(x * width - cx, width)
    {near_z, far_z} = offsets(z * width - cz, width)

    {:math.sqrt(near_x * near_x + near_z * near_z), :math.sqrt(far_x * far_x + far_z * far_z)}
  end

  defp offsets(first, width) do
    last = first + width - 1
    near = if first <= 0 and last >= 0, do: 0, else: min(abs(first), abs(last))
    {near, max(abs(first), abs(last))}
  end
end
