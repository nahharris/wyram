defmodule Wyram.Engine.DistantTerrain do
  @moduledoc """
  Plans and requests the coarse terrain around the player and beyond the loaded chunks.

  Distant terrain is drawn in rings. The first one also covers the area of the loaded
  chunks, and the client leaves out every place where it can draw a chunk. Each further
  ring reaches twice as far as the one inside it, with cells twice as wide. A tile is 32
  cells wide and named by its cell size and position in tiles. Tiles come from the world
  generator and the saved edits: they create no regions and take no part in simulation. A
  tile is made again shortly after an edit inside it.

  Distances are in chunk columns.
  """
  alias Wyram.Engine.{Native, PluginManager, Submerged, World}

  @default_rings 3
  @most_rings 5
  @most_reach 352
  # Distant terrain always reaches this many chunks.
  @least_reach 22
  @batch 4
  # How far past the edges of its ring a tile is prepared or kept, so that it is ready
  # when the player gets there and is not requested again on the way back.
  @prepare 3
  @keep 6

  # Edits often come in groups, so tiles wait this long before they are made again.
  @refresh_ms 1_000

  defstruct rings: [],
            center: nil,
            pending: [],
            sent: MapSet.new(),
            tasks: %{},
            limit: 2,
            # Tiles with edits since they were made, and those now due to be made again.
            changed: MapSet.new(),
            outdated: []

  @type key :: {cell :: pos_integer(), integer(), integer()}
  @type ring :: {cell :: pos_integer(), first :: number(), last :: number()}

  if Mix.env() == :prod do
    def ring_count(near), do: max(@default_rings, least_rings(near))
  else
    def ring_count(near), do: ring_count(near, System.get_env("WYRAM_DISTANT_RINGS"))
  end

  @doc "The number of rings to begin with. The client asks for another one if it wants."
  @spec ring_count(pos_integer(), String.t() | nil) :: 1..5
  def ring_count(near, value) do
    count =
      case Integer.parse(value || "") do
        {count, ""} when count in 0..@most_rings -> count
        _ -> @default_rings
      end

    fit(near, count)
  end

  @doc """
  The fewest rings around a near radius. They reach at least 352 blocks, so the ground stays
  in sight from high above. The client applies the same rule in `rings.rs`, and
  `verification/lean/Near.lean` proves it.
  """
  @spec least_rings(pos_integer()) :: 1..4
  def least_rings(near) when near * 2 >= @least_reach, do: 1
  def least_rings(near) when near * 4 >= @least_reach, do: 2
  def least_rings(near) when near * 8 >= @least_reach, do: 3
  def least_rings(_near), do: 4

  @doc "The highest ring that fits within 352 chunks."
  def most_rings(near) when near * 32 <= @most_reach, do: @most_rings
  def most_rings(near) when near * 16 <= @most_reach, do: 4
  def most_rings(_near), do: 3

  def fit(near, count), do: count |> max(least_rings(near)) |> min(most_rings(near))

  @spec rings(pos_integer(), 0..5) :: [ring()]
  def rings(near, count),
    do:
      for(
        ring <- 1..min(count, most_rings(near))//1,
        do: {2 ** ring, first(near, ring), near * 2 ** ring}
      )

  defp first(_near, 1), do: 0
  defp first(near, ring), do: near * 2 ** (ring - 1)

  def new(near, count), do: %__MODULE__{rings: rings(near, count)}

  defp plan(near, count, detail) when detail > near and count > 0,
    do: [{1, 0, detail} | rings(detail, count)]

  defp plan(near, count, _detail), do: rings(near, count)

  @doc "Changes the view distance. Tiles stay until the next `move/2` finds them unneeded."
  def resize(stream, near, count, detail \\ nil),
    do: %{stream | rings: plan(near, count, detail || near), center: nil}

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
        ring = List.keyfind(stream.rings, cell, 0)
        ring != nil and within?(ring, extent(key, center), @keep)
      end)

    sent = MapSet.new(kept)
    busy = for {_, %{keys: keys}} <- stream.tasks, key <- keys, into: MapSet.new(), do: key
    pending = Enum.reject(wanted, &(MapSet.member?(sent, &1) or MapSet.member?(busy, &1)))

    # In flight, fill newly exposed ground before refining places already covered.
    # Keep the nearest tiles first within each ring and on initial load.
    pending =
      if match?([{1, _, _} | _], stream.rings) and MapSet.size(sent) > 0,
        do: Enum.sort_by(pending, &elem(&1, 0), :desc),
        else: pending

    outdated = Enum.filter(stream.outdated, &MapSet.member?(sent, &1))

    {%{stream | center: center, pending: pending, sent: sent, outdated: outdated}, forgotten}
  end

  @doc """
  Notes an edited chunk. The calling process receives `:refresh_distant` once the tiles
  that show it are due, and then calls `refresh/1`.
  """
  def changed(stream, {cx, _, cz}) do
    # Tiles also hold the nearest cells of their neighbors.
    keys =
      for {cell, _, _} <- stream.rings,
          margin = div(cell + 15, 16),
          x <- [cx - margin, cx, cx + margin],
          z <- [cz - margin, cz, cz + margin],
          key = {cell, Integer.floor_div(x, 2 * cell), Integer.floor_div(z, 2 * cell)},
          MapSet.member?(stream.sent, key) or busy?(stream, key),
          into: stream.changed,
          do: key

    if MapSet.size(stream.changed) == 0 and MapSet.size(keys) > 0, do: schedule_refresh()
    %{stream | changed: keys}
  end

  @doc "Queues changed tiles. Those still being made wait, as they may lack the edit."
  def refresh(stream) do
    {busy, ready} = Enum.split_with(stream.changed, &busy?(stream, &1))
    if busy != [], do: schedule_refresh()
    ready = Enum.filter(ready, &MapSet.member?(stream.sent, &1))
    %{stream | changed: MapSet.new(busy), outdated: Enum.uniq(stream.outdated ++ ready)}
  end

  defp schedule_refresh, do: Process.send_after(self(), :refresh_distant, @refresh_ms)

  defp busy?(stream, key), do: Enum.any?(stream.tasks, fn {_, %{keys: keys}} -> key in keys end)

  @doc "Starts bounded tasks for missing tiles, then for outdated ones."
  def dispatch(stream, fetch \\ &generate/2)
  def dispatch(%{pending: [], outdated: []} = stream, _), do: stream

  def dispatch(%{tasks: tasks, limit: limit} = stream, _) when map_size(tasks) >= limit,
    do: stream

  def dispatch(stream, fetch) do
    # A long flight can keep the initial queue busy past the refresh deadline.
    queue =
      if stream.outdated == [] or
           (stream.pending != [] and not match?([{1, _, _} | _], stream.rings)),
         do: :pending,
         else: :outdated

    [{cell, _, _} | _] = keys = Map.fetch!(stream, queue)

    batch =
      keys
      |> Stream.take_while(&(elem(&1, 0) == cell))
      |> Enum.take(@batch)

    task =
      Task.Supervisor.async_nolink(Wyram.Engine.StreamSupervisor, fn ->
        {:ok, tiles} = fetch.(cell, Enum.map(batch, fn {_, x, z} -> {x, z} end))
        {:distant, Enum.map(tiles, fn {{x, z}, data} -> {{cell, x, z}, data} end)}
      end)

    tasks = Map.put(stream.tasks, task.ref, %{task: task, keys: batch})
    stream = Map.put(stream, queue, Enum.drop(keys, length(batch)))
    dispatch(%{stream | tasks: tasks}, fetch)
  end

  @doc "Accepts a finished task. Returns the tiles to send."
  def complete(stream, ref, {:distant, tiles}) do
    case Map.pop(stream.tasks, ref) do
      {nil, _} ->
        {stream, []}

      {_, tasks} ->
        Process.demonitor(ref, [:flush])

        tiles =
          Enum.filter(tiles, fn {{cell, _, _} = key, _} ->
            ring = List.keyfind(stream.rings, cell, 0)

            MapSet.member?(stream.sent, key) or
              (ring != nil and within?(ring, extent(key, stream.center), @prepare))
          end)

        sent = Enum.reduce(tiles, stream.sent, fn {key, _}, sent -> MapSet.put(sent, key) end)
        {%{stream | tasks: tasks, sent: sent}, tiles}
    end
  end

  def cancel(stream) do
    Enum.each(stream.tasks, fn {ref, %{task: task}} ->
      Process.exit(task.pid, :kill)
      Process.demonitor(ref, [:flush])
    end)

    %{
      stream
      | tasks: %{},
        pending: [],
        sent: MapSet.new(),
        center: nil,
        changed: MapSet.new(),
        outdated: []
    }
  end

  defp generate(cell, keys) do
    edits = keys |> Enum.flat_map(&regions(cell, &1)) |> Enum.uniq() |> World.edited_chunks()
    submerged = Submerged.liquids(PluginManager.liquids())
    Native.distant_tiles(World.generation().resource, cell, keys, edits, submerged)
  end

  # Regions under a tile and the cells around it.
  defp regions(cell, {x, z}) do
    margin = div(cell + 15, 16)

    span = fn at ->
      first = at * 2 * cell - margin
      last = (at + 1) * 2 * cell + margin - 1
      Integer.floor_div(first, 4)..Integer.floor_div(last, 4)
    end

    for rx <- span.(x), rz <- span.(z), do: {rx, rz}
  end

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
