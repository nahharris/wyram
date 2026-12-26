defmodule Wyram.Engine.CharacterLandingTest do
  use ExUnit.Case, async: true
  alias Wyram.Ability.{Jump, Land, Roll, Slide, Sneak, Walk}
  alias Wyram.Character.{Body, Definition, Input, State, Step}
  alias Wyram.Engine.Native

  # Throws the creature back up from every landing.
  defmodule Spring do
    use Wyram.Ability

    @impl true
    def settle(%{contact: %{landed: true}, motion: %{velocity: {x, _, z}}} = turn),
      do: Turn.move(turn, velocity: {x, 8.0, z})

    def settle(turn), do: turn
  end

  # Takes every landing over without changing how the creature moves.
  defmodule Cushion do
    use Wyram.Ability
    @impl true
    def settle(%{contact: %{landed: true}} = turn), do: Turn.move(turn, cue: {:splash, 0.2})
    def settle(turn), do: turn
  end

  @run %{Input.idle() | forward: 1.0, running: true}
  @roll %{@run | rolling: true}
  @abilities [%Roll{}, %Jump{}, %Land{}, %Sneak{}, %Walk{}, %Slide{}]

  test "both needs gate running and recovery and share one nonlethal loss" do
    advance = fn hunger, thirst, health, input ->
      body = %{falling(0, 0) | grounded: true, play_mode: :survival}
      survival = %{body.survival | health: health, thirst: thirst, hunger: hunger}
      State.snapshot(step(%{body | survival: survival}, input))
    end

    run = advance.(1 / 3, 1 / 3, 0.5, @run)
    assert run.mode == :run and run.health > 0.5
    assert run.hunger < advance.(1 / 3, 1 / 3, 0.5, Input.idle()).hunger
    assert %{mode: :walk, health: 0.5} = advance.(0.333, 1.0, 0.5, @run)

    for {food, water} <- [{0.0, 0.0}, {1.0, 0.0}, {0.0, 1.0}] do
      assert %{mode: :walk, health: 0.49975} = advance.(food, water, 0.5, @run)
      assert advance.(food, water, 0.25001, @run).health == 0.25
      assert advance.(food, water, 0.1, @run).health == 0.1
    end
  end

  test "effort costs water and only rested dwarves run and recover" do
    body = %{falling(0, 0) | grounded: true, play_mode: :survival}

    advance = fn thirst, health, input ->
      body = %{body | survival: %{body.survival | health: health, thirst: thirst}}
      State.snapshot(step(body, input))
    end

    rested = advance.(1 / 3, 0.5, @run)
    assert rested.mode == :run
    assert rested.health > 0.5
    assert rested.thirst < advance.(1 / 3, 0.5, Input.idle()).thirst
    assert %{mode: :walk, health: 0.5} = advance.(0.333, 0.5, @run)
    assert advance.(0.0, 0.5, @run).health < 0.5
    assert advance.(0.0, 0.25001, @run).health == 0.25
    assert advance.(0.0, 0.1, @run).health == 0.1

    empty = put_in(body.survival.thirst, 0.0)

    assert %{mode: :run, thirst: +0.0} =
             State.snapshot(step(%{empty | play_mode: :creative}, @run))

    falling = %{empty | position: {0.5, 0.1, 0.5}, grounded: false, velocity: {0.0, -40.0, 0.0}}
    assert %{health: 1.0, harm_sequence: hit} = State.snapshot(step(falling, @run))
    assert hit > 0
  end

  test "a fast downward sweep that only hits a wall leaves health full" do
    wall = &world(&1, fn {_, _, z} -> z < 0 end)
    body = falling(3)
    hit = step(%{body | play_mode: :survival, velocity: {0.0, -40.0, -29.0}}, @run, wall)
    assert %{health: 1.0, grounded: false, velocity: [_, down, stopped]} = State.snapshot(hit)
    assert down == -40 and stopped == 0
  end

  test "terminal impact returns once to the original start, clearing the old contact" do
    body = falling(2)
    falling = State.teleport(body, {2.0, 0.1, 0.5}, {0.0, 0.0}, 1)
    returned = step(%{falling | play_mode: :survival, velocity: {0.0, -40.0, 0.0}}, @run)

    assert %{health: 1.0, feet: [0.5, 2.0, 0.5], action: nil} =
             State.snapshot(returned)

    assert State.snapshot(returned).velocity == [0, 0, 0]
    next = State.snapshot(step(returned, @run))
    assert next.y < State.snapshot(returned).y
    assert next.health == 1.0
  end

  test "recovery gains five percent in four active seconds and stops at full" do
    body = falling(0.1)
    hurt = step(%{body | play_mode: :survival, velocity: {0.0, -33.0, 0.0}}, @run)
    paused = List.last(trace(%{hurt | play_mode: :creative}, Input.idle(), 200))
    assert State.snapshot(paused).health == State.snapshot(hurt).health
    resumed = List.last(trace(%{paused | play_mode: :survival}, Input.idle(), 200))
    assert_in_delta State.snapshot(resumed).health, State.snapshot(hurt).health + 0.05, 1.0e-9
    assert State.snapshot(List.last(trace(resumed, Input.idle(), 2200))).health == 1.0
  end

  test "only a downward landing costs health, once, with credit for a successful roll" do
    for {impact, input, remaining} <- [
          {26.99, @run, 1.0},
          {27, @run, 1.0},
          {27.01, @run, 12.99 / 13},
          {33.5, @run, 0.5},
          {35, @roll, 1.0},
          {40, @roll, 8 / 13},
          {35, %{@roll | cancel_actions: true}, 5 / 13}
        ] do
      creature = falling(0.1, 9, body: %Body{gravity: 0.0})
      landed = step(%{creature | play_mode: :survival, velocity: {0.0, -impact, -9.0}}, input)
      assert_in_delta State.snapshot(landed).health, remaining, 1.0e-8
      assert State.snapshot(step(landed, @run)).health >= remaining - 1.0e-8
    end
  end

  test "jumps and drops of up to five blocks cost no speed" do
    for height <- [1, 2, 3, 4, 5] do
      {before, landed, _} = land(falling(height), fn _ -> @run end)
      assert_in_delta speed(landed), speed(before), 1.0e-6
      assert pose(landed) == nil
    end

    jumping = trace(%{falling(0) | grounded: true}, %{@run | jump: true}, 60)
    assert Enum.any?(jumping, &(elem(&1.position, 1) > 1.5))
    assert Enum.all?(jumping, &(speed(&1) > 8.99 and pose(&1) == nil))
  end

  test "a drop of six blocks or more costs speed, the more the harder the impact" do
    kept =
      for height <- [6, 9, 12, 18, 24] do
        {before, landed, after_it} = land(falling(height), fn _ -> @run end)
        assert pose(landed) == "heavy_landing"
        assert landed.transition == :landing
        # The creature answers in the next step, and soon runs again.
        assert speed(hd(after_it)) > speed(landed)
        assert Enum.find_index(after_it, &(speed(&1) > 8.99)) * 0.02 < 0.8
        speed(landed) / speed(before)
      end

    assert hd(kept) < 0.7
    assert List.last(kept) > 0.1
    assert kept == Enum.sort(kept, :desc) and kept == Enum.uniq(kept)
  end

  test "a heavy landing never keeps a creature from acting" do
    {_, landed, _} = land(falling(9), fn _ -> @run end)
    assert %{grounded: false} = jumped = step(landed, %{@run | jump: true})
    assert elem(jumped.velocity, 1) > 9.0
    assert pose(jumped) == nil
    assert %{action: %{kind: :roll}} = step(landed, @roll)

    # A creature that goes on is up again sooner than one that stands.
    [going, standing] =
      for input <- [@run, Input.idle()] do
        {_, _, after_it} = land(falling(9), fn _ -> input end)
        Enum.find_index(after_it, &(pose(&1) != "heavy_landing")) * 0.02
      end

    assert going < 0.25
    assert standing > going and standing < 0.6
  end

  test "a roll pressed in the last 0.2 seconds keeps the speed, and then runs on" do
    for speed <- [9.0, 18.0], early <- [1, 5, 9] do
      {before, landed, after_it} = land(falling(9, speed), pressed(early, 3))
      assert_in_delta speed(landed), speed(before), 1.0e-6
      rolling = Enum.take_while(after_it, & &1.action)
      assert length(rolling) * 0.02 > 0.3 and length(rolling) * 0.02 < 0.5
      assert Enum.all?(rolling, &(pose(&1) == "rolling_landing" and &1.action.kind == :roll))
      assert Enum.all?(rolling, &(abs(speed(&1) - speed(before)) < 1.0e-6))
      assert Enum.all?(Enum.drop(rolling, 1), &(&1.posture == :prone))
      after_roll = Enum.at(after_it, length(rolling) + 2)
      assert %{posture: :stand, action: nil} = after_roll
      assert pose(after_roll) == nil
      assert speed(after_roll) > speed(before) - 0.6
    end
  end

  test "a roll pressed too early, held for long or pressed too late is a heavy landing" do
    for inputs <- [pressed(13, 3), pressed(20, 60), fn _ -> %{@run | rolling: false} end] do
      {before, landed, _} = land(falling(9), inputs)
      assert speed(landed) < 0.7 * speed(before)
      assert pose(landed) == "heavy_landing"
    end

    # Nothing happens when the landing wasn't heavy.
    {_, _, after_it} = land(falling(4), pressed(5, 3))
    assert Enum.all?(after_it, &(&1.action == nil))
  end

  test "a rolling landing goes where the creature flies, or ahead when it falls straight down" do
    for {right, direction, name} <- [
          {0.0, :forward, "rolling_landing"},
          {1.0, :right, "rolling_landing_right"},
          {-1.0, :left, "rolling_landing_left"}
        ] do
      forward = if right == 0, do: 1.0, else: 0.0
      velocity = {9.0 * right, 0.0, -9.0 * forward}
      falling = %{falling(9) | velocity: velocity}
      change = &%{pressed(5, 3).(&1) | forward: forward, right: right}
      {_, _, [first | _]} = land(falling, change)
      assert %{local_direction: ^direction} = first.action
      assert pose(first) == name
    end

    straight = %{falling(9) | velocity: {0.0, 0.0, 0.0}}
    {_, _, after_it} = land(straight, &%{pressed(5, 3).(&1) | forward: 0.0})
    assert %{local_direction: :forward} = hd(after_it).action
    rolled = after_it |> Enum.take_while(& &1.action) |> List.last()
    assert -elem(rolled.position, 2) > 1.0
    assert speed(rolled) <= 5.0 + 1.0e-9
  end

  test "an early jump leaps off a heavy landing with the speed that is left, and off a roll with all" do
    jump = &if(&1 in 1..4, do: %{&2 | jump: true}, else: &2)
    {before, landed, [leap | _]} = land(falling(9), &jump.(&1, @run))
    assert speed(landed) < 0.7 * speed(before)
    assert %{grounded: false} = leap
    assert speed(leap) < 0.7 * speed(before)

    {before, _, [leap | _]} = land(falling(9), &jump.(&1, pressed(5, 3).(&1)))
    assert %{grounded: false, action: nil, posture: :stand} = leap
    assert speed(leap) > speed(before) - 0.1

    # So does a jump in the middle of the roll. Holding Space all the time is no new press.
    {before, _, after_it} = land(falling(9), pressed(5, 3))
    rolling = Enum.at(after_it, 6)
    assert %{action: %{kind: :roll}} = rolling
    leap = step(rolling, %{@run | jump: true})
    assert %{grounded: false, action: nil} = leap
    assert pose(leap) == nil
    assert speed(leap) > speed(before) - 0.1
    {_, _, after_it} = land(falling(9), &%{pressed(5, 3).(&1) | jump: true})
    assert %{action: %{kind: :roll}} = Enum.at(after_it, 6)
  end

  test "a held slide pays for a heavy landing first and then slides on what is left" do
    slide = %{@run | sneaking: true}
    {before, landed, [next | _]} = land(falling(9, 20.0), fn _ -> slide end)
    assert speed(landed) < 0.7 * speed(before)
    assert %{action: %{kind: :slide}} = next
    # Too slow for a slide.
    {_, _, after_it} = land(falling(9), fn _ -> slide end)
    assert Enum.all?(after_it, &(&1.action == nil))
  end

  test "an ability listed earlier can take a landing over" do
    for {ability, up} <- [{%Spring{}, 8.0}, {%Cushion{}, 0.0}], input <- [@run, @roll] do
      falling = falling(9, 9.0, abilities: [ability | @abilities])
      input = if input == @roll, do: pressed(5, 3), else: fn _ -> input end
      met = falling |> fall(input) |> Enum.find(&(&1.contact && &1.contact.landed))
      assert %{action: nil, velocity: {_, ^up, _}} = met
      assert_in_delta speed(met), 9.0, 1.0e-6
      assert pose(met) == nil
    end
  end

  test "settings suit other creatures and gravities, and a creature without it lands lightly" do
    feather = %Body{gravity: 9.0}
    # Six blocks end at about ten blocks per second there.
    for {heavy, heavy?} <- [{10.0, true}, {20.5, false}] do
      abilities = [%Land{heavy: heavy, hardest: 30.0}, %Walk{}]
      falling = falling(6, 9.0, body: feather, abilities: abilities)
      {before, landed, _} = land(falling, fn _ -> @run end)
      assert speed(landed) < speed(before) - 1.0 == heavy?
      assert pose(landed) == "heavy_landing" == heavy?
    end

    {before, landed, _} = land(falling(20, 9.0, abilities: [%Walk{}]), fn _ -> @run end)
    assert_in_delta speed(landed), speed(before), 1.0e-6
  end

  test "a wall, missing ground and lost controls end a rolling landing" do
    {_, _, after_it} = land(falling(9), pressed(5, 3))
    rolling = Enum.at(after_it, 3)
    {x, y, z} = rolling.position
    wall = &world(&1, fn {_, by, bz} -> by < 0 or bz < floor(z) - 1 end)
    stopped = Enum.reduce(1..10, rolling, fn _, body -> step(body, @run, wall) end)
    assert stopped.action == nil
    air = &world(&1, fn _ -> false end)

    assert %{action: nil, grounded: false} =
             flying = rolling |> step(@run, air) |> step(@run, air)

    assert speed(flying) > 8.9
    # A press just after the edge still jumps, with that speed.
    jumped = step(flying, %{@run | jump: true}, air)
    assert elem(jumped.velocity, 1) > 5.0 and speed(jumped) > 8.8
    lost = step(rolling, %{Input.idle() | cancel_actions: true})
    assert %{action: nil} = lost
    assert pose(lost) == nil
    assert %{unavailable: true, action: nil} = step(rolling, @run, &Native.sweep_bodies([], &1))
    assert {x, y} == {0.5, 0.0}
  end

  # The step before the landing, the landing, and a second of steps after it.
  defp land(creature, input) do
    steps = fall(creature, input)
    landing = Enum.find_index(steps, & &1.grounded)
    {Enum.at(steps, landing - 1), Enum.at(steps, landing), Enum.drop(steps, landing + 1)}
  end

  # Gives inputs by how many steps there are until the landing.
  defp fall(creature, input) do
    landing = Enum.find_index(trace(creature, @run, 200), &(&1.contact && &1.contact.landed))

    Enum.scan(landing..-50//-1, creature, fn left, creature -> step(creature, input.(left)) end)
  end

  # Presses roll this many steps before the landing, for a number of steps.
  defp pressed(early, steps),
    do: &if(&1 <= early and &1 > early - steps, do: @roll, else: @run)

  defp falling(height, speed \\ 9.0, options \\ []) do
    names =
      for name <- ~w(heavy_landing rolling_landing),
          side <- ["", "_back", "_left", "_right"],
          do: name <> side

    definition = %Definition{
      body: Keyword.get(options, :body, %Body{}),
      abilities: Keyword.get(options, :abilities, @abilities),
      poses: Map.new(names, &{&1, &1}),
      position: {0.5, height / 1, 0.5}
    }

    %{State.new(definition) | velocity: {0.0, 0.0, -speed}}
  end

  defp pose(creature), do: State.snapshot(creature).pose[:id]
  defp speed(%{velocity: {x, _, z}}), do: :math.sqrt(x * x + z * z)

  defp trace(creature, input, steps),
    do: Enum.scan(1..steps, creature, fn _, creature -> step(creature, input) end)

  defp step(creature, input, terrain \\ &ground/1) do
    {:ok, %{"it" => next}} = Step.advance([{"it", creature, input}], terrain)
    next
  end

  defp ground(queries), do: Native.sweep_bodies(flat(), queries)

  defp flat do
    with nil <- Process.get(:flat) do
      chunks =
        for x <- -3..2, y <- -1..1, z <- -3..1 do
          {{x, y, z}, :binary.copy(<<if(y < 0, do: 1, else: 0)::little-16>>, 4096)}
        end

      Process.put(:flat, chunks)
      chunks
    end
  end

  defp world(queries, solid) do
    chunks =
      for x <- -1..0, y <- -1..0, z <- -2..0 do
        {{x, y, z}, blocks({x * 16, y * 16, z * 16}, solid)}
      end

    Native.sweep_bodies(chunks, queries)
  end

  defp blocks({x, y, z}, solid) do
    for by <- 0..15, bz <- 0..15, bx <- 0..15, into: <<>> do
      id = if solid.({x + bx, y + by, z + bz}), do: 1, else: 0
      <<id::little-16>>
    end
  end
end
