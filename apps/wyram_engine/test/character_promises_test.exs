defmodule Wyram.Engine.CharacterPromisesTest do
  # What holds for the player whatever it does. `verification/lean` proves these promises of single
  # functions and of steps that follow each other. Here creatures play at random with all abilities at
  # once, over real terrain, so this also covers how the functions are put together.
  use ExUnit.Case, async: true

  alias Wyram.Ability.{
    Bounce,
    Crawl,
    Fly,
    Hang,
    Hook,
    Jump,
    Land,
    Roll,
    Scramble,
    Slide,
    Sneak,
    Swim,
    Walk,
    WallSlide
  }

  alias Wyram.Capability.Surface
  alias Wyram.Character.{Body, Input, State, Step}
  alias Wyram.Engine.{Native, Surfaces}
  alias Wyram.Plugin.Providers

  # The body of Wyram's dwarves and the player's abilities, in the player's order.
  @dwarf %Body{
    radius: 0.375,
    postures: %{stand: {1.375, 1.125}, crouch: {1.25, 0.875}, prone: {0.875, 0.5}}
  }
  @player [
    %Fly{},
    %Bounce{},
    %Hook{},
    %Roll{},
    %WallSlide{},
    %Hang{},
    %Scramble{},
    %Swim{},
    %Jump{},
    %Land{},
    %Crawl{},
    %Sneak{},
    %Walk{run_speed: 10.0, run_acceleration: 10.5},
    %Slide{}
  ]
  @reach 4

  @stone 1
  @bouncy 2

  test "nobody gets more than the reach above the ground, and no ability passes the body's limits" do
    terrain = hills(@stone)
    climbers = without([Fly, Bounce, Hook])

    kinds =
      for lane <- play(climbers, terrain, 40, 600), reduce: MapSet.new() do
        kinds ->
          for {before, next} <- lane, reduce: {elem(hd(lane), 0).position |> elem(1), kinds} do
            {ground, kinds} ->
              assert_within(next)
              feet = elem(next.position, 1)
              # The feet can pass the edge by a little on their way over it, but not by a block.
              check(feet < ground + @reach + 1, {ground, before, next})
              if next.grounded, do: assert(feet <= ground + @reach + 1.0e-6)
              {if(next.grounded, do: feet, else: ground), MapSet.put(kinds, kind(next))}
          end
          |> elem(1)
      end

    # The play has to come to all of them.
    assert MapSet.subset?(MapSet.new([nil, :hang, :scramble, :roll]), kinds)
  end

  test "the limits hold with flying, bouncing and the hook too" do
    kinds =
      for lane <- play(@player, hills(@bouncy), 40, 600), {_, next} <- lane, uniq: true do
        assert_within(next)
        kind(next)
      end

    for kind <- [:fly, :hang, :scramble], do: assert(kind in kinds)
  end

  test "bounces that nobody boosts get lower and end, whatever the drop and the ground" do
    :rand.seed(:exsss, {1, 2, 3})

    for _ <- 1..30 do
      {drop, bounciness} = {0.5 + 29 * :rand.uniform(), 0.9 * :rand.uniform()}
      steps = fall(drop, bounciness, fn _ -> Input.idle() end, 900)
      speeds = for {before, next} <- steps, thrown?(before, next), do: elem(next.velocity, 1)

      # `Bounce.ends` in Lean takes this for granted: a flight adds no more than a twentieth.
      for {speed, later} <- Enum.zip(speeds, Enum.drop(speeds, 1)),
          do: check(later <= speed * 0.9 * 21 / 20, {drop, bounciness, speeds})

      check(length(speeds) < 200, {drop, bounciness})
      {_, last} = List.last(steps)
      check(last.grounded and last.velocity == {0.0, 0.0, 0.0}, {drop, bounciness, last})
    end
  end

  test "presses bring no bounce above `highest`, unless the impact was harder" do
    :rand.seed(:exsss, {4, 5, 6})

    fastest =
      for _ <- 1..30 do
        {drop, bounciness} = {0.5 + 29 * :rand.uniform(), 0.9 * :rand.uniform()}
        presses = for(_ <- 1..600, do: :rand.uniform() < 0.3) |> List.to_tuple()
        press = &%{Input.idle() | jump: elem(presses, &1)}

        {fastest, _} =
          for {before, next} <- fall(drop, bounciness, press, 600), reduce: {0.0, 0.0} do
            {fastest, impact} ->
              {down, up} = {-elem(before.velocity, 1), elem(next.velocity, 1)}
              # The speed at the end of the step in which the creature met the ground.
              impact = if down > 0, do: down + next.body.gravity * 0.02, else: impact
              check(up <= max(20.0, impact) + 1.0e-6, {drop, bounciness, before, next})
              {max(fastest, up), impact}
          end

        fastest
      end

    # The presses have to matter.
    assert Enum.count(fastest, &(&1 > 19.0)) > 5
  end

  test "a rope never lets a creature further away than it is long, and pulls nobody" do
    ropes =
      for lane <- play([%Hook{range: 6.0} | without([Hook])], hills(@stone), 40, 600),
          {before, next} <- lane,
          rope = rope(next),
          rope != nil and rope.state == :attached,
          reduce: {0, 0} do
        {all, tight} ->
          {x, y, z} = rope.hook
          # The rope ends at the chest, 0.7 of the way up a standing dwarf.
          center = {x, y - 0.7 * 1.375, z}
          {from, to} = {distance(before.position, center), distance(next.position, center)}
          check(to <= max(from, rope.length) + 1.0e-5, {before, next})
          {all + 1, if(to > rope.length - 0.01, do: tight + 1, else: tight)}
      end

    # Ropes that are never tight would prove nothing.
    {all, tight} = ropes
    assert all > 1000 and tight > 100
  end

  test "leaps out of the water that follow each other don't get higher" do
    :rand.seed(:exsss, {7, 7, 7})

    water =
      Wyram.TestTerrain.build(fn {_, y, _} ->
        cond do
          y < -12 -> :stone
          y < 0 -> :water
          true -> nil
        end
      end)

    leaps =
      for _ <- 1..12 do
        dive = %{Input.idle() | pitch: -1.4, forward: 1.0, running: true}
        rise = %{dive | pitch: 1.5}

        inputs =
          Stream.repeatedly(fn ->
            jump = Enum.random([true, false])

            List.duplicate(dive, Enum.random(25..70)) ++
              List.duplicate(%{rise | jump: jump}, Enum.random(40..80))
          end)
          |> Stream.flat_map(& &1)
          |> Enum.take(1200)
          |> List.to_tuple()

        swimmer = State.new(@dwarf, without([Fly, Hook, Bounce]), {0.5, -6.0, 0.5})
        steps = follow(swimmer, &elem(inputs, &1), 1200, water)
        for {_, next} <- steps, do: check(elem(next.velocity, 1) <= 12.6, next)

        # Those with nearly all the speed that swimming gives.
        Enum.count(steps, fn {before, next} ->
          elem(before.position, 1) < 0 and elem(next.position, 1) >= 0 and
            elem(next.velocity, 1) > 9.0
        end)
      end

    assert Enum.sum(leaps) > 30
  end

  # A creature that falls onto flat ground of this bounciness.
  defp fall(drop, bounciness, input, steps) do
    {:ok, surface} = Providers.Surface.lower(%Surface{bounciness: bounciness}, %{})
    surfaces = Surfaces.table([%{id: "bouncy", descriptor: surface}], %{"bouncy" => @bouncy})
    air = :binary.copy(<<0::little-16>>, 4096)
    ground = :binary.copy(<<@bouncy::little-16>>, 4096)

    chunks =
      for x <- -1..0, z <- -1..0, y <- -1..3, do: {{x, y, z}, if(y < 0, do: ground, else: air)}

    State.new(@dwarf, without([Fly, Hook]), {0.5, drop, 0.5})
    |> follow(input, steps, &Native.sweep_bodies(chunks, &1, [], surfaces))
  end

  defp follow(creature, input, steps, terrain) do
    {steps, _} =
      Enum.map_reduce(0..(steps - 1), creature, fn index, creature ->
        {:ok, %{1 => next}} = Step.advance([{1, creature, input.(index)}], terrain)
        {{creature, next}, next}
      end)

    steps
  end

  defp thrown?(before, next), do: elem(before.velocity, 1) < 0 and elem(next.velocity, 1) > 0

  defp rope(%{abilities: abilities}),
    do: Enum.find_value(abilities, &(&1.ability == Hook && &1.state.rope))

  defp distance({x, y, z}, {a, b, c}),
    do: :math.sqrt((x - a) * (x - a) + (y - b) * (y - b) + (z - c) * (z - c))

  defp assert_within(%{velocity: {x, y, z}, body: body} = creature) do
    check(x * x + z * z <= body.max_speed * body.max_speed * (1 + 1.0e-12), creature)
    check(y <= body.max_speed and y >= -body.max_fall_speed, creature)
  end

  # The message costs more than all of the play, so only a failure gets one.
  defp check(true, _about), do: :ok
  defp check(false, about), do: flunk(inspect(about))

  defp without(abilities), do: Enum.reject(@player, &(&1.__struct__ in abilities))
  defp kind(%{action: action}), do: action && action.kind

  # Every creature's steps, each with the creature before and after it.
  defp play(abilities, terrain, creatures, steps) do
    :rand.seed(:exsss, {7, 8, 9})

    bodies =
      for id <- 1..creatures do
        {x, z} = {Enum.random(-12..11), Enum.random(-12..11)}

        {id,
         %{State.new(@dwarf, abilities, {x + 0.5, height(x, z) * 1.0, z + 0.5}) | grounded: true}}
      end

    inputs = for id <- 1..creatures, do: {id, inputs(steps)}

    {rounds, _} =
      Enum.map_reduce(0..(steps - 1), {bodies, inputs}, fn _, {bodies, inputs} ->
        entries =
          for {{id, body}, {id, [input | _]}} <- Enum.zip(bodies, inputs), do: {id, body, input}

        {:ok, next} = Step.advance(entries, terrain)
        round = for {id, body} <- bodies, do: {body, next[id]}

        {round,
         {for({id, _} <- bodies, do: {id, next[id]}),
          for({id, [_ | rest]} <- inputs, do: {id, rest})}}
      end)

    Enum.zip_with(rounds, & &1)
  end

  # Keys that stay down for a while, and mostly those that lead up a wall.
  defp inputs(steps) do
    {[], %{Input.idle() | yaw: 1.57}}
    |> Stream.iterate(fn {_, last} ->
      next = %{
        last
        | yaw: Enum.random([last.yaw, last.yaw, 1.57, -1.57, 3.14, 0.0, 0.8]),
          pitch: Enum.random([-0.5, 0.3, 0.9]),
          forward: Enum.random([1.0, 1.0, 1.0, 0.0, -1.0]),
          right: Enum.random([0.0, 0.0, 0.0, 1.0, -1.0]),
          running: Enum.random([true, false]),
          jump: Enum.random([true, true, false]),
          sneaking: Enum.random([true | List.duplicate(false, 9)]),
          rolling: Enum.random([true | List.duplicate(false, 9)]),
          cancel_actions: Enum.random([true | List.duplicate(false, 19)]),
          flight_request: last.flight_request + Enum.random([1 | List.duplicate(0, 14)]),
          hook_request: last.hook_request + Enum.random([1 | List.duplicate(0, 4)]),
          hook: Enum.random([true | List.duplicate(false, 4)]),
          reeling: Enum.random([true, false])
      }

      {List.duplicate(next, Enum.random(1..25)), next}
    end)
    |> Stream.flat_map(&elem(&1, 0))
    |> Enum.take(steps)
  end

  # Pillars and walls between 0 and 9 blocks high, on a floor and with a rim around them.
  defp height(x, z) when abs(x) > 14 or abs(z) > 14, do: 14

  defp height(x, z),
    do:
      Enum.at(
        [0, 0, 0, 0, 1, 2, 3, 4, 5, 6, 7, 9],
        :erlang.phash2({div(x + 16, 2), div(z + 16, 2)}, 12)
      )

  defp hills(top) do
    chunks =
      for x <- -1..0, y <- -1..0, z <- -1..0 do
        data =
          for by <- 0..15, bz <- 0..15, bx <- 0..15, into: <<>> do
            {gx, gy, gz} = {x * 16 + bx, y * 16 + by, z * 16 + bz}
            <<block(gy, height(gx, gz), top)::little-16>>
          end

        {{x, y, z}, data}
      end

    surfaces = surfaces()
    &Native.sweep_bodies(chunks, &1, [], surfaces)
  end

  defp block(y, high, _top) when y >= high, do: 0
  defp block(y, high, top) when y == high - 1 and high in [0, 2], do: top
  defp block(_y, _high, _top), do: @stone

  defp surfaces do
    {:ok, bouncy} = Providers.Surface.lower(%Surface{bounciness: %{top: 0.8}}, %{})

    Surfaces.table([%{id: "bouncy", descriptor: bouncy}], %{"bouncy" => @bouncy})
  end
end
