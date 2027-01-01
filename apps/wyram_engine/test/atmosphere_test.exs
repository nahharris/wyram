defmodule Wyram.Engine.AtmosphereTest do
  use ExUnit.Case, async: true
  alias Wyram.Engine.{Atmosphere, Front, Precipitation, Weathering}

  test "a mixed fall accounts for every unit once, even under an island" do
    fall = Precipitation.fall(10.0, 0.16, 980, {-8, -4, -2}, 0)
    assert_in_delta fall.evaporated, 2, 1.0e-6
    # Three intercepted units, four on warm stone and one on cold ground.
    island = Precipitation.contact(fall, 3 / 8, 1, 0, 2)
    assert_in_delta island.delivered, 9, 1.0e-6
    assert_in_delta island.intercepted, 3, 1.0e-6
    assert_in_delta island.rain, 5, 1.0e-6
    warm = Precipitation.contact(%{fall | frozen: 4.0}, 0, 0, 0, 3)
    cold = Precipitation.contact(%{fall | frozen: 1.0}, 0, 0, 0, -1)
    assert_in_delta warm.rain + cold.snow + island.intercepted + island.fog, 9, 1.0e-6
    assert island.snow == 0
    assert Precipitation.contact(fall, 1, 0, 0, -2).snow == 0
    assert Precipitation.contact(%{fall | frozen: 1}, 0, 0, 0, -1).snow == 1
  end

  test "a single atmospheric column can melt and refreeze before contact" do
    for {profile, amount, energy, kind} <- [
          {{-7, -2, -1}, 0.5, 0, :snow},
          {{-6, -1, 0}, 0.5, 0, :wet_snow},
          {{-8, 3, -5}, 0.5, 0, :ice_pellets},
          {{-8, 3, -1}, 0.5, 0, :freezing_rain},
          {{-8, 4, 8}, 0.8, 0.9, :hail},
          {{-8, 4, 8}, 0.8, 0, :downpour},
          {{-8, 4, 8}, 0.35, 0, :rain},
          {{1, 5, 8}, 0.1, 0, :drizzle}
        ] do
      assert Precipitation.fall(amount, 1, 400, profile, energy).phase == kind
    end

    assert %{phase: :virga, frozen: +0.0, liquid: +0.0} =
             Precipitation.fall(0.35, 0, 400, {-5, 2, 10}, 0)
  end

  test "all four fronts occur and a skipped interval needs no advancing" do
    observations = for x <- -9000..9000//90, t <- [0, 8888, 500_000], do: Front.at(2026, x, 25, t)
    assert MapSet.new(observations, & &1.kind) == MapSet.new([:cold, :dry, :stationary, :warm])
    assert Enum.all?(observations, &(&1.wet >= 0 and &1.wet <= 1))
    assert List.last(observations) == Front.at(2026, 9000, 25, 500_000)
  end

  test "the first storm to reach a wooden roof can ignite it and rain puts it out" do
    ids = %{
      flame: 1,
      snow: 2,
      puddle: 3,
      catcher: 4,
      full: 5,
      wood: MapSet.new([6]),
      sand: 7,
      ash: 8
    }

    dry = %{contact: %{rain: 0.0, snow: 0.0}, ground_temperature: 4, dust: nil}
    wet = put_in(dry.contact.rain, 0.8)
    assert Atmosphere.deposit(ids, 6, dry, true, false) == {:above, 1}
    assert Atmosphere.deposit(ids, 1, wet, false, false) == {:replace, 0}
    assert Atmosphere.deposit(ids, 4, wet, false, false) == {:replace, 5}
    assert Atmosphere.deposit(ids, 6, wet, false, false) == :keep
    assert Atmosphere.deposit(ids, 6, wet, false, true) == {:above, 3}
  end

  test "a flier and a walker agree on the same illuminated and shaded ledges" do
    p = %{base: 650, air: -2.0, energy: 0, inversion: 0.0, humidity: 1.0, source: 0.8}

    sample = %{
      location: [12, 500, -9],
      ground_temperature: -2.0,
      temperature: -2.0,
      water: %{},
      contact: %{fog: 0.0, dew: 0.0},
      profile: p
    }

    high = Atmosphere.receive_at(%{sample | temperature: -20.0}, 520, 0)
    low = Atmosphere.receive_at(sample, 520, 0)
    assert high.contact == low.contact
    assert high.location == [12, 520, -9]
    assert high.contact.snow == 0.8
    assert high.contact.retained == 0.8
    assert Atmosphere.receive_at(sample, 520, 15).contact.rain == 0.8
    assert Atmosphere.receive_at(sample, 651, 0).contact.delivered == 0.0
  end

  test "a deposited layer thaws over visits and a dwarf's cover survives both" do
    ids = %{snow: 1, thaw: 2, flame: 3, wood: MapSet.new()}
    w = %{ground_temperature: 4, contact: %{rain: 0.0, snow: 0.0}, dust: nil}
    assert Atmosphere.deposit(ids, 1, w, false, false) == {:replace, 2}
    assert Atmosphere.deposit(ids, 2, w, false, false) == {:replace, 0}

    assert Atmosphere.deposit(ids, 2, %{w | ground_temperature: -1}, false, false) ==
             {:replace, 1}

    permanent =
      Weathering.placed(%{"wyram:snow_cover" => 1, "wyram:laid_snow" => 4}, 1)

    assert permanent == 4
    assert Atmosphere.deposit(ids, permanent, w, false, false) == :keep
  end
end
