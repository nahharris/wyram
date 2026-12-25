# Run from web/engine with `elixir test/world_test.exs`. It needs neither Mix nor Popcorn.
#
# How the browser's `World`, as `prepare.exs` builds it, waits for a region owner. On desktop
# an owner answers from its own thread within moments. In the page every owner asks the one
# Wasm instance and can stand behind seconds of terrain.
ExUnit.start()

defmodule Wyram.Web.WorldTest do
  use ExUnit.Case, async: false

  alias Wyram.Engine.World
  # The prepared module is compiled in setup_all.
  @compile {:no_warn_undefined, World}

  @engine Path.expand("..", __DIR__)
  # Longer than a desktop caller waits for a region.
  @slow 5_300

  setup_all do
    Code.put_compiler_option(:ignore_module_conflict, true)
    Code.require_file("prepare.exs", @engine)

    # Only modules that these tests never reach are missing.
    ExUnit.CaptureIO.capture_io(:stderr, fn ->
      for name <- ~w(chunk_data world),
          do: Code.compile_file(Path.join(@engine, "_build/engine/#{name}.ex"))
    end)

    :ok
  end

  setup do
    start_supervised!({Registry, keys: :unique, name: Wyram.Engine.RegionRegistry})
    :ok
  end

  # Stands in for the owner of region {0, 0}. It counts what it is asked and answers through `serve`.
  defp owner(serve) do
    test = self()

    pid =
      spawn(fn ->
        {:ok, _} = Registry.register(Wyram.Engine.RegionRegistry, {0, 0}, nil)
        send(test, :owned)
        loop(test, serve)
      end)

    assert_receive :owned
    pid
  end

  defp loop(test, serve) do
    receive do
      {:"$gen_call", from, request} ->
        send(test, {:asked, request})
        GenServer.reply(from, serve.(request))
        loop(test, serve)
    end
  end

  # The world's own process, asked only for its directory here.
  defp world do
    spawn(fn ->
      Process.register(self(), World)

      receive do
        {:"$gen_call", from, :directory} -> GenServer.reply(from, "session")
      end
    end)
  end

  @tag timeout: 30_000
  test "an owner that is busy for longer than five seconds is waited for, and asked once" do
    world()

    owner(fn
      {:chunk, _} = request ->
        Process.sleep(@slow)
        {:done, request}

      :edited_chunks ->
        %{{0, 0, 0} => %{data: "edited", revision: 3}}
    end)

    chunk = Task.async(fn -> World.get_chunk(1, 2, 3) end)
    # Distant terrain reads the edits of the same owner, behind the chunk.
    edits = Task.async(fn -> World.edited_chunks([{0, 0}]) end)

    assert Task.await(chunk, 20_000) == {:done, {:chunk, {1, 2, 3}}}
    assert Task.await(edits, 20_000) == [{{0, 0, 0}, "edited"}]

    assert_received {:asked, {:chunk, {1, 2, 3}}}
    assert_received {:asked, :edited_chunks}
    # Nobody gave up and asked again, which would make an edit twice.
    refute_received {:asked, _}
  end

  test "an owner that dies while it is asked still fails its caller at once" do
    owner(fn _ -> exit(:generator_lost) end)

    assert {:generator_lost, _} = catch_exit(World.get_chunk(0, 0, 0))
    assert_received {:asked, {:chunk, {0, 0, 0}}}
  end
end
