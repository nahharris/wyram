defmodule Wyram.Engine.CharacterMovesTest do
  use ExUnit.Case, async: true
  import ExUnit.CaptureLog, only: [with_log: 1]
  alias Wyram.Ability.{Climb, Crawl, Fly, Jump, Roll, Slide, Sneak, Walk, WallSlide}
  alias Wyram.Character.{Body, Input, State, Step}
  alias Wyram.Engine.Native

  # Each creature here lists only the abilities a test needs.

  test "sneaking and crawling are separate, each with its own speed" do
    both = [%Crawl{speed: 0.5}, %Sneak{speed: 1.5}, %Walk{}]
    sneak = %{Input.idle() | right: 1.0, sneaking: true}
    crawl = %{Input.idle() | right: 1.0, crawling: true, sneaking: true}

    sneaking = run(creature(both), sneak, ground(), 30)
    assert %{posture: :crouch, mode: :sneak} = sneaking
    assert_in_delta elem(sneaking.velocity, 0), 1.5, 1.0e-9

    crawling = run(creature(both), crawl, ground(), 30)
    assert %{posture: :prone, mode: :crawl} = crawling
    assert_in_delta elem(crawling.velocity, 0), 0.5, 1.0e-9

    only_sneaks = run(creature([%Sneak{}, %Walk{}]), %{crawl | sneaking: false}, ground(), 30)
    assert %{posture: :stand, mode: :walk} = only_sneaks
    only_crawls = run(creature([%Crawl{}, %Walk{}]), sneak, ground(), 30)
    assert %{posture: :stand, mode: :walk} = only_crawls
  end

  test "sneaking and crawling stop at a ledge that walking falls from" do
    ledge = terrain(fn {x, y, _} -> y < 0 and x < 1 end)

    for {ability, input} <- [
          {%Sneak{}, %{Input.idle() | right: 1.0, sneaking: true}},
          {%Crawl{speed: 1.9}, %{Input.idle() | right: 1.0, crawling: true}}
        ] do
      stopped = run(creature([ability, %Walk{}]), input, ledge, 100)
      assert stopped.grounded
      assert elem(stopped.position, 1) == 0.0
      assert elem(stopped.position, 0) > 1.2 and elem(stopped.position, 0) < 1.28

      assert elem(run(creature([%Walk{}]), input, ledge, 100).position, 1) < -1.0
    end
  end

  test "a creature that guards ledges still falls when the ground under it is removed" do
    gone = terrain(fn {_, y, _} -> y < -8 end)
    sneak = %{Input.idle() | right: 1.0, sneaking: true}
    crawl = %{Input.idle() | crawling: true}

    for {ability, input} <- [{%Sneak{}, sneak}, {%Crawl{}, crawl}] do
      guarded = run(creature([ability, %Walk{}]), input, ground(), 5)
      fallen = run(guarded, input, gone, 60)
      assert fallen.grounded
      assert_in_delta elem(fallen.position, 1), -8.0, 1.0e-9
    end

    roll = %{Input.idle() | right: 1.0, rolling: true}
    rolling = run(creature([%Roll{}, %Walk{}]), roll, ground(), 3)
    assert %{action: nil, grounded: false} = run(rolling, roll, gone, 1)
  end

  test "a slide needs its ability, and lasts until its speed runs out" do
    run = %{Input.idle() | right: 1.0, running: true}
    slide = %{run | sneaking: true}

    # From 9 to 3 blocks/s takes 0.6 seconds.
    abilities = [%Sneak{}, %Walk{}, %Slide{friction: 10.0, exit_speed: 3.0}]
    slider = run(creature(abilities, {-12.5, 0.0, 0.5}), run, ground(), 40)
    sliding = run(slider, slide, ground(), 14)
    assert %{mode: :slide, posture: :crouch, action: %{kind: :slide}} = sliding
    assert elem(sliding.velocity, 0) > 6.0
    assert %{action: %{kind: :slide}} = run(sliding, slide, ground(), 15)
    assert %{action: nil} = run(sliding, slide, ground(), 17)

    other = run(creature([%Sneak{}, %Walk{}]), run, ground(), 40)
    assert %{mode: :sneak, action: nil} = run(other, slide, ground(), 1)
  end

  test "a roll covers its distance, needs its ability and waits for its cooldown" do
    roll = %{Input.idle() | right: 1.0, rolling: true}
    still = Input.idle()
    abilities = [%Roll{distance: 2.0, duration: 0.2, cooldown: 0.5}, %Walk{}]

    rolling = run(creature(abilities), roll, ground(), 1)
    assert %{kind: :roll, local_direction: :right, duration: 0.2} = rolling.action
    assert rolling.posture == :prone
    rolled = run(rolling, still, ground(), 9)
    assert rolled.action == nil
    assert_in_delta elem(rolled.position, 0), 2.5, 1.0e-9

    assert run(rolled, roll, ground(), 1).action == nil
    assert run(run(rolled, still, ground(), 16), roll, ground(), 1).action.kind == :roll
    assert run(creature([%Walk{}]), roll, ground(), 1).action == nil
  end

  test "a roll stops at a ledge without another ability that guards it" do
    ledge = terrain(fn {x, y, _} -> y < 0 and x < 3 end)
    rolling = %{Input.idle() | right: 1.0, rolling: true}
    rolled = run(creature([%Roll{}, %Walk{}]), rolling, ledge, 1)
    rolled = run(rolled, Input.idle(), ledge, 30)
    assert %{grounded: true, action: nil} = rolled
    assert elem(rolled.position, 0) > 3.0 and elem(rolled.position, 0) < 3.28
  end

  test "a slide flies off a ledge with its speed, and goes on where it lands" do
    # A step down of two blocks at x = 3.
    ledge = terrain(fn {x, y, _} -> y < -2 or (y < 0 and x < 3) end)
    run = %{Input.idle() | right: 1.0, running: true}
    slide = %{run | sneaking: true}

    # Sneaking guards ledges, but not against a slide.
    abilities = [%Jump{}, %Sneak{}, %Walk{}, %Slide{}]
    fast = run(creature(abilities, {-4.5, 0.0, 0.5}), run, ledge, 40)
    steps = trace(fast, slide, ledge, 60)
    {sliding, rest} = Enum.split_while(steps, & &1.grounded)
    {flying, landed} = Enum.split_while(rest, &(not &1.grounded))
    assert Enum.all?(sliding, &(&1.action.kind == :slide))
    assert Enum.all?(flying, &(&1.action == nil))
    {left, _, _} = List.last(sliding).velocity
    assert_in_delta elem(List.last(flying).velocity, 0), left, 0.2
    assert [_, %{action: %{kind: :slide}, velocity: {speed, _, _}} | _] = landed
    assert speed > left - 0.6
    assert elem(hd(landed).position, 1) == -2.0

    # A press just after the edge still jumps, with that speed.
    jumped = run(Enum.at(flying, 1), %{slide | jump: true}, ledge, 1)
    assert %{velocity: {kept, up, _}} = jumped
    assert up > 5.0 and kept > left - 0.3
    late = run(Enum.at(flying, 7), %{slide | jump: true}, ledge, 1)
    assert elem(late.velocity, 1) < 0

    # Without enough speed there is no slide, and sneaking still guards the edge.
    slow = trace(creature(abilities), %{slide | running: false}, ledge, 150)
    assert %{grounded: true, position: {x, +0.0, _}} = List.last(slow)
    assert x < 3.28
  end

  test "sliding down a wall limits the fall only for a creature with that ability" do
    wall = terrain(fn {x, y, _} -> y < 0 or x >= 1 end)
    press = %{Input.idle() | right: 1.0, sneaking: true}
    start = {0.72, 9.0, 0.5}

    slow = run(creature([%WallSlide{speed: 1.5}, %Walk{}], start), press, wall, 40)
    assert %{mode: :wall_slide, action: %{kind: :wall_slide}} = slow
    assert elem(slow.velocity, 1) == -1.5

    fast = run(creature([%Walk{}], start), press, wall, 30)
    assert %{action: nil} = fast
    assert elem(fast.velocity, 1) < -20.0

    landed = Enum.find(trace(slow, press, wall, 400), & &1.grounded)
    assert %{action: nil, mode: :walk} = landed
  end

  test "climbing reaches as high as the creature's ability allows" do
    two = terrain(fn {x, y, _} -> y < 0 or (x >= 1 and y < 2) end)
    input = %{Input.idle() | right: 1.0, jump: true}

    climbed = run(creature([%Climb{height: 2}, %Jump{}, %Walk{}]), input, two, 110)
    assert %{grounded: true, action: nil} = climbed
    assert_in_delta elem(climbed.position, 1), 2.0, 1.0e-9

    for abilities <- [[%Climb{height: 1}, %Jump{}, %Walk{}], [%Jump{}, %Walk{}]] do
      stopped = run(creature(abilities), input, two, 110)
      assert_in_delta elem(stopped.position, 1), 0.0, 1.0e-9
      assert_in_delta elem(stopped.position, 0), 0.72, 1.0e-9
    end
  end

  test "a climb needs a jump, not just a fall past the edge" do
    # The creature walks off a block next to a wall and holds jump only on the way down, too late
    # for a jump from the edge.
    solid = fn {x, y, _} -> y < 0 or (x < 1 and y < 3) or (x >= 2 and y < 5) end
    abilities = [%Climb{}, %Jump{}, %Walk{}]
    walk = %{Input.idle() | right: 1.0}
    falling = run(creature(abilities, {0.9, 3.0, 0.5}), walk, terrain(solid), 16)
    refute falling.grounded
    fell = trace(falling, %{walk | jump: true}, terrain(solid), 60)
    refute Enum.any?(fell, &(&1.mode == :climb))
    assert List.last(fell).grounded
  end

  test "holding jump next to a wall on a long way down or up doesn't stop anyone" do
    # The edge that the jump could have reached gets more than 8 blocks away, which is farther than
    # one question can look.
    abilities = [%Climb{}, %Jump{}, %Walk{}]
    input = %{Input.idle() | right: 1.0, jump: true}

    shaft = terrain(fn {x, y, _} -> y < -14 or (x < 1 and y < 0) or x >= 2 end)
    faller = creature(abilities, {0.9, 0.0, 0.5})
    {fell, log} = with_log(fn -> trace(faller, input, shaft, 120) end)
    refute log =~ "Climb"
    assert Enum.any?(fell, &(elem(&1.position, 1) > 1.0))
    assert %{grounded: true, position: {_, -14.0, _}} = List.last(fell)

    wall = terrain(fn {x, y, _} -> y < -10 or x >= 1 end)
    strong = [%Climb{}, %Jump{height: 12.5}, %Walk{}]
    leaper = %{creature(strong, {0.72, -10.0, 0.5}) | grounded: true}
    {leapt, log} = with_log(fn -> trace(leaper, input, wall, 120) end)
    refute log =~ "Climb"
    assert Enum.any?(leapt, &(elem(&1.position, 1) > 2.0))
    assert %{grounded: true, position: {_, -10.0, _}} = List.last(leapt)
  end

  test "flying needs its ability, survives released controls and ends on the ground" do
    request = %{Input.idle() | flight_request: 1}
    abilities = [%Fly{speed: 6.0, landing_speed: 1.0}, %Jump{}, %Walk{}]
    start = {0.5, 3.0, 0.5}

    flying = run(creature(abilities, start), request, ground(), 1)
    assert %{mode: :fly, action: %{kind: :fly}} = flying
    released = run(flying, Input.release(request), ground(), 20)
    assert %{mode: :fly, action: %{kind: :fly}, position: ^start} = released

    down = trace(released, %{request | forward: 1.0, sneaking: true}, ground(), 60)
    landed = Enum.find(down, & &1.grounded)
    assert %{mode: :walk, action: nil, transition: :landing} = landed
    assert_in_delta elem(landed.velocity, 2), -1.0, 1.0e-9
    assert Enum.all?(down, &(elem(&1.position, 1) >= 0.0))

    falling = run(creature([%Jump{}, %Walk{}], start), request, ground(), 5)
    assert falling.mode == :walk
    assert elem(falling.velocity, 1) < 0
  end

  test "every new flight request switches flying on or off" do
    request = &%{Input.idle() | right: 1.0, flight_request: &1}
    abilities = [%Fly{}, %Jump{}, %Walk{}]
    flying = run(creature(abilities, {0.5, 9.0, 0.5}), request.(1), ground(), 15)
    assert %{mode: :fly, velocity: {speed, _, _}} = flying

    # It keeps its speed and falls.
    dropped = run(flying, request.(2), ground(), 1)
    assert %{action: nil, mode: :walk, grounded: false, velocity: {kept, fall, _}} = dropped
    assert kept > speed - 1.0 and fall < 0
    assert %{mode: :fly} = run(dropped, request.(3), ground(), 1)

    # Two requests between two steps cancel each other out.
    assert %{mode: :fly} = run(flying, request.(3), ground(), 5)
    assert %{mode: :walk} = run(dropped, request.(4), ground(), 5)

    # Letting go of the controls is no request.
    assert %{mode: :fly} = run(flying, Input.release(request.(1)), ground(), 5)
  end

  test "ending a flight right above the ground leaves no jump behind" do
    jump = %{Input.idle() | jump: true, flight_request: 2}

    flying =
      run(creature([%Fly{}, %Jump{}, %Walk{}]), %{Input.idle() | flight_request: 1}, ground(), 1)

    dropped = run(flying, %{jump | jump: false}, ground(), 1)
    assert %{action: nil, grounded: false} = dropped
    assert elem(run(dropped, jump, ground(), 1).velocity, 1) < elem(dropped.velocity, 1)
  end

  test "creatures with different abilities run in one batch as they do alone" do
    solid = fn {x, y, _} -> y < 0 or (x >= 4 and y < 2) end
    base = Input.idle()

    entries = [
      {:walker, creature([%Walk{}]), %{base | right: 1.0, rolling: true, sneaking: true}},
      {:sneak, creature([%Sneak{}, %Walk{}]), %{base | right: 1.0, sneaking: true}},
      {:roller, creature([%Roll{}, %Walk{}]), %{base | right: 1.0, rolling: true}},
      {:climber, creature([%Climb{}, %Jump{}, %Walk{}], {3.0, 0.0, 0.5}),
       %{base | right: 1.0, jump: true}},
      {:flyer, creature([%Fly{}, %Walk{}]), %{base | flight_request: 1, jump: true}},
      {:slider, creature([%WallSlide{}, %Walk{}], {3.72, 1.9, 0.5}),
       %{base | right: 1.0, sneaking: true}}
    ]

    together =
      Enum.reduce(1..60, Map.new(entries, fn {id, body, _} -> {id, body} end), fn _, bodies ->
        batch = for {id, _, input} <- entries, do: {id, bodies[id], input}
        {:ok, next} = Step.advance(batch, terrain(solid))
        next
      end)

    for {id, body, input} <- entries,
        do:
          assert(
            State.snapshot(together[id]) == State.snapshot(run(body, input, terrain(solid), 60))
          )

    assert together.flyer.mode == :fly
    assert elem(together.climber.position, 1) == 2.0
    assert together.walker.posture == :stand
    assert together.sneak.posture == :crouch
  end

  defp creature(abilities, position \\ {0.5, 0.0, 0.5}) do
    body = State.new(%Body{}, abilities, position)
    %{body | grounded: elem(position, 1) == 0.0}
  end

  defp run(body, input, collision, steps),
    do: body |> trace(input, collision, steps) |> List.last()

  defp trace(body, input, collision, steps) do
    Enum.scan(1..steps, body, fn _, body ->
      {:ok, %{"it" => next}} = Step.advance([{"it", body, input}], collision)
      next
    end)
  end

  defp ground, do: terrain(fn {_, y, _} -> y < 0 end)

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
