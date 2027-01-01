defmodule Wyram.Engine.Weathering do
  @moduledoc """
  Sample one small set of exposed columns per active tick. The region which
  owns a column resolves its last edit, shelter and deposition together.
  """
  use GenServer
  alias Wyram.Engine.{Atmosphere, ClientPort, Native, PluginManager, Sky, World}

  def start_link(_), do: GenServer.start_link(__MODULE__, nil, name: __MODULE__)

  @impl true
  def init(_) do
    ids = palette(PluginManager.blocks())

    if ids && Map.get(World.generation(), :atmosphere),
      do: Process.send_after(self(), :tick, 1000)

    {:ok, {ids, []}}
  end

  @doc "Last accepted water handoffs, each for one active second. Reading does not advance the weather."
  def contacts, do: GenServer.call(__MODULE__, :contacts)

  @impl true
  def handle_call(:contacts, _from, {_, recent} = state), do: {:reply, recent, state}

  @impl true
  def handle_info(:tick, {ids, _}) do
    samples =
      case ClientPort.snapshot() do
        %{connected: true, player: %{x: x, y: y, z: z}} ->
          {g, time, mode} = Sky.snapshot()

          tick(g, {floor(x), floor(y), floor(z)}, time, mode, ids)

        _ ->
          []
      end

    for %{strike: true, location: [x, top, z]} <- samples do
      send(ClientPort, {:strike, [x + 0.5, top + 1.0, z + 0.5]})
    end

    Process.send_after(self(), :tick, 1000)
    {:noreply, {ids, samples}}
  end

  def palette(blocks) do
    ids = %{
      thaw: blocks["wyram:thawing_snow"],
      snow: blocks["wyram:snow_cover"],
      sand: blocks["wyram:blown_sand"],
      ash: blocks["wyram:blown_ash"],
      puddle: blocks["wyram:puddle"],
      flame: blocks["wyram:storm_fire"],
      catcher: blocks["wyram:rain_catcher"],
      full: blocks["wyram:filled_catcher"]
    }

    if Enum.all?(Map.values(ids)) do
      wood =
        for {id, n} <- blocks,
            String.ends_with?(id, ["wood", "log", "bark", "leaves", "branch"]),
            not String.contains?(id, ["petrified", "stone"]),
            into: MapSet.new(),
            do: n

      heat =
        for {id, n} <- blocks,
            String.ends_with?(id, ["lava", "magma", "hot_spring", "steamstone", "storm_fire"]),
            into: MapSet.new(),
            do: n

      Map.merge(ids, %{wood: wood, heat: heat})
    end
  end

  # A placed layer uses a permanent handle, even if picked from a drift.
  def placed(blocks, id) do
    cond do
      id in [blocks["wyram:snow_cover"], blocks["wyram:thawing_snow"]] ->
        blocks["wyram:laid_snow"]

      id == blocks["wyram:blown_sand"] ->
        blocks["wyram:laid_sand"]

      id == blocks["wyram:blown_ash"] ->
        blocks["wyram:laid_ash"]

      true ->
        id
    end
  end

  def tick(g, {x, y, z}, time, mode, ids) do
    turn = floor(time)
    # Sweep the square around the dwarf without keeping a queue of missed work.
    points =
      for i <- 0..15,
          index = Integer.mod(turn * 16 + i, 441),
          a = x + rem(index, 21) - 10,
          b = z + div(index, 21) - 10,
          abs(a) <= 1_000_000 and abs(b) <= 1_000_000,
          do: {a, b}

    sites = Atmosphere.sites(g, points)

    active = Enum.filter(sites, &nearby?(&1, y, g.atmosphere))
    {:ok, heights} = Native.surface_heights(g.resource, Enum.map(active, &elem(&1, 0)))
    strike = if rem(turn, 8) == 0, do: :erlang.phash2({g.seed, turn}, 16)

    requests =
      for {{{{a, b}, _} = site, h}, index} <- Enum.with_index(Enum.zip(active, heights)) do
        w = Atmosphere.observe(g, site, h, time, Sky.preset(mode))

        top =
          case w.island do
            [_, level] when level < hd(w.cloud_heights) -> max(level, h - 1)
            _ -> h - 1
          end

        {{a, top, b}, w, index == strike and w.storm > 0.2}
      end

    resolve(requests, ids)
  end

  defp nearby?({_, [column | _]}, y, sea) do
    abs(y - max(column.height, sea)) < 56 or
      (column.island != nil and abs(y - elem(column.island, 1)) < 56)
  end

  @sides [{0, 0}, {-1, 0}, {1, 0}, {0, -1}, {0, 1}]
  @doc "Return the actual first contacts accepted by the owners, including intercepted amounts."
  def resolve(requests, ids) do
    intervals =
      for {{x, h, z}, w, _} <- requests,
          {dx, dz} <- @sides,
          do: {x + dx, h - 33, z + dz, max(h + 1, hd(w.cloud_heights))}

    {stamps, cells} = World.weather_snapshot(Enum.uniq(intervals))
    liquids = PluginManager.liquids()
    readings = Enum.flat_map(requests, &exposure(&1, ids, cells, liquids))
    edits = for {_, _, edit} <- readings, edit != nil, do: edit
    accepted = World.weather_apply(stamps, edits)
    for {pos, sample, _} <- readings, World.accepted_weather?(accepted, pos), do: sample
  end

  defp exposure({{x, h, z}, w, bolt}, ids, cells, liquids) do
    # An absent natural surface cannot establish exposure underground.
    ceiling = hd(w.cloud_heights) - 1

    top =
      Enum.find(ceiling..(h - 32)//-1, fn y ->
        Map.get(cells, {x, y, z}, if(y <= h, do: nil, else: 0)) != 0
      end)

    with true <- is_integer(top), id when is_integer(id) <- cells[{x, top, z}] do
      pos = {x, top, z}
      above = {x, top + 1, z}
      heat = nearby_heat(cells, pos, ids.heat)
      w = Atmosphere.receive_at(w, top, heat)
      sample = Map.merge(w, %{strike: bolt, receiver: id})
      action = Atmosphere.deposit(ids, id, w, bolt, hollow?(cells, above))
      change = change(action, {pos, id}, above, cells, liquids)
      [{pos, sample, change}]
    else
      _ -> []
    end
  end

  defp change({:replace, next}, {pos, id}, _, _, _), do: {pos, id, next}

  defp change({:above, next}, {_, id}, above, cells, liquids) do
    if cells[above] == 0 and not Map.has_key?(liquids, id), do: {above, 0, next}
  end

  defp change(_, _, _, _, _), do: nil

  defp nearby_heat(cells, {x, y, z}, hot) do
    nearby = for {dx, dz} <- @sides, do: cells[{x + dx, y, z + dz}]
    if Enum.any?([cells[{x, y - 1, z}] | nearby], &MapSet.member?(hot, &1)), do: 28, else: 0
  end

  defp hollow?(cells, {x, y, z}) do
    Enum.all?(tl(@sides), fn {dx, dz} -> Map.get(cells, {x + dx, y, z + dz}, 0) != 0 end)
  end
end
