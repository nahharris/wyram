defmodule Wyram.Playground.CoursesTest do
  use ExUnit.Case, async: true
  alias Wyram.Ability.{Hang, Hook, Scramble, Walk}
  alias Wyram.Capability.Surface
  alias Wyram.Character.{Input, Step}
  alias Wyram.Engine.{Native, Surfaces}
  alias Wyram.Playground
  alias Wyram.Playground.Course
  alias Wyram.Plugin.Providers
  alias Wyram.{TestCreature, TestTerrain}

  # The dwarf of the Wyram plugin runs a little faster than the standard creature.
  @dwarf %Walk{run_speed: 10.0, run_acceleration: 10.5}

  test "a running jump crosses five blocks, and seven only for a dwarf with a late press" do
    course = Playground.course("jump_gaps")
    # The body leaves the edge at -0.28. A late press still counts nearly a block behind it.
    on_ground = [0.4, 0.2, 0.0, -0.2]
    late = [-0.5, -0.8, -1.1]

    for {walk, too_short} <- [{%Walk{}, on_ground ++ late}, {@dwarf, on_ground}] do
      for width <- 2..5 do
        landed = run_and_jump(course, width, 0.4, walk)
        assert elem(landed.position, 1) == 0.0, "#{width} blocks at #{walk.run_speed}"
      end

      for from <- too_short do
        landed = run_and_jump(course, 7, from, walk)
        assert elem(landed.position, 1) == -2.0, "from #{from} at #{walk.run_speed}"
      end
    end

    # A good press takes the dwarf over six.
    assert elem(run_and_jump(course, 6, 0.0, @dwarf).position, 1) == 0.0
  end

  test "a full jump gets onto a wall of one block, and over two to four without a stop" do
    course = Playground.course("walls")
    collision = terrain(course, %{"wyram:ice" => %Surface{slipperiness: 0.8}})
    go = %{Input.idle() | forward: 1.0, running: true, jump: true}

    for {height, without, top} <- [
          {1, [Hang], 1},
          {2, [Hang], 0},
          {2, [], 2},
          {3, [], 3},
          {4, [Scramble], 0},
          {4, [], 4},
          {5, [], 0},
          # As high as four, but slippery.
          {"ice", [], 0}
        ] do
      # Next to the wall.
      {x, _, _} = Course.start(course, height)
      body = %{TestCreature.new({x, 0.0, 0.5}, without: without) | grounded: true}
      steps = Enum.scan(1..80, body, fn _, body -> step(body, go, collision) end)
      # Space stays held, and there is no second jump on top.
      heights = Enum.map(steps, &elem(&1.position, 1))
      on_top = Enum.find_index(steps, & &1.grounded)
      assert Enum.at(heights, on_top) == top, "#{height} blocks"
      assert Enum.all?(Enum.drop(heights, on_top), &(&1 <= top)), "#{height} blocks"

      if top > 0,
        do: assert(on_top * 0.02 < 0.25 * top + 0.3, "#{height} blocks: #{on_top} steps")
    end
  end

  test "every start of every course is a free place to stand" do
    for course <- Playground.courses() do
      collision = terrain(course)

      for {name, position} <- course.starts do
        body = body(course, name)
        still = Enum.reduce(1..5, body, fn _, body -> step(body, Input.idle(), collision) end)
        assert {course.id, name, still.position} == {course.id, name, position}
        assert still.grounded
      end
    end
  end

  test "walls stand from one to five blocks high, and an icy one is as high as four" do
    course = Playground.course("walls")
    collision = terrain(course)

    for {start, height} <- [{"ice", 4} | Enum.map(1..5, &{&1, &1})] do
      {x, _, _} = Course.start(course, start)
      # Dropping onto the wall finds its top.
      assert_in_delta top(collision, {x, 8.0, -0.5}), height, 1.0e-6
    end
  end

  test "low tunnels let a crawling character through and stop a standing one" do
    course = Playground.course("low_tunnels")
    collision = terrain(course)

    for {name, _} <- course.starts, name != "bend" do
      walk = %{Input.idle() | forward: 1.0}
      assert elem(go(course, name, walk, 200, collision).position, 2) > 0
      crawled = go(course, name, %{walk | crawling: true}, 1200, collision)
      assert elem(crawled.position, 2) < -8
    end
  end

  test "the running track is clear for a hundred blocks" do
    course = Playground.course("track")
    run = %{Input.idle() | forward: 1.0, running: true}
    {_, _, from} = Course.start(course)
    {_, y, to} = go(course, "start", run, 600, terrain(course)).position
    assert y == 0.0
    assert from - to > 100
  end

  test "the ice course has room to slide out, and an icy wall next to one that holds" do
    course = Playground.course("ice")
    collision = terrain(course, %{"wyram:ice" => %Surface{slipperiness: 0.8}})
    run = %{Input.idle() | forward: 1.0, running: true}
    on_ice = until(body(course, "lane"), run, collision, &(elem(&1.position, 2) < -1.0))
    sliding = step(on_ice, %{run | sneaking: true}, collision)
    assert sliding.action.kind == :slide
    slid = until(sliding, %{run | sneaking: true}, collision, &(&1.action == nil))
    assert elem(slid.position, 2) < -30 and elem(slid.position, 2) > -60

    # Jump from the platform against the wall, and slide down.
    [icy, stone] =
      for top <- ["icy_top", "stone_top"] do
        leap = %{Input.idle() | forward: 1.0, jump: true}
        press = %{Input.idle() | forward: 1.0, sneaking: true}
        jumping = until(body(course, top), leap, collision, &elem(&1.contact.blocked, 2))
        on_wall = until(jumping, press, collision, &(&1.mode == :wall_slide))
        down = until(on_wall, press, collision, & &1.grounded)
        assert elem(down.position, 1) == 0.0
        (down.sequence - on_wall.sequence) * 0.02
      end

    assert icy * 2 < stone
  end

  test "the trampolines under the platforms throw a creature back up, but never as high" do
    course = Playground.course("bounce")
    bouncy = bouncy(course)

    for height <- [3, 6, 12] do
      off = until(body(course, height), %{Input.idle() | right: 1.0}, bouncy, &(not &1.grounded))
      steps = Enum.scan(1..90, off, fn _, body -> step(body, Input.idle(), bouncy) end)
      hit = Enum.find_index(steps, & &1.contact.landed)
      highest = steps |> Enum.drop(hit) |> Enum.map(&elem(&1.position, 1)) |> Enum.max()
      assert highest > 0.5 * height and highest < 0.7 * height
    end
  end

  test "the hall of the bounce course throws back from its ceiling and its wall" do
    course = Playground.course("bounce")
    bouncy = bouncy(course)
    under = go(course, "cap", %{Input.idle() | forward: 1.0}, 75, bouncy)
    assert elem(under.position, 2) < 2.0
    jump = %{Input.idle() | jump: true}
    steps = Enum.scan(1..20, under, fn _, body -> step(body, jump, bouncy) end)
    assert Enum.any?(steps, &(elem(&1.velocity, 1) < -4.0 and not &1.grounded))

    run = %{Input.idle() | forward: 1.0, running: true}
    hit = until(body(course, "cap"), run, bouncy, &elem(&1.contact.blocked, 2))
    assert elem(hit.velocity, 2) > 5.0
    assert elem(hit.position, 2) < -12.0
  end

  test "the chain of trampolines is crossed only by jumping at every contact" do
    course = Playground.course("bounce")
    bouncy = bouncy(course)
    # The middle of each trampoline and a place on the wall at the end.
    stops = [{-6.0, 0.0}, {-15.0, 0.0}, {-26.0, 0.0}, {-33.5, 4.0}]

    for {boosts, arrives} <- [{true, true}, {false, false}] do
      {steps, _} =
        Enum.map_reduce(1..300, {body(course, "chain", [@dwarf]), stops}, fn _, {body, stops} ->
          landed =
            body.contact != nil and body.contact.landed and
              body.contact.position |> elem(1) == 0.0

          stops = if landed and tl(stops) != [], do: tl(stops), else: stops
          next = step(body, hurry(body, hd(stops), boosts), bouncy)
          {next, {next, stops}}
        end)

      assert Enum.any?(steps, &(&1.grounded and elem(&1.position, 1) == 4.0)) == arrives
    end
  end

  test "the shelf of the edge course ends at a post and at a corner" do
    course = Playground.course("edges")
    collision = terrain(course)
    hanging = hang(course, "along", collision)
    right = steps(hanging, %{Input.idle() | right: 1.0}, 300, collision)
    left = steps(hanging, %{Input.idle() | right: -1.0}, 300, collision)
    assert %{kind: :hang} = right.action
    assert_in_delta elem(right.position, 0), 8 - right.radius, 0.05
    assert %{kind: :hang} = left.action
    assert elem(left.position, 0) < 1.0
  end

  test "a wall and a column of one block are enough to hang from and to stand on" do
    course = Playground.course("edges")
    collision = terrain(course)

    for name <- ["thin", "post"] do
      hanging = hang(course, name, collision)
      over = until(hanging, %{Input.idle() | forward: 1.0}, collision, & &1.grounded)
      assert {_, 3.0, z} = steps(over, Input.idle(), 30, collision).position
      assert z > -1.0 and z < 0.0
    end
  end

  test "the roof of the edge course leaves only room to crouch, and none on the right" do
    course = Playground.course("edges")
    collision = terrain(course)
    hanging = hang(course, "roof", collision)
    up = %{Input.idle() | forward: 1.0}
    under = until(hanging, up, collision, & &1.grounded)
    assert {_, 2.0, _} = under.position
    assert under.posture == :crouch

    aside =
      until(hanging, %{Input.idle() | right: 1.0}, collision, &(elem(&1.position, 0) > 28.5))

    assert %{posture: :stand, position: {_, 2.0, _}} = until(aside, up, collision, & &1.grounded)
  end

  test "hands catch the far side of a gap that a jump alone doesn't reach" do
    course = Playground.course("edges")
    collision = terrain(course)
    run = %{Input.idle() | forward: 1.0, running: true}

    for {without, height} <- [{[], 5.0}, {[Hang], 0.0}] do
      body = %{TestCreature.new(Course.start(course, "catch"), without: without) | grounded: true}
      running = until(body, run, collision, &(elem(&1.position, 2) < 0.3))
      jumping = steps(running, %{run | jump: true}, 5, collision)
      landed = until(jumping, %{run | jump: true}, collision, & &1.grounded)
      assert elem(landed.position, 1) == height
    end
  end

  test "a leap reaches the edge on the other side, but nothing leads up the shaft" do
    course = Playground.course("edges")
    collision = terrain(course)
    look = fn right -> %{Input.idle() | yaw: right * :math.pi() / 2} end

    for x <- [44.5, 54.0] do
      left = hang(TestCreature.new({x, 0.0, -3.0}), look.(-1), collision)
      assert elem(left.position, 0) < x

      {_, highest} =
        Enum.reduce(1..6, {left, 0.0}, fn turn, {body, highest} ->
          away = look.(if rem(turn, 2) == 1, do: 1, else: -1)
          before = steps(body, away, 2, collision)
          leaping = steps(before, %{away | jump: true}, 3, collision)
          over = until(leaping, %{away | jump: true}, collision, &hanging?/1)
          assert (elem(over.position, 0) - x) * (elem(body.position, 0) - x) < 0
          {over, max(highest, elem(over.position, 1))}
        end)

      assert highest < 3.0
    end
  end

  test "stepping off a high platform falls its whole height" do
    course = Playground.course("platforms")
    collision = terrain(course)
    heights = for {height, _} <- course.starts, is_integer(height), do: height
    assert Enum.min(heights) <= 3 and Enum.max(heights) >= 20

    for height <- heights do
      assert elem(Course.start(course, height), 1) == height
      off = %{Input.idle() | right: 1.0}
      assert elem(go(course, height, off, 200, collision).position, 1) == 0.0
    end
  end

  test "the pool leads from wading through a hole under water to the far shore" do
    course = Playground.course("pool")
    pool = liquid(course)
    walk = %{Input.idle() | forward: 1.0}
    wading = go(course, "shore", walk, 65, pool)
    assert %{grounded: true, action: nil} = wading
    assert elem(wading.position, 1) == -1.0

    # The wall stops it at the surface.
    stopped = Enum.reduce(1..500, wading, fn _, body -> step(body, walk, pool) end)
    assert %{kind: :swim, phase: :surface} = stopped.action
    assert elem(stopped.position, 2) > -19

    # So it looks at a hole and swims there, through it, and out at the other end.
    before =
      Enum.reduce(1..100, stopped, fn _, body -> step(body, %{walk | forward: -1.0}, pool) end)

    through =
      Enum.reduce(1..300, before, fn _, body ->
        step(body, toward(body, {6.5, -3.5, -22.0}), pool)
      end)

    assert %{phase: :dive} = through.action
    assert_in_delta elem(through.position, 2), -22, 1

    shore =
      Enum.reduce(1..350, through, fn at, body ->
        # Below the cover first, and then up and out. Each press jumps once.
        z = elem(body.position, 2)
        up = z < -32.5
        swim = %{walk | running: true, pitch: if(up, do: 0.8, else: -0.1)}
        swim = %{swim | jump: up and z > -43 and rem(at, 100) < 80}
        step(body, if(z > -45, do: swim, else: Input.idle()), pool)
      end)

    assert %{grounded: true, action: nil} = shore
    assert elem(shore.position, 1) == 0.0
    assert elem(shore.position, 2) < -43
  end

  test "falling from the board of the pool ends in the water, above its floor" do
    course = Playground.course("pool")
    pool = liquid(course)
    off = %{Input.idle() | right: -1.0}

    fall =
      Enum.scan(1..200, body(course, "board"), fn step, body ->
        step(body, if(step < 40, do: off, else: Input.idle()), pool)
      end)

    lowest = fall |> Enum.map(&elem(&1.position, 1)) |> Enum.min()
    assert lowest < -1.5 and lowest > -6
    assert %{kind: :swim} = List.last(fall).action
  end

  test "every platform of the diving course ends in deep water, and the last one doesn't" do
    course = Playground.course("dive")
    pool = liquid(course)
    dive = %{Input.idle() | forward: 1.0, running: true, pitch: -1.2}
    heavy? = &(&1.transition == :landing and &1.transition_time > 0.15)
    heights = for {height, _} <- course.starts, is_integer(height), do: height
    assert Enum.min(heights) <= 4 and Enum.max(heights) >= 20

    deepest =
      for height <- heights do
        steps = Enum.scan(1..110, body(course, height), fn _, body -> step(body, dive, pool) end)
        refute Enum.any?(steps, heavy?), "#{height} high"
        # How deep it gets in the first half second in the water.
        wet = Enum.filter(steps, & &1.contact.immersion)
        wet |> Enum.at(25) |> Map.fetch!(:position) |> elem(1)
      end

    assert deepest == Enum.sort(deepest, :desc)
    assert hd(deepest) < -3.0 and List.last(deepest) < -7.0

    steps = Enum.scan(1..80, body(course, "shallow"), fn _, body -> step(body, dive, pool) end)
    assert Enum.any?(steps, heavy?)
  end

  test "the banks of the diving course can be climbed up to three blocks" do
    course = Playground.course("dive")
    pool = liquid(course)
    climb = %{Input.idle() | forward: 1.0, jump: true}

    for height <- 0..5 do
      start = TestCreature.new(Course.start(course, "bank_#{height}"))
      out = until(%{start | grounded: true}, climb, pool, &(elem(&1.position, 2) < -24.0), 400)
      high = out && until(out, climb, pool, &(&1.grounded and &1.action == nil), 200)
      assert high != nil == height <= 3, "#{height} high"
      if high, do: assert(elem(high.position, 1) == height)
    end
  end

  test "crossing the lava takes much longer than crossing water" do
    course = Playground.course("lava_pool")
    walk = %{Input.idle() | forward: 1.0}

    [lava, water] =
      for thickness <- [3.0, 1.0] do
        pool = liquid(course, thickness)

        steps = Enum.scan(1..800, body(course, "shore"), fn _, body -> step(body, walk, pool) end)
        # How many steps end in the deep part.
        Enum.count(steps, &(elem(&1.position, 2) < -4 and elem(&1.position, 2) > -10))
      end

    assert water > 60
    assert lava > 2 * water
  end

  test "a hook holds on the targets within its reach, and falls short of the last one" do
    course = Playground.course("hook")
    collision = terrain(course)

    for {name, held?} <- [{8, true}, {16, true}, {24, true}, {31, true}, {36, false}] do
      hook = shoot(course, name, 0.0, collision)
      assert {name, hook.state == :attached} == {name, held?}

      if held? do
        {_, _, z} = Course.start(course, name)
        assert_in_delta z - elem(hook.hook, 2), name, 1.0e-6
      end
    end
  end

  test "a hook holds above the smooth part of a target, but not on it" do
    course = Playground.course("hook")
    collision = terrain(course, %{"test_playground:smooth" => %Surface{hooks: false}})
    assert shoot(course, "smooth", 0.0, collision).state == :ready
    assert shoot(course, "smooth", 0.5, collision).state == :attached
  end

  test "beams high above a free space are in reach of a hook" do
    course = Playground.course("hook")
    collision = terrain(course)
    hook = shoot(course, "beams", 0.9, collision)
    assert %{state: :attached, hook: {_, height, _}} = hook
    assert height >= 16
  end

  test "a swing leads over the gap to the first island, and two in a row to the second" do
    course = Playground.course("swing")
    collision = terrain(course)
    first = course |> swing("islands", {2.5, 24.0, -10.5}, collision) |> let_go(collision)
    landed = until(first, forward(), collision, & &1.grounded)
    assert {_, 10.0, z} = landed.position
    assert z < -23 and z > -31
    # Without a rope nobody gets there.
    far =
      until(body(course, "islands"), %{forward() | running: true}, collision, &below?(&1, 0.1))

    assert elem(far.position, 2) > -10

    # On the way up from the first beam two presses go on to the second.
    edge = %{landed | position: {2.5, 10.0, -29.5}}
    beams = [{2.5, 24.0, -41.5}, {2.5, 24.0, -61.5}]

    last =
      beams |> Enum.reduce(edge, &swing(up(&2, collision), &1, collision)) |> let_go(collision)

    assert {_, 10.0, z} = until(last, forward(), collision, & &1.grounded).position
    assert z < -73 and z > -87
  end

  test "a tap that lets go and one that shoots lead from beam to beam along a row of five, without touching the ground" do
    course = Playground.course("swing")
    collision = terrain(course)

    beams =
      for {z, y} <- [{-11.5, 28}, {-31.5, 31}, {-51.5, 28}, {-71.5, 31}, {-91.5, 28}],
          do: {38.5, y / 1, z}

    last =
      Enum.reduce(beams, body(course, "row"), fn beam, body ->
        swinging = body |> up(collision) |> swing(beam, collision)
        swinging
      end)

    assert hooks(last) == 9
    landed = last |> let_go(collision) |> until(forward(), collision, & &1.grounded)
    assert {_, 14.0, z} = landed.position
    assert z < -105 and z > -125
  end

  test "a swing goes through the pool, and a leap out of it begins another one" do
    course = Playground.course("swing")
    pool = liquid(course)
    body = swing(TestCreature.new(Course.start(course, "pool")), {14.5, 12.0, -11.5}, pool)
    wet = until(body, forward(1), pool, &match?(%{action: %{kind: :swim}}, &1))
    assert rope(wet).state == :attached
    # A leap needs way from below.
    deep = steps(wet, %{forward(1) | running: true, pitch: -1.3}, 50, pool)
    leap = %{forward(1) | jump: true, running: true, pitch: 0.9}
    assert until(deep, leap, pool, &(&1.mode == :swing and elem(&1.position, 1) > 0.0))
  end

  test "a trampoline throws a swing back, with its rope through a plate" do
    course = Playground.course("swing")
    collision = terrain(course, %{"wyram:trampoline" => %Surface{bounciness: 0.75}})
    body = swing(body(course, "trampoline"), {26.5, 20.0, -11.5}, collision)
    beyond = until(body, forward(1), collision, &(elem(&1.position, 2) < -18.0))
    assert %{state: :attached, hook: {_, 20.0, _}} = rope(beyond)
    back = until(beyond, forward(1), collision, &(elem(&1.velocity, 2) > 3.0))
    assert back.transition == :bounce
  end

  test "a reel leads from the ground over the edge of a cliff of 24 blocks" do
    course = Playground.course("reel")
    collision = terrain(course)
    held = hooked(course, "cliff", {2.5, 23.7, 0.0}, collision)
    up = reel(1)
    hanging = until(held, up, collision, &match?(%{kind: :hang, phase: :hold}, &1.action), 200)
    top = until(hanging, %{up | jump: true}, collision, & &1.grounded, 60)
    assert {_, 24.0, z} = top.position
    assert z < 0.3
  end

  test "a reel ends right below a roof, at the hook" do
    course = Playground.course("reel")
    collision = terrain(course)
    below = hooked(course, "roof", {14.5, 20.0, -3.5}, collision)
    resting = steps(below, %{reel(1) | forward: 0.0}, 300, collision)
    assert {_, y, z} = resting.position
    assert_in_delta y, 20.0 - 1.8, 0.01
    assert_in_delta z, -3.5, 0.05
  end

  test "a swing gets onto a high wall only when it is reeled in" do
    course = Playground.course("reel")
    collision = terrain(course)
    swinging = swing(course, "swing", {26.5, 26.0, -13.5}, collision)
    lowest = until(swinging, forward(1), collision, &(elem(&1.position, 2) < -13.0))

    [alone, reeled] =
      for reels <- [false, true] do
        # Lets go on the way up, and holds on to whatever it reaches.
        lowest
        |> steps(if(reels, do: reel(1), else: forward(1)), 28, collision)
        |> step(%{forward(2) | jump: true}, collision)
        |> until(%{forward(2) | jump: true}, collision, &(&1.grounded or below?(&1, 0.5)), 200)
      end

    assert below?(alone, 12.0)
    assert {_, 20.0, _} = reeled.position
  end

  # Stands at a start with a hook that holds at this place.
  defp hooked(course, start, place, collision) do
    body = %{TestCreature.new(Course.start(course, start)) | grounded: true}
    shoot = %{toward(body, place) | forward: 0.0, gadget_request: 1}
    until(body, shoot, collision, &(rope(&1).state == :attached), 60)
  end

  # Shoots at a place, and walks off the edge until it swings.
  defp swing(course, start, place, collision),
    do: swing(body(course, start), place, collision)

  defp swing(body, place, collision) do
    # A tap lets go of the hook that is still out.
    taps = if out?(body), do: 2, else: 1
    shoot = %{toward(body, place) | forward: 0.0, gadget_request: hooks(body) + taps}
    held = until(body, shoot, collision, &(rope(&1).state == :attached), 40)
    until(held, forward(shoot.gadget_request), collision, &(&1.mode == :swing))
  end

  defp let_go(body, collision),
    do: body |> up(collision) |> step(%{forward(hooks(body)) | jump: true}, collision)

  # Swings on until the way up, once the hook is well behind.
  defp up(%{mode: :swing} = body, collision) do
    {_, _, hook} = rope(body).hook
    up? = &(elem(&1.position, 2) < hook - 0.55 * rope(&1).length)
    until(body, forward(hooks(body)), collision, up?)
  end

  defp up(body, _collision), do: body

  defp out?(%{abilities: abilities}),
    do: Enum.any?(abilities, &match?(%{ability: Hook, state: %{rope: %{}}}, &1))

  defp hooks(%{abilities: abilities}) do
    [requests] = for %{ability: Hook, state: %{request: requests}} <- abilities, do: requests
    requests
  end

  defp forward(hooks \\ 0), do: %{Input.idle() | forward: 1.0, gadget_request: hooks}
  # Holds the key of the hook, after so many presses.
  defp reel(hooks), do: %{forward(hooks + 1) | gadget: true}
  defp below?(%{position: {_, y, _}}, height), do: y < height

  defp rope(%{abilities: abilities}) do
    [rope] = for %{shown: {:rope, rope}} <- abilities, do: rope
    rope
  end

  # Where the rope is once a hook had time to fly as far as it goes.
  defp shoot(course, start, pitch, collision) do
    shoot = %{Input.idle() | gadget_request: 1, pitch: pitch}
    body = %{TestCreature.new(Course.start(course, start), with: [%Hook{}]) | grounded: true}
    shot = steps(body, shoot, 60, collision)
    rope(shot)
  end

  # Swims with the look at a place.

  defp toward(%{position: {x, y, z}, eye_height: eye}, {to_x, to_y, to_z}) do
    {x, y, z} = {to_x - x, to_y - y - eye, to_z - z}
    pitch = :math.atan2(y, :math.sqrt(x * x + z * z))
    %{Input.idle() | forward: 1.0, yaw: :math.atan2(x, -z), pitch: pitch}
  end

  # The terrain of a course with its liquids.
  defp liquid(course, thickness \\ 3.0) do
    name = &Map.get(%{"wyram:water" => :water, "wyram:lava" => :lava}, &1, :stone)
    TestTerrain.course(course, name, liquids: %{lava: %{thickness: thickness}})
  end

  test "a run off a platform ends in each kind of landing" do
    course = Playground.course("platforms")
    collision = terrain(course)
    run = %{Input.idle() | right: 1.0, running: true}

    for {height, _} <- course.starts, is_integer(height) do
      steps =
        Enum.scan(1..200, body(course, height), fn _, body -> step(body, run, collision) end)

      flight = Enum.find_index(steps, &(not &1.grounded))
      time = Enum.find_index(Enum.drop(steps, flight), & &1.grounded)
      leaving = Enum.at(steps, flight)
      # There is room for a run-up.
      assert speed(leaving) > 0.9 * 9.0, "#{height} blocks"

      landed = fn pressed, steps ->
        Enum.reduce(1..steps, leaving, fn step, body ->
          step(body, %{run | rolling: step in pressed}, collision)
        end)
      end

      plain = landed.([], time)
      assert plain.grounded
      if height < 6, do: assert(speed(plain) >= speed(leaving)), else: assert(speed(plain) < 6.0)
      rolling = landed.((time - 5)..time, time + 1)
      assert speed(rolling) >= speed(leaving)
      assert rolling.action != nil == height >= 6
    end
  end

  defp speed(%{velocity: {x, _, z}}), do: :math.sqrt(x * x + z * z)

  defp go(course, start, input, ticks, collision),
    do: Enum.reduce(1..ticks, body(course, start), fn _, body -> step(body, input, collision) end)

  defp top(collision, {x, y, z}) do
    {:ok, [{{_, landed, _}, _, false, _}]} =
      collision.([{{x, y, z}, {0.0, -7.9, 0.0}, 0.28, 1.0}])

    landed
  end

  # Runs forward, jumps past `from` over the gap at z = 0 and stops once on the other side.
  defp run_and_jump(course, start, from, walk) do
    collision = terrain(course)
    run = %{Input.idle() | forward: 1.0, running: true}

    Enum.reduce(1..150, body(course, start, [walk]), fn _, body ->
      at = elem(body.position, 2)

      input =
        cond do
          at < -1.5 and body.grounded -> Input.idle()
          at < from -> %{run | jump: true}
          true -> run
        end

      step(body, input, collision)
    end)
  end

  defp body(course, start, with \\ []) do
    %{
      TestCreature.new(Course.start(course, start), without: [Hang], with: with)
      | grounded: true
    }
  end

  # Walks up to the wall that the creature looks at, and jumps up to its edge.
  defp hang(course, start, collision) when is_binary(start),
    do: hang(TestCreature.new(Course.start(course, start)), Input.idle(), collision)

  defp hang(body, look, collision) do
    walk = %{look | forward: 1.0}
    there = until(%{body | grounded: true}, walk, collision, &hit?/1)
    hanging = until(there, %{look | jump: true}, collision, &hanging?/1)
    # Going up or away takes a new press.
    step(hanging, look, collision)
  end

  defp hit?(%{contact: %{blocked: {hit_x, _, hit_z}}}), do: hit_x or hit_z

  defp hanging?(body), do: match?(%{kind: :hang, phase: :hold}, body.action)

  defp steps(body, input, count, collision),
    do: Enum.reduce(1..count, body, fn _, body -> step(body, input, collision) end)

  defp step(body, input, collision) do
    {:ok, bodies} = Step.advance([{"player", body, input}], collision)
    bodies["player"]
  end

  defp until(body, input, collision, done?, most \\ 1000) do
    1..most
    |> Stream.scan(body, fn _, body -> step(body, input, collision) end)
    |> Enum.find(done?)
  end

  # Runs, jumps off the edge at z = 0, and steers in the air so that it comes down at a stop.
  defp hurry(%{grounded: true} = body, {_, _}, _boosts) do
    {_, _, z} = body.position

    %{
      Input.idle()
      | forward: if(z > -33.0, do: 1.0, else: 0.0),
        running: true,
        jump: z < 0.4 and z > -1.0
    }
  end

  defp hurry(%{position: {_, y, z}, velocity: {_, up, along}}, {stop, top}, boosts) do
    left = (up + :math.sqrt(max(0.0, up * up + 72.0 * (y - top)))) / 36.0
    short = z + along * left - stop
    # The key stays down on the way up, and is pressed again just before the next contact.
    press = if up > 0, do: boosts or z > -5.0, else: boosts and y + up * 0.05 < top
    %{Input.idle() | forward: max(-1.0, min(1.0, short)), running: true, jump: press}
  end

  # The course with the surfaces that its blocks have in the game.
  defp bouncy(course) do
    terrain(course, %{
      "wyram:trampoline" => %Surface{bounciness: %{top: 0.75}},
      "wyram:puffcap" => %Surface{bounciness: 0.6}
    })
  end

  # `special` gives the surfaces of some blocks by name. The others are ordinary.
  defp terrain(course, special \\ %{}) do
    handles = special |> Map.keys() |> Enum.with_index(2) |> Map.new()

    blocks =
      for {name, surface} <- special do
        {:ok, lowered} = Providers.Surface.lower(surface, %{})
        %{id: name, descriptor: lowered}
      end

    chunks = Course.terrain(course, &Map.get(handles, &1, 1))
    &Native.sweep_bodies(chunks, &1, [], Surfaces.table(blocks, handles))
  end
end
