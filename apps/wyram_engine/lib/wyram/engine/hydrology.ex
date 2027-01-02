defmodule Wyram.Engine.Hydrology do
  @moduledoc "Local conditions on ordinary water. The clock counts accepted active visits only."

  alias Wyram.Engine.Native

  # A single printable byte indexes the local palette at each of 32×32
  # sites. The same fixed world lattice covers both terrain renderers.
  def grid(g, left, north, step) do
    points = for j <- -12..19, i <- -12..19, do: {bound(left + i * step), bound(north + j * step)}
    {:ok, columns} = Native.sample_world(g.resource, points)
    names = List.to_tuple(g.biome_names)
    colors = Enum.map(columns, &optics(elem(names, &1.land), &1.drainage))
    palette = Enum.uniq(colors)
    lookup = palette |> Enum.with_index(?A) |> Map.new()
    {palette, for(color <- colors, into: <<>>, do: <<Map.fetch!(lookup, color)>>)}
  end

  defp bound(n), do: max(-1_000_000, min(1_000_000, n))

  @doc "Standing conditions for ecology, sampled independently of rainfall this tick."
  def habitat(%{drainage: d, height: height, climate: [_, rain | _]}, name) do
    groundwater = if d.aquifer, do: height - d.aquifer
    bank = if groundwater, do: max(0.0, 1.0 - groundwater / 28), else: 0.0
    wet = if d.level || d.marsh, do: 1.0, else: max(bank, d.influence)
    [_, _, _, clarity] = optics(name, d)

    d
    |> Map.take([:ocean, :supply, :lake, :marsh, :level, :closed, :abandoned, :sediment])
    |> Map.merge(%{
      groundwater_depth: groundwater,
      moisture: max(rain, wet),
      salinity: salinity(d, name),
      clarity: clarity
    })
  end

  def habitat(_, _), do: %{}

  defp salinity(%{ocean: true}, _), do: :marine
  defp salinity(%{closed: true, lake: true}, "wyram:salt_basins"), do: :hypersaline
  defp salinity(%{estuary: true}, _), do: :brackish
  defp salinity(%{delta: true}, _), do: :brackish
  defp salinity(_, _), do: :fresh

  # Linear light and underwater visibility in blocks. The renderer interpolates
  # on the world lattice, independently of which biome contains the camera.
  def optics(_, %{estuary: true}), do: [0.037, 0.23, 0.235, 16.0]
  def optics(_, %{delta: true}), do: [0.18, 0.17, 0.092, 8.0]

  def optics(name, water) do
    cond do
      water[:marsh] -> [0.14, 0.155, 0.051, 7.0]
      water[:glacial] -> [0.24, 0.55, 0.58, 13.0]
      water[:closed] && water[:lake] -> [0.29, 0.47, 0.40, 19.0]
      water[:ocean] -> marine(name)
      match?(%{supply: s, lake: false} when s > 270, water) -> [0.20, 0.19, 0.092, 10.0]
      true -> inland(name)
    end
  end

  defp marine(name) do
    cond do
      String.contains?(name, "kelp") -> [0.028, 0.21, 0.17, 20.0]
      String.contains?(name, "reef") -> [0.041, 0.40, 0.46, 37.0]
      true -> [0.018, 0.116, 0.31, 32.0]
    end
  end

  defp inland(name) do
    cond do
      String.contains?(name, ["karst", "limestone", "sinklands"]) -> [0.04, 0.35, 0.37, 46.0]
      String.contains?(name, ["ice", "snow"]) -> [0.17, 0.38, 0.49, 30.0]
      String.contains?(name, ["marsh", "fen", "wetland"]) -> [0.13, 0.16, 0.061, 9.0]
      String.contains?(name, ["desert", "badland"]) -> [0.26, 0.166, 0.086, 12.0]
      String.contains?(name, ["forest", "wood", "jungle"]) -> [0.04, 0.19, 0.138, 17.0]
      true -> [0.039, 0.23, 0.32, 26.0]
    end
  end

  @doc "A sweep returns within 28 ticks. Missing one restarts the interval."
  def ice(stage, degrees, history, now) do
    case {stage, degrees <= 0} do
      {:water, true} -> {:forming, {:forming, 0, now}}
      {:forming, true} -> wait(:forming, history, now, 120, :solid)
      {:solid, false} -> {:cracked, {:cracked, 0, now}}
      {:cracked, false} -> wait(:cracked, history, now, 30, :clear)
      {bearing, true} when bearing in [:solid, :cracked] -> {:solid, nil}
      _ -> {:clear, nil}
    end
  end

  defp wait(stage, history, now, seconds, next) do
    age =
      case history do
        {^stage, age, last} when (now - last) in 1..30 -> age + now - last
        _ -> 0
      end

    if age >= seconds, do: {next, nil}, else: {stage, {stage, age, now}}
  end
end
