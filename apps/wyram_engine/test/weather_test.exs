defmodule Wyram.Engine.WeatherTest do
  use ExUnit.Case, async: true
  alias Wyram.Engine.Weather

  @steady %{clouds: 0.3, rain: 0.25, storms: 0.5, fog: 0.2}
  @spell 240

  defp middles(weather, seed \\ 7),
    do: for(i <- 0..3999, do: Weather.at(weather, seed, i * @spell + 30))

  defp share(samples, key), do: Enum.count(samples, &(&1[key] > 0)) / length(samples)

  test "it rains and is foggy as often as the biome says" do
    samples = middles(@steady)
    assert_in_delta share(samples, :rain), 0.25, 0.03
    assert_in_delta share(samples, :fog), 0.2, 0.03
    assert_in_delta share(samples, :storm), 0.125, 0.03
    dry = Enum.filter(samples, &(&1.rain == 0))
    assert_in_delta Enum.sum(Enum.map(dry, & &1.scattered)) / length(dry), 0.3, 0.03
  end

  test "extremes are exact and every value stays between zero and one" do
    never = middles(%{clouds: 0.0, rain: 0.0, storms: 1.0, fog: 0.0})
    assert Enum.all?(never, fn now -> Enum.all?(Map.values(now), &(&1 == 0)) end)
    always = middles(%{clouds: 1.0, rain: 1.0, storms: 1.0, fog: 1.0})
    assert Enum.all?(always, &(&1.rain > 0 and &1.fog > 0 and &1.storm > 0))
    assert Enum.all?(always, fn now -> Enum.all?(Map.values(now), &(&1 >= 0 and &1 <= 1)) end)
  end

  test "weather changes smoothly, always the same way, and never rains from a clear sky" do
    samples = for time <- 0..40_000//5, do: Weather.at(@steady, 7, time)
    assert samples == for(time <- 0..40_000//5, do: Weather.at(@steady, 7, time))
    refute samples == for(time <- 0..40_000//5, do: Weather.at(@steady, 8, time))

    for [before, later] <- Enum.chunk_every(samples, 2, 1, :discard),
        {key, value} <- before,
        do: assert_in_delta(value, later[key], 0.35)

    assert Enum.any?(samples, &(&1.rain > 0.5))
    for now <- samples, do: assert(now.rain <= now.rain_clouds and now.storm <= now.rain_clouds)
  end

  test "more clouds become rain clouds, below fewer scattered ones, without a jump" do
    skies =
      for share <- 0..1000, do: Weather.clouded(%{clouds: share / 1000, rain: 1.0, storm: 1.0})

    for now <- skies, {_, value} <- now, do: assert(value >= 0 and value <= 1)
    for now <- skies, do: assert(now.rain == now.rain_clouds)

    for [before, later] <- Enum.chunk_every(skies, 2, 1, :discard),
        {layer, value} <- before,
        do: assert_in_delta(value, later[layer], 0.004)

    assert %{rain_clouds: +0.0, scattered: +0.0, veils: +0.0} = hd(skies)
    # A fair day has no heavy clouds, and a storm still leaves gaps high above it.
    assert %{rain_clouds: +0.0, scattered: 0.35, veils: veils} = Enum.at(skies, 350)
    assert veils > 0.35
    assert %{rain_clouds: 1.0, scattered: scattered} = List.last(skies)
    assert scattered < 0.5
  end

  test "above the land its rain clouds stay, and the skies may add their own" do
    storm = Weather.clouded(%{clouds: 1.0, rain: 1.0, storm: 1.0, fog: 0.0})
    fair = Weather.clouded(%{clouds: 0.2, rain: 0.0, storm: 0.0, fog: 0.5})
    above = Weather.above(fair, storm)

    assert Map.take(above, [:rain_clouds, :rain, :storm]) == %{
             rain_clouds: 1.0,
             rain: 1.0,
             storm: 1.0
           }

    assert Map.take(above, [:scattered, :veils, :fog]) ==
             Map.take(fair, [:scattered, :veils, :fog])

    assert Weather.above(storm, fair) == storm
  end

  test "neighboring biomes blend by their weight" do
    wet = %{clouds: 1.0, rain: 1.0, storms: 0.0, fog: 0.0}
    dry = %{clouds: 0.0, rain: 0.0, storms: 0.0, fog: 0.0}
    [wet_now, dry_now] = Enum.map([wet, dry], &Weather.at(&1, 7, 30))
    half = Weather.blend([{wet_now, 0.5}, {dry_now, 0.5}])
    assert_in_delta half.rain, wet_now.rain / 2, 1.0e-9
    assert Weather.blend([{wet_now, 1.0}, {dry_now, 0.0}]) == wet_now
  end
end
