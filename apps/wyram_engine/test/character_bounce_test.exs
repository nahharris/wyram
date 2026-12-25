defmodule Wyram.Engine.CharacterBounceTest do
  use ExUnit.Case, async: true
  alias Wyram.Ability.{Bounce, Fly}
  alias Wyram.Capability.Surface
  alias Wyram.Character.{Body, Input, State, Step}
  alias Wyram.Engine.{BlockRegistry, Collision, Native, Surfaces}
  alias Wyram.Plugin.Providers
  alias Wyram.TestCreature

  @stone 1
  @bouncy 2
  @idle Input.idle()
  @run %{@idle | forward: 1.0, running: true}

  test "a creature bounces lower each time and comes to rest within a few seconds" do
    drum = ground(%{top: 0.75})
    steps = trace(falling(8), @idle, 300, drum)
    [first | _] = tops = tops(steps)
    # Three quarters of the speed is a little more than half of the height.
    assert_in_delta first, 8 * 0.75 * 0.75, 0.05
    assert length(tops) in 3..6
    assert Enum.zip(tops, tl(tops)) |> Enum.all?(fn {high, low} -> low < high * 0.6 end)
    assert List.last(tops) > 0.2

    rest = Enum.find_index(steps, & &1.grounded)
    assert rest * 0.02 < 5.0
    assert steps |> Enum.drop(rest) |> Enum.all?(&(&1.grounded and height(&1) == 0.0))
  end

  test "the height of a bounce follows the drop, whatever part of a step the impact comes in" do
    drum = ground(%{top: 0.75})

    for height <- [1.0, 1.7, 3.0, 3.1, 3.2, 3.3, 6.0, 10.0] do
      [first | _] = tops(trace(falling(height), @idle, 150, drum))
      assert_in_delta first, height * 0.5625, 0.05
    end

    # No drop is too bouncy to ever end.
    for height <- [0.5, 0.75, 1.0, 1.25, 1.5] do
      assert List.last(trace(falling(height), @idle, 600, ground(0.9))).grounded
    end
  end

  test "a creature without the ability only lands, and so does everyone on ordinary blocks" do
    for {creature, terrain} <- [
          {falling(5, without: [Bounce]), ground(0.75)},
          {falling(5), ground(%{side: 0.75, bottom: 0.75})},
          {falling(5), ground(0.75, @stone)}
        ] do
      steps = trace(creature, @idle, 100, terrain)
      landed = Enum.find_index(steps, & &1.grounded)
      assert steps |> Enum.drop(landed) |> Enum.all?(& &1.grounded)
    end
  end

  test "a bounce keeps the speed sideways, and is no heavy landing" do
    drum = ground(%{top: 0.75})

    for height <- [3, 9, 20], input <- [@run, %{@run | rolling: true}] do
      flying = moving(falling(height), 14.0)
      steps = trace(flying, input, 200, drum)
      landing = Enum.find_index(steps, & &1.contact.landed)
      bounced = Enum.at(steps, landing)
      assert_in_delta speed(bounced), 14.0, 1.0e-6
      assert %{grounded: false, action: nil, transition: :bounce} = bounced
      assert State.snapshot(bounced).pose == nil
      # Until it stays down, the ground takes nothing.
      up = Enum.take_while(steps, &(not &1.grounded))
      assert length(up) > landing + 20
      assert Enum.all?(up, &(abs(speed(&1) - 14.0) < 1.0e-6))
    end
  end

  test "sneaking cancels a bounce, and then a long fall is a heavy landing again" do
    drum = ground(0.75)
    still = trace(falling(4), %{@idle | sneaking: true}, 100, drum)
    assert tops(still) == []
    assert %{grounded: true, posture: :crouch} = List.last(still)

    steps = trace(moving(falling(9), 9.0), %{@idle | sneaking: true}, 60, drum)
    landed = Enum.find(steps, & &1.grounded)
    assert landed.transition == :landing
    assert speed(landed) < 6.0

    # So a held slide goes on along the floor.
    slide = %{@run | sneaking: true}
    steps = trace(moving(falling(3), 9.0), slide, 60, drum)
    assert Enum.any?(steps, &match?(%{action: %{kind: :slide}, grounded: true}, &1))
    assert tops(steps) == []

    # Sneaking only after the bounce changes nothing about it.
    [bounced | _] = steps = Enum.drop_while(trace(falling(4), @idle, 60, drum), &falls?/1)
    [top | _] = tops(steps)
    [same | _] = tops(trace(bounced, %{@idle | sneaking: true}, 60, drum))
    assert_in_delta same, top, 1.0e-6
  end

  test "a press of jump around the contact makes the bounce stronger, however it is timed" do
    drum = ground(%{top: 0.75})
    plain = top_with(drum, 4, nil)
    # Steps before and after the contact, about a tenth of a second each way.
    boosted = for at <- -4..5, do: top_with(drum, 4, at)
    assert Enum.all?(boosted, &(&1 > plain * 1.8))
    assert Enum.max(boosted) - Enum.min(boosted) < 0.05
    for at <- [-9, -7, 7, 9], do: assert_in_delta(top_with(drum, 4, at), plain, 0.05)

    # A short press is as good as a long one, and a held key is no new press.
    for at <- [-3, 0, 3] do
      assert_in_delta top_with(drum, 4, at, 1), top_with(drum, 4, at, 60), 1.0e-6
    end

    assert_in_delta top_with(drum, 4, -20, 60), plain, 0.05
    # Sneaking cancels that too, and leaves an ordinary jump.
    body = land_with(drum, 4, &%{@idle | sneaking: true, jump: &1 in -3..-1})
    assert_in_delta body |> trace(%{@idle | jump: true}, 60, drum) |> tops() |> hd(), 1.6, 0.05
  end

  test "jumping on every contact settles at one height, from below and from above" do
    for bounciness <- [0.4, 0.75, 0.9] do
      drum = ground(%{top: bounciness})
      heights = for from <- [1.6, 20.0], do: Enum.take(rhythm(falling(from), drum), 12)
      [[first | _] = rising, sinking] = heights
      assert List.last(rising) > first
      assert List.last(rising) < 6.0 and List.last(rising) > 1.7
      assert_in_delta List.last(rising), List.last(sinking), 0.5
      # Never higher than it came down from, once it is up there.
      assert [20.0 | sinking] |> Enum.zip(sinking) |> Enum.all?(fn {a, b} -> b < a + 0.05 end)
    end
  end

  test "a jump from a standstill on a bouncy block is an ordinary one" do
    drum = ground(0.75)
    standing = List.last(trace(falling(0), @idle, 3, drum))
    assert standing.grounded
    [top | _] = tops(trace(standing, %{@idle | jump: true}, 30, drum))
    assert_in_delta top, 1.6, 0.05
  end

  test "a wall throws a creature back and leaves the rest of its speed alone" do
    hall = room(%{side: 0.6}, fn {_, y, z} -> y < 0 or z < -4 end)
    flying = %{falling(3) | velocity: {3.0, 0.0, -14.0}}
    steps = trace(flying, @idle, 40, hall)
    hit = Enum.find_index(steps, &elem(&1.contact.blocked, 2))
    {x, up, back} = Enum.at(steps, hit).velocity
    before = Enum.at(steps, hit - 1)
    assert_in_delta back, 0.6 * -elem(before.velocity, 2), 1.0e-6
    # Only gravity and the usual drag in the air work on the others.
    assert_in_delta up, elem(before.velocity, 1) - 36.0 * 0.02, 1.0e-6
    assert x > 0.0 and x <= 3.0

    # The wall of a trampoline is solid.
    solid = room(%{top: 0.75}, fn {_, y, z} -> y < 0 or z < -4 end)
    hit = Enum.find(trace(flying, @idle, 40, solid), &elem(&1.contact.blocked, 2))
    assert elem(hit.velocity, 2) == 0.0
  end

  test "running into a bouncy wall throws back, walking into it doesn't, and neither goes on" do
    hall = room(0.6, fn {_, y, z} -> y < 0 or z < -4 end)
    walk = %{@idle | forward: 1.0}
    standing = List.last(trace(falling(0), @idle, 2, hall))
    assert Enum.all?(trace(standing, walk, 200, hall), &(elem(&1.velocity, 2) <= 0.0))

    steps = trace(moving(standing, 9.0), @run, 300, hall)
    back = Enum.map(steps, &elem(&1.velocity, 2))
    assert Enum.max(back) > 4.0
    # It leans on the wall soon.
    assert steps |> Enum.drop(100) |> Enum.all?(&elem(&1.contact.blocked, 2))
    assert Enum.all?(steps, & &1.grounded)
  end

  test "a corner throws back on both sides" do
    corner = room(0.6, fn {x, y, z} -> y < 0 or z < -4 or x > 4 end)
    # Just as far from both walls.
    flying = %{falling(3) | velocity: {12.0, 0.0, -12.0}}
    hit = Enum.find(trace(flying, @idle, 40, corner), &elem(&1.contact.blocked, 2))
    assert {x, _, z} = hit.velocity
    assert_in_delta x, -z, 1.0e-6
    assert z > 6.0
  end

  test "a press of jump around the contact pushes off a wall, without any height" do
    hall = room(%{side: 0.6}, fn {_, y, z} -> y < 0 or z < -4 end)
    flying = moving(falling(6), 14.0)
    hit = Enum.find_index(trace(flying, @idle, 60, hall), &elem(&1.contact.blocked, 2))

    [plain | boosted] =
      for at <- [nil, -3, 0, 3] do
        Enum.scan(-hit..10, flying, fn step, body ->
          step(body, %{@idle | jump: at != nil and step in at..(at + 2)//1}, hall)
        end)
        |> List.last()
      end

    for body <- boosted do
      assert speed(body) > speed(plain) + 5.0
      assert_in_delta height(body), height(plain), 1.0e-6
    end
  end

  test "two bouncy walls are no way up" do
    # A shaft of two blocks.
    shaft = room(%{side: 0.9}, fn {_, y, z} -> y < 0 or z not in -1..0 end)

    for every <- [5, 9, 14] do
      {steps, _} =
        Enum.map_reduce(1..400, moving(falling(0), 9.0), fn step, body ->
          # It always steers to the wall it flies to.
          forward = if elem(body.velocity, 2) > 0, do: -1.0, else: 1.0
          input = %{@run | forward: forward, jump: rem(step, every) < 2}
          next = step(body, input, shaft)
          {next, next}
        end)

      assert steps |> Enum.map(&height/1) |> Enum.max() < 1.7
      assert Enum.all?(steps, &(speed(&1) <= 30.0))
    end
  end

  test "a ceiling throws down, and the jump that led there doesn't make it stronger" do
    # A room of two blocks.
    low = room(%{bottom: 0.6}, fn {_, y, _} -> y < -1 or y > 0 end)
    body = %{falling(0) | position: {0.5, -1.0, 0.5}}
    standing = List.last(trace(body, @idle, 20, low))
    steps = trace(standing, %{@idle | jump: true}, 20, low)
    hit = Enum.find_index(steps, &(elem(&1.velocity, 1) < 0))
    # A full jump starts at 10.7, and gravity takes 0.7 of that in the first step.
    assert hit == 0
    assert_in_delta elem(hd(steps).velocity, 1), -0.6 * 10.0, 0.05
    # It is back down much sooner than by falling, and stays there.
    down = Enum.find_index(steps, & &1.grounded)
    assert (down - hit) * 0.02 < 0.12
    assert steps |> Enum.drop(down) |> Enum.all?(& &1.grounded)
  end

  test "a roll into a bouncy wall comes back, and flying doesn't bounce" do
    hall = room(0.6, fn {_, y, z} -> y < 0 or z < -2 end)
    standing = List.last(trace(falling(0), @idle, 2, hall))
    steps = trace(standing, %{@idle | rolling: true}, 30, hall)
    assert Enum.any?(steps, &match?(%{kind: :roll}, &1.action))
    hit = Enum.find_index(steps, &elem(&1.contact.blocked, 2))
    assert elem(Enum.at(steps, hit).velocity, 2) > 4.0
    assert Enum.at(steps, hit + 1).action == nil
    assert height(Enum.at(steps, 29)) == 0.0

    fly = TestCreature.new({0.5, 3.0, 0.5}).abilities |> Enum.map(& &1.settings)
    flying = State.new(%Body{}, [%Fly{} | fly], {0.5, 3.0, 0.5})
    ahead = %{@idle | forward: 1.0, flight_request: 1}
    steps = trace(flying, ahead, 60, hall)
    assert Enum.all?(steps, &(elem(&1.velocity, 2) <= 0.0 and &1.action.kind == :fly))
  end

  test "opening a menu doesn't stop a bounce, and missing terrain does" do
    drum = ground(0.75)
    away = %{@idle | cancel_actions: true}
    assert_in_delta falling(4) |> trace(away, 60, drum) |> tops() |> hd(), 2.25, 0.05
    [bounced | _] = Enum.drop_while(trace(falling(4), @idle, 60, drum), &falls?/1)
    lost = step(bounced, @idle, &Native.sweep_bodies([], &1))
    assert %{unavailable: true, velocity: {+0.0, +0.0, +0.0}} = lost
  end

  test "other settings suit other creatures" do
    drum = ground(0.75)
    steady = %Bounce{least: 20.0}
    assert tops(trace(falling(4, with: [steady]), @idle, 100, drum)) == []
    # One that never boosts, and one that hardly has to time it.
    plain = with_settings(%Bounce{boost: 0.0}, drum, -3)
    assert_in_delta plain, 2.25, 0.05
    assert with_settings(%Bounce{early: 0.3}, drum, -12) > 4.0
    assert with_settings(%Bounce{early: 0.0, late: 0.0}, drum, 1) < 2.3
    low = rhythm(falling(1.6, with: [%Bounce{highest: 15.0}]), drum)
    assert_in_delta low |> Enum.take(12) |> List.last(), 3.1, 0.3
  end

  test "bounces stay within the limits of the body" do
    for {terrain, velocity} <- [
          {ground(0.9), {30.0, -40.0, 0.0}},
          {room(0.9, fn {_, y, z} -> y < -8 or z < -4 end), {0.0, 0.0, -30.0}}
        ],
        jump <- [false, true] do
      body = %{falling(3) | velocity: velocity}
      input = &%{@idle | jump: jump and rem(&1, 4) < 2}

      Enum.reduce(1..60, body, fn at, body ->
        next = step(body, input.(at), terrain)
        {_, up, _} = next.velocity
        assert speed(next) <= 30.0 + 1.0e-9 and up <= 30.0
        next
      end)
    end
  end

  test "the hands reach an edge from the top of a bounce, and no higher than ever from a jump" do
    # A bouncy floor in front of a wall from z = -1 on.
    wall = &room(%{top: 0.75}, fn {_, y, z} -> y < -8 or (z < 0 and y < &1 - 8) end)
    low = %{falling(0) | position: {0.5, -8.0, 0.5}, grounded: true}
    look = %{@idle | jump: true}

    # Full jumps from a stand, next to the wall.
    for height <- 4..6 do
      steps = trace(low, look, 60, wall.(height))
      assert Enum.all?(steps, &(&1.action == nil)), "#{height}"
    end

    # Kicks up the wall reach four blocks, and don't make a bounce longer.
    for height <- 4..6 do
      steps = trace(low, %{look | forward: 1.0}, 60, wall.(height))
      assert Enum.any?(steps, &match?(%{kind: :hang}, &1.action)) == (height == 4), "#{height}"
    end

    # Bounces of up to 5.5 blocks. The hands are 1.9 above the feet.
    for {height, reached} <- [{6, true}, {7, true}, {8, false}], forward <- [0.0, 1.0] do
      {steps, _} =
        Enum.map_reduce(1..170, %{low | position: {0.5, -6.4, 0.5}, grounded: false}, fn _,
                                                                                         body ->
          {_, up, _} = body.velocity
          near = up < 0 and height(body) + up * 0.06 < -8
          next = step(body, %{@idle | jump: near or up > 0, forward: forward}, wall.(height))
          {next, next}
        end)

      assert Enum.any?(steps, &match?(%{kind: :hang}, &1.action)) == reached, "#{height}"
    end
  end

  test "the reach after a bounce counts from the bouncy ground, not from the one before the fall" do
    # From 12 blocks above it the bounce brings the hands up to 8.2, and kicks would add another.
    wall = room(%{top: 0.75}, fn {_, y, z} -> y < -8 or (z < 0 and y < 1) end)
    start = %{falling(0) | position: {0.5, 4.0, 0.5}, grounded: true}
    fallen = List.last(trace(start, @idle, 44, wall))
    assert %{velocity: {_, up, _}, position: {_, y, _}} = fallen
    assert up > 10 and y < 0
    # Too late for a boost.
    rising = List.last(trace(fallen, %{@idle | forward: 1.0}, 10, wall))
    steps = trace(rising, %{@idle | forward: 1.0, jump: true}, 60, wall)
    assert Enum.max(Enum.map(steps, &height/1)) > -2.0
    assert Enum.all?(steps, &(&1.action == nil))
  end

  test "water takes the force out of a bounce, and a swimmer goes on swimming" do
    # A bouncy floor at y = -8, with and without water up to y = 0.
    [dry, wet] =
      for block <- [nil, "test:water"] do
        pool(fn {_, y, _} -> if y < -8, do: "test:bouncy", else: y < 0 && block end)
      end

    [from_dry, from_wet] =
      for pool <- [dry, wet] do
        steps = trace(%{falling(1) | velocity: {0.0, -40.0, 0.0}}, @idle, 120, pool)
        steps |> Enum.map(&elem(&1.velocity, 1)) |> Enum.max()
      end

    assert from_dry > 25.0
    assert from_wet < 5.0

    # Pushed at the floor below the surface. The dive isn't interrupted.
    diving = List.last(trace(falling(-6), @idle, 5, wet))
    assert %{action: %{kind: :swim}} = diving
    steps = trace(%{diving | velocity: {0.0, -30.0, 0.0}}, @idle, 40, wet)
    assert Enum.any?(steps, &(elem(&1.velocity, 1) > 4.0))
    assert %{action: %{kind: :swim}} = List.last(steps)
  end

  # The height that a drop of `height` leads to when jump is pressed `at` steps after the contact.
  defp top_with(terrain, height, at, long \\ 3) do
    terrain
    |> flight(height, &%{@idle | jump: at != nil and &1 in at..(at + long - 1)//1})
    |> tops()
    |> hd()
  end

  defp with_settings(bounce, terrain, at),
    do:
      terrain |> flight(4, &%{@idle | jump: &1 in at..(at + 2)}, with: [bounce]) |> tops() |> hd()

  # The creature in the step of the contact.
  defp land_with(terrain, height, input),
    do: terrain |> flight(height, input) |> hd()

  # Gives inputs by the number of steps since the first contact, and the steps from there on.
  defp flight(terrain, height, input, changes \\ []) do
    contact = &(&1.contact != nil and &1.contact.landed)
    landing = Enum.find_index(trace(falling(height), @idle, 200, terrain), contact)

    steps =
      Enum.scan(-landing..60, falling(height, changes), fn at, body ->
        step(body, input.(at), terrain)
      end)

    Enum.drop(steps, landing)
  end

  # Presses jump at every contact and gives the tops.
  defp rhythm(creature, terrain) do
    {steps, _} =
      Enum.map_reduce(1..680, creature, fn _, body ->
        {_, y, _} = body.position
        {_, up, _} = body.velocity
        near = up < 0 and y + up * 0.06 < 0
        next = step(body, %{@idle | jump: near}, terrain)
        {next, next}
      end)

    tops(steps)
  end

  defp height(%{position: {_, y, _}}), do: y

  # The highest point of each way up.
  defp tops(steps) do
    steps
    |> Enum.chunk_every(3, 1, :discard)
    |> Enum.filter(fn [a, b, c] -> height(b) > height(a) and height(b) >= height(c) end)
    |> Enum.map(fn [_, top, _] -> height(top) end)
  end

  defp falls?(%{velocity: {_, up, _}}), do: up <= 0
  defp speed(%{velocity: {x, _, z}}), do: :math.sqrt(x * x + z * z)
  # Moving forward, toward -z.
  defp moving(creature, speed), do: %{creature | velocity: {0.0, 0.0, -speed}}

  defp falling(height, changes \\ []), do: TestCreature.new({0.5, height / 1, 0.5}, changes)

  defp trace(creature, input, steps, terrain),
    do: Enum.scan(1..steps, creature, fn _, creature -> step(creature, input, terrain) end)

  defp step(creature, input, terrain) do
    {:ok, %{"it" => next}} = Step.advance([{"it", creature, input}], terrain)
    next
  end

  # Bouncy blocks wherever `solid` says so.
  defp room(bounciness, solid) do
    chunks = chunks(&if(solid.(&1), do: @bouncy, else: 0))
    surfaces = surfaces(bounciness)
    &Native.sweep_bodies(chunks, &1, [], surfaces)
  end

  # Terrain with water. `block` names the block in a cell.
  defp pool(block) do
    form = %{geometry: %{primitive: :cube}, material: %{color: {1, 2, 3}, mode: :opaque}}
    solid = Map.put(form, :collision, %{primitive: :cube})
    {:ok, surface} = Providers.Surface.lower(%Surface{bounciness: 0.75}, %{})
    water = %{flow_ms: 200, max_level: 7, thickness: 1.0, buoyancy: 1.0}

    blocks =
      BlockRegistry.expand([
        %{id: "test:bouncy", descriptor: Map.merge(solid, surface)},
        %{
          id: "test:water",
          descriptor: Map.merge(form, %{collision: %{primitive: :none}, liquid: water})
        }
      ])

    ids = blocks |> Enum.map(& &1.id) |> Enum.with_index(1) |> Map.new()
    chunks = chunks(&Map.get(ids, block.(&1), 0))
    tables = BlockRegistry.tables(blocks, ids)
    &Collision.sweep(chunks, &1, tables)
  end

  # Chunks around the origin with the handle that `block` gives for each cell.
  defp chunks(block) do
    for x <- -1..0, y <- -1..0, z <- -1..0 do
      {{x, y, z},
       for by <- 0..15, bz <- 0..15, bx <- 0..15, into: <<>> do
         <<block.({x * 16 + bx, y * 16 + by, z * 16 + bz})::little-16>>
       end}
    end
  end

  # Flat ground of bouncy blocks.
  defp ground(bounciness, block \\ @bouncy) do
    {chunks, surfaces} = {floor_of(block), surfaces(bounciness)}
    &Native.sweep_bodies(chunks, &1, [], surfaces)
  end

  defp floor_of(block) do
    with nil <- Process.get({:floor, block}) do
      chunks =
        for x <- -1..0, y <- -1..1, z <- -4..0 do
          {{x, y, z}, :binary.copy(<<if(y < 0, do: block, else: 0)::little-16>>, 4096)}
        end

      Process.put({:floor, block}, chunks)
      chunks
    end
  end

  # The surfaces of the test blocks, built like those of an installed plugin.
  defp surfaces(bounciness) do
    {:ok, lowered} =
      Providers.Surface.lower(%Surface{bounciness: bounciness}, %{})

    Surfaces.table(
      [%{id: "test:stone", descriptor: %{}}, %{id: "test:bouncy", descriptor: lowered}],
      %{"test:stone" => @stone, "test:bouncy" => @bouncy}
    )
  end
end
