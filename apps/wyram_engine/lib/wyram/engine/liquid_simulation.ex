defmodule Wyram.Engine.LiquidSimulation do
  @moduledoc """
  Coordinates bounded neighborhood snapshots; regions own cells and pending work.

  Only regions with due work are visited, so flow speed does not depend on how much
  of the world is loaded.
  """
  use GenServer
  alias Wyram.Engine.{LiquidFlow, PluginManager, World}

  @sides [{1, 0, 0}, {-1, 0, 0}, {0, 0, 1}, {0, 0, -1}]
  @interval 100
  @region_budget 8
  @cell_budget 64

  def start_link(_), do: GenServer.start_link(__MODULE__, [], name: __MODULE__)
  def changed(positions, delay), do: GenServer.cast(__MODULE__, {:changed, positions, delay})

  def affected({x, y, z} = position) do
    [
      position,
      {x, y + 1, z},
      {x, y - 1, z}
      | Enum.flat_map(@sides, fn {dx, _, dz} -> [{x + dx, y, z + dz}, {x + dx, y + 1, z + dz}] end)
    ]
  end

  @doc "Regions to advance now, longest waiting first."
  @spec select(%{region => integer()}, integer(), pos_integer()) :: [region]
        when region: {integer(), integer()}
  def select(active, now, budget) do
    active
    |> Enum.filter(fn {_, due} -> due <= now end)
    |> Enum.sort_by(fn {region, due} -> {due, region} end)
    |> Enum.take(budget)
    |> Enum.map(&elem(&1, 0))
  end

  @impl true
  def init(_) do
    Enum.each(regions(), fn {_key, pid} -> GenServer.cast(pid, :seed_liquids) end)
    Process.send_after(self(), :tick, @interval)
    {:ok, %{table: PluginManager.liquids(), active: %{}}}
  end

  @impl true
  def handle_cast({:changed, positions, delay}, state) do
    scheduled =
      positions
      |> Enum.flat_map(&affected/1)
      |> Enum.uniq()
      |> World.schedule_liquids(System.monotonic_time(:millisecond) + delay)

    {:noreply, %{state | active: Enum.into(scheduled, state.active)}}
  end

  @impl true
  def handle_info(:tick, state) do
    now = System.monotonic_time(:millisecond)

    {positions, active} =
      state.active
      |> select(now, @region_budget)
      |> Enum.flat_map_reduce(state.active, &take_frontier(&1, now, &2))

    advance(positions, state.table)
    Process.send_after(self(), :tick, @interval)
    {:noreply, %{state | active: active}}
  end

  defp regions do
    Registry.select(Wyram.Engine.RegionRegistry, [{{:"$1", :"$2", :_}, [], [{{:"$1", :"$2"}}]}])
  end

  defp take_frontier(region, now, active) do
    case World.liquid_frontier(region, now, @cell_budget) do
      {positions, nil} -> {positions, Map.delete(active, region)}
      {positions, due} -> {positions, Map.put(active, region, due)}
    end
  catch
    :exit, _ -> {[], Map.delete(active, region)}
  end

  defp advance([], _table), do: :ok

  defp advance(positions, table) do
    samples = positions |> Enum.flat_map(&neighborhood/1) |> Enum.uniq() |> World.get_blocks()

    edits =
      Enum.flat_map(positions, fn {x, y, z} = position ->
        id = samples[position]

        sides =
          Enum.map(@sides, fn {dx, _, dz} ->
            {samples[{x + dx, y, z + dz}], samples[{x + dx, y - 1, z + dz}]}
          end)

        next = LiquidFlow.next(id, samples[{x, y + 1, z}], sides, table)
        if next == id, do: [], else: [{position, id, next}]
      end)

    World.apply_liquid_edits(edits)
  catch
    :exit, _ -> changed(positions, @interval)
  end

  defp neighborhood({x, y, z} = position) do
    [
      position,
      {x, y + 1, z}
      | Enum.flat_map(@sides, fn {dx, _, dz} -> [{x + dx, y, z + dz}, {x + dx, y - 1, z + dz}] end)
    ]
  end
end
