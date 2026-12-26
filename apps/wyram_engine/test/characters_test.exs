defmodule Wyram.Engine.CharactersTest do
  use ExUnit.Case, async: true
  alias Wyram.Ability.{Fly, Jump, Walk}
  alias Wyram.Block.Ref
  alias Wyram.Character.{Body, Definition}
  alias Wyram.Engine.{Characters, PlayerEdit, WorldSave}

  @tag :tmp_dir
  test "a dive resumes from frozen breath across a Creative restart", %{tmp_dir: dir} do
    water = Wyram.TestTerrain.build(fn _ -> :water end)

    open = fn directory ->
      definition = %Definition{
        body: %Body{gravity: 0.0},
        abilities: [],
        position: {0.5, 0.5, 0.5}
      }

      pid =
        start_supervised!(
          {Characters,
           name: nil,
           tick: false,
           directory: directory,
           definitions: [definition],
           collision: water,
           publish: fn _ -> :ok end}
        )

      Characters.connect(pid)
      pid
    end

    :ok =
      WorldSave.write_player(dir, :survival, %{health: 0.4, thirst: 0.2, hunger: 0.7, breath: 1.0})

    player = open.(dir)
    Characters.play_mode(:survival, player)
    for _ <- 1..33, do: send(player, :tick)
    %{health: 0.4, thirst: thirst, hunger: hunger, breath: left} = Characters.snapshot(player)
    assert_in_delta thirst, 0.2 - 33 / 72_000, 1.0e-9
    assert_in_delta hunger, 0.7 - 33 / 144_000, 1.0e-9
    assert left < 1.0
    Characters.play_mode(:creative, player)
    for _ <- 1..50, do: send(player, :tick)
    assert Characters.snapshot(player).breath == left
    stop_supervised!(Characters)
    resumed = open.(dir)

    assert %{health: 0.4, thirst: ^thirst, hunger: ^hunger, breath: ^left, play_mode: :creative} =
             Characters.snapshot(resumed)

    Characters.play_mode(:survival, resumed)
    send(resumed, :tick)
    assert_in_delta Characters.snapshot(resumed).breath, 0.966, 1.0e-9
    stop_supervised!(Characters)

    # A world reopened after abrupt interruption sees the first hit, then
    # one checkpoint per simulation second during sustained harm.
    assert :ok = WorldSave.write_player(dir, :survival, %{health: 1.0, breath: 0.0})
    drowning = open.(dir)
    for _ <- 1..49, do: send(drowning, :tick)
    assert_in_delta Characters.snapshot(drowning).health, 0.902, 1.0e-9
    assert_in_delta WorldSave.read_survival(dir).health, 0.998, 1.0e-9
    send(drowning, :tick)
    assert_in_delta Characters.snapshot(drowning).health, 0.9, 1.0e-9
    assert_in_delta WorldSave.read_survival(dir).health, 0.9, 1.0e-9
    stop_supervised!(Characters)
    assert Characters.snapshot(open.(Path.join(dir, "other"))).breath == 1.0
  end

  @tag :tmp_dir
  test "a hurt player resumes after Creative and restart at the same active time", %{tmp_dir: dir} do
    floor = fn queries ->
      {:ok,
       Enum.map(queries, fn {{x, y, z}, {dx, dy, dz}, _, _} ->
         {{x + dx, max(0.0, y + dy), z + dz}, {false, y + dy < 0, false}, false, {nil, nil, nil}}
       end)}
    end

    open = fn directory ->
      definition = %Definition{
        body: %Body{},
        abilities: [%Wyram.Ability.Land{}, %Walk{}],
        position: {0.5, 15.0, 0.5}
      }

      pid =
        start_supervised!(
          {Characters,
           name: nil,
           tick: false,
           directory: directory,
           definitions: [definition],
           collision: floor,
           publish: fn _ -> :ok end}
        )

      Characters.connect(pid)
      pid
    end

    player = open.(dir)
    Characters.play_mode(:survival, player)
    for _ <- 1..60, do: send(player, :tick)
    %{health: hurt, thirst: thirst, hunger: hunger} = Characters.snapshot(player)
    assert_in_delta hunger, 1 - 60 / 144_000, 1.0e-9
    assert_in_delta thirst, 1 - 60 / 72_000, 1.0e-9
    assert hurt > 0 and hurt < 1
    Characters.play_mode(:creative, player)
    for _ <- 1..300, do: send(player, :tick)
    assert Characters.snapshot(player).health == hurt
    stop_supervised!(Characters)
    reopened = open.(dir)

    assert %{health: ^hurt, thirst: ^thirst, hunger: ^hunger, play_mode: :creative} =
             Characters.snapshot(reopened)

    Characters.play_mode(:survival, reopened)
    send(reopened, :tick)
    assert_in_delta Characters.snapshot(reopened).health, hurt + 0.00025, 1.0e-9
    stop_supervised!(Characters)
    resumed = Characters.snapshot(open.(dir))
    assert_in_delta resumed.hunger, hunger - 1 / 144_000, 1.0e-9
    assert_in_delta resumed.thirst, thirst - 1 / 72_000, 1.0e-9
    assert resumed.play_mode == :survival
    assert_in_delta resumed.health, hurt + 0.00025, 1.0e-9
    stop_supervised!(Characters)
    assert Characters.snapshot(open.(Path.join(dir, "other"))).health == 1.0
  end

  @tag :tmp_dir
  test "empty-hand use checks the current water, reach, epoch and mode without healing", %{
    tmp_dir: dir
  } do
    alias Wyram.Engine.WorldSave
    :ok = WorldSave.write_player(dir, :survival, %{health: 0.4, thirst: 0.2})

    definition = %Definition{
      drink: Ref.new!("test", "water"),
      body: %Body{},
      abilities: [%Walk{}],
      position: {0.5, 0.0, 0.5}
    }

    {:ok, world} = Agent.start_link(fn -> %{} end)
    read = fn cells -> Agent.get(world, &Map.take(&1, cells)) end

    pid =
      start_supervised!(
        {Characters,
         name: nil,
         tick: false,
         directory: dir,
         definitions: [definition],
         read_cells: read,
         publish: fn _ -> :ok end}
      )

    Characters.connect(pid)
    water = %{{0, 1, -2} => "test:water"}

    for cells <- [
          %{},
          %{{0, 1, -1} => "wyram:lava"},
          %{{0, 1, -5} => "test:water"},
          Map.put(water, {0, 1, -1}, "stone")
        ] do
      Agent.update(world, fn _ -> cells end)
      Characters.use_hand(0, nil, {0.0, 0.0}, pid)
      assert Characters.snapshot(pid).thirst == 0.2
    end

    Agent.update(world, fn _ -> water end)
    Characters.use_hand(1, nil, {0.0, 0.0}, pid)
    Characters.use_hand(0, 12, {0.0, 0.0}, pid)
    assert Characters.snapshot(pid).thirst == 0.2
    Characters.play_mode(:creative, pid)
    Characters.use_hand(0, nil, {0.0, 0.0}, pid)
    assert Characters.snapshot(pid).thirst == 0.2
    Characters.play_mode(:survival, pid)
    Characters.use_hand(0, nil, {0.0, 0.0}, pid)
    assert %{health: 0.4, thirst: 1.0} = Characters.snapshot(pid)
    assert WorldSave.read_survival(dir).thirst == 1.0
  end

  @tag :tmp_dir
  test "death clears held input and starts a fresh epoch above an obstructed start", %{
    tmp_dir: dir
  } do
    :ok = WorldSave.write_player(dir, :survival, %{health: 0.001, breath: 0.0, thirst: 0.2})

    terrain =
      Wyram.TestTerrain.build(fn
        {_, y, _} when y < 0 -> :water
        {0, 3, 0} -> :stone
        _ -> nil
      end)

    definition = %Definition{
      drink: Ref.new!("test", "water"),
      body: %Body{gravity: 0.0},
      abilities: [%Walk{}],
      position: {0.5, 2.0, 0.5}
    }

    pid =
      start_supervised!(
        {Characters,
         name: nil,
         tick: false,
         directory: dir,
         definitions: [definition],
         collision: terrain,
         publish: fn _ -> :ok end,
         read_cells: fn cells -> Map.take(%{{0, 5, -1} => "test:water"}, cells) end}
      )

    Characters.connect(pid)
    :ok = Characters.teleport(0.5, -2.0, 0.5, 0, 0, pid)
    Characters.input(intent(8, 1), pid)
    send(pid, :tick)

    assert %{
             feet: [0.5, 4.0, 0.5],
             epoch: 2,
             input_sequence: 0,
             health: 1.0,
             breath: 1.0,
             harm_sequence: hit,
             posture: :stand
           } = Characters.snapshot(pid)

    Characters.input(intent(9, 1), pid)
    Characters.use_hand(1, nil, {0.0, 0.0}, pid)
    send(pid, :tick)

    assert %{
             feet: [0.5, 4.0, 0.5],
             epoch: 2,
             input_sequence: 0,
             health: 1.0,
             harm_sequence: ^hit,
             thirst: thirst
           } = Characters.snapshot(pid)

    assert thirst < 0.2
    Characters.use_hand(2, nil, {0.0, 0.0}, pid)
    assert Characters.snapshot(pid).thirst == 1.0
    Characters.input(intent(1, 2), pid)
    send(pid, :tick)
    assert Characters.snapshot(pid).input_sequence == 1
  end

  @tag :tmp_dir
  test "the mode of the world decides for every creature that can die", %{tmp_dir: dir} do
    definition = fn id, x, dies ->
      %Definition{
        id: id,
        dies: dies,
        body: %Body{gravity: 0.0},
        abilities: [],
        position: {x, 2.0, 0.5}
      }
    end

    pid =
      start_supervised!(
        {Characters,
         name: nil,
         tick: false,
         directory: dir,
         definitions: [
           definition.("player", 0.5, true),
           definition.("companion", 3.5, true),
           definition.("dummy", 6.5, false)
         ],
         collision: Wyram.TestTerrain.solid(fn {_, y, _} -> y < 0 end),
         publish: fn _ -> :ok end}
      )

    Characters.connect(pid)

    # Strikes everyone and says what is left of their health.
    strike = fn harm ->
      hit = %Wyram.Character.Hit{harm: harm}
      for id <- ~w(player companion dummy), do: :ok = Characters.hit(id, hit, pid)
      send(pid, :tick)
      :sys.get_state(pid).bodies |> Map.new(fn {id, body} -> {id, body.survival.health} end)
    end

    assert strike.(0.5) == %{"player" => 1.0, "companion" => 1.0, "dummy" => 1.0}
    Characters.play_mode(:survival, pid)
    assert strike.(0.25) == %{"player" => 0.75, "companion" => 0.75, "dummy" => 1.0}
    assert WorldSave.read_survival(dir).health == 0.75

    # The companion dies, comes back and can die again.
    :ok = Characters.hit("companion", %Wyram.Character.Hit{harm: 1.0}, pid)
    send(pid, :tick)
    companion = :sys.get_state(pid).bodies["companion"]
    assert companion.position == {3.5, 2.0, 0.5}
    # It has no hunger or thirst, because it can't eat or drink.
    assert companion.survival == %{health: 1.0, thirst: 1.0, hunger: 1.0, breath: 1.0}

    Characters.play_mode(:creative, pid)
    left = strike.(0.0)
    assert strike.(0.5) == left
  end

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

    test "held over a landing, then pressed again by a new client before the next step, jumps", %{
      pid: pid,
      send: send,
      step: step
    } do
      send.(2, true, 1)
      assert Enum.max(for _ <- 1..60, do: Enum.at(step.().feet, 1)) > 1.5
      Characters.connect(pid)
      Characters.input(Map.put(intent(1, 0), "cancel_actions", true), pid)
      send.(2, true, 1)
      assert Enum.any?(1..2, fn _ -> not step.().grounded end)
      landed = for _ <- 1..60, do: step.()
      assert List.last(landed).grounded
      assert List.last(landed).shown == [%{kind: :presses, data: %{count: 2}}]
    end
  end

  # What a creature saw of the keys that count, one line per ability that has a say.
  defmodule CountPresses do
    use Wyram.Ability, state: %{jump: false, roll: false, jumps: 0, rolls: 0}

    @impl true
    def update(%{input: input, state: state} = turn) do
      state = %{
        jump: input.jump,
        roll: input.rolling,
        jumps: state.jumps + if(input.jump and not state.jump, do: 1, else: 0),
        rolls: state.rolls + if(input.rolling and not state.roll, do: 1, else: 0)
      }

      shown = [jumps: state.jumps, rolls: state.rolls, flights: input.flight_request]
      Turn.show(%{turn | state: state}, :presses, [{:hooks, input.hook_request} | shown])
    end
  end

  describe "presses while terrain is missing" do
    setup do
      floor = Wyram.TestTerrain.build(fn {_, y, _} -> if y < 0, do: :stone end)
      missing = :atomics.new(1, [])

      # Terrain can be missing as a whole, or only around the creature.
      collision = fn queries ->
        case :atomics.get(missing, 1) do
          0 -> floor.(queries)
          1 -> {:error, :terrain_unavailable}
          2 -> Wyram.TestTerrain.missing(queries)
        end
      end

      %{collision: collision, missing: missing}
    end

    for {how, code} <- [everywhere: 1, around_the_creature: 2] do
      test "#{how} wait for it and then count once", %{collision: collision, missing: missing} do
        abilities = [%Wyram.Ability.Hook{}, %CountPresses{}]
        pid = owner(abilities, collision)
        presses = Map.new(~w(jump roll flight hook), &{"#{&1}_request", 1})
        step(pid)
        :atomics.put(missing, 1, unquote(code))

        packet = Map.merge(presses, %{"jump" => true, "rolling" => true, "pitch" => -1.0})
        Characters.input(Map.merge(intent(1, 0), packet), pid)
        assert %{unavailable: true} = step(pid)
        assert %{unavailable: true} = step(pid)
        :atomics.put(missing, 1, 0)

        for _ <- 1..5, do: step(pid)
        assert %{jumps: 1, rolls: 1, flights: 1, hooks: 1} = shown(pid, :presses)
        assert %{state: :attached} = shown(pid, :rope)
      end

      test "#{how} still make the creature jump, fly and roll", context do
        %{collision: collision, missing: missing} = context

        for {ability, name, moves?} <- [
              {%Jump{}, "jump", &(not &1.grounded)},
              {%Fly{}, "flight", &(&1.mode == :fly)},
              {%Wyram.Ability.Roll{}, "roll", &(&1.mode == :roll)}
            ] do
          :atomics.put(missing, 1, 0)
          pid = owner([ability, %Walk{}], collision)
          step(pid)
          :atomics.put(missing, 1, unquote(code))
          packet = %{"#{name}_request" => 1}
          Characters.input(Map.merge(intent(1, 0), packet), pid)
          step(pid)
          :atomics.put(missing, 1, 0)
          steps = for _ <- 1..60, do: step(pid)
          assert steps |> Enum.take(3) |> Enum.any?(moves?), name

          # Once: what goes on by itself later is no second press.
          if name != "flight", do: refute(steps |> Enum.drop(40) |> Enum.any?(moves?), name)
        end
      end
    end

    test "are not kept from a creature that was teleported out of it", context do
      %{collision: collision, missing: missing} = context
      pid = owner([%Fly{}, %Walk{}], collision)
      :atomics.put(missing, 1, 1)
      assert step(pid).unavailable
      :atomics.put(missing, 1, 0)
      assert :ok = Characters.teleport(0.5, 5.0, 0.5, 0.0, 0.0, pid)
      refute Characters.snapshot(pid).unavailable
      Characters.input(Map.put(intent(1, 1), "flight_request", 1), pid)
      assert step(pid).mode == :fly
    end
  end

  test "a tap on the key of a roll between two steps rolls once" do
    floor = Wyram.TestTerrain.build(fn {_, y, _} -> if y < 0, do: :stone end)
    pid = owner([%Wyram.Ability.Roll{}, %Walk{}], floor)
    step(pid)
    Characters.input(Map.merge(intent(1, 0), %{"rolling" => true, "roll_request" => 1}), pid)
    Characters.input(Map.merge(intent(2, 0), %{"rolling" => false, "roll_request" => 1}), pid)
    modes = for _ <- 1..80, do: step(pid).mode
    assert hd(modes) == :roll
    assert modes |> Enum.dedup() |> Enum.count(&(&1 == :roll)) == 1

    # Held through a menu it is still the same press.
    Characters.input(Map.merge(intent(3, 0), %{"rolling" => true, "roll_request" => 2}), pid)
    assert step(pid).mode == :roll

    Characters.input(
      Map.merge(intent(4, 0), %{"cancel_actions" => true, "roll_request" => 2}),
      pid
    )

    for _ <- 1..60, do: step(pid)
    Characters.input(Map.merge(intent(5, 0), %{"rolling" => true, "roll_request" => 2}), pid)
    refute Enum.any?(1..5, fn _ -> step(pid).mode == :roll end)
  end

  test "the next hook flies where the player looked at the press, not at the step" do
    # A floor to hook, and a ceiling that a hook would meet along the later look.
    room = Wyram.TestTerrain.build(fn {_, y, _} -> if y < 0 or y > 12, do: :stone end)
    pid = owner([%Wyram.Ability.Hook{}, %Walk{}], room)
    hook = &Map.merge(intent(&1, 0), Map.merge(%{"forward" => 0.0}, &2))
    Characters.input(hook.(1, %{"pitch" => -1.0, "hook_request" => 1}), pid)
    for _ <- 1..5, do: step(pid)
    assert %{state: :attached, hook: [_, y, _]} = shown(pid, :rope)
    assert_in_delta y, 0.0, 1.0e-6

    press = %{"hook_request" => 2, "hook_yaw" => 1.0, "hook_pitch" => -1.0}

    Characters.input(
      hook.(2, Map.merge(press, %{"yaw" => 1.0, "pitch" => -1.0, "hook" => true})),
      pid
    )

    Characters.input(hook.(3, Map.merge(press, %{"yaw" => 0.0, "pitch" => 1.0})), pid)
    step(pid)
    assert %{state: :flying, way: [x, y, _]} = shown(pid, :rope)
    assert x > 0.4 and y < -0.8

    # The first shot does the same.
    for _ <- 1..5, do: step(pid)
    let_go = %{"pitch" => 1.0, "hook_request" => 3, "hook" => true}
    Characters.input(hook.(4, let_go), pid)
    for _ <- 1..20, do: step(pid)
    Characters.input(hook.(5, %{"hook_request" => 3}), pid)
    step(pid)
    assert %{state: :ready} = shown(pid, :rope)
    later = %{"pitch" => 1.0, "hook_request" => 4, "hook_yaw" => 0.0, "hook_pitch" => -1.0}
    Characters.input(hook.(6, later), pid)
    step(pid)
    assert %{state: :flying, way: [_, y, _]} = shown(pid, :rope)
    assert y < -0.8
  end

  # Edits come at any time, also while a step has looked at the terrain and not moved the body yet.
  test "a block that the player places never ends up in a body, whatever that does" do
    {:ok, blocks} = Agent.start_link(fn -> MapSet.new() end)
    {:ok, plan} = Agent.start_link(fn -> {0, nil} end)

    edit = fn at, id, characters ->
      current = if Agent.get(blocks, &(at in &1)), do: 1, else: 0

      with :ok <- PlayerEdit.check(at, id, current, characters, []) do
        change = if id == 0, do: &MapSet.delete/2, else: &MapSet.put/2
        Agent.update(blocks, &change.(&1, at))
      end
    end

    # After so many looks at the terrain the edit is asked for, in the middle of the step.
    collision = fn queries ->
      placed = Agent.get(blocks, & &1)
      solid = fn {_, y, _} = at -> if y < 0 or at in placed, do: :stone end
      terrain = Process.get(placed) || Wyram.TestTerrain.build(solid)
      Process.put(placed, terrain)
      answers = terrain.(queries)

      case Agent.get_and_update(plan, fn {looks, ask} -> {{looks, ask}, {looks - 1, ask}} end) do
        {1, ask} -> ask.()
        _ -> :ok
      end

      answers
    end

    dwarf = %{Definition.player() | position: {0.5, 0.0, 0.5}, pitch: 0.0}

    pid =
      start_supervised!(
        {Characters,
         name: nil,
         tick: false,
         definitions: [dwarf],
         collision: collision,
         edit: edit,
         publish: fn _ -> :ok end}
      )

    Characters.connect(pid)
    crawl = %{"forward" => 0.0, "crawling" => true}

    placed =
      for {keys, at} <- [
            {%{}, {0, 1, 0}},
            {%{"jump" => true}, {0, 2, 0}},
            {%{"forward" => 1.0}, {0, 0, -1}},
            {%{"rolling" => true}, {0, 0, -1}}
          ],
          prone <- [true, false],
          looks <- 1..4 do
        Agent.update(blocks, fn _ -> MapSet.new() end)
        assert :ok = Characters.teleport(0.5, 1.62, 0.5, 0.0, 0.0, pid)
        epoch = Characters.snapshot(pid).epoch
        Characters.input(Map.merge(intent(1, epoch), %{crawl | "crawling" => prone}), pid)
        for _ <- 1..3, do: step(pid)

        counts = %{"jump_request" => 1, "roll_request" => 1, "forward" => 0.0}
        Characters.input(intent(2, epoch) |> Map.merge(counts) |> Map.merge(keys), pid)
        Agent.update(plan, fn _ -> {looks, fn -> Characters.edit(at, 1, pid) end} end)

        for _ <- 1..4 do
          body = step(pid)
          for cell <- Agent.get(blocks, &MapSet.to_list/1), do: refute(inside?(body, cell))
        end

        # It is not stuck either.
        before = Characters.snapshot(pid).feet
        Characters.input(Map.merge(intent(3, epoch), %{"right" => 1.0, "forward" => 0.0}), pid)
        for _ <- 1..10, do: step(pid)
        assert Characters.snapshot(pid).feet != before
        Agent.get(blocks, &(at in &1))
      end

    # Edits that hit nobody go through, so refusing all of them is no way out.
    assert Enum.count(placed, & &1) > 5
  end

  defp inside?(%{feet: feet, radius: radius, height: height}, cell) do
    low = Enum.zip_with(feet, [-radius, 0.0, -radius], &+/2)
    high = Enum.zip_with(feet, [radius, height, radius], &+/2)

    [low, high, Tuple.to_list(cell)]
    |> Enum.zip_with(fn [a, b, c] -> a < c + 1 - 1.0e-6 and b > c + 1.0e-6 end)
    |> Enum.all?()
  end

  test "Survival ends active flight and spends denied presses without replacing the dwarf" do
    pid = owner([%Fly{}, %Walk{}], Wyram.TestTerrain.build(fn _ -> nil end))
    assert Characters.snapshot(pid).play_mode == :creative
    Characters.input(Map.put(intent(1, 0), "flight_request", 1), pid)
    assert %{mode: :fly, feet: feet, epoch: epoch} = step(pid)

    Characters.play_mode(:survival, pid)

    assert %{play_mode: :survival, feet: ^feet, epoch: ^epoch, action: nil} =
             Characters.snapshot(pid)

    refute step(pid).mode == :fly
    Characters.input(Map.put(intent(2, 0), "flight_request", 2), pid)
    refute step(pid).mode == :fly

    Characters.input(Map.put(intent(3, 0), "flight_request", 3), pid)
    Characters.play_mode(:creative, pid)
    refute step(pid).mode == :fly
    Characters.input(Map.put(intent(4, 0), "flight_request", 4), pid)
    assert step(pid).mode == :fly
    Characters.play_mode(:survival, pid)
    Characters.play_mode(:creative, pid)
    refute step(pid).mode == :fly

    Characters.play_mode(:survival, pid)
    Characters.input(Map.put(intent(5, 0), "flight_request", 5), pid)
    Characters.play_mode(:creative, pid)
    Characters.connect(pid)
    Characters.input(Map.put(intent(1, 0), "flight_request", 1), pid)
    assert step(pid).mode == :fly
  end

  defp owner(abilities, collision) do
    definition = %Definition{position: {0.5, 0.0, 0.5}, body: %Body{}, abilities: abilities}

    pid =
      start_supervised!(
        {Characters,
         name: nil,
         tick: false,
         definitions: [definition],
         collision: collision,
         publish: fn _ -> :ok end},
        id: make_ref()
      )

    Characters.connect(pid)
    pid
  end

  defp shown(pid, kind),
    do: Enum.find_value(Characters.snapshot(pid).shown, &if(&1.kind == kind, do: &1.data))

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
  end

  defp step(pid) do
    send(pid, :tick)
    Characters.snapshot(pid)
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
