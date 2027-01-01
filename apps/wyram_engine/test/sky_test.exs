defmodule Wyram.Engine.SkyTest do
  use ExUnit.Case, async: true
  import ExUnit.CaptureLog
  alias Wyram.Block.Ref
  alias Wyram.Engine.{Sky, WorldGenerator, WorldSave}
  alias Wyram.WorldGen.{Air, Biome, Clouds, Config, Weather}

  @moduletag :tmp_dir
  @rainy %{clouds: 1.0, rain: 1.0, storms: 0.0, fog: 0.0}
  @clear_air %{haze: 1.0, red: 1.0, green: 1.0, blue: 1.0}

  # Time only passes when a test says so.
  defp start(dir, options \\ []) do
    clock = :counters.new(1, [])

    options =
      Keyword.merge(
        [
          name: nil,
          id: make_ref(),
          directory: dir,
          generation: %{
            seed: 7,
            resource: nil,
            weather: [@rainy],
            air: [@clear_air],
            clouds: [600, 750, 950],
            skies: nil
          },
          now: fn -> :counters.get(clock, 1) end
        ],
        options
      )

    pid = start_supervised!({Sky, options}, id: options[:id])
    {pid, fn seconds -> :counters.add(clock, 1, seconds * 1000) end}
  end

  # The names sort the other way around than the realms do.
  defp rainy_land_over_dry_depths do
    stone = Ref.new!("game", "stone")

    land = %{
      id: "z",
      realm: :surface,
      surface: stone,
      soil: stone,
      rock: stone,
      weather: Weather.new!(%{rain: 1})
    }

    depths = %{
      id: "a",
      realm: :underworld,
      rock: stone,
      weather: Weather.new!(%{rain: 0}),
      air: Air.new!(%{haze: 9, color: {255, 51, 0}})
    }

    config = Config.new!(%{biomes: Enum.map([depths, land], &Biome.new!/1)})
    {:ok, context} = WorldGenerator.compile(config, 7, nil, %{"game:stone" => 1})
    context
  end

  defp saved_world(dir), do: File.write!(Path.join(dir, "world.json"), "{}")

  test "a front reaches different places at different times and survives reopening", %{
    tmp_dir: dir
  } do
    saved_world(dir)
    {sky, pass} = start(dir, id: :crossing)
    here = {0, 80, 0}
    far = {2400, 80, 0}
    a = Sky.at(here, sky)
    b = Sky.at(far, sky)
    refute a.rain == b.rain
    assert Sky.at(here, sky) == a
    pass.(610)
    changed = Sky.at(here, sky)
    refute changed == a
    stop_supervised!(:crossing)
    {again, _} = start(dir)
    assert Sky.at(here, again) == changed
  end

  test "a new world starts in the morning and an hour lasts a minute", %{tmp_dir: dir} do
    {sky, pass} = start(dir)
    assert %{hour: 8.0, hours_per_second: pace} = Sky.at({0, 0, 0}, sky)
    assert_in_delta pace * 60, 1.0, 1.0e-9
    pass.(90)
    assert_in_delta Sky.at({0, 0, 0}, sky).hour, 9.5, 1.0e-6
    pass.(60 * 24)
    assert_in_delta Sky.at({0, 0, 0}, sky).hour, 9.5, 1.0e-6
  end

  test "time can be skipped but does not run backwards", %{tmp_dir: dir} do
    {sky, _} = start(dir)
    assert :ok = Sky.pass(20, sky)
    assert_in_delta Sky.at({0, 0, 0}, sky).hour, 4.0, 1.0e-6

    for hours <- [-1, 25, "3"],
        do: assert({:error, :invalid_time} = Sky.pass(hours, sky))

    assert :ok = Sky.set_hour(3.5, sky)
    assert_in_delta Sky.at({0, 0, 0}, sky).hour, 3.5, 1.0e-6
    assert {:error, :invalid_time} = Sky.set_hour(24, sky)
  end

  test "the weather follows the biome until a player chooses one", %{tmp_dir: dir} do
    {sky, _} = start(dir)
    assert %{weather: "changing", rain: rain} = Sky.at({0, 0, 0}, sky)
    assert rain > 0
    assert :ok = Sky.set_weather("clear", sky)
    assert %{weather: "clear", rain: +0.0, fog: +0.0} = Sky.at({0, 0, 0}, sky)
    assert :ok = Sky.set_weather("storm", sky)
    assert %{weather: "storm", rain: 1.0, storm: 1.0} = Sky.at({0, 0, 0}, sky)
    assert {:error, :unknown_weather} = Sky.set_weather("frogs", sky)
    assert :ok = Sky.set_weather("changing", sky)
    assert %{rain: ^rain} = Sky.at({0, 0, 0}, sky)
  end

  test "weather and air change with the realm, without a jump", %{tmp_dir: dir} do
    {sky, _} = start(dir, generation: rainy_land_over_dry_depths())
    land = Sky.at({0, 300, 0}, sky)
    assert %{haze: 1.0, tint: [1.0, 1.0, 1.0]} = land
    assert land.biome == "z"
    assert land.rain > 0
    deep = Sky.at({0, -900, 0}, sky)
    assert deep.biome == "a"
    assert %{rain: +0.0, haze: 9.0, tint: [1.0, 0.2, +0.0]} = deep

    hazes = for y <- 300..-900//-1, do: Sky.at({0, y, 0}, sky).haze
    assert Enum.sort(hazes) == hazes

    for [above, below] <- Enum.chunk_every(hazes, 2, 1, :discard),
        do: assert_in_delta(above, below, 1.0)

    # The chosen weather is the same everywhere, but the air stays that of the place.
    :ok = Sky.set_weather("storm", sky)
    assert %{rain: 1.0, haze: 9.0} = Sky.at({0, -900, 0}, sky)
  end

  test "a storm stays below whoever rises above it into dry skies", %{tmp_dir: dir} do
    stone = Ref.new!("game", "stone")
    ground = %{surface: stone, soil: stone, rock: stone}

    land =
      Map.merge(ground, %{
        id: "land",
        realm: :surface,
        weather: Weather.new!(%{rain: 1, storms: 1})
      })

    dry = Weather.new!(%{clouds: 0.1, rain: 0, fog: 0})
    skies = Map.merge(ground, %{id: "skies", realm: :skies, weather: dry})

    config =
      Config.new!(%{
        biomes: Enum.map([land, skies], &Biome.new!/1),
        clouds: Clouds.new!(%{rain: 580, scattered: 700, veils: 800})
      })

    {:ok, context} = WorldGenerator.compile(config, 7, nil, %{"game:stone" => 1})
    {sky, _} = start(dir, generation: context)

    [below | _] = seen = for y <- 300..900//4, do: Sky.at({0, y, 0}, sky)
    assert below.storm > 0 and below.rain > 0
    assert below.cloud_heights == [580, 700, 800]

    for now <- seen,
        key <- [:rain_clouds, :rain, :storm],
        do: assert_in_delta(now[key], below[key], 1.0e-6)

    # The other clouds are those of the skies.
    assert List.last(seen).scattered < 0.2
    assert below.scattered > 0.3
  end

  test "a saved world remembers its time", %{tmp_dir: dir} do
    {sky, pass} = start(dir, id: :first)
    pass.(300)
    assert WorldSave.read_time(dir) == nil
    saved_world(dir)
    before = Sky.at({0, 0, 0}, sky).hour
    stop_supervised!(:first)

    {sky, _} = start(dir)
    assert_in_delta Sky.at({0, 0, 0}, sky).hour, before, 1.0e-3
  end

  test "a world without edits writes nothing", %{tmp_dir: dir} do
    start(dir, id: :first)
    stop_supervised!(:first)
    assert File.ls!(dir) == []
  end

  test "a damaged time file starts the day again", %{tmp_dir: dir} do
    saved_world(dir)

    for text <- ["", "[]", ~s({"format":1,"time":-5}), ~s({"format":1,"time":"x"})] do
      File.write!(Path.join(dir, "time.json"), text)
      assert capture_log(fn -> assert WorldSave.read_time(dir) == nil end) =~ "time.json"
    end
  end
end
