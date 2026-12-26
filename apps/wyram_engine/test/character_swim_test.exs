defmodule Wyram.Engine.CharacterSwimTest do
  use ExUnit.Case, async: true
  alias Wyram.Ability.{Crawl, Fly, Hang, Jump, Roll, Slide, Sneak, Swim, Walk, WallSlide}
  alias Wyram.Character.{Body, Input, State, Step}
  alias Wyram.TestTerrain

  # The dwarf's body: its eyes are 1.125 above its feet, and it is 0.875 high when it swims flat.
  @dwarf %Body{
    radius: 0.375,
    postures: %{stand: {1.375, 1.125}, crouch: {1.25, 0.875}, prone: {0.875, 0.5}}
  }
  @abilities [
    %Fly{},
    %Roll{},
    %WallSlide{},
    %Hang{},
    %Swim{},
    %Jump{},
    %Crawl{},
    %Sneak{},
    %Walk{},
    %Slide{}
  ]
  @idle Input.idle()
  @forward %{@idle | forward: 1.0}

  test "the eye cell decides breath at a shoreline, even with the body half in water" do
    edge = TestTerrain.build(fn {x, _, _} -> if x < 0, do: :water end)
    body = creature({-0.01, -2.0, 0.5}, abilities: [], body: %{@dwarf | gravity: 0.0})
    wet = run(%{body | play_mode: :survival}, @idle, edge, 10)
    assert State.snapshot(wet).breath < 1.0
    dry = State.teleport(wet, {0.01, -2.0, 0.5}, {0.0, 0.0}, 1)
    assert State.snapshot(step(dry, @idle, edge)).breath > State.snapshot(wet).breath
  end

  test "hard strokes cost more breath than cruising or holding run while idle" do
    water = lake()
    diver = %{creature({0.5, -10.0, 0.5}) | play_mode: :survival}
    left = fn input -> State.snapshot(run(diver, input, water, 50)).breath end
    assert left.(%{@forward | running: true}) < left.(@forward)
    assert left.(%{@idle | running: true}) == left.(@idle)

    for {stroke, sign} <- [{%{@idle | jump_held: true}, 1}, {%{@idle | sneaking: true}, -1}] do
      fast = run(diver, %{stroke | running: true}, water, 15)
      slow = run(diver, stroke, water, 15)
      assert (elem(fast.position, 1) + 10.0) * sign > 0
      assert State.snapshot(fast).breath < State.snapshot(slow).breath
    end
  end

  test "after breath runs out, ten active seconds remain to reach air" do
    water = lake()
    start = creature({0.5, 2.0, 0.5}, abilities: [], body: %{@dwarf | gravity: 0.0})
    diver = State.teleport(start, {0.5, -5.0, 0.5}, {0.0, 0.0}, 1)
    empty = run(%{diver | play_mode: :survival}, @idle, water, 1000)
    assert State.snapshot(empty).health == 1.0
    assert State.snapshot(empty).breath == 0.0
    hurt = run(empty, @idle, water, 250)
    assert_in_delta State.snapshot(hurt).health, 0.5, 1.0e-8
    paused = run(%{hurt | play_mode: :creative}, @idle, water, 600)
    assert State.snapshot(paused).health == State.snapshot(hurt).health
    assert State.snapshot(paused).breath == 0.0
    last = run(%{paused | play_mode: :survival}, @idle, water, 249)
    assert_in_delta State.snapshot(last).health, 0.002, 1.0e-8
    surface = State.teleport(last, {0.5, -1.0, 0.5}, {0.0, 0.0}, 1)
    safe = step(surface, @idle, water)
    assert State.snapshot(safe).health >= State.snapshot(last).health
    assert State.snapshot(safe).breath > 0.0
    assert State.snapshot(run(safe, @idle, water, 200)).breath == 1.0
    returned = step(last, @idle, water)
    assert %{health: 1.0, breath: 1.0, feet: [0.5, 2.0, 0.5]} = State.snapshot(returned)
    assert State.snapshot(step(returned, @idle, water)).health == 1.0
  end

  test "eyes exactly at the surface of flowing water can breathe" do
    flow = TestTerrain.build(fn {_, y, _} -> if y == 0, do: {:water, 2} end)

    for {feet, wet} <- [{-0.376, true}, {-0.375, false}, {-0.374, false}] do
      body = creature({0.5, feet, 0.5}, abilities: [], body: %{@dwarf | gravity: 0.0})
      moved = step(%{body | play_mode: :survival}, @idle, flow)
      assert State.snapshot(moved).breath < 1.0 == wet
    end
  end

  test "a dwarf that does nothing treads water, with its eyes above it, and bobs a little" do
    # It walks off the edge of a pool, or falls in from three blocks above.
    for from <- [0.0, 3.0] do
      resting = trace(creature({0.5, from, 0.5}), @idle, lake(), 500) |> Enum.drop(300)
      assert Enum.all?(resting, &match?(%{kind: :swim, phase: :surface}, &1.action))
      assert Enum.all?(resting, &(eyes(&1) > 0.05 and eyes(&1) < 0.4))
      {low, high} = resting |> Enum.map(&eyes/1) |> Enum.min_max()
      assert high - low > 0.03 and high - low < 0.15
    end
  end

  test "swimming along the surface works like walking" do
    afloat = run(creature({0.5, -1.0, 0.5}), @idle, lake(), 100)

    for {input, {x, z}} <- [
          {@forward, {0.0, -1.0}},
          {%{@idle | forward: -1.0}, {0.0, 1.0}},
          {%{@idle | right: 1.0}, {1.0, 0.0}},
          # Looking up or a little down changes nothing at the surface.
          {%{@forward | pitch: 1.2}, {0.0, -1.0}},
          {%{@forward | pitch: -0.35}, {0.0, -1.0}},
          {%{@forward | yaw: :math.pi() / 2}, {1.0, 0.0}}
        ] do
      swimming = trace(afloat, input, lake(), 100)
      assert Enum.all?(swimming, &(eyes(&1) > 0.0)), inspect(input)
      %{velocity: {vx, _, vz}} = List.last(swimming)
      assert_in_delta vx, 3.5 * x, 0.05
      assert_in_delta vz, 3.5 * z, 0.05
    end

    fast = run(afloat, %{@forward | running: true}, lake(), 100)
    assert_in_delta speed(fast), 5.5, 0.05
  end

  test "under water it swims where it looks" do
    diver = run(creature({0.5, -10.0, 0.5}), @idle, lake(), 5)

    for pitch <- [-1.4, -0.7, 0.0, 0.7, 1.4], yaw <- [0.0, 2.0] do
      swimming = run(diver, %{@forward | pitch: pitch, yaw: yaw}, lake(), 70)
      assert %{kind: :swim, phase: :dive} = swimming.action
      {x, y, z} = swimming.velocity
      {look_x, look_y, look_z} = look(yaw, pitch)
      assert_in_delta x, 3.5 * look_x, 0.05
      assert_in_delta y, 3.5 * look_y, 0.05
      assert_in_delta z, 3.5 * look_z, 0.05
    end

    fast = run(diver, %{@forward | running: true}, lake(), 70)
    assert_in_delta elem(fast.velocity, 2), -5.5, 0.05
  end

  test "Space goes up and Shift goes down, also while it swims forward" do
    diver = run(creature({0.5, -10.0, 0.5}), @idle, lake(), 5)
    up = run(diver, %{@idle | jump: true}, lake(), 70)
    down = run(diver, %{@idle | sneaking: true}, lake(), 70)
    assert_in_delta elem(up.velocity, 1), 3.5, 0.05
    assert_in_delta elem(down.velocity, 1), -3.5, 0.05
    # Swimming up fast gathers the speed for a leap.
    assert elem(run(diver, %{@idle | jump: true, running: true}, lake(), 30).velocity, 1) > 9.0

    {_, y, z} = run(diver, %{@forward | sneaking: true}, lake(), 70).velocity
    assert y < -1.5 and z < -2.0
    assert_in_delta speed(run(diver, %{@forward | jump: true}, lake(), 60)), 3.5, 0.5
  end

  test "looking down while swimming dives from the surface, and swimming up comes back to it" do
    afloat = run(creature({0.5, -1.0, 12.5}), @idle, lake(), 100)

    for dive <- [%{@forward | pitch: -0.9}, %{@idle | sneaking: true}] do
      diving = trace(afloat, dive, lake(), 60)
      assert %{phase: :dive} = hd(diving).action
      assert eyes(List.last(diving)) < -2.0

      for up <- [%{@forward | pitch: 0.9}, %{@idle | jump: true}, @idle] do
        rising = trace(List.last(diving), up, lake(), 500)
        # It comes up once, and stays there.
        assert [:dive, :surface] = rising |> Enum.map(& &1.action.phase) |> Enum.dedup()
        assert eyes(List.last(rising)) > 0.0
      end
    end

    # Only looking down does nothing.
    assert %{phase: :surface} = run(afloat, %{@idle | pitch: -1.5}, lake(), 50).action
  end

  test "speed builds up and fades gradually, and a fall keeps its speed at first" do
    diver = run(creature({0.5, -6.0, 0.5}), @idle, lake(), 5)
    starting = trace(diver, @forward, lake(), 100)
    speeds = Enum.map(starting, &(-elem(&1.velocity, 2)))
    assert Enum.at(speeds, 4) < 1.5
    assert Enum.at(speeds, 14) > 2.0 and Enum.at(speeds, 14) < 3.0
    assert Enum.at(speeds, 49) > 3.3
    assert speeds == Enum.sort(speeds)

    moving = List.last(starting)
    coasting = run(moving, @idle, lake(), 100)
    glide = elem(moving.position, 2) - elem(coasting.position, 2)
    assert glide > 0.6 and glide < 1.2

    falling = trace(creature({0.5, 8.0, 0.5}), @idle, lake(), 150)
    wet = Enum.filter(falling, & &1.contact.immersion)
    assert -elem(hd(wet).velocity, 1) > 20
    assert -elem(Enum.at(wet, 5).velocity, 1) > 12
    assert eyes(Enum.min_by(wet, &eyes/1)) < -3.0
  end

  test "it floats up slowly when it does nothing, and other creatures hover or sink" do
    rising = trace(creature({0.5, -15.0, 0.5}), @idle, lake(), 100) |> List.last()
    assert elem(rising.velocity, 1) > 0.3 and elem(rising.velocity, 1) < 0.8

    hover = creature({0.5, -9.0, 0.5}, body: %{@dwarf | buoyancy: 1.0})
    assert_in_delta eyes(run(hover, @idle, lake(), 500)), -8.5, 0.3

    heavy = creature({0.5, -1.0, 0.5}, body: %{@dwarf | buoyancy: 0.9})
    swimming = run(heavy, @forward, lake(), 100)
    assert %{phase: :surface} = swimming.action
    assert eyes(swimming) > 0.0
    sinking = trace(swimming, @idle, lake(), 100)
    assert eyes(List.last(sinking)) < -1.0
    refute Enum.any?(tl(sinking), &(&1.action.phase == :surface))
  end

  test "lava is slow and heavy to swim through" do
    [water, lava] =
      for liquid <- [:water, :lava] do
        run(creature({0.5, -8.0, 0.5}), @forward, lake(liquid), 80)
      end

    assert_in_delta -elem(lava.velocity, 2), 3.5 / 3, 0.05
    assert elem(water.velocity, 2) < 2.5 * elem(lava.velocity, 2)

    # Diving still works, and so does staying at the surface.
    afloat = run(creature({0.5, 0.0, 0.5}), @idle, lake(:lava), 200)
    assert eyes(afloat) > 0.0
    assert eyes(run(afloat, %{@idle | sneaking: true}, lake(:lava), 300)) < -1.5
  end

  test "water one block deep is for walking, and deeper water for swimming" do
    # One block of water for z >= 0, and five for z < 0.
    pool = TestTerrain.build(&pool/1)
    wading = trace(creature({0.5, -1.0, 12.5}), @forward, pool, 150)
    assert Enum.all?(Enum.take(wading, 100), &(&1.action == nil and &1.grounded))
    # A jump there isn't swimming either.
    jump = trace(creature({0.5, -1.0, 12.5}), %{@idle | jump: true}, pool, 60)
    assert Enum.all?(jump, &(&1.action == nil))
    assert Enum.max(Enum.map(jump, &elem(&1.position, 1))) > 0.2

    # Over the edge it starts once, and coming back it ends once. The eyes stay dry.
    out = trace(List.last(wading), @forward, pool, 200)
    assert %{kind: :swim} = List.last(out).action
    back = trace(List.last(out), %{@forward | forward: -1.0}, pool, 400)
    assert %{action: nil, grounded: true} = List.last(back)
    assert elem(List.last(back).position, 1) == -1.0
    assert changes(wading ++ out ++ back) == 2
    assert Enum.all?(wading ++ out ++ back, &(eyes(&1) > 0.0))
  end

  test "it never changes back and forth between walking and swimming, whatever the depth" do
    # The floor and the level of the water give depths from 1 to 2 blocks in steps of an eighth.
    for level <- 1..7, input <- [@idle, @forward, %{@forward | running: true}] do
      depth = (8 - level) / 8

      shallow =
        TestTerrain.build(fn
          {_, y, _} when y < -1 -> :stone
          {_, -1, _} -> :water
          {_, 0, _} -> {:water, level}
          _ -> nil
        end)

      steps = trace(creature({0.5, 1.0, 14.5}), input, shallow, 200)
      assert changes(steps) <= 1, "#{1 + depth} blocks deep"
      later = Enum.drop(steps, 100)
      assert later |> Enum.map(& &1.posture) |> Enum.uniq() == [:stand]
      assert Enum.all?(later, &(eyes(&1) - depth > 0.0)), "#{1 + depth} blocks deep"
    end
  end

  test "a stream that gets deeper and shallower changes the way of moving only where it has to" do
    # The surface goes down by one block over 7 blocks of flowing water, over a floor in steps.
    stream =
      TestTerrain.build(fn
        {_, y, z} when y < -3 or (y < -2 and z < 4) or (y < -1 and z < -4) -> :stone
        {_, y, _} when y < 0 -> :water
        {_, 0, z} when z > 7 -> :water
        {_, 0, z} when z > 0 -> {:water, 8 - z}
        _ -> nil
      end)

    afloat = run(creature({0.5, 0.0, 12.5}), @idle, stream, 100)
    assert %{phase: :surface} = afloat.action

    for input <- [@forward, %{@forward | running: true}, %{@forward | pitch: 0.5}] do
      steps = [afloat | trace(afloat, input, stream, 400)]
      assert changes(steps) == 1
      assert %{action: nil, grounded: true} = List.last(steps)
    end
  end

  test "it swims flat through a gap of one block, and stays flat in it" do
    # A wall from z = 0 to z = -8 with a tunnel one block high and wide at y = -5.
    tunnel =
      TestTerrain.build(fn
        {_, y, _} when y < -10 or y >= 0 -> if y < -10, do: :stone
        {x, y, z} when z <= 0 and z >= -8 -> if y == -5 and x == 0, do: :water, else: :stone
        _ -> :water
      end)

    # It only has to look at the hole, from wherever it is.
    [inside | _] =
      for from <- [{0.5, -4.9, 6.5}, {0.5, -3.0, 6.5}, {0.5, -8.0, 4.5}, {3.5, -6.0, 5.5}] do
        diver = run(creature(from), %{@idle | sneaking: true}, tunnel, 1)

        steps =
          Enum.scan(1..200, diver, fn _, body ->
            step(body, at(body, {0.5, -4.5, 0.0}), tunnel)
          end)

        inside = Enum.find(steps, &(elem(&1.position, 2) < 0.4))
        assert %{posture: :prone, action: %{phase: :dive}} = inside, inspect(from)
        run(inside, @forward, tunnel, 30)
      end

    # Nothing it does there gets its body or its eyes into the rock.
    for input <- [@idle, %{@idle | jump: true}, %{@idle | sneaking: true}, %{@forward | yaw: 1.5}] do
      for body <- trace(inside, input, tunnel, 40) do
        assert body.posture == :prone
        {_, y, _} = body.position
        assert y >= -5.0 and y + body.height <= -4.0
        assert eyes(body) > -4.9 and eyes(body) < -4.1
      end
    end

    through = run(inside, @forward, tunnel, 200)
    assert elem(through.position, 2) < -9
  end

  test "a flooded tunnel can be entered from land, and a half full one is for crawling" do
    for {cell, kind} <- [{:water, :swim}, {{:water, 5}, nil}] do
      # Dry ground for z >= 0, then a tunnel one block high.
      tunnel =
        TestTerrain.build(fn
          {_, y, _} when y < 0 -> :stone
          {0, 0, z} when z < 0 -> cell
          {_, _, z} when z < 0 -> :stone
          _ -> nil
        end)

      crawl = %{@forward | crawling: true}
      steps = trace(creature({0.5, 0.0, 1.5}), crawl, tunnel, 400)
      deep = Enum.find(steps, &(elem(&1.position, 2) < -1.5))
      assert %{posture: :prone} = deep
      assert (deep.action && deep.action.kind) == kind
      assert changes(steps) <= 1
      # Also without the key, because there is no room to get up.
      assert run(deep, @forward, tunnel, 60).posture == :prone
    end
  end

  test "holding Space brings a taller creature onto ground one block below the surface" do
    tall = %Body{postures: %{stand: {1.8, 1.62}}}
    pool = TestTerrain.build(&pool/1)
    afloat = run(creature({0.5, -1.5, -6.5}, body: tall), @idle, pool, 100)
    back = %{@forward | forward: -1.0, jump: true}
    assert %{action: nil, position: {_, y, z}} = run(afloat, back, pool, 250)
    assert z > 2.0 and y >= -1.0
  end

  test "under a ceiling it can't come up, and it finds the hole" do
    # Stone lies on the water, except for z < -4.
    ice =
      TestTerrain.build(fn
        {_, y, _} when y < -12 -> :stone
        {_, y, _} when y < 0 -> :water
        {_, 0, z} when z >= -4 -> :stone
        _ -> nil
      end)

    below = trace(creature({0.5, -4.0, 8.5}), %{@idle | jump: true}, ice, 200)
    assert Enum.all?(Enum.drop(below, 1), &(&1.posture == :prone and &1.action.phase == :dive))
    assert_in_delta elem(List.last(below).position, 1), -0.875, 1.0e-6

    out = trace(List.last(below), %{@forward | pitch: 0.3}, ice, 400)
    assert %{phase: :surface} = List.last(out).action
    assert eyes(List.last(out)) > 0.0
    assert out |> Enum.map(& &1.action.phase) |> Enum.dedup() == [:dive, :surface]
  end

  test "other moves don't get in the way of swimming" do
    afloat = run(creature({0.5, -1.0, 0.5}), @idle, lake(), 100)
    diver = run(creature({0.5, -8.0, 0.5}), @idle, lake(), 5)
    # So deep that swimming up doesn't end in a leap here.
    deep = run(creature({0.5, -18.0, 0.5}), @idle, lake(), 5)

    for start <- [afloat, deep],
        key <- [:jump, :rolling, :crawling, :sneaking],
        body <- trace(start, Map.put(%{@forward | running: true}, key, true), lake(), 60) do
      assert %{kind: :swim} = body.action
      up = key == :jump and start == deep
      assert speed(body) < if(up, do: 12.0, else: 7.0), "#{key}"
    end

    # Flying takes over at once and swimming goes on after it.
    fly = %{@idle | flight_request: 1}
    flying = run(diver, fly, lake(), 50)
    assert %{kind: :fly} = flying.action
    assert flying.posture == :stand
    assert_in_delta elem(flying.position, 1), elem(diver.position, 1), 0.5
    assert %{kind: :swim} = run(flying, %{@idle | flight_request: 2}, lake(), 3).action
  end

  test "a hang from an edge holds with the legs in the water, and letting go leads to swimming" do
    # The edge is level with the water, or one block above it.
    for top <- [0, 1] do
      shaft =
        TestTerrain.build(fn
          {_, y, z} when y < -8 or (z < -2 and y < top) -> :stone
          {_, y, _} when y < 0 -> :water
          _ -> nil
        end)

      falling = creature({0.5, top - 0.3, -1.6})
      hanging = trace(falling, @forward, shaft, 150) |> Enum.drop(70)
      assert Enum.all?(hanging, &match?(%{kind: :hang, phase: :hold}, &1.action))
      assert eyes(List.last(hanging)) > top

      dropped = trace(List.last(hanging), %{@idle | sneaking: true}, shaft, 100)
      assert %{kind: :swim, phase: :dive} = List.last(dropped).action
    end
  end

  test "in shallow water it rolls, ducks and crawls as on land" do
    shore = TestTerrain.build(&pool/1)
    running = run(creature({0.5, -1.0, 14.5}), %{@forward | running: true}, shore, 40)
    assert running.grounded and running.action == nil

    rolled = trace(running, %{@forward | rolling: true}, shore, 15)
    assert Enum.all?(rolled, &match?(%{kind: :roll}, &1.action))

    for {key, posture} <- [sneaking: :crouch, crawling: :prone] do
      low = trace(running, Map.put(@forward, key, true), shore, 100) |> Enum.drop(50)
      assert Enum.all?(low, &(&1.grounded and &1.posture == posture and &1.action == nil))
    end
  end

  test "an ability listed earlier can take over from swimming, and gives back" do
    defmodule Grab do
      use Wyram.Ability

      @impl true
      def update(turn),
        do: if(turn.input.rolling, do: Turn.start(turn, :grab), else: Turn.stop(turn))

      @impl true
      def move(turn), do: Turn.move(turn, velocity: {0.0, 0.0, 0.0}, gravity: 0.0)
    end

    abilities = [struct!(Grab) | @abilities]
    diver = run(creature({0.5, -5.0, 0.5}, abilities: abilities), @forward, lake(), 50)
    held = run(diver, %{@forward | rolling: true}, lake(), 20)
    assert %{action: %{kind: :grab}, velocity: {+0.0, +0.0, +0.0}} = held
    assert %{action: %{kind: :swim, phase: :dive}} = run(held, @forward, lake(), 2)
  end

  test "letting go of the controls leaves it afloat" do
    away = %{@idle | cancel_actions: true, pitch: -1.0}

    for from <- [-1.0, -3.0] do
      afloat = run(creature({0.5, from, 0.5}), @forward, lake(), 50)
      steps = trace(afloat, away, lake(), 400) |> Enum.drop(300)
      assert Enum.all?(steps, &(&1.action.phase == :surface and eyes(&1) > 0.0))
    end
  end

  test "water that isn't loaded stops it safely, and it goes on when the water is there" do
    ahead =
      TestTerrain.build(fn {_, y, _} -> if y < 0, do: :water end,
        missing: [{0, -1, -1}, {0, 0, -1}]
      )

    diver = run(creature({0.5, -5.0, 0.6}), @idle, lake(), 5)
    stopped = run(diver, @forward, ahead, 60)
    assert %{unavailable: true, action: nil, velocity: {+0.0, +0.0, +0.0}} = stopped
    assert %{kind: :swim} = run(stopped, @forward, lake(), 3).action
  end

  test "it asks for a pose for each way of swimming, and changes once between them" do
    names = [:swim, :tread, :dive, :hover, :rise, :sink]
    poses = Map.new(names, &{Atom.to_string(&1), Atom.to_string(&1)})
    afloat = %{run(creature({0.5, -1.0, 0.5}), @idle, lake(), 100) | poses: poses}

    # What it does one after the other, and the poses that this shows.
    for {input, shown} <- [
          {@idle, ["tread"]},
          {@forward, ["tread", "swim"]},
          {%{@forward | running: true, right: 1.0}, ["tread", "swim"]},
          {%{@forward | forward: -1.0}, ["tread"]},
          {%{@idle | right: 1.0}, ["tread"]},
          {%{@forward | pitch: -0.9}, ["hover", "dive"]},
          {%{@idle | sneaking: true}, ["hover", "sink"]}
        ] do
      steps = trace(afloat, input, lake(), 60)
      assert shown(steps) == shown, inspect(input)
    end

    diver = run(afloat, %{@forward | pitch: -0.9}, lake(), 60)
    assert shown(trace(diver, @forward, lake(), 20)) == ["dive"]
    assert shown(trace(diver, %{@forward | pitch: 1.0}, lake(), 200)) == ["dive", "swim"]
    assert shown(trace(diver, @idle, lake(), 400)) == ["dive", "hover", "tread"]
    up = trace(run(diver, @idle, lake(), 60), %{@idle | jump: true}, lake(), 200)
    assert shown(up) == ["hover", "rise", "tread"]
    fall = %{creature({0.5, 9.0, 0.5}) | poses: poses}
    assert shown(trace(fall, @idle, lake(), 600)) == [nil, "sink", "hover", "tread"]

    # It doesn't swim against a wall.
    wall = TestTerrain.build(fn {_, _, z} -> if z < -1, do: :stone, else: :water end)
    diver = %{run(creature({0.5, -5.0, 0.5}), @idle, wall, 30) | poses: poses}
    assert shown(trace(diver, @forward, wall, 100)) == ["hover", "dive", "hover"]
  end

  test "a creature that can't lie down swims and dives as it stands" do
    tall = %Body{radius: 0.3, postures: %{stand: {1.8, 1.6}}}
    diver = run(creature({0.5, -5.0, 0.5}, body: tall), @forward, lake(), 60)
    assert %{action: %{phase: :dive}, posture: :stand, height: 1.8} = diver
    afloat = run(diver, %{@idle | jump: true}, lake(), 300)
    assert %{action: %{phase: :surface}} = afloat
    assert eyes(afloat) > 0.0
  end

  test "many creatures in different liquids swim in one step" do
    mixed =
      TestTerrain.build(fn {x, y, _} -> if y < 0, do: if(x < 0, do: :lava, else: :water) end)

    entries =
      for {id, x} <- [water: 8.5, lava: -8.5, dry: 4.5],
          do: {id, creature({x, if(id == :dry, do: 25.0, else: -5.0), 0.5}), @forward}

    bodies =
      Enum.reduce(1..50, Map.new(entries, fn {id, body, _} -> {id, body} end), fn _, bodies ->
        {:ok, next} =
          Step.advance(Enum.map(bodies, fn {id, body} -> {id, body, @forward} end), mixed)

        next
      end)

    assert_in_delta speed(bodies.water), 3.5, 0.1
    assert_in_delta speed(bodies.lava), 3.5 / 3, 0.1
    assert bodies.dry.action == nil
  end

  test "swimming settings are checked" do
    assert {:error, "Wyram.Ability.Swim: fast_speed must be at least speed (3.5), got 2.0"} =
             Wyram.Ability.validate(%Swim{fast_speed: 2.0})

    assert {:error, "Wyram.Ability.Swim: leap_speed must be at least fast_speed (5.5), got 5.0"} =
             Wyram.Ability.validate(%Swim{leap_speed: 5.0})
  end

  # Water one block deep for z >= 0, and five for z < 0.
  defp pool({_, y, z}) do
    cond do
      y < -5 or (y < -1 and z >= 0) -> :stone
      y < 0 -> :water
      true -> nil
    end
  end

  # The poses these steps show, without repeating.
  defp shown(bodies),
    do: bodies |> Enum.map(&get_in(State.snapshot(&1), [:pose, :id])) |> Enum.dedup()

  # Swims with the look at a place.
  defp at(%{position: {x, y, z}, eye_height: eye}, {to_x, to_y, to_z}) do
    {x, y, z} = {to_x - x, to_y - y - eye, to_z - z}
    %{@forward | yaw: :math.atan2(x, -z), pitch: :math.atan2(y, :math.sqrt(x * x + z * z))}
  end

  # How often it changes between swimming and not swimming.
  defp changes(bodies),
    do: (bodies |> Enum.map(&(&1.action != nil)) |> Enum.dedup() |> length()) - 1

  defp look(yaw, pitch),
    do: {:math.sin(yaw) * :math.cos(pitch), :math.sin(pitch), -:math.cos(yaw) * :math.cos(pitch)}

  defp lake(liquid \\ :water) do
    TestTerrain.build(fn
      {_, y, _} when y < -20 -> :stone
      {_, y, _} when y < 0 -> liquid
      _ -> nil
    end)
  end

  defp creature(position, options \\ []) do
    State.new(
      Keyword.get(options, :body, @dwarf),
      Keyword.get(options, :abilities, @abilities),
      position
    )
  end

  defp run(body, input, terrain, steps), do: body |> trace(input, terrain, steps) |> List.last()

  defp trace(body, input, terrain, steps),
    do: Enum.scan(1..steps, body, fn _, body -> step(body, input, terrain) end)

  defp step(body, input, terrain) do
    {:ok, bodies} = Step.advance([{"player", body, input}], terrain)
    bodies["player"]
  end

  # How far the eyes are above the water, whose surface is at 0.
  defp eyes(%{position: {_, y, _}, eye_height: eye}), do: y + eye
  defp speed(%{velocity: {x, y, z}}), do: :math.sqrt(x * x + y * y + z * z)
end
