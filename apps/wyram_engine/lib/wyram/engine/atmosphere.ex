defmodule Wyram.Engine.Atmosphere do
  @moduledoc """
  A fixed footprint over immutable terrain. Neither distant chunks nor a
  timeline of past storms are needed to reconstruct a single observation.
  """
  alias Wyram.Engine.{Front, Native, Precipitation, Weather}
  import :math, only: [sin: 1, cos: 1]
  @step 96
  @reach 3
  @offsets [
    {0, 0},
    {-48, 0},
    {48, 0},
    {0, -48},
    {0, 48},
    {-384, 0},
    {384, 0},
    {-1536, 0},
    {1536, 0}
  ]

  def at(g, {x, y, z}, t, chosen) do
    [site] = sites(g, [{floor(x), floor(z)}])
    observe(g, site, y, t, chosen)
  end

  def sites(g, points) do
    taps = for {x, z} <- points, {dx, dz} <- @offsets, do: {bound(x + dx), bound(z + dz)}
    {:ok, columns} = Native.sample_world(g.resource, taps)
    Enum.zip(points, Enum.chunk_every(columns, length(@offsets)))
  end

  def grid(g, {x, _y, z}, t, chosen) do
    left = (floor(x / @step) - @reach) * @step
    north = (floor(z / @step) - @reach) * @step
    points = for j <- 0..7, i <- 0..7, do: {left + i * @step, north + j * @step}

    samples =
      for site = {_, [c | _]} <- sites(g, points) do
        w = observe(g, site, max(g.atmosphere, c.height) + 1, t, chosen)
        {{elem(site, 0), w}, [w.fog, w.fog_top, w.rain_clouds, w.water.source]}
      end

    flash =
      if rem(floor(t), 8) == 4 do
        Enum.find_value(samples, fn {{{a, b}, w}, _} ->
          if w.storm > 0.3 and abs(a - x) + abs(b - z) > 120, do: [a, hd(w.cloud_heights) + 32, b]
        end)
      end

    %{
      weather_origin: [left, north],
      weather_grid: Enum.map(samples, &elem(&1, 1)),
      weather_clock: t,
      cloud_flash: flash
    }
  end

  @doc "The six source basins in geological order, with moisture change from the previous age."
  def history(g, x, z) do
    g.resource
    |> Native.climate_history(x, z)
    |> Enum.with_index(1)
    |> Enum.map_reduce(nil, fn {sample, age}, last ->
      delta = if last, do: sample.moisture - last
      {Map.merge(sample, %{age: age, moisture_change: delta}), sample.moisture}
    end)
    |> elem(0)
  end

  def observe(g, {{x, z}, [c, w, e, n, s, ww, ee, west, east]}, y, t, chosen) do
    f = Front.at(g.seed, x, z, t)
    sea = g.atmosphere
    ground = max(sea, c.height)
    name = Enum.at(g.biome_names, c.land)
    [heat, wet | _] = c.climate
    [base, heaps, veils] = g.clouds
    day = cos((t - 840) / 1440 * 2 * :math.pi())
    shore = fn a -> unit((sea + 24 - a.height) / 48) end
    maritime = (shore.(w) + shore.(e) + shore.(n) + shore.(s)) / 4
    {u, v} = f.wind
    up = unit(0.5 + u / 6)
    supply = up * (shore.(ww) + shore.(west)) + (1 - up) * (shore.(ee) + shore.(east))

    ridge =
      up * max(w.height, max(ww.height, west.height)) +
        (1 - up) * max(e.height, max(ee.height, east.height))

    shadow = unit((ridge - ground) / 300)
    slope = (e.height - w.height) / 96
    cross = (s.height - n.height) / 96
    lift = clamp((slope * u + cross * v) / 6, -1.0, 1.0)
    bank = unit((w.height + e.height + n.height + s.height - 4 * ground) / 120)
    shade = if c.island, do: 1.0, else: 0.0
    current = sin(x / 3200 + z / 5000 + f.phase)
    belt = sin(z / 9200 + sin(x / 8200) * 0.42 + f.phase)
    warmth = 12 + 27 * (heat - 0.5) + 13 * belt + local_heat(name)

    temperature =
      warmth + day * (6 - 3 * maritime) + f.change - 0.064 * (ground - sea) - 2 * shade

    vapour =
      unit(
        0.1 + 0.62 * wet + supply * (0.145 + 0.055 * current) + recycle(name) + f.wet * 0.32 -
          0.31 * shadow
      )

    humidity =
      unit(
        vapour - day * 0.12 + 0.16 * lift - current * maritime * 0.12 + (ground - sea) * 0.00045
      )

    local_fog = unit((humidity - 0.76) * 4 + bank * (1 - day) * 0.28 + local_heat(name) * 0.014)
    weather = chosen || natural(f, humidity, lift, local_fog, shadow)
    cloud = Weather.clouded(weather)
    floor_y = max(sea + 32, round(base - 260 * cloud.rain_clouds - 115 * humidity + 72 * shadow))
    rain_base = min(heaps - 65, max(ground + 16, floor_y))
    heights = [rain_base, heaps + round(f.cell * 55), veils + round(f.cell * 110)]
    lapse = fn altitude -> temperature - 0.064 * (altitude - ground) end
    depth = rain_base - ground
    middle = lapse.(ground + depth / 2) + max(0, -day) * bank * 14

    water =
      Precipitation.fall(
        cloud.rain,
        humidity,
        depth,
        {lapse.(rain_base), middle, temperature},
        f.cell
      )

    surface = temperature + day * (1 - cloud.rain_clouds) * (4 - 2 * shade) - slope * 2

    interception = if c.island && elem(c.island, 1) < rain_base, do: 1.0, else: 0.0

    contact =
      Precipitation.contact(
        water,
        interception,
        cloud.fog * 0.025,
        unit((humidity - 0.93) * 10) * max(0, -day) * 0.02,
        surface
      )

    breeze = day * (shore.(w) - shore.(e)) * 2

    wind = [
      u * (1 - 0.55 * shadow) + breeze + slope * day,
      lift * 3 + shade * 1.8,
      v + cross * day
    ]

    roof = c.roof || -1_000_001
    realm = unit((y - roof) / 64)
    cloud = Map.new(cloud, fn {k, a} -> {k, a * realm} end)

    Map.merge(cloud, %{
      interval: [floor(t), floor(t) + 1],
      location: [x, ground, z],
      temperature: lapse.(max(y, ground)),
      ground_temperature: surface,
      humidity: humidity,
      vapour: vapour,
      front: f.kind,
      gust: f.gust,
      wind: wind,
      water: water,
      dust: dust(name, f.gust),
      contact: contact,
      cloud_heights: heights,
      fog_top: ground + 8 + 98 * cloud.fog + 32 * bank,
      fog_kind: mist(name, maritime, temperature, bank),
      rain: (water.liquid + water.frozen) * realm,
      salt_spray:
        if(maritime > 0 and maritime < 1 and ground - sea <= 32,
          do: maritime * (1 - shadow) * abs(u) / 12,
          else: 0.0
        ),
      terrain_height: ground,
      island: if(c.island, do: Tuple.to_list(c.island))
    })
  end

  defp natural(f, h, lift, fog, shadow) do
    chance = unit(f.wet * 1.35 + h * 0.88 + lift * 0.18 - 0.89 - shadow * 0.2)

    %{
      clouds: unit(0.12 + h * 0.44 + f.cloud * 0.68 + lift * 0.18),
      rain: chance,
      storm: unit((f.cell - 0.27) * 1.55),
      fog: fog
    }
  end

  defp local_heat(name), do: if(String.ends_with?(name, "firelands"), do: 14, else: 0)

  defp dust(name, gust) do
    cond do
      gust < 0.45 -> nil
      String.ends_with?(name, "firelands") -> :ash
      String.ends_with?(name, ["desert", "basins"]) -> :sand
      recycle(name) > 0 -> :pollen
      true -> nil
    end
  end

  @doc "Re-evaluate fall at first contact. Only the receiving surface gets the input."
  def receive_at(%{terrain_height: ground, cloud_heights: [base | _]} = w, y, heat) do
    depth = max(0, base - y)
    local = w.ground_temperature - 0.064 * (y - ground) + heat

    water =
      cond do
        y >= base ->
          Precipitation.fall(0.0, 0, 0, {0, 0, 0}, 0)

        abs(y - ground) < 3 ->
          w.water

        true ->
          air = w.temperature - 0.064 * (y - ground)

          Precipitation.fall(
            w.water.source,
            w.humidity,
            depth,
            {air - depth * 0.064, air - depth * 0.032, air},
            w.storm
          )
      end

    contact = Precipitation.contact(water, 0.0, w.contact.fog, w.contact.dew, local)
    %{w | contact: contact, ground_temperature: local, water: water}
  end

  @doc "The receiving block has already been checked for exposure by its region."
  def deposit(%{flame: id}, id, w, _, _), do: remove(w.contact.rain > 0.04 or w.contact.snow > 0)
  def deposit(%{snow: id}, id, w, _, _), do: remove(w.ground_temperature > 0)

  def deposit(%{puddle: id}, id, w, _, _),
    do: remove(w.contact.rain <= 0.04 and w.ground_temperature > 0)

  def deposit(%{ash: id}, id, w, _, _), do: remove(w.contact.rain > 0.04 or is_nil(w.dust))
  def deposit(%{sand: id}, id, w, _, _), do: remove(w.contact.rain > 0.04 or is_nil(w.dust))
  def deposit(%{full: id}, id, _, _, _), do: :keep

  def deposit(%{catcher: id, full: full}, id, w, _, _),
    do: if(w.contact.rain > 0.04, do: {:replace, full}, else: :keep)

  def deposit(ids, block, w, bolt, hollow) do
    wet = w.contact.rain > 0.04

    cond do
      bolt and not wet and MapSet.member?(ids.wood, block) -> {:above, ids.flame}
      w.contact.snow > 0.04 -> {:above, ids.snow}
      wet and hollow -> {:above, ids.puddle}
      drifting?(wet, w.dust) -> {:above, ids[w.dust]}
      true -> :keep
    end
  end

  defp drifting?(wet, dust), do: not wet and dust in [:ash, :sand]
  defp remove(true), do: {:replace, 0}
  defp remove(false), do: :keep

  defp recycle(name),
    do:
      if(String.ends_with?(name, ["forests", "woodland", "wetlands", "riverlands"]),
        do: 0.12,
        else: 0.0
      )

  defp mist(name, marine, temp, basin) do
    cond do
      temp < -12 -> :ice
      local_heat(name) > 0 -> :steam
      marine > 0.5 -> :sea
      String.ends_with?(name, "riverlands") -> :spray
      recycle(name) > 0 -> :forest
      basin > 0.2 -> :valley
      true -> :mountain
    end
  end

  defp bound(v), do: clamp(v, -1_000_000, 1_000_000)
  defp unit(v), do: clamp(v, 0.0, 1.0)
  defp clamp(v, lo, hi), do: min(hi, max(lo, v))
end
