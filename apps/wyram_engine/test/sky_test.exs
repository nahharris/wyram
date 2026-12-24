defmodule Wyram.Engine.SkyTest do
  use ExUnit.Case, async: true
  import ExUnit.CaptureLog
  alias Wyram.Engine.{Sky, WorldSave}

  @moduletag :tmp_dir
  @rainy %{clouds: 1.0, rain: 1.0, storms: 0.0, fog: 0.0}

  # Time only passes when a test says so.
  defp start(dir, options \\ []) do
    clock = :counters.new(1, [])

    options =
      Keyword.merge(
        [
          name: nil,
          id: make_ref(),
          directory: dir,
          generation: %{seed: 7, resource: nil, weather: [@rainy]},
          now: fn -> :counters.get(clock, 1) end
        ],
        options
      )

    pid = start_supervised!({Sky, options}, id: options[:id])
    {pid, fn seconds -> :counters.add(clock, 1, seconds * 1000) end}
  end

  defp saved_world(dir), do: File.write!(Path.join(dir, "world.json"), "{}")

  test "a new world starts in the morning and an hour lasts a minute", %{tmp_dir: dir} do
    {sky, pass} = start(dir)
    assert %{hour: 8.0, hours_per_second: pace} = Sky.at({0, 0}, sky)
    assert_in_delta pace * 60, 1.0, 1.0e-9
    pass.(90)
    assert_in_delta Sky.at({0, 0}, sky).hour, 9.5, 1.0e-6
    pass.(60 * 24)
    assert_in_delta Sky.at({0, 0}, sky).hour, 9.5, 1.0e-6
  end

  test "time can be skipped but does not run backwards", %{tmp_dir: dir} do
    {sky, _} = start(dir)
    assert :ok = Sky.pass(20, sky)
    assert_in_delta Sky.at({0, 0}, sky).hour, 4.0, 1.0e-6

    for hours <- [-1, 25, "3"],
        do: assert({:error, :invalid_time} = Sky.pass(hours, sky))

    assert :ok = Sky.set_hour(3.5, sky)
    assert_in_delta Sky.at({0, 0}, sky).hour, 3.5, 1.0e-6
    assert {:error, :invalid_time} = Sky.set_hour(24, sky)
  end

  test "the weather follows the biome until a player chooses one", %{tmp_dir: dir} do
    {sky, _} = start(dir)
    assert %{weather: "changing", rain: rain} = Sky.at({0, 0}, sky)
    assert rain > 0
    assert :ok = Sky.set_weather("clear", sky)
    assert %{weather: "clear", rain: +0.0, fog: +0.0} = Sky.at({0, 0}, sky)
    assert :ok = Sky.set_weather("storm", sky)
    assert %{weather: "storm", rain: 1.0, storm: 1.0} = Sky.at({0, 0}, sky)
    assert {:error, :unknown_weather} = Sky.set_weather("frogs", sky)
    assert :ok = Sky.set_weather("changing", sky)
    assert %{rain: ^rain} = Sky.at({0, 0}, sky)
  end

  test "a saved world remembers its time", %{tmp_dir: dir} do
    {sky, pass} = start(dir, id: :first)
    pass.(300)
    assert WorldSave.read_time(dir) == nil
    saved_world(dir)
    before = Sky.at({0, 0}, sky).hour
    stop_supervised!(:first)

    {sky, _} = start(dir)
    assert_in_delta Sky.at({0, 0}, sky).hour, before, 1.0e-3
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
