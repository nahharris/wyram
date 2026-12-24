defmodule Wyram.Engine.CharactersTest do
  use ExUnit.Case, async: true
  alias Wyram.Ability.{Fly, Jump, Walk}
  alias Wyram.Character.{Body, Definition}
  alias Wyram.Engine.Characters

  defp intent(sequence, epoch) do
    %{
      "sequence" => sequence,
      "epoch" => epoch,
      "forward" => 1.0,
      "right" => 0.0,
      "yaw" => 0.0,
      "pitch" => 0.0,
      "running" => true,
      "jump" => false
    }
  end

  test "one owner rejects stale input and teleport-invalidated epochs" do
    collision = fn queries ->
      {:ok,
       Enum.map(queries, fn {{x, y, z}, {dx, dy, dz}, _, _} ->
         {{x + dx, y + dy, z + dz}, {false, false, false}, false, {nil, nil, nil}}
       end)}
    end

    pid =
      start_supervised!(
        {Characters,
         name: nil,
         tick: false,
         definitions: [Definition.player()],
         collision: collision,
         publish: fn _ -> :ok end}
      )

    Characters.connect(pid)
    Characters.input(intent(2, 0), pid)
    Characters.input(intent(1, 0), pid)
    send(pid, :tick)
    snapshot = Characters.snapshot(pid)
    assert snapshot.input_sequence == 2
    assert snapshot.z < 0.5
    assert :ok = Characters.teleport(10.0, 80.0, 10.0, 0.0, 0.0, pid)
    Characters.input(intent(100, 0), pid)
    send(pid, :tick)
    teleported = Characters.snapshot(pid)
    assert teleported.epoch == 1
    assert teleported.input_sequence == 0
    assert_in_delta teleported.z, 10.0, 1.0e-9
  end

  test "the simulation keeps its fixed rate in real time" do
    collision = fn queries ->
      {:ok,
       Enum.map(queries, fn {at, _, _, _} ->
         {at, {false, false, false}, false, {nil, nil, nil}}
       end)}
    end

    pid =
      start_supervised!(
        {Characters,
         name: nil,
         definitions: [Definition.player()],
         collision: collision,
         publish: fn _ -> :ok end}
      )

    Characters.connect(pid)
    first = Characters.snapshot(pid).sequence
    started = System.monotonic_time(:microsecond)
    Process.sleep(1_500)
    ticks = Characters.snapshot(pid).sequence - first
    elapsed_ms = (System.monotonic_time(:microsecond) - started) / 1000
    expected = elapsed_ms / 20
    # A busy machine may stall once, and the clock drops the time of a long stall. Steps
    # that wait for coarse timers would only reach two thirds.
    assert ticks >= expected * 0.8 and ticks <= expected + 5,
           "#{ticks} steps instead of #{expected}"
  end

  test "expired input clears crawl intent and permits standing when clearance is available" do
    collision = fn queries ->
      {:ok,
       Enum.map(queries, fn {position, _, _, _} ->
         {position, {false, false, false}, false, {nil, nil, nil}}
       end)}
    end

    pid =
      start_supervised!(
        {Characters,
         name: nil,
         tick: false,
         definitions: [Definition.player()],
         collision: collision,
         publish: fn _ -> :ok end}
      )

    Characters.connect(pid)
    Characters.input(Map.put(intent(1, 0), "crawling", true), pid)
    send(pid, :tick)
    assert Characters.snapshot(pid).posture == :prone
    :sys.replace_state(pid, &%{&1 | received_at: System.monotonic_time(:millisecond) - 300})
    send(pid, :tick)
    snapshot = Characters.snapshot(pid)
    assert snapshot.posture == :stand
    assert snapshot.mode == :walk
    assert elem(:sys.get_state(pid).bodies["player"].velocity, 0) == 0.0
  end

  test "one dense owner simulates distinct creatures without applying player input to peers" do
    definitions = [
      Definition.player(),
      %Definition{
        id: "other",
        body: %Body{postures: %{stand: {1.4, 1.26}}},
        abilities: [%Walk{walk_speed: 2.0, run_speed: 4.0}],
        position: {2.5, 71.38, 0.5}
      }
    ]

    collision = fn queries ->
      {:ok,
       Enum.map(queries, fn {{x, y, z}, {dx, dy, dz}, _, _} ->
         {{x + dx, y + dy, z + dz}, {false, false, false}, false, {nil, nil, nil}}
       end)}
    end

    pid =
      start_supervised!(
        {Characters,
         name: nil,
         tick: false,
         definitions: definitions,
         collision: collision,
         publish: fn _ -> :ok end}
      )

    Characters.connect(pid)
    Characters.input(intent(1, 0), pid)
    send(pid, :tick)
    _ = Characters.snapshot(pid)
    bodies = :sys.get_state(pid).bodies
    assert bodies["player"].height == 1.8
    assert bodies["other"].height == 1.4
    assert elem(bodies["player"].position, 2) < 0.5
    assert elem(bodies["other"].position, 2) == 0.5
    assert %Walk{run_speed: 9.0} = walk(bodies["player"])
    assert %Walk{run_speed: 4.0} = walk(bodies["other"])
  end

  defp walk(body),
    do: Enum.find_value(body.abilities, &if(&1.ability == Walk, do: &1.settings))

  test "coalesced flight requests survive a released jump and teleport invalidates them" do
    collision = fn queries ->
      {:ok,
       Enum.map(queries, fn {{x, y, z}, {dx, dy, dz}, _, _} ->
         {{x + dx, y + dy, z + dz}, {false, false, false}, false, {nil, nil, nil}}
       end)}
    end

    flyer = %Definition{body: %Body{}, abilities: [%Fly{}, %Jump{}, %Walk{}]}

    pid =
      start_supervised!(
        {Characters,
         name: nil,
         tick: false,
         definitions: [flyer],
         collision: collision,
         publish: fn _ -> :ok end}
      )

    Characters.connect(pid)
    Characters.input(intent(1, 0) |> Map.put("flight_request", 1) |> Map.put("jump", true), pid)
    Characters.input(intent(2, 0) |> Map.put("flight_request", 1), pid)
    send(pid, :tick)
    snapshot = Characters.snapshot(pid)
    assert snapshot.mode == :fly
    assert snapshot.input_sequence == 2
    assert :ok = Characters.teleport(10.0, 80.0, 10.0, 0.0, 0.0, pid)
    Characters.input(intent(3, 0) |> Map.put("flight_request", 2), pid)
    send(pid, :tick)
    snapshot = Characters.snapshot(pid)
    assert snapshot.mode == :walk
    assert snapshot.input_sequence == 0
  end

  defmodule CountJumps do
    use Wyram.Ability, state: %{held: false, count: 0}

    @impl true
    def update(%{input: input, state: state} = turn) do
      count = if input.jump and not state.held, do: state.count + 1, else: state.count
      Turn.show(%{turn | state: %{held: input.jump, count: count}}, :presses, count: count)
    end
  end

  describe "a press of the jump key" do
    setup do
      floor = Wyram.TestTerrain.build(fn {_, y, _} -> if y < 0, do: :stone end)

      jumper = %Definition{
        position: {0.5, 0.0, 0.5},
        body: %Body{},
        abilities: [%Fly{}, %Jump{}, %Walk{}, %CountJumps{}]
      }

      pid =
        start_supervised!(
          {Characters,
           name: nil,
           tick: false,
           definitions: [jumper],
           collision: floor,
           publish: fn _ -> :ok end}
        )

      Characters.connect(pid)

      send = fn sequence, jump, requests ->
        packet = %{"jump" => jump, "jump_request" => requests}
        Characters.input(Map.merge(intent(sequence, 0), packet), pid)
      end

      step = fn ->
        send(pid, :tick)
        Characters.snapshot(pid)
      end

      send.(1, false, 0)
      assert step.().grounded
      %{pid: pid, send: send, step: step}
    end

    test "that begins and ends between two steps still hops, once", %{send: send, step: step} do
      send.(2, true, 1)
      send.(3, false, 1)
      heights = for _ <- 1..60, do: Enum.at(step.().feet, 1)
      assert Enum.max(heights) > 0.9 and Enum.max(heights) < 1.3
      assert Enum.take(heights, -10) == List.duplicate(0.0, 10)
    end

    test "a plugin sees each press in a pause once, even in one packet", %{
      pid: pid,
      send: send,
      step: step
    } do
      send.(2, true, 1)
      assert [%{data: %{count: 1}}] = step.().shown
      :sys.replace_state(pid, &%{&1 | received_at: System.monotonic_time(:millisecond) - 300})
      assert [%{data: %{count: 1}}] = step.().shown
      send.(3, true, 3)
      counts = for _ <- 1..5, do: hd(step.().shown).data.count
      assert counts == [2, 2, 3, 3, 3]
    end

    test "counts again when the release got lost between two steps", %{send: send, step: step} do
      send.(2, true, 1)
      steps = for _ <- 1..60, do: step.()
      assert List.last(steps).grounded
      send.(3, false, 1)
      send.(4, true, 2)
      assert Enum.any?(1..2, fn _ -> not step.().grounded end)
    end

    test "held through a pause, menu or teleport never jumps twice", %{
      pid: pid,
      send: send,
      step: step
    } do
      send.(2, true, 1)
      assert Enum.max(for _ <- 1..60, do: Enum.at(step.().feet, 1)) > 1.5

      :sys.replace_state(pid, &%{&1 | received_at: System.monotonic_time(:millisecond) - 300})
      assert step.().grounded
      send.(3, true, 1)
      assert Enum.all?(1..5, fn _ -> step.().grounded end)

      Characters.input(
        Map.merge(intent(4, 0), %{"cancel_actions" => true, "jump_request" => 1}),
        pid
      )

      assert step.().grounded
      send.(5, true, 1)
      assert Enum.all?(1..5, fn _ -> step.().grounded end)

      assert :ok = Characters.teleport(0.5, 1.62, 0.5, 0.0, 0.0, pid)
      assert step.().grounded
      Characters.input(Map.merge(intent(6, 1), %{"jump" => true, "jump_request" => 0}), pid)
      assert Enum.all?(1..5, fn _ -> step.().grounded end)
      Characters.input(Map.merge(intent(7, 1), %{"jump" => true, "jump_request" => 1}), pid)
      refute step.().grounded
    end

    test "resumes rising in flight even when the count is still zero", %{pid: pid, step: step} do
      assert :ok = Characters.teleport(0.5, 8.0, 0.5, 0.0, 0.0, pid)
      fly = Map.merge(intent(2, 1), %{"jump" => true, "jump_request" => 0, "flight_request" => 1})
      Characters.input(fly, pid)
      assert %{mode: :fly, velocity: [_, up, _]} = step.()
      assert up > 0
      :sys.replace_state(pid, &%{&1 | received_at: System.monotonic_time(:millisecond) - 300})
      assert step.().velocity == [0.0, 0.0, 0.0]
      Characters.input(%{fly | "sequence" => 3}, pid)
      assert Enum.at(step.().velocity, 1) > 0
    end

    test "waits through a menu if the release packet carries the first news of it",
         %{send: send, step: step} = context do
      Characters.input(
        Map.merge(intent(2, 0), %{"jump_request" => 1, "cancel_actions" => true}),
        context.pid
      )

      assert step.().grounded
      send.(3, false, 1)
      refute step.().grounded
      assert Enum.all?(Enum.drop(for(_ <- 1..60, do: step.()), 40), & &1.grounded)

      for bad <- [-1, 1.5, "1"], do: send.(4, false, bad)
      assert step.().input_sequence == 3
    end
  end

  # The process that owns the client can crash. A new one starts a new client, which counts its
  # packets and presses from zero again. The character flies on in the meantime.
  describe "a new client in place of a lost one" do
    setup do
      test = self()

      free = fn queries ->
        {:ok,
         Enum.map(queries, fn {{x, y, z}, {dx, dy, dz}, _, _} ->
           {{x + dx, y + dy, z + dz}, {false, false, false}, false, {nil, nil, nil}}
         end)}
      end

      pid =
        start_supervised!(
          {Characters,
           name: nil,
           tick: false,
           definitions: [%Definition{body: %Body{}, abilities: [%Fly{}, %Jump{}, %Walk{}]}],
           collision: free,
           publish: fn _ -> send(test, :published) end}
        )

      Characters.connect(pid)
      for sequence <- 1..40, do: press(sequence, 3, pid)
      assert %{mode: :fly, input_sequence: 40} = step(pid)
      assert_received :published
      %{pid: pid}
    end

    test "is heard from its first packet and first press on", %{pid: pid} do
      for lose <- [fn -> :ok end, fn -> Characters.disconnect(pid) end] do
        lose.()
        Characters.connect(pid)
        assert step(pid).mode == :fly
        press(1, 0, pid)
        assert %{mode: :fly, input_sequence: 1} = step(pid)
        press(2, 1, pid)
        assert %{mode: :run, input_sequence: 2} = step(pid)
        # Fly again for the next round.
        press(3, 2, pid)
        assert %{mode: :fly} = step(pid)
      end
    end

    test "gets the characters, although the lost one never asked for more", %{pid: pid} do
      step(pid)
      refute_received :published
      Characters.connect(pid)
      Characters.snapshot(pid)
      assert_received :published
    end

    defp press(sequence, flights, pid),
      do: Characters.input(Map.put(intent(sequence, 0), "flight_request", flights), pid)

    defp step(pid) do
      send(pid, :tick)
      Characters.snapshot(pid)
    end
  end

  test "a creature made of abilities is owned, teleported and frozen like any other" do
    missing = :atomics.new(1, [])

    collision = fn queries ->
      if :atomics.get(missing, 1) == 1 do
        {:error, :terrain_unavailable}
      else
        {:ok,
         Enum.map(queries, fn {{x, y, z}, {dx, dy, dz}, _, _} ->
           {{x + dx, y + dy, z + dz}, {false, false, false}, false, {nil, nil, nil}}
         end)}
      end
    end

    definition = %Definition{
      model: "forest:dwarf",
      body: %Body{postures: %{stand: {1.4, 1.2}}},
      abilities: [%Jump{}, %Walk{}],
      yaw: 0.5
    }

    pid =
      start_supervised!(
        {Characters,
         name: nil,
         tick: false,
         definitions: [definition],
         collision: collision,
         publish: fn _ -> :ok end}
      )

    assert %{model: "forest:dwarf", standing_height: 1.4, yaw: 0.5} = Characters.snapshot(pid)
    Characters.connect(pid)
    Characters.input(intent(1, 0), pid)
    send(pid, :tick)
    moving = Characters.snapshot(pid)
    assert Enum.at(moving.velocity, 2) < 0

    assert :ok = Characters.teleport(10.0, 80.0, 10.0, 0.0, 0.0, pid)
    placed = Characters.snapshot(pid)
    assert placed.feet == [10.0, 80.0 - 1.2, 10.0]
    assert placed.velocity == [0.0, 0.0, 0.0]

    :atomics.put(missing, 1, 1)
    send(pid, :tick)
    frozen = Characters.snapshot(pid)
    assert frozen.unavailable
    assert frozen.feet == placed.feet
  end
end
