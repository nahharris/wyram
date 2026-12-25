defmodule Wyram.Engine.Weather do
  @moduledoc """
  Weather as a function of the world's seed and its time, so that only the time is saved.

  Time is divided into spells. Each draws its own numbers, and the share of rain and fog
  that a biome asks for decides what they mean there. A spell therefore brings rain to
  the wettest biomes first, and near borders the weather of both sides mixes.

  A weather also tells how much of the sky each of the three layers of clouds covers.
  """

  @spell 240
  # How long one spell takes to become the next one.
  @change 60

  @type climate :: %{clouds: float(), rain: float(), storms: float(), fog: float()}
  @type t :: %{
          rain_clouds: float(),
          scattered: float(),
          veils: float(),
          rain: float(),
          storm: float(),
          fog: float()
        }

  @doc "The weather that `climate` has `time` seconds after the start of the world."
  @spec at(climate(), non_neg_integer(), number()) :: t()
  def at(climate, seed, time) do
    index = floor(time / @spell)
    into = time - index * @spell - (@spell - @change)
    share = smooth(max(into, 0) / @change)

    if share == 0,
      do: climate |> spell(seed, index) |> clouded(),
      else:
        clouded(
          blend([
            {spell(climate, seed, index), 1 - share},
            {spell(climate, seed, index + 1), share}
          ])
        )
  end

  @doc """
  Shares the clouds of a weather out among the three layers.

  Up to half a sky of them are scattered ones. More of them sink and grow into rain clouds,
  which thins out the scattered ones above. There is never more rain or lightning than rain
  clouds, so they gather before the first drop falls.
  """
  @spec clouded(%{:clouds => number(), :rain => number(), :storm => number(), atom() => number()}) ::
          map()
  def clouded(%{clouds: clouds, rain: rain, storm: storm} = weather) do
    heavy = min(max((clouds - 0.5) / 0.35, 0.0), 1.0)

    weather
    |> Map.delete(:clouds)
    |> Map.merge(%{
      rain_clouds: heavy,
      scattered: clouds * (1 - 0.6 * heavy),
      veils: min(clouds * 1.5, 0.6),
      rain: rain * heavy,
      storm: storm * heavy
    })
  end

  @doc """
  The weather of the skies above some land. The land's rain clouds and all that falls from
  them stay below whoever rises through them, and the skies may add their own.
  """
  @spec above(t(), t()) :: t()
  def above(skies, land) do
    %{
      skies
      | rain_clouds: max(skies.rain_clouds, land.rain_clouds),
        rain: max(skies.rain, land.rain),
        storm: max(skies.storm, land.storm)
    }
  end

  @doc "Mixes weathers, or the airs of several biomes, by their weights."
  @spec blend(nonempty_list({map(), number()})) :: map()
  def blend([{first, _} | _] = parts) do
    Map.new(first, fn {key, _} -> {key, sum(parts, key, 0.0)} end)
  end

  # Plain enough for `verification/lean/Weather.lean`, which proves it as it stands.
  defp sum([], _key, sum), do: sum

  defp sum([{part, weight} | parts], key, sum),
    do: sum(parts, key, sum + Map.fetch!(part, key) * weight)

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
