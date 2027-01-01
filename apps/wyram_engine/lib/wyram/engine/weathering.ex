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

    {:ok, ids}
  end

  @impl true
  def handle_info(:tick, ids) do
    case ClientPort.snapshot() do
      %{connected: true, player: %{x: x, y: y, z: z}} ->
        {g, time, mode} = Sky.snapshot()

        case tick(g, {floor(x), floor(y), floor(z)}, time, mode, ids) do
          nil -> :ok
          hit -> send(ClientPort, {:strike, hit})
        end

      _ ->
        :ok
    end

    Process.send_after(self(), :tick, 1000)
    {:noreply, ids}
  end

  def palette(blocks) do
    ids = %{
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
      id == blocks["wyram:snow_cover"] -> blocks["wyram:laid_snow"]
      id == blocks["wyram:blown_sand"] -> blocks["wyram:laid_sand"]
      id == blocks["wyram:blown_ash"] -> blocks["wyram:laid_ash"]
      true -> id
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

    active =
      Enum.filter(sites, fn {_, [c | _]} ->
        abs(y - max(c.height, g.atmosphere)) < 56 or
          (c.island != nil and abs(y - elem(c.island, 1)) < 56)
      end)

    {:ok, heights} = Native.surface_heights(g.resource, Enum.map(active, &elem(&1, 0)))
    strike = if rem(turn, 8) == 0, do: :erlang.phash2({g.seed, turn}, 16)

    active
    |> Enum.zip(heights)
    |> Enum.with_index()
    |> Enum.reduce(nil, fn {{{{a, b}, _} = site, h}, index}, bolt ->
      w = Atmosphere.observe(g, site, h, time, Sky.preset(mode))
      {top, sample} = receiver(w, h - 1)
      hit = index == strike and w.storm > 0.2

      case World.weather({a, top, b}, ids, sample, hit) do
        {:hit, top} -> [a + 0.5, top + 1.0, b + 0.5]
        _ -> bolt
      end
    end)
  end

  # Only an island below this deck receives its precipitation.
  defp receiver(%{island: [_, top], cloud_heights: [base | _]} = w, ground) when top < base do
    {max(top, ground), w}
  end

  defp receiver(w, ground), do: {ground, w}
end
