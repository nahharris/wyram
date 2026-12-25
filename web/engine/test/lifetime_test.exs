# Run from web/engine with `elixir test/lifetime_test.exs`. It needs neither Mix nor Popcorn.
ExUnit.start()

Code.require_file("../../session/lib/session_store.ex", __DIR__)
Code.require_file("../lib/lifetime.ex", __DIR__)

defmodule Wyram.Web.LifetimeTest do
  use ExUnit.Case, async: false

  alias Wyram.Web.{Lifetime, SessionStore}

  # Stands in for a game process such as Characters, and for the client port.
  defp process(name), do: Supervisor.child_spec({Agent, fn -> name end}, id: name)

  defp start(children, fatal) do
    Process.flag(:trap_exit, true)
    {:ok, session} = Lifetime.start_link(children, fatal)
    on_exit(fn -> Process.alive?(session) and Process.exit(session, :kill) end)
    session
  end

  defp pid(session, id) do
    {^id, pid, _, _} = List.keyfind(Supervisor.which_children(session), id, 0)
    pid
  end

  defp kill(pid) do
    ref = Process.monitor(pid)
    Process.exit(pid, :kill)
    assert_receive {:DOWN, ^ref, :process, ^pid, :killed}
  end

  defp await_restart(session, id, old) do
    case pid(session, id) do
      new when is_pid(new) and new != old -> new
      _ -> await_restart(session, id, old)
    end
  end

  test "a crashed game process restarts and the page keeps its edits" do
    session =
      start([SessionStore, process(:characters), process(:client_port)], [
        SessionStore,
        :client_port
      ])

    :ok = SessionStore.put("session/regions/r.0.0.bin", %{chunks: %{{0, 0, 0} => "edited"}})
    store = pid(session, SessionStore)
    port = pid(session, :client_port)

    characters = pid(session, :characters)
    kill(characters)
    await_restart(session, :characters, characters)

    assert Process.alive?(session)
    assert {pid(session, SessionStore), pid(session, :client_port)} == {store, port}
    assert SessionStore.get("session/regions/r.0.0.bin") == %{chunks: %{{0, 0, 0} => "edited"}}
    refute_received {:EXIT, ^session, _}
  end

  test "losing the store ends the session and no empty store takes its place" do
    session = start([SessionStore, process(:characters)], [SessionStore])
    :ok = SessionStore.put("session/regions/r.0.0.bin", :edited)
    characters = pid(session, :characters)

    kill(pid(session, SessionStore))

    assert_receive {:EXIT, ^session, :shutdown}
    refute Process.alive?(characters)
    assert Process.whereis(SessionStore) == nil
    assert :ets.whereis(SessionStore) == :undefined
  end

  test "the session ends with a fatal process however it stops" do
    for reason <- [:normal, :shutdown, :kill] do
      session = start([SessionStore, process(:client_port)], [SessionStore, :client_port])
      port = pid(session, :client_port)

      if reason == :kill, do: Process.exit(port, :kill), else: Agent.stop(port, reason)

      assert_receive {:EXIT, ^session, :shutdown}
      assert Process.whereis(SessionStore) == nil
    end
  end

  test "a game process that keeps crashing ends the session, as on desktop" do
    session = start([SessionStore, process(:sky)], [SessionStore])

    # A supervisor allows three restarts in five seconds by default.
    for _ <- 1..3 do
      sky = pid(session, :sky)
      kill(sky)
      await_restart(session, :sky, sky)
    end

    kill(pid(session, :sky))
    assert_receive {:EXIT, ^session, :shutdown}
    assert Process.whereis(SessionStore) == nil
  end

  test "a fatal process that is not among the children is a mistake" do
    Process.flag(:trap_exit, true)

    assert_raise ArgumentError, ~r/client_port/, fn ->
      Lifetime.start_link([SessionStore], [:client_port])
    end
  end
end
