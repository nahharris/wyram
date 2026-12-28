defmodule Wyram.EntityTest do
  use ExUnit.Case, async: true
  alias Wyram.Ability.{Draw, Load, Punch, Roll, Sneak, Vector, Walk}
  alias Wyram.Character.{Body, Hit, Input, Runner, State, Step, Strike, Touch}
  alias Wyram.{Entities, Entity, TestTerrain}
  alias Wyram.Entity.{Projectile, Shot}

  # Remembers every hit.
  defmodule Tally do
    use Wyram.Ability, settings: [], state: []
    @impl true
    def settle(%{hits: hits, state: taken} = turn), do: %{turn | state: taken ++ hits}
  end

  # Shoots at each press.
  defmodule Shooter do
    use Wyram.Ability, settings: [shot: {nil, :any}]
    @impl true
    def check(_), do: :ok
    @impl true
    def update(turn),
      do: if(turn.input.punching, do: Turn.shoot(turn, turn.settings.shot), else: turn)
  end

  @box %{center: [0.0, 0.0, 0.0], size: [0.1, 0.5, 0.1], color: [200, 200, 200]}
  @arrow %Projectile{id: "test:arrow", boxes: [@box]}
  @straight %{@arrow | gravity: 0.0, drag: 0.0}
  @shot %Shot{speed: 30.0, harm: 0.3, push: 3.0, projectile: @straight}
  @press %{Input.idle() | punching: true}
  @draw %{Input.idle() | kicking: true}

  defp ground, do: TestTerrain.solid(fn {_, y, _} -> y < 0 end)
  defp air, do: TestTerrain.solid(fn _ -> false end)

  defp body(position, abilities \\ []),
    do: %{State.new(%Body{}, abilities ++ [%Tally{}], position) | grounded: true, pitch: 0.0}

  defp archer(shot \\ @shot, position \\ {0.5, 0.0, 0.5}),
    do: body(position, [%Shooter{shot: shot}])

  # A world of creatures and entities, stepped as the owner of both does it.
  defp world(bodies), do: {Entities.new(1), bodies}

  defp step({entities, bodies}, terrain, inputs \\ %{}) do
    entries = for {id, body} <- bodies, do: {id, body, Map.get(inputs, id, Input.idle())}
    {:ok, next} = Step.advance(entries, terrain)
    {entities, next} = Entities.advance(entities, bodies, next, terrain)
    Entities.launch(entities, next)
  end

  defp steps(world, terrain, count),
    do: Enum.reduce(1..count//1, world, fn _, world -> step(world, terrain) end)

  defp all({entities, _}), do: entities.all |> Map.values() |> Enum.sort_by(& &1.id)
  defp one(world), do: world |> all() |> hd()
  defp taken({_, bodies}, id), do: Enum.find(bodies[id].abilities, &(&1.ability == Tally)).state

  # An entity in the air, without anybody who shot it.
  defp thrown(position, velocity, kind \\ @arrow, shot \\ nil) do
    entity = %Entity{
      id: 1,
      kind: kind,
      position: position,
      velocity: velocity,
      way: {0.0, 0.0, -1.0},
      until: 1_000_000,
      shot: shot && %{by: "nobody", left: true, speed: shot, harm: 0.3, push: 3.0, lift: 0.0}
    }

    %{Entities.new(1) | all: %{1 => entity}, next: 2}
  end

  test "a shot leaves once from the eyes, along the look, and hits once" do
    you = body({0.5, 0.0, -8.0})
    world = step(world(%{me: archer(), you: you}), ground(), %{me: @press})
    assert %{position: {0.5, 1.62, 0.5}, velocity: {x, y, -30.0}} = one(world)
    assert abs(x) < 1.0e-9 and abs(y) < 1.0e-9

    world = steps(world, ground(), 40)
    assert [_] = all(world)

    assert [%Hit{part: :head, kind: :pierce, speed: 1.0, harm: harm, push: push}] =
             taken(world, :you)

    assert_in_delta harm, 0.6, 1.0e-9
    assert_in_delta elem(push, 2), -3.0, 1.0e-9
    assert taken(world, :me) == []
    assert %{hold: {:creature, :you, _, _}, shot: nil} = one(world)
  end

  test "only the speed along the aim counts" do
    look = {0.0, 0.0, -1.0}
    assert Shot.velocity(@shot, look, {9.0, 4.0, 0.0}) == {0.0, 0.0, -30.0}
    assert Shot.velocity(@shot, look, {9.0, 4.0, -10.0}) == {0.0, 0.0, -40.0}
    assert Shot.velocity(@shot, look, {0.0, 0.0, 10.0}) == {0.0, 0.0, -20.0}
    assert Shot.velocity(@shot, look, {0.0, 0.0, 60.0}) == {0.0, 0.0, -15.0}
  end

  test "whoever shoots is only hit after the shot left their body" do
    up = %{@press | pitch: 1.5}
    kind = %{@arrow | drag: 0.0}
    me = archer(%{@shot | speed: 12.0, projectile: kind})
    world = step(world(%{me: me}), ground(), %{me: up})
    {entities, bodies} = steps(world, ground(), 5)
    assert taken({entities, bodies}, :me) == []

    # It comes down again on the same spot.
    world = {update_in(entities.all[1].velocity, fn {_, y, _} -> {0.0, y, 0.0} end), bodies}
    world = {put_in(elem(world, 0).all[1].position, {0.5, 3.0, 0.5}), bodies}
    assert [%Hit{part: :head}] = world |> steps(ground(), 120) |> taken(:me)
  end

  test "it stops at the first thing on its way" do
    wall = TestTerrain.solid(fn {_, y, z} -> y < 0 or z == -5 end)

    bodies = %{
      me: archer(),
      near: body({0.5, 0.0, -2.0}),
      far: body({0.5, 0.0, -3.5}),
      behind: body({0.5, 0.0, -7.0})
    }

    world = bodies |> world() |> step(wall, %{me: @press}) |> steps(wall, 40)
    assert [_] = taken(world, :near)
    assert taken(world, :far) == []
    assert taken(world, :behind) == []

    world =
      Map.drop(bodies, [:near, :far]) |> world() |> step(wall, %{me: @press}) |> steps(wall, 40)

    assert taken(world, :behind) == []
    assert %{hold: {:block, {_, _, into}}, position: {_, _, z}} = one(world)
    assert into < 0 and and_in(z, -4.0, 0.01)
  end

  defp and_in(value, at, by), do: abs(value - at) <= by

  test "no wall is passed at any speed and angle" do
    :rand.seed(:exsss, {1, 2, 3})
    inside = fn {x, y, z} -> abs(x) < 6 and abs(y) < 6 and abs(z) < 6 end
    # A room with thin walls.
    room =
      TestTerrain.solid(fn {x, y, z} -> Enum.any?([x, y, z], &(&1 in [-7, 6])) end)

    for _ <- 1..150 do
      by =
        Vector.scale(
          Vector.look(:rand.uniform() * 6.28, (:rand.uniform() - 0.5) * 3),
          5 + :rand.uniform() * 190
        )

      kind = %{
        @arrow
        | bounce: :rand.uniform() * 0.9,
          sticks_from: Enum.random([0.0, 6.0, 200.0])
      }

      start = {thrown({:rand.uniform() * 8 - 4, 0.5, 0.5}, by, kind, 30.0), %{}}

      Enum.reduce(1..60, start, fn _, world ->
        world = step(world, room)
        assert %{position: {x, y, z}} = one(world)
        assert inside.({x * 0.999, y * 0.999, z * 0.999}), inspect({by, {x, y, z}})
        world
      end)
    end
  end

  # The same question answered by looking at a thousand moments of the step.
  defp slowly(from, by, moved, at, size) do
    Enum.find_value(0..2000, fn n ->
      t = n / 2000

      {x, y, z} =
        Vector.sub(Vector.add(from, Vector.scale(by, t)), Vector.add(at, Vector.scale(moved, t)))

      if abs(x) <= size and abs(z) <= size and y >= 0 and y <= 1.8, do: t
    end)
  end

  test "a body and a projectile never pass through each other, however fast both are" do
    :rand.seed(:exsss, {4, 5, 6})
    any = fn size -> (:rand.uniform() - 0.5) * 2 * size end

    met =
      for _ <- 1..400 do
        at = {any.(1.0), any.(1.5), any.(1.0)}
        moved = {any.(0.8), any.(0.8), any.(0.8)}
        from = {any.(2.0), any.(3.0), any.(2.0)}
        aim = {any.(1.0), 1.0 + any.(1.5), any.(1.0)}
        by = Vector.scale(Vector.sub(aim, from), 0.3 + :rand.uniform() * 2)
        size = 0.28 + 0.05
        relative = Vector.sub(from, at)
        way = Vector.sub(by, moved)
        found = Entity.meet(relative, way, {-size, 0.0, -size}, {size, 1.8, size}, 1.0)
        slow = slowly(from, by, moved, at, size)

        # The slow way can miss a corner that is touched for less than a moment.
        if slow, do: assert_in_delta(found, slow, 0.001)

        if found && !slow do
          again = Vector.add(relative, Vector.scale(way, found))

          assert Entity.meet(
                   again,
                   {0.0, 0.0, 0.0},
                   {-size - 1.0e-9, -1.0e-9, -size - 1.0e-9},
                   {size + 1.0e-9, 1.8 + 1.0e-9, size + 1.0e-9},
                   1.0
                 )
        end

        slow != nil
      end

    assert Enum.count(met, & &1) > 30
    # Straight through somebody who runs towards it, in one step.
    you = %{body({0.5, 0.0, -2.0}) | velocity: {0.0, 0.0, 20.0}}
    entities = thrown({0.5, 1.0, 0.5}, {0.0, 0.0, -180.0}, @straight, 100.0)
    before = %{you: %{you | position: {0.5, 0.0, -2.4}}}
    {entities, bodies} = Entities.advance(entities, before, %{you: you}, air())
    assert [%Hit{speed: 2.0}] = bodies.you.combat.hits
    assert %{hold: {:creature, :you, _, _}} = entities.all[1]
  end

  test "harm follows the speed at which they close" do
    assert Projectile.force(30.0, 30.0) == 1.0
    assert Projectile.force(15.0, 30.0) == 0.5
    assert Projectile.force(-3.0, 30.0) == 0.0
    assert Projectile.force(60.0, 30.0) == 2.0
    assert Projectile.force(47.5, 30.0) == Strike.gain(17.5)

    forces = for closing <- 0..200, do: Projectile.force(closing, 30.0)
    assert forces == Enum.sort(forces) and Enum.max(forces) == 2.0
  end

  test "one chance decides whether it survives" do
    refute Projectile.survives?(0.0, 0.0)
    assert Projectile.survives?(0.999999, 1.0)

    wall = TestTerrain.solid(fn {_, _, z} -> z == -3 end)

    broken = fn kind, bodies ->
      Enum.count(1..200, fn seed ->
        entities = %{thrown({0.5, 1.0, 0.5}, {0.0, 0.0, -30.0}, kind, 30.0) | seed: seed}
        world = steps({entities, bodies}, wall, 12)
        entity = one(world)
        # It snaps when it meets something, and never later.
        assert one(steps(world, wall, 30)).broken == entity.broken
        assert entity.shot == nil
        entity.broken
      end)
    end

    you = %{you: %{body({0.5, 0.0, -1.0}) | respawn: nil}}
    assert broken.(%{@straight | survives_miss: 1.0, survives_hit: 0.0}, %{}) == 0
    assert broken.(%{@straight | survives_miss: 0.0, survives_hit: 1.0}, %{}) == 200
    assert broken.(%{@straight | survives_miss: 0.75}, %{}) in 30..70
    assert broken.(%{@straight | survives_miss: 0.0, survives_hit: 1.0}, you) == 0
    assert broken.(%{@straight | survives_miss: 1.0, survives_hit: 0.0}, you) == 200

    entities = thrown({0.5, 1.0, 0.5}, {0.0, 0.0, -30.0}, %{@arrow | survives_miss: 0.0}, 30.0)
    assert [] = {entities, %{}} |> steps(ground(), 200) |> all()
  end

  test "it sticks when it meets a block hard enough, and falls when that block is gone" do
    wall = TestTerrain.solid(fn {_, y, z} -> y < 0 or z == -5 end)
    stuck = steps({thrown({0.5, 3.0, 0.5}, {0.0, 0.0, -30.0}, @arrow, 30.0), %{}}, wall, 30)
    assert %{hold: {:block, _}, position: at} = one(stuck)
    assert one(steps(stuck, wall, 100)).position == at

    assert %{hold: {:block, {_, down, _}}, position: {_, y, _}} = one(steps(stuck, ground(), 200))
    assert down < 0 and and_in(y, 0.0, 0.01)

    # Along a wall it bounces off, however fast it is.
    flat = steps({thrown({0.5, 3.0, -3.5}, {40.0, 0.0, -3.0}, @arrow, 40.0), %{}}, wall, 10)
    assert %{hold: :loose, shot: nil, velocity: {x, _, z}} = one(flat)
    assert x > 25 and z > 0
  end

  test "bouncing and sliding never make it faster" do
    :rand.seed(:exsss, {7, 8, 9})

    for _ <- 1..2000 do
      velocity =
        Vector.scale(
          Vector.look(:rand.uniform() * 6.28, (:rand.uniform() - 0.5) * 3),
          :rand.uniform() * 100
        )

      touch = %Touch{
        side: Enum.random([:top, :bottom, :north, :south, :east, :west]),
        slipperiness: :rand.uniform(),
        bounciness: :rand.uniform() * 0.9
      }

      after_it = Entity.bounce(velocity, %{@arrow | bounce: :rand.uniform() * 0.9}, touch)
      assert Vector.size(after_it) <= Vector.size(velocity) + 1.0e-9
      assert Vector.dot(after_it, Entity.out(touch.side)) >= -1.0e-9
    end

    stone = %Touch{side: :top}
    ice = %Touch{side: :top, slipperiness: 0.95}

    slid = fn touch ->
      Enum.reduce_while(1..2000, {{8.0, 0.0, 0.0}, 0.0}, fn _, {velocity, far} ->
        velocity = velocity |> Entity.fall(@arrow, nil, 0.02) |> Entity.bounce(@arrow, touch)

        if Vector.size(velocity) < 0.2,
          do: {:halt, {velocity, far}},
          else: {:cont, {velocity, far + elem(velocity, 0) * 0.02}}
      end)
      |> elem(1)
    end

    assert slid.(stone) > 0.5
    assert slid.(ice) > 4 * slid.(stone)
  end

  test "it comes to rest on the ground and lies there" do
    world = steps({thrown({0.5, 2.0, 0.5}, {4.0, 0.0, -2.0}), %{}}, ground(), 150)
    assert %{hold: {:block, _}, velocity: {+0.0, +0.0, +0.0}, way: {_, +0.0, _}} = one(world)
    # At rest it changes nothing that a client has to know.
    assert elem(steps(world, ground(), 50), 0).revision == elem(world, 0).revision
  end

  test "water stops it soon" do
    sea = TestTerrain.build(fn {_, y, _} -> if(y < -20, do: :stone, else: :water) end)
    dry = steps({thrown({0.5, 0.0, 10.5}, {0.0, 0.0, -30.0}, @straight), %{}}, air(), 40)
    wet = steps({thrown({0.5, 0.0, 10.5}, {0.0, 0.0, -30.0}, @straight), %{}}, sea, 40)
    assert elem(one(dry).position, 2) < -10
    assert elem(one(wet).position, 2) > 2
    assert Vector.size(one(wet).velocity) < 3
  end

  test "what is stuck in a creature goes where it goes and falls off in the end" do
    you = body({0.5, 0.0, -2.0})

    world =
      steps(
        {update_in(
           thrown({0.5, 1.0, 0.5}, {0.0, 0.0, -30.0}, %{@arrow | drag: 0.0}, 30.0).all[1].shot,
           &%{&1 | push: 0.0}
         ), %{you: you}},
        ground(),
        10
      )

    assert %{hold: {:creature, :you, {_, y, z}, {_, _, way}}} = one(world)
    # In front of a body that looks the same way it hit from behind.
    assert and_in(y, 0.95, 0.05) and and_in(z, 0.33, 0.05) and way < -0.99

    # It turned around since, so the arrow comes out on the other side.
    {entities, bodies} = world
    turned = {entities, put_in(bodies.you.yaw, :math.pi())}
    look = %{you: %{Input.idle() | yaw: :math.pi()}}
    later = Enum.reduce(1..560, turned, fn _, world -> step(world, ground(), look) end)
    assert %{hold: {:block, _}, position: {_, _, z}} = one(later)
    assert z < -2.2

    away = fn change ->
      next = change.(bodies.you)
      {entities, bodies} = Entities.advance(entities, bodies, %{you: next}, ground())
      one({entities, bodies})
    end

    assert %{hold: :loose, position: {_, _, z}} = away.(&%{&1 | respawn: 5})
    assert and_in(z, -1.67, 0.1)
    assert %{hold: :loose} = away.(&%{&1 | epoch: &1.epoch + 1})
    assert %{hold: :loose, position: {x, _, _}} = away.(&%{&1 | position: {30.5, 0.0, 0.5}})
    assert and_in(x, 0.5, 0.1)
    assert {%{all: none}, _} = Entities.advance(entities, bodies, %{}, ground())
    assert none == %{}
  end

  test "there are never too many, and none stays longer than five minutes" do
    crowd = %{me: archer()}

    world =
      Enum.reduce(1..300, world(crowd), fn _, world -> step(world, ground(), %{me: @press}) end)

    assert length(all(world)) == Entities.most()
    assert one(world).id == 300 - Entities.most() + 1

    lying = steps({%{thrown({0.5, 0.2, 0.5}, {0.0, 0.0, 0.0}) | now: 0}, %{}}, ground(), 20)
    until = 15_000
    lying = {put_in(elem(lying, 0).all[1].until, until), %{}}
    assert [_] = all(steps({%{elem(lying, 0) | now: until - 2}, %{}}, ground(), 1))
    assert [] = all(steps({%{elem(lying, 0) | now: until - 2}, %{}}, ground(), 2))
  end

  test "nothing moves where terrain is missing" do
    world = {thrown({0.5, 2.0, 0.5}, {4.0, 0.0, -2.0}, @arrow, 30.0), %{}}
    assert one(steps(world, &TestTerrain.missing/1, 20)).position == {0.5, 2.0, 0.5}
    assert one(steps(world, fn _ -> {:error, :gone} end, 20)).position == {0.5, 2.0, 0.5}
  end

  describe "drawing" do
    defp drawer(settings \\ []),
      do: body({0.5, 0.0, 0.5}, [struct!(%Draw{speed: 40.0, seconds: 0.4}, settings)])

    defp armed(body, projectile) do
      weapon = %Wyram.Character.Weapon{id: "test:bow", projectile: projectile}
      put_in(body.combat.weapon, weapon)
    end

    # Holds the button for some steps and lets go.
    defp drawn(world, count) do
      held = Enum.reduce(1..count//1, world, fn _, world -> step(world, air(), %{me: @draw}) end)
      step(held, air())
    end

    test "a longer draw never gives a worse shot" do
      shots =
        for count <- 1..40 do
          world = drawn(world(%{me: armed(drawer(), @straight)}), count)
          assert [%{shot: shot, velocity: velocity}] = all(world)
          assert_in_delta Vector.size(velocity), shot.speed, 1.0e-9
          {shot.speed, shot.harm}
        end

      assert shots == Enum.sort(shots)
      assert hd(shots) == {10.0, 0.1}
      assert {speed, harm} = List.last(shots)
      assert_in_delta speed, 40.0, 1.0e-9
      assert_in_delta harm, 0.3, 1.0e-9
      assert {:error, _} = Wyram.Ability.validate(%Draw{least_speed: 50.0, speed: 40.0})
    end

    test "a press during the cooldown waits for its end" do
      world = drawn(world(%{me: armed(drawer(cooldown: 0.5), @straight)}), 5)
      held = Enum.reduce(1..23, world, fn _, world -> step(world, air(), %{me: @draw}) end)
      assert {_, %{me: %{abilities: [%{shown: nil} | _]}}} = held
      held = Enum.reduce(1..10, held, fn _, world -> step(world, air(), %{me: @draw}) end)
      assert {_, %{me: %{abilities: [%{shown: {:draw, %{part: part}}} | _]}}} = held
      assert part > 0.1 and part < 0.6
      assert length(all(step(held, air()))) == 2
    end

    test "a throw leaves once, when the arm has come forward, whatever happens meanwhile" do
      # The keys right after the button came up.
      menu = %{Input.idle() | cancel_actions: true}
      roll = %{Input.idle() | rolling: true}

      for keys <- [%{}, %{me: menu}, %{me: roll}, %{me: @draw}] do
        thrower = drawer(thrown: true, swing: 0.06, cooldown: 0.5)
        world = drawn(world(%{me: armed(thrower, @straight)}), 25)
        assert all(world) == []
        world = Enum.reduce(1..2, world, fn _, world -> step(world, air(), keys) end)
        assert all(world) == []
        world = step(world, air(), keys)
        assert [%{shot: %{harm: harm}}] = all(world)
        assert_in_delta harm, 0.3, 1.0e-9
        world = Enum.reduce(1..5, world, fn _, world -> step(world, air()) end)
        assert length(all(world)) == 1
      end

      assert {:error, _} = Wyram.Ability.validate(%Draw{swing: 0.5, cooldown: 0.5})
    end

    test "a menu drops the draw, and a roll begins it anew" do
      world =
        Enum.reduce(1..10, world(%{me: armed(drawer(), @straight)}), fn _, world ->
          step(world, air(), %{me: @draw})
        end)

      menu = step(world, air(), %{me: %{Input.idle() | cancel_actions: true}})
      assert all(steps(menu, air(), 10)) == []

      me = body({0.5, 0.0, 0.5}, [%Draw{seconds: 0.4}, %Roll{}]) |> armed(@straight)
      forward = %{@draw | forward: 1.0}

      world =
        Enum.reduce(1..10, world(%{me: me}), fn _, world ->
          step(world, ground(), %{me: forward})
        end)

      press = %{me: %{forward | rolling: true}}
      # The draw comes before the roll, so it sees it one step later.
      rolling = world |> step(ground(), press) |> step(ground(), press)

      assert {_,
              %{
                me: %{
                  action: %{kind: :roll},
                  abilities: [%{state: %{drawn: nil, waits: true}} | _]
                }
              }} = rolling

      after_it =
        Enum.reduce(1..25, rolling, fn _, world -> step(world, ground(), %{me: forward}) end)

      assert {_, %{me: %{action: nil, abilities: [%{state: %{drawn: drawn}} | _]}}} = after_it
      assert drawn > 0.0 and drawn < 0.3
    end

    test "no order of keys shoots faster than the cooldown, and a blow with the bow never shoots" do
      :rand.seed(:exsss, {3, 4, 0})
      floor = ground()
      # The blow comes from the left button, beside the draw on the right one.
      abilities = [%Punch{hand: :main}, %Draw{speed: 40.0, seconds: 0.4, cooldown: 0.5}]
      fighter = body({0.5, 0.0, 0.5}, abilities)

      counts =
        for _ <- 1..60 do
          start = {world(%{me: armed(fighter, @straight)}), {false, false}, []}

          {_, _, shots} =
            Enum.reduce(1..200, start, fn at, {world, keys, shots} ->
              {left, right} =
                keys =
                if :rand.uniform(6) == 1,
                  do: {:rand.uniform(2) == 1, :rand.uniform(2) == 1},
                  else: keys

              menu = :rand.uniform(80) == 1
              input = %{Input.idle() | punching: left, kicking: right, cancel_actions: menu}

              # Each step starts without the earlier arrows, so whatever is there afterwards is new.
              {%{all: now}, bodies} = step(world, floor, %{me: input})
              new = for {_, %{shot: shot}} <- now, do: {at, shot}
              {{Entities.new(1), bodies}, keys, new ++ shots}
            end)

          for {_, shot} <- shots, do: assert(shot.speed >= 10.0 and shot.speed <= 40.0)
          times = shots |> Enum.map(&elem(&1, 0)) |> Enum.reverse()
          for [a, b] <- Enum.chunk_every(times, 2, 1, :discard), do: assert(b - a >= 25)
          length(shots)
        end

      assert Enum.sum(counts) > 60
    end

    test "without a projectile nothing is shot" do
      assert all(drawn(world(%{me: drawer()}), 5)) == []
    end
  end

  describe "loading" do
    defp loader(weapon \\ @straight),
      do: armed(body({0.5, 0.0, 0.5}, [%Load{seconds: 0.4, recover: 0.1, speed: 60.0}]), weapon)

    # Steps with these keys, and the shots of each step.
    defp shots(world, input, count, terrain \\ ground()) do
      Enum.map_reduce(1..count//1, world, fn _, world ->
        {%{all: now}, bodies} = step(world, terrain, %{me: input})
        {map_size(now), {Entities.new(1), bodies}}
      end)
    end

    defp shown({_, %{me: me}}), do: Enum.find(State.snapshot(me).shown, &(&1.kind == :draw))

    test "each load gives one shot, at once" do
      {[0, 0, 0], world} = shots(world(%{me: loader()}), @press, 3)
      {_, world} = shots(world, Input.idle(), 1)
      assert shown(world) == nil
      {none, world} = shots(world, @draw, 20)
      assert Enum.sum(none) == 0
      assert %{data: %{part: 1.0, pulls: false}} = shown(world)
      {still, world} = shots(world, Input.idle(), 100)
      assert Enum.sum(still) == 0
      assert %{data: %{part: 1.0}} = shown(world)
      assert {[1, 0, 0], world} = shots(world, @press, 3)
      assert shown(world) == nil
      {_, world} = shots(world, Input.idle(), 1)
      assert {[0, 0], _} = shots(world, @press, 2)
    end

    test "a click gives a shot or a blow, never both" do
      :rand.seed(:exsss, {8, 2, 6})
      floor = ground()
      load = %Load{seconds: 0.4, recover: 0.1, blow: %Punch{hand: :main, harm: 0.15}}
      assert {:error, _} = Wyram.Ability.validate(%{load | blow: %Punch{harm: -1}})
      assert {:error, _} = Wyram.Ability.validate(%{load | blow: %Draw{}})
      fighter = armed(body({0.5, 0.0, 0.5}, [%Roll{}, load]), @straight)

      totals =
        for _ <- 1..40 do
          idle = %{left: false, right: false, clicks: 0, shots: 0, blows: 0, since: 0.0}

          {_, seen} =
            Enum.reduce(1..300, {world(%{me: fighter}), idle}, fn _, {world, seen} ->
              # As `Input.press/2` has it: with the controls off no key is down, and it has to be pressed again.
              off = :rand.uniform(80) == 1
              switch = :rand.uniform(10) == 1
              left = not off and if(switch, do: :rand.uniform(2) == 1, else: seen.left)
              right = not off and if(switch, do: :rand.uniform(3) > 1, else: seen.right)

              input = %{
                Input.idle()
                | punching: left,
                  kicking: right,
                  rolling: :rand.uniform(60) == 1,
                  cancel_actions: off
              }

              {[new], {_, %{me: me}} = world} = shots(world, input, 1, floor)
              %{blow: blow} = Enum.find(me.abilities, &(&1.ability == Load)).state
              # The time since the last blow begins anew with each one.
              blows = if blow != nil and blow.since == 0.0 and seen.since != 0.0, do: 1, else: 0
              assert new + blows <= 1
              clicks = seen.clicks + if(left and not seen.left, do: 1, else: 0)
              seen = %{seen | left: left, right: right, clicks: clicks}
              seen = %{seen | shots: seen.shots + new, blows: seen.blows + blows}
              seen = %{seen | since: (blow && blow.since) || 0.0}
              assert seen.shots + seen.blows <= seen.clicks
              {world, seen}
            end)

          seen
        end

      assert Enum.sum_by(totals, & &1.shots) > 40
      assert Enum.sum_by(totals, & &1.blows) > 40
    end

    test "loading that is let go too early loads nothing" do
      {_, world} = shots(world(%{me: loader()}), @draw, 19)
      assert %{data: %{part: part, pulls: true}} = shown(world)
      assert part > 0.9 and part < 1.0
      {_, world} = shots(world, Input.idle(), 1)
      assert shown(world) == nil
      {_, world} = shots(world, @draw, 19)
      assert {[0, 0], _} = shots(world, @press, 2)
    end

    test "it stays loaded through every movement and a menu, and a click in a roll comes at its end" do
      rolls = %Roll{}
      body = body({0.5, 0.0, 0.5}, [rolls, %Load{seconds: 0.4}])
      {_, world} = shots(world(%{me: armed(body, @straight)}), @draw, 20)

      for input <- [
            %{Input.idle() | forward: 1.0, running: true},
            %{Input.idle() | jump: true},
            %{Input.idle() | cancel_actions: true}
          ],
          terrain <- [ground(), air()] do
        {none, moved} = shots(world, input, 60, terrain)
        assert Enum.sum(none) == 0
        assert %{data: %{part: 1.0}} = shown(moved)
      end

      roll = %{Input.idle() | forward: 1.0, rolling: true}
      {_, rolling} = shots(world, roll, 3)
      assert %{action: %{kind: :roll}} = elem(rolling, 1).me
      {taken, _} = shots(rolling, %{roll | punching: true}, 60)
      assert Enum.sum(taken) == 1
      assert hd(taken) == 0
    end

    test "no order of keys gives a shot without a whole load" do
      :rand.seed(:exsss, {5, 1, 2})
      floor = ground()

      counts =
        for _ <- 1..60 do
          {_, _, loads, shots} =
            Enum.reduce(1..300, {world(%{me: loader()}), {false, false}, 0, 0}, fn
              _, {world, keys, held, shots} ->
                {left, right} =
                  keys =
                  if :rand.uniform(12) == 1,
                    do: {:rand.uniform(2) == 1, :rand.uniform(3) > 1},
                    else: keys

                menu = :rand.uniform(80) == 1
                input = %{Input.idle() | punching: left, kicking: right, cancel_actions: menu}
                {[new], world} = shots(world, input, 1, floor)
                # A shot needs 20 steps with the key since the last one.
                if new == 1, do: assert(held >= 20)

                {world, keys, if(new == 1, do: 0, else: held + if(right, do: 1, else: 0)),
                 shots + new}
            end)

          assert loads >= 0
          shots
        end

      assert Enum.sum(counts) > 60
    end
  end

  describe "aiming" do
    @run %{Input.idle() | forward: 1.0, running: true}

    # Somebody who already runs, with room ahead.
    defp runner(ability) do
      body = armed(body({0.5, 0.0, 14.5}, [ability, %Sneak{}, %Walk{}]), @straight)
      %{body | velocity: {0.0, 0.0, -9.0}}
    end

    # The speed over the ground after each of these steps.
    defp speeds(world, input, count, terrain \\ ground()) do
      Enum.map_reduce(1..count//1, world, fn _, world ->
        {_, bodies} = step(world, terrain, %{me: input})
        {x, _, z} = bodies.me.velocity
        {:math.sqrt(x * x + z * z), {Entities.new(1), bodies}}
      end)
    end

    test "whoever draws or loads soon walks as slowly as sneaking, and runs again afterwards" do
      for ability <- [%Draw{seconds: 0.4}, %Load{seconds: 0.4}] do
        {before, _} = speeds(world(%{me: runner(ability)}), @run, 10)
        assert Enum.all?(before, &(abs(&1 - 9.0) < 1.0e-6))

        {slower, world} = speeds(world(%{me: runner(ability)}), %{@run | kicking: true}, 40)
        assert slower == Enum.sort(slower, :desc)
        assert Enum.all?(Enum.drop(slower, 15), &(abs(&1 - 2.0) < 1.0e-6))

        # A draw is over now, and a load stays until the shot.
        {after_it, world} = speeds(world, @run, 20)
        if match?(%Load{}, ability), do: assert(Enum.max(after_it) < 2.0 + 1.0e-6)
        {_, world} = speeds(world, %{@run | punching: true}, 1)
        {again, _} = speeds(world, @run, 45)
        assert List.last(again) > 7.0
      end
    end

    test "it makes nobody faster, and in the air nobody slower" do
      hold = %{@run | kicking: true}

      for ability <- [%Draw{pace: 7.0}, %Load{pace: 7.0}] do
        slow = %{runner(ability) | velocity: {0.0, 0.0, 0.0}}
        {crept, _} = speeds(world(%{me: slow}), %{hold | sneaking: true}, 40)
        assert Enum.max(crept) < 2.0 + 1.0e-6
      end

      for ability <- [%Draw{}, %Load{}] do
        {flown, _} = speeds(world(%{me: %{runner(ability) | grounded: false}}), hold, 20, air())
        assert Enum.all?(flown, &(abs(&1 - 9.0) < 1.0e-6))
      end
    end

    test "a loaded weapon points ahead until the shot" do
      {_, world} = shots(world(%{me: loader()}), @draw, 21)
      pose = fn {_, %{me: me}} -> with {name, _, _, _} <- Runner.pose(me), do: name end
      {_, idle} = shots(world, Input.idle(), 1)
      assert :aim = pose.(idle)
      {_, high} = shots(world, Input.idle(), 1, air())
      {_, high} = shots(high, Input.idle(), 1, air())
      assert :aim_air = pose.(high)
      {[1], shot} = shots(idle, @press, 1)
      assert :release = pose.(shot)
      {_, later} = shots(shot, Input.idle(), 60)
      assert pose.(later) == nil
    end
  end

  test "a wrong projectile says what is wrong" do
    assert Projectile.validate(@arrow) == :ok
    assert {:error, "survives_hit" <> _} = Projectile.validate(%{@arrow | survives_hit: 1.5})
    assert {:error, "bounce" <> _} = Projectile.validate(%{@arrow | bounce: 1.0})
    assert {:error, "the kind" <> _} = Projectile.validate(%{@arrow | kind: :fire})
    assert {:error, "a projectile needs" <> _} = Projectile.validate(%{@arrow | boxes: []})
  end
end
