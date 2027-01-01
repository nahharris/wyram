defmodule Wyram.Engine.Front do
  @moduledoc """
  A front is sampled in moving coordinates. A band has a leading edge, a
  trailing edge and a crosswind extent. The clock never advances a particle.
  """
  import :math, only: [sin: 1, cos: 1]
  @kinds {:cold, :warm, :dry, :stationary}

  def at(seed, x, z, t) do
    phase = rem(seed, 997) * 0.013
    belt = sin(z / 13_000 + phase + 0.22 * sin(x / 8100))
    east = (1 + tanh(7 * belt)) / 2
    westward = band(seed, -x, z, t, 1)
    eastward = band(seed, x, z, t, 0)
    {front, direction} = if east > 0.5, do: {eastward, 1}, else: {westward, -1}
    mix = fn key -> westward[key] + (eastward[key] - westward[key]) * east end
    # Occasional reversals travel against the prevailing current.
    reverse = band(seed, -direction * x, z, t, 2)
    turn = unit(3 * sin(t / 900 + z / 1900 + phase) - 1.9) * abs(2 * east - 1)
    flow = (2 * east - 1) * (1 - 2 * turn)
    local = cell(seed, x, z, t)
    ahead = cell(seed, x, z, t + 30)
    edge = max(unit((ahead - local) * 2), mix.(:gust) * (1 - turn) + reverse.gust * turn)
    cover = mix.(:cover) * (1 - turn) + reverse.cover * turn
    wet = mix.(:wet) * (1 - turn) + reverse.wet * turn
    energy = max(local, mix.(:energy) * (1 - turn) + reverse.energy * turn)
    speed = 2.8 + 6 * edge + 4 * energy

    %{
      kind: if(turn > 0.5, do: reverse.kind, else: front.kind),
      gust: edge,
      cell: energy,
      cloud: max(cover, local),
      wet: max(wet, local),
      prevailing: east,
      phase: phase,
      wind: {flow * speed, 1.2 + sin(x / 1700 + t / 117) + edge * 2},
      change: mix.(:change) * (1 - turn) + reverse.change * turn
    }
  end

  defp tanh(v), do: :math.tanh(v)

  defp band(seed, x, z, t, track) do
    # At six blocks per second time shifts by one second every six blocks.
    arrival = t - x / 6 + 37 * sin(z / 670) + 9 * sin(z / 91)
    n = floor(arrival / 840)
    age = arrival - n * 840
    kind = elem(@kinds, :erlang.phash2({seed, n, track}, 3))
    width = if kind == :warm, do: 510, else: 180 + 110 * draw(seed, n, track)
    gust = ramp(age, 75, 105) * ramp(age, 193, 107)
    body = ramp(age, 123, 152) * ramp(age, 138 + width, 84 + width)
    cloud = ramp(age, 0, 120) * ramp(age, 240 + width, 119 + width)
    gaps = 0.65 + 0.35 * cos(z / 163 + n + sin(age / 43))
    strength = if kind == :dry, do: 0.0, else: body * gaps
    # A slowly varying anchored boundary can admit several successive cells.
    cycle = t / 5400 + track * 0.31

    stall_time = if rem(seed + track, 17) == 0, do: 3, else: 1

    stalled =
      ramp(sin(x / 1600 + z / 3200 + rem(seed, 37)), 0.87, 0.99) *
        ramp(cos(cycle * 6.283185 / stall_time), 0.15, 0.7)

    wet = max(strength, stalled * (0.55 + 0.45 * sin(age * :math.pi() / 140)))

    %{
      kind: if(stalled > 0.5, do: :stationary, else: kind),
      gust: gust,
      cover: max(stalled, cloud),
      wet: wet,
      energy: if(kind == :cold, do: strength, else: 0.0),
      change: body * if(kind == :warm, do: 4, else: -6)
    }
  end

  # Two overlapping birth windows. A younger neighbour grows beside the
  # first cell without recursively looking up ancestors.
  defp cell(seed, x, z, t) do
    n = floor(t / 240)

    for k <- [n - 1, n], reduce: 0.0 do
      peak ->
        age = t - 240 * k
        u = x - age * 1.8 + 2900 * draw(seed, k, 4)
        v = z + 2400 * draw(seed, k, 5)
        parent = tower(u, v, age)
        child = tower(u - 320, v + 195, age - 120)
        max(peak, max(parent, child * draw(seed, k, 6)))
    end
  end

  defp tower(x, z, age) do
    distance = :math.sqrt((x - round(x / 2900) * 2900) ** 2 + (z - round(z / 2400) * 2400) ** 2)
    ramp(distance, 560, 145) * ramp(age, 0, 90) * ramp(age, 300, 155)
  end

  defp draw(seed, n, key), do: :erlang.phash2({seed, n, key}, 65_536) / 65_536

  defp ramp(x, a, b) do
    v = unit((x - a) / (b - a))
    v * v * (3 - 2 * v)
  end

  defp unit(v), do: min(1.0, max(0.0, v))
end
