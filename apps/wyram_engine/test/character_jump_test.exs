defmodule Wyram.Engine.CharacterJumpTest do
  use ExUnit.Case, async: true
  alias Wyram.Ability.{Climb, Jump, Walk, WallSlide}
  alias Wyram.Character.{Body, Input, State, Step}
  alias Wyram.Engine.Native
  alias Wyram.TestCreature

  test "one-block obstacles land cleanly at 30/60/144 Hz and through a presentation stall" do
    assert State.tick_ms() == 20

    for diagonal <- [false, true] do
      collision = terrain(fn {x, y, _} -> y < 0 or (x >= 1 and y == 0) end)
      input = %{Input.idle() | right: 1.0, forward: if(diagonal, do: 1.0, else: 0.0), jump: true}
      paths = for rate <- [30, 60, 144], do: replay(frames(rate), input, collision)
      assert Enum.uniq(paths) |> length() == 1
      {body, apex} = hd(paths)
      assert body.grounded
      assert elem(body.position, 0) > 1.28
      assert_in_delta elem(body.position, 1), 1.0, 1.0e-9
      assert apex > 1 and apex < 2
      assert replay([0, 200, 900, 1000], input, collision) == hd(paths)
    end
  end

  test "the default jump cannot clear two blocks, and ceilings cancel ascent" do
    input = %{Input.idle() | right: 1.0, jump: true}
    wall = terrain(fn {x, y, _} -> y < 0 or (x >= 1 and y in 0..1) end)
    {stopped, apex} = replay(frames(60), input, wall)
    assert_in_delta elem(stopped.position, 0), 0.72, 1.0e-8
    assert_in_delta elem(stopped.position, 1), 0.0, 1.0e-9
    assert stopped.grounded
    assert apex < 2
    ceiling = terrain(fn {_, y, _} -> y < 0 or y == 2 end)
    {under, apex} = replay(frames(60), %{input | right: 0.0}, ceiling)
    assert apex <= 0.2 + 1.0e-8
    assert under.grounded
  end

  test "a full jump rises about 1.6 blocks, whatever the gravity" do
    for gravity <- [10.0, 20.0, 36.0, 80.0] do
      steps = trace(jumper(%Jump{}, gravity: gravity), hold(120), ground())
      assert_in_delta peak(steps), 1.6, 0.02, "gravity #{gravity}"
    end
  end

  test "a press leaves the ground at once, and holding it jumps only once" do
    steps = trace(jumper(%Jump{}), hold(100), ground())
    refute hd(steps).grounded
    assert elem(hd(steps).position, 1) > 0.0
    landed = Enum.find_index(steps, & &1.grounded)
    assert Enum.all?(Enum.drop(steps, landed), &(&1.grounded and elem(&1.position, 1) == 0.0))
    again = List.last(steps) |> trace(release(1) ++ hold(1), ground()) |> List.last()
    refute again.grounded
  end

  test "a press in the air doesn't jump again" do
    # Released and pressed on the way up, at the top and on the way down.
    for steps <- [2, 5, 10, 15, 20] do
      inputs = hold(steps) ++ release(1) ++ hold(1)
      [before, pressed] = jumper(%Jump{}) |> trace(inputs, ground()) |> Enum.take(-2)
      assert elem(pressed.velocity, 1) < elem(before.velocity, 1), "after #{steps} steps"
    end
  end

  test "a short press hops clearly lower than a full jump, and still clears a block" do
    # Every press up to a tenth of a second is short, unless the whole way up is hardly longer.
    for {gravity, longest} <- [{10.0, 5}, {20.0, 5}, {36.0, 5}, {80.0, 3}] do
      for pressed <- 1..longest do
        inputs = hold(pressed) ++ release(120)
        height = jumper(%Jump{}, gravity: gravity) |> trace(inputs, ground()) |> peak()
        assert height > 1.05 and height < 1.25, "#{height} with gravity #{gravity}"
      end
    end

    step = terrain(fn {x, y, _} -> y < 0 or (x >= 1 and y == 0) end)
    inputs = for input <- hold(1) ++ release(60), do: %{input | right: 1.0}
    assert_in_delta elem(List.last(trace(jumper(%Jump{}), inputs, step)).position, 1), 1.0, 1.0e-9
  end

  test "a longer press never jumps lower" do
    heights =
      for pressed <- 1..20,
          do: jumper(%Jump{}) |> trace(hold(pressed) ++ release(60), ground()) |> peak()

    for {shorter, longer} <- Enum.zip(heights, tl(heights)),
        do: assert(longer >= shorter - 1.0e-2)

    assert_in_delta List.last(heights), 1.6, 0.02
  end

  test "a press up to a tenth of a second after walking off an edge still jumps" do
    ledge = terrain(fn {x, y, _} -> y == -1 and x < 1 end)

    jumps? = fn jump, late ->
      walk = %{Input.idle() | right: 1.0}

      falling =
        jumper(jump) |> trace(List.duplicate(walk, 40), ledge) |> Enum.drop_while(& &1.grounded)

      pressed = Enum.at(falling, late - 1) |> step(%{walk | jump: true}, ledge)
      elem(pressed.velocity, 1) > 0
    end

    # The first step in the air is already over when the player sees it.
    assert for(late <- 1..8, jumps?.(%Jump{}, late), do: late) == [1, 2, 3, 4, 5]
    assert for(late <- 1..8, jumps?.(%Jump{late: 0.04}, late), do: late) == [1, 2]
    refute Enum.any?(1..8, &jumps?.(%Jump{late: 0.0}, &1))
  end

  test "a press up to a tenth of a second before landing jumps on landing, once" do
    falling = %{jumper(%Jump{}) | position: {0.5, 2.2, 0.5}, grounded: false}
    landing = Enum.find_index(trace(falling, release(60), ground()), & &1.grounded) + 1

    after_landing = fn jump, early, held ->
      inputs = release(landing - early) ++ hold(held) ++ release(early + 80 - held)
      falling = %{falling | abilities: jumper(jump).abilities}
      falling |> trace(inputs, ground()) |> Enum.drop(landing)
    end

    jumps? = fn jump, early -> peak(after_landing.(jump, early, 60)) > 0.0 end
    assert for(early <- 0..8, jumps?.(%Jump{}, early), do: early) == [0, 1, 2, 3, 4, 5]
    assert for(early <- 0..8, jumps?.(%Jump{early: 0.04}, early), do: early) == [0, 1, 2]
    assert for(early <- 0..8, jumps?.(%Jump{early: 0.0}, early), do: early) == [0]

    # Space is held from before the first landing until after the second.
    steps = after_landing.(%Jump{}, 3, 60)
    assert_in_delta peak(steps), 1.6, 0.02
    assert steps |> Enum.chunk_by(& &1.grounded) |> length() == 2

    # Space is already released on landing.
    assert_in_delta peak(after_landing.(%Jump{}, 3, 1)), 1.12, 0.05
  end

  test "letting go of the controls forgets a press that waits for the ground" do
    falling = %{jumper(%Jump{}) | position: {0.5, 0.2, 0.5}, grounded: false}
    lost = [%{Input.idle() | cancel_actions: true}]

    # Also in the very step in which it would jump.
    for waited <- 0..5 do
      inputs = release(1) ++ hold(1) ++ release(waited) ++ lost ++ release(20)
      steps = trace(falling, inputs, ground())
      landing = Enum.find_index(steps, & &1.grounded)
      # The jump comes one step after landing, unless the controls are gone by then.
      jumped = landing + 1 < waited + 2
      assert Enum.any?(Enum.drop(steps, landing), &(not &1.grounded)) == jumped, "#{waited}"
    end
  end

  test "sliding down a wall leaves no late press behind" do
    # The wide body leaves the edge and touches the opposite wall a moment later.
    shaft = terrain(fn {x, y, _} -> (x < 1 and y < 0) or x >= 2 or y < -10 end)
    slider = State.new(%Body{radius: 0.4}, [%WallSlide{}, %Jump{}, %Walk{}], {0.5, 0.0, 0.5})
    press = %{Input.idle() | right: 1.0, sneaking: true}
    steps = trace(%{slider | grounded: true}, List.duplicate(press, 60), shaft)
    left = Enum.find_index(steps, &(not &1.grounded))
    slid = Enum.find_index(steps, &(&1.mode == :wall_slide))
    assert slid - left < 4
    jumped = step(Enum.at(steps, slid), %{press | jump: true}, shaft)
    assert elem(jumped.velocity, 1) < 0
  end

  test "a late press never adds a second jump" do
    # A low ceiling ends the way up at once, so that the next press comes soon after the ground.
    low = terrain(fn {_, y, _} -> y < 0 or y == 2 end)
    inputs = hold(2) ++ release(1) ++ hold(1)
    [before, pressed] = jumper(%Jump{}) |> trace(inputs, low) |> Enum.take(-2)
    refute before.grounded
    assert elem(before.velocity, 1) <= 0
    assert elem(pressed.velocity, 1) < elem(before.velocity, 1)
  end

  test "nothing gets a character over a two-block wall by jumping" do
    # The wall stands across a gap, two blocks above the edge the character comes from.
    for gap <- 0..4, late <- 0..6 do
      course = terrain(fn {x, y, _} -> (x < 0 and y < 0) or (x >= gap and y < 2) or y < -8 end)
      run = %{Input.idle() | right: 1.0, running: true}
      start = %{jumper(%Jump{}) | position: {-10.0, 0.0, 0.5}}

      {_, steps} =
        Enum.reduce(1..150, {0, [start]}, fn _, {fallen, [body | _] = steps} ->
          fallen = if elem(body.position, 0) > 0.28, do: fallen + 1, else: 0
          input = %{run | jump: fallen > late or elem(body.position, 0) > gap - 0.3}
          {fallen, [step(body, input, course) | steps]}
        end)

      assert Enum.all?(steps, &(elem(&1.position, 1) < 1.62)), "gap #{gap}, #{late} steps late"
      refute Enum.any?(steps, &(elem(&1.position, 0) > gap)), "gap #{gap}, #{late} steps late"
    end
  end

  test "a ceiling at the very top of a jump is not ground" do
    room = terrain(fn {_, y, _} -> y < 0 or y == 3 end)
    jump = %{Input.idle() | jump: true}

    # The jump of this creature rises for a last, tiny part of the step in which its speed turns
    # downward. A body of the right height only touches the ceiling then.
    for height <- 1550..1750 do
      height = height / 1000
      body = %Body{postures: %{stand: {height, 1.0}}}
      creature = State.new(body, [%Jump{height: 1.36125}, %Walk{}], {0.5, 0.0, 0.5})

      steps =
        Enum.scan(1..60, %{creature | grounded: true}, fn _, body -> step(body, jump, room) end)

      {up, down} =
        steps
        |> Enum.drop_while(&(elem(&1.position, 1) == 0.0))
        |> Enum.split_while(&(elem(&1.position, 1) > 0.0))

      assert length(up) > 20
      refute Enum.any?(up, &(&1.grounded or &1.contact.landed)), "height #{height}"
      assert hd(down).contact.landed
    end
  end

  defp jumper(jump, body \\ []) do
    creature = State.new(struct!(Body, body), [jump, %Walk{}], {0.5, 0.0, 0.5})
    %{creature | grounded: true}
  end

  defp hold(steps), do: List.duplicate(%{Input.idle() | jump: true}, steps)

  defp release(steps), do: List.duplicate(Input.idle(), steps)

  defp trace(body, inputs, collision),
    do: Enum.scan(inputs, body, fn input, body -> step(body, input, collision) end)

  defp peak(steps), do: steps |> Enum.map(&elem(&1.position, 1)) |> Enum.max()

  defp ground, do: terrain(fn {_, y, _} -> y < 0 end)

  defp frames(rate), do: for(frame <- 0..rate, do: div(frame * 1000, rate))

  defp replay(frames, input, collision) do
    initial = %{
      TestCreature.new({0.5, 0.0, 0.5}, without: [Climb])
      | grounded: true
    }

    {body, apex, _} =
      Enum.reduce(frames, {initial, 0.0, 0}, fn ms, {body, apex, previous} ->
        target = div(ms, 20)
        {body, apex} = ticks(body, apex, target - previous, input, collision)
        {body, apex, target}
      end)

    {body, apex}
  end

  defp ticks(body, apex, 0, _, _), do: {body, apex}

  defp ticks(body, apex, count, input, collision) do
    next = step(body, input, collision)
    ticks(next, max(apex, elem(next.position, 1)), count - 1, input, collision)
  end

  defp step(body, input, collision) do
    {:ok, bodies} = Step.advance([{"player", body, input}], collision)
    bodies["player"]
  end

  defp terrain(solid) do
    chunks = for x <- -1..0, y <- -1..0, z <- -1..0, do: {{x, y, z}, chunk({x, y, z}, solid)}
    &Native.sweep_bodies(chunks, &1)
  end

  defp chunk({x, y, z}, solid) do
    for by <- 0..15, bz <- 0..15, bx <- 0..15, into: <<>> do
      id = if solid.({x * 16 + bx, y * 16 + by, z * 16 + bz}), do: 1, else: 0
      <<id::little-16>>
    end
  end
end
