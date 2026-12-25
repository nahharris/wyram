# Run from web/engine with `elixir test/client_port_test.exs`. It needs neither Mix nor Popcorn.
#
# The browser's client port and sky as `prepare.exs` builds them, with the page, the Wasm
# instance and the other owners played by the test. The page talks to the port in the two ways
# Popcorn gives it: `{:wasm, bytes}` messages in, `Popcorn.JS` calls out.
ExUnit.start()

defmodule Wyram.Web.ClientPortTest.Stage do
  @moduledoc false
  def put(test), do: :persistent_term.put(__MODULE__, test)
  def tell(message), do: send(:persistent_term.get(__MODULE__), message)
end

defmodule Popcorn.JS do
  @moduledoc false
  alias Wyram.Web.ClientPortTest.Stage
  def send(event), do: Stage.tell({:event, event})

  def run!(_code, %{packet: <<255, packet::binary>>}, timeout: :infinity),
    do: Stage.tell({:packet, JSON.decode!(packet)})
end

defmodule Jason do
  @moduledoc false
  defdelegate decode(bytes), to: JSON
  defdelegate encode!(term), to: JSON
end

defmodule Wyram.Engine.Native do
  @moduledoc "The one Wasm instance. A sample waits here for as long as the test keeps it."
  alias Wyram.Web.ClientPortTest.Stage

  def air_at(1, place) do
    Stage.tell({:air_at, self(), place})

    receive do
      :answer -> [1.0]
      :crash -> exit(:instance_lost)
    end
  end
end

defmodule Wyram.Engine.PluginManager do
  @moduledoc false
  for name <- ~w(blocks placeable world)a, do: def(unquote(name)(), do: %{})
  def collision, do: %{connecting: []}

  for name <-
        ~w(block_colors block_textures block_icons render_descriptors noncolliding
           refusing_hooks character_models character_poses)a,
      do: def(unquote(name)(), do: [])
end

defmodule Wyram.Engine.WorldSave do
  @moduledoc false
  def notices(_world), do: []
  def read_time(_directory), do: nil
  def write_time(_directory, _time), do: :ok
end

defmodule Wyram.Engine.World do
  @moduledoc false
  def generation, do: %{resource: 1, bounds: {0, 511}}
  # Terrain that the instance has not made yet.
  def get_chunk_snapshots(_keys), do: Process.sleep(:infinity)
end

defmodule Wyram.Engine.Characters do
  @moduledoc false
  alias Wyram.Web.ClientPortTest.Stage
  def latest, do: [%{id: "player", x: 8.5, y: 70.0, z: -3.5}]
  def connect, do: :ok
  def acknowledge, do: :ok
  def input(packet), do: Stage.tell({:input, packet})
end

defmodule Wyram.Web.ClientPortTest do
  use ExUnit.Case, async: false

  alias Wyram.Engine.{ClientPort, Sky}
  alias Wyram.Web.ClientPortTest.Stage

  @engine Path.expand("..", __DIR__)

  setup_all do
    Code.put_compiler_option(:ignore_module_conflict, true)
    Code.require_file("prepare.exs", @engine)
    built = Path.join(@engine, "_build/engine")

    # Only modules that these tests never reach are missing.
    ExUnit.CaptureIO.capture_io(:stderr, fn ->
      Code.compile_file(Path.join(@engine, "lib/sky_samples.ex"))

      for name <- ~w(weather sky chunk_stream chunk_loader distant_terrain client_port),
          do: Code.compile_file(Path.join(built, name <> ".ex"))
    end)

    :ok
  end

  setup do
    Stage.put(self())
    start_supervised!({Task.Supervisor, name: Wyram.Engine.StreamSupervisor})

    generation = %{
      resource: 1,
      seed: 2026,
      weather: [%{clouds: 0.5, rain: 0.2, storms: 0.1, fog: 0.1}],
      air: [%{haze: 0.5, red: 0.5, green: 0.6, blue: 0.7}],
      clouds: [300, 420, 560],
      skies: nil
    }

    start_supervised!({Sky, generation: generation, directory: "session"})
    port = start_supervised!(ClientPort)
    assert_receive {:packet, %{"type" => "hello"}}
    {:ok, port: port}
  end

  defp page_sends(port, packet), do: send(port, {:wasm, JSON.encode!(packet)})

  # The regular sample, on its way and waiting in the instance.
  defp sampling do
    assert_receive {:air_at, task, place}
    {task, place}
  end

  defp skies do
    receive do
      {:packet, %{"type" => "sky"} = sky} -> [sky | skies()]
    after
      100 -> []
    end
  end

  test "the port reads input while the instance keeps the sky waiting", %{port: port} do
    {task, place} = sampling()
    assert place == {8, 70, -4}

    for sequence <- 1..20 do
      page_sends(port, %{type: "input", sequence: sequence, forward: 1})
      assert_receive {:event, :received}, 1_000
      assert_receive {:input, %{"sequence" => ^sequence}}, 1_000
    end

    # No sky left the port meanwhile, and the same sample is still the only one.
    assert skies() == []
    send(task, :answer)

    assert_receive {:packet,
                    %{"type" => "sky", "hour" => hour, "cloud_heights" => [300, 420, 560]}}

    assert_in_delta hour, 8.0, 0.1
    refute_receive {:air_at, _, _}, 100
    assert Process.alive?(port)
  end

  test "a regular refresh while a sample waits starts no other", %{port: port} do
    {task, _} = sampling()
    for _ <- 1..5, do: send(port, :sky)
    page_sends(port, %{type: "input", sequence: 1})
    assert_receive {:input, _}, 1_000
    refute_receive {:air_at, _, _}, 100

    send(task, :answer)
    assert [_one] = skies()
  end

  test "the page is told of passed time once, by a sample taken after it", %{port: port} do
    {old, _} = sampling()

    # The owner of the clock answers although a sample is waiting in the instance.
    page_sends(port, %{type: "pass_time", hours: 3})
    page_sends(port, %{type: "set_weather", weather: "storm"})
    page_sends(port, %{type: "input", sequence: 1})
    assert_receive {:input, _}, 1_000
    refute_receive {:air_at, _, _}, 100

    # What the old sample knew is out of date and never reaches the page.
    send(old, :answer)
    {new, _} = sampling()
    assert skies() == []
    send(new, :answer)
    assert [%{"hour" => hour, "weather" => "storm"}] = skies()
    assert_in_delta hour, 11.0, 0.1
  end

  test "a sample that dies leaves the port running, and the next refresh takes another", %{
    port: port
  } do
    {task, _} = sampling()

    ExUnit.CaptureLog.capture_log(fn ->
      send(task, :crash)
      page_sends(port, %{type: "input", sequence: 1})
      assert_receive {:input, _}, 1_000
      # Nothing asks again by itself.
      refute_receive {:air_at, _, _}, 100
    end)

    send(port, :sky)
    {task, _} = sampling()
    send(task, :answer)
    assert [_one] = skies()
    assert Process.alive?(port)
  end
end
