defmodule Wyram.Engine.Weather do
  @moduledoc """
  Weather as a function of the world's seed and its time, so that only the time is saved.

  Time is divided into spells. Each draws its own numbers, and the share of rain and fog
  that a biome asks for decides what they mean there. A spell therefore brings rain to
  the wettest biomes first, and near borders the weather of both sides mixes.
  """

  @spell 240
  # How long one spell takes to become the next one.
  @change 60

  @type climate :: %{clouds: float(), rain: float(), storms: float(), fog: float()}
  @type t :: %{clouds: float(), rain: float(), storm: float(), fog: float()}

  @doc "The weather that `climate` has `time` seconds after the start of the world."
  @spec at(climate(), non_neg_integer(), number()) :: t()
  def at(climate, seed, time) do
    index = floor(time / @spell)
    into = time - index * @spell - (@spell - @change)
    share = smooth(max(into, 0) / @change)

    now =
      if share == 0,
        do: spell(climate, seed, index),
        else:
          blend([
            {spell(climate, seed, index), 1 - share},
            {spell(climate, seed, index + 1), share}
          ])

    # Clouds gather before the first drop falls.
    wet = min(max((now.clouds - 0.4) / 0.4, 0.0), 1.0)
    %{now | rain: now.rain * wet, storm: now.storm * wet}
  end

  @doc "Mixes weathers, or the airs of several biomes, by their weights."
  @spec blend(nonempty_list({map(), number()})) :: map()
  def blend([{first, _} | _] = parts) do
    Map.new(first, fn {key, _} ->
      {key, parts |> Enum.map(fn {part, weight} -> part[key] * weight end) |> Enum.sum()}
    end)
  end

  defp spell(climate, seed, index) do
    draw = fn name -> :erlang.phash2({seed, index, name}, 16_777_216) / 16_777_216 end
    rains = draw.(:rain) < climate.rain

    strength = fn name, happens ->
      if happens, do: 0.4 + 0.6 * draw.({:strength, name}), else: 0.0
    end

    %{
      clouds:
        if(rains,
          do: 0.85 + 0.15 * draw.(:clouds),
          else: min(climate.clouds * (0.5 + draw.(:clouds)), 1.0)
        ),
      rain: strength.(:rain, rains),
      storm: strength.(:storm, rains and draw.(:storm) < climate.storms),
      fog: strength.(:fog, draw.(:fog) < climate.fog)
    }
  end

  defp smooth(x), do: x * x * (3 - 2 * x)
end
