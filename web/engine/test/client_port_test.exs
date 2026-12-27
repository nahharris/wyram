# Run from web/engine with `elixir test/client_port_test.exs`. No dependencies are needed.
#
# The browser's client port and sky as `prepare.exs` builds them, with the page, the Wasm
# instance and the other owners played by the test. The page talks to the port in the two ways
# Popcorn gives it: `{:wasm, bytes}` messages in, `Popcorn.JS` calls out.
ExUnit.start()

defmodule Wyram.Web.ClientPortTest.Stage do
  @moduledoc false
  def put(test), do: :persistent_term.put(__MODULE__, test)
  def tell(message), do: send(:persistent_term.get(__MODULE__), message)

  def move(x, y, z),
    do: :persistent_term.put({__MODULE__, :player}, %{id: "player", x: x, y: y, z: z})

  def characters, do: [:persistent_term.get({__MODULE__, :player})]
end

defmodule Wyram.Web.ClientPortTest do
  use ExUnit.Case, async: false

  alias Wyram.Engine.{ClientPort, Sky}
  alias Wyram.Web.ClientPortTest.Stage

  @engine Path.expand("..", __DIR__)

  setup_all do
    # Compile the same branches of the desktop modules as the page, even under MIX_ENV=dev.
    Mix.start()
    previous = Mix.env()
    Mix.env(:prod)
    on_exit(fn -> Mix.env(previous) end)
    Code.put_compiler_option(:ignore_module_conflict, true)
    Code.require_file("prepare.exs", @engine)
    built = Path.join(@engine, "_build/engine")

    # The world and specs tests compile the real World, WorldSave and Native.
    # Install the page's stand-ins here so the order of the suites doesn't matter.
    Code.compile_file("client_port_stubs.exs", __DIR__)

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
    Stage.move(8.5, 70.0, -3.5)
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
    assert_receive {:packet, %{"type" => "hello", "distant" => view, "world_start" => [0.5, 0.5]}}
    {:ok, port: port, view: view}
  end

  defp page_sends(port, packet), do: send(port, {:wasm, JSON.encode!(packet)})

  test "hand use requires an explicit selection and epoch", %{port: port} do
    page_sends(port, %{type: "use_hand", epoch: 2})
    page_sends(port, %{type: "use_hand", epoch: 3, held: nil})
    click = %{type: "use_hand", epoch: 4, held: nil, yaw: 1.5, pitch: -0.25}
    page_sends(port, %{click | yaw: "bad"})
    page_sends(port, %{click | pitch: 1.56})
    page_sends(port, Map.delete(click, :held))
    page_sends(port, click)
    assert_receive {:use_hand, 4, nil, {1.5, -0.25}}
    refute_received {:use_hand, _, _, _}
  end

  test "the menu accepts only known play modes", %{port: port} do
    page_sends(port, %{type: "set_play_mode", mode: "unknown"})
    page_sends(port, %{type: "set_play_mode", mode: "survival"})
    page_sends(port, %{type: "set_play_mode", mode: "creative"})
    assert_receive {:play_mode, :survival}
    assert_receive {:play_mode, :creative}
    refute_received {:play_mode, _}
  end

  test "the browser starts at radius four with three rings and accepts view changes", %{
    port: port,
    view: view
  } do
    assert %{"near" => 4, "rings" => 3} = view
    refute Map.has_key?(view, "detail")
    page_sends(port, %{type: "view", near: 4, detail: 22, rings: 5})

    assert_receive {:packet,
                    %{"type" => "view", "distant" => %{"near" => 4, "detail" => 22, "rings" => 4}}}

    page_sends(port, %{type: "view", near: 16, rings: 5})
    assert_receive {:packet, %{"type" => "view", "distant" => %{"near" => 16, "rings" => 4}}}
    page_sends(port, %{type: "view", near: 11, rings: 5})
    assert_receive {:packet, %{"type" => "view", "distant" => %{"near" => 11, "rings" => 5}}}
  end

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

  test "a character update invalidates the old sky without blocking input", %{port: port} do
    {old, _} = sampling()
    Stage.move(8.9, 70.0, -4.1)
    GenServer.cast(port, :characters_ready)
    assert_receive {:packet, %{"type" => "character_states"}}
    send(old, :answer)
    assert {latest, {8, 70, -5}} = sampling()
    page_sends(port, %{type: "input", sequence: 9})
    assert_receive {:input, %{"sequence" => 9}}
    assert skies() == []
    send(latest, :answer)
    assert [_one] = skies()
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
