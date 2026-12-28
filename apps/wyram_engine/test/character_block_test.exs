defmodule Wyram.CharacterBlockTest do
  use ExUnit.Case, async: true

  alias Wyram.Ability.{Block, Hook, Jump, Kick, Punch, Roll, Slide, Sneak, Vector, Walk}

  alias Wyram.Character.{
    Body,
    Definition,
    Gadget,
    Hit,
    Input,
    Runner,
    State,
    Step,
    Style,
    Weapon
  }

  alias Wyram.TestTerrain

  # Remembers what was left of every hit.
  defmodule Tally do
    use Wyram.Ability, settings: [], state: []
    @impl true
    def settle(%{hits: hits, state: taken} = turn), do: %{turn | state: taken ++ hits}
  end

  # Turns the body to where the look is at the start, as hanging from an edge does.
  defmodule Pinned do
    use Wyram.Ability, settings: []
    @impl true
    def settle(turn), do: Turn.face(turn, 0.0)
  end

  @box %{center: [0.0, 0.0, 0.0], size: [0.1, 0.1, 0.1], color: [1, 2, 3]}
  @idle Input.idle()
  @up %{@idle | gadget_1: true}
  @names ~w(block block_run block_air block_slide block_rope block_open
           bash bash_run bash_air bash_slide bash_crawl bash_rope)
  @poses Map.new(for name <- @names, side <- ["", "_left"], do: {name <> side, name <> side})

  defp shield(settings \\ []) do
    %Gadget{
      id: "test:shield",
      abilities: [struct!(Block, settings)],
      poses: @poses,
      boxes: [@box],
      place: :arm
    }
  end

  # Building it is most of the work of a test.
  defp ground do
    with nil <- Process.get(:ground) do
      ground = TestTerrain.solid(fn {_, y, _} -> y < 0 end)
      Process.put(:ground, ground)
      ground
    end
  end

  # It strikes with a style, as in the game, whose abilities run before those of gadgets.
  defp fighter(options \\ []) do
    %Definition{
      body: %Body{},
      style: %Style{id: "test:fists", abilities: [%Punch{}, %Kick{}]},
      abilities: [%Roll{}, %Jump{}, %Sneak{}, %Walk{}, %Slide{}, %Tally{}],
      position: Keyword.get(options, :position, {0.5, 0.0, 0.5}),
      pitch: 0.0
    }
    |> State.new()
    |> Map.put(:grounded, true)
    |> State.wear([Keyword.get(options, :shield, shield()), nil, nil])
  end

  defp step(body, input, terrain \\ ground()) do
    {:ok, %{me: next}} = Step.advance([{:me, body, input}], terrain)
    next
  end

  defp steps(body, input, count),
    do: Enum.reduce(1..count//1, body, fn _, body -> step(body, input) end)

  defp raised(options \\ []), do: options |> fighter() |> steps(@up, 12)

  defp memory(body, ability), do: Enum.find(body.abilities, &(&1.ability == ability)).state
  defp left(body), do: List.last(memory(body, Tally))
  defp pose(body), do: with({name, _, _, _} <- Runner.pose(body), do: name)

  # A hit from this many degrees to the right of a look ahead, and this many above it.
  defp from(aside, above \\ 0.0, changes \\ []) do
    [yaw, pitch] = Enum.map([aside, above], &(&1 * :math.pi() / 180))
    way = Vector.scale(Vector.look(yaw, pitch), -1.0)
    struct!(%Hit{harm: 0.4, push: Vector.scale(way, 8.0), way: way}, changes)
  end

  defp struck(body, hit, input \\ @up), do: body |> State.hit(hit) |> step(input)

  test "a raised shield stops its share of the harm and the push from the front" do
    hit = from(0.0)
    assert left(struck(raised(), hit)).harm == 0.4 * 0.25
    assert left(struck(raised(), hit)).push == Vector.scale(hit.push, 0.25)
    assert left(struck(fighter(), hit, @idle)) == hit
    assert left(struck(raised(shield: shield(share: 0.5)), hit)).harm == 0.2
    # Nobody knows where it comes from.
    assert left(struck(raised(), %{hit | way: nil})).harm == 0.4
  end

  test "each shield covers its own width around the look, and nothing else" do
    for width <- [80.0, 120.0, 170.0], aside <- -180..180//5, above <- [-80, -30, 0, 30, 80] do
      body = raised(shield: shield(width: width))
      hit = from(aside * 1.0, above * 1.0)
      ahead = Vector.dot(Vector.look(0.0, 0.0), Vector.scale(hit.way, -1.0))
      angle = :math.acos(ahead |> min(1.0) |> max(-1.0)) * 180 / :math.pi()

      if abs(angle - width / 2) > 0.01 do
        harm = if angle < width / 2, do: 0.1, else: 0.4
        assert_in_delta left(struck(body, hit)).harm, harm, 1.0e-9, "#{width} #{aside} #{above}"
      end
    end
  end

  test "the cover turns with the look" do
    behind = %{@up | yaw: :math.pi()}
    assert_in_delta left(struck(raised(), from(180.0), behind)).harm, 0.1, 1.0e-9
    assert left(struck(raised(), from(0.0), behind)).harm == 0.4
    above = %{@up | pitch: 1.2}
    assert_in_delta left(struck(raised(), from(0.0, 80.0), above)).harm, 0.1, 1.0e-9
  end

  test "a block never adds to a hit and never turns it around" do
    for share <- [0.0, 0.3, 0.75, 1.0], width <- [0.0, 1.0, 90.0, 360.0] do
      body = raised(shield: shield(share: share, width: width))

      for aside <- -180..180//45, above <- [-90, -20, 0, 90], harm <- [0.0, 0.1, 3.0] do
        hit = from(aside * 1.0, above * 1.0, harm: harm)
        now = left(struck(body, hit))
        assert Hit.lowered?([hit], [now])
        assert now.harm >= harm * (1.0 - share) - 1.0e-12
      end
    end
  end

  test "it takes its time to come up and goes down at once" do
    body = fighter()
    # Ten steps are 0.2 seconds.
    for count <- 0..14 do
      harm = left(body |> steps(@up, count) |> struck(from(0.0))).harm
      assert_in_delta harm, if(count >= 9, do: 0.1, else: 0.4), 1.0e-9, "after #{count} steps"
    end

    assert left(struck(raised(), from(0.0), @idle)).harm == 0.4
    {:block, nil, _, part} = Runner.pose(steps(body, @up, 5))
    assert_in_delta part, 0.5, 1.0e-9
  end

  test "a heavy hit knocks it open for a second, and a light one never does" do
    lights = Enum.reduce(1..20, raised(), fn _, body -> struck(body, from(0.0)) end)
    assert_in_delta left(lights).harm, 0.1, 1.0e-9

    open = struck(raised(), from(0.0, 0.0, heavy: true))
    assert_in_delta left(open).harm, 0.1, 1.0e-9
    assert pose(open) == :block_open

    # It stays down for 50 steps and needs 10 more to come up, with the key still down or pressed again.
    for keys <- [fn _ -> @up end, &if(rem(&1, 2) == 0, do: @up, else: @idle)] do
      body = Enum.reduce(1..49, open, fn at, body -> step(body, keys.(at)) end)
      assert memory(body, Block).up == 0.0
      assert left(struck(body, from(0.0))).harm == 0.4
    end

    assert_in_delta left(open |> steps(@up, 60) |> struck(from(0.0))).harm, 0.1, 1.0e-9
  end

  # The steps with the key down until it is all the way up again, without a hit.
  defp closed(body), do: closed(step(body, @up), 1)
  defp closed(_body, count) when count > 700, do: :never

  defp closed(body, count),
    do: if(memory(body, Block).up > 0.199, do: count, else: closed(step(body, @up), count + 1))

  test "a hit that says so keeps it down for longer, and none makes that shorter" do
    heavy = &from(0.0, 0.0, heavy: true, opens: &1)
    # A second of its own and 0.2 seconds to come up are 60 steps, give or take one for rounding.
    for {opens, count} <- [{0.0, 60}, {0.5, 60}, {1.0, 60}, {2.0, 110}, {10.0, 510}],
        do: assert_in_delta(closed(struck(raised(), heavy.(opens))), count, 1)

    whole = closed(struck(raised(), heavy.(2.0)))

    # Of a weak hit it is only a number.
    assert pose(struck(raised(), from(0.0, 0.0, opens: 2.0))) == :block
    assert pose(struck(raised(), from(120.0, 0.0, heavy: true, opens: 2.0))) == :block

    # Both in one step, in either order.
    for hits <- [[2.0, 0.0], [0.0, 2.0]] do
      body = Enum.reduce(hits, raised(), &State.hit(&2, heavy.(&1)))
      assert closed(step(body, @up)) == whole
    end

    # Others that follow while it is down.
    for hit <- [heavy.(0.0), from(0.0), heavy.(2.0)], at <- [1, 30, 90] do
      body = raised() |> struck(heavy.(2.0)) |> steps(@up, at - 1) |> struck(hit)
      assert_in_delta closed(body), whole - at, 1
    end

    assert_in_delta closed(struck(raised(shield: shield(opened: 3.0)), heavy.(2.0))), 160, 1
  end

  test "taking it off and on again brings it up no sooner" do
    worn = shield()
    open = struck(raised(shield: worn), from(0.0, 0.0, heavy: true, opens: 2.0))
    whole = closed(open)
    bare = open |> State.wear([nil, nil, nil]) |> steps(@idle, 10)

    for slots <- [[worn, nil, nil], [%{worn | id: "test:other"}, nil, nil]] do
      body = bare |> State.wear(slots) |> step(@idle)
      assert_in_delta closed(body), whole - 11, 1
    end

    # Somebody who is put elsewhere begins anew.
    moved = State.teleport(open, {0.5, 0.0, 0.5}, {0.0, 0.0}, 1)
    assert closed(%{moved | grounded: true}) == 10
  end

  test "a full charge opens it for as long as its weapon says, and no lighter one opens it" do
    for {charge, count} <- [{41, 110}, {39, nil}] do
      kick = %Kick{opens: 2.0}
      me = %{fighter() | abilities: put_kick(fighter().abilities, kick)}
      charged = steps(me, %{@idle | kicking: true}, charge)
      {:ok, bodies} = Step.advance([{:me, charged, @idle}, {:you, target(), @up}], ground())
      you = step(bodies.you, @up)

      if count,
        do: assert_in_delta(closed(you), count, 1),
        else: refute(match?(%{combat: %{down: down}} when down > 0, you))
    end
  end

  defp put_kick(abilities, kick),
    do: Enum.map(abilities, &if(&1.ability == Kick, do: %{&1 | settings: kick}, else: &1))

  test "a heavy hit from the side leaves it up" do
    body = struck(raised(), from(120.0, 0.0, heavy: true))
    assert left(body).harm == 0.4
    assert pose(body) == :block
  end

  test "only a full charge is heavy" do
    for {charge, stomps} <- [{39, false}, {40, true}, {60, true}] do
      charged = steps(fighter(), %{@idle | kicking: true}, charge + 1)
      {:ok, bodies} = Step.advance([{:me, charged, @idle}, {:you, target(), @up}], ground())
      {:ok, %{you: you}} = Step.advance(for({id, b} <- bodies, do: {id, b, @up}), ground())
      assert (pose(you) == :block_open_left or pose(you) == :block_open) == stomps, "#{charge}"
      # It meets the head, which takes twice as much.
      assert left(you).part == :head
      harm = 2 * 0.2 * (0.4 + 0.6 * min(charge / 40, 1.0))
      assert_in_delta left(you).harm, harm * 0.25, 1.0e-6
    end

    assert [%{heavy: false}] = strikes(fighter(), %{@idle | punching: true}, Punch)
  end

  # Stands ahead of the other one, looks back at it and blocks.
  defp target do
    body = %{fighter(position: {0.5, 0.0, -1.0}) | yaw: :math.pi()}
    body = steps(body, %{@up | yaw: :math.pi()}, 12)
    # The next steps have a look of their own.
    %{body | abilities: Enum.map(body.abilities, &wide/1)}
  end

  defp wide(%{ability: Block} = entry), do: put_in(entry.settings.width, 360.0)
  defp wide(entry), do: entry

  test "it works in every movement that leaves the arms free" do
    walk = %{@up | forward: 1.0}
    assert pose(raised()) == :block
    assert pose(steps(fighter(), %{walk | jump: true}, 8)) == :block_air

    running = steps(fighter(), %{@idle | forward: 1.0, running: true}, 60)
    assert pose(step(running, %{walk | running: true})) == :block_run
    slide = %{walk | running: true, sneaking: true}
    sliding = steps(running, %{slide | gadget_1: false}, 3)
    assert %{kind: :slide} = sliding.action
    sliding = steps(sliding, slide, 12)
    assert pose(sliding) == :block_slide
    assert_in_delta left(struck(sliding, from(0.0), slide)).harm, 0.1, 1.0e-9

    # A roll has no use for it.
    rolling = steps(running, %{walk | rolling: true}, 12)
    assert %{kind: :roll} = rolling.action
    assert memory(rolling, Block).up == 0.0
    assert left(struck(rolling, from(0.0), walk)).harm == 0.4
  end

  test "it blocks on a rope, whose hook is a gadget of its own" do
    hook = %Gadget{id: "test:hook", abilities: [%Hook{}], boxes: [@box]}
    beam = TestTerrain.solid(fn {_, y, z} -> y == 9 and z in -2..0 end)

    hanging = fighter(position: {0.5, 2.0, 5.5})
    body = %{State.wear(hanging, [shield(), hook, nil]) | grounded: false}
    # The order in which they were put on makes no difference.
    order = &Enum.map(&1.abilities, fn entry -> entry.ability end)
    other = hanging |> State.wear([nil, hook, nil]) |> State.wear([shield(), hook, nil])
    assert order.(other) == order.(body)

    # Presses from before it was put on aren't for it.
    body = step(body, @idle, beam)
    shot = %{@idle | gadget_2_request: 1, pitch: 0.85}
    body = Enum.reduce(1..16, body, fn _, body -> step(body, shot, beam) end)
    hanging = %{shot | gadget_1: true, pitch: 0.0}
    body = Enum.reduce(1..16, body, fn _, body -> step(body, hanging, beam) end)
    assert body.carried
    assert pose(body) == :block_rope
    assert_in_delta left(body |> State.hit(from(0.0)) |> step(hanging, beam)).harm, 0.1, 1.0e-9
  end

  test "whoever blocks walks at the pace of the shield, and sneaks no faster" do
    walk = %{@up | forward: 1.0}

    for {pace, input, speed} <- [
          {2.0, walk, 2.0},
          {1.2, %{walk | running: true}, 1.2},
          {3.0, %{walk | sneaking: true}, 2.0}
        ] do
      body = steps(fighter(shield: shield(pace: pace)), input, 60)
      assert_in_delta Vector.size(body.velocity), speed, 1.0e-6
    end
  end

  test "a strike and a block wait for each other" do
    slash = %{@up | punching: true}
    # Behind the shield the weapon does nothing.
    body = step(raised(), slash)
    assert memory(body, Punch).since > 1
    assert step(raised(), %{@up | kicking: true}) |> memory(Kick) |> Map.fetch!(:charged) == nil

    # A strike goes on to its end, and then the shield comes up.
    body = fighter() |> step(%{@idle | punching: true}) |> step(@up)
    assert pose(body) == :punch
    assert memory(steps(body, @up, 10), Block).up == 0.0
    assert pose(steps(body, @up, 30)) == :block

    # Both keys in one step give the strike.
    body = fighter() |> step(slash) |> step(@up)
    assert {pose(body), memory(body, Block).up} == {:punch, 0.0}
  end

  # What an ability strikes with in the next step. After a whole step the strikes are gone.
  defp strikes(body, input, ability) do
    {body, _posture} = Runner.update(body, input, [])
    for {^ability, strike} <- body.combat.strikes, do: strike
  end

  # Whether the ability struck in the last step.
  defp struck?(body, ability), do: memory(body, ability).since == 0.0
  defp count(bodies, ability), do: Enum.count(bodies, &struck?(&1, ability))

  test "a click behind it is a bash, which pushes hard and harms little" do
    click = %{@up | punching: true}

    assert [%{harm: 0.05, push: 9.0, kind: :blunt, heavy: false}] =
             strikes(raised(), click, Block)

    assert strikes(raised(), click, Punch) == []
    body = step(raised(), click)
    assert pose(body) == :bash
    # The shield goes on stopping hits, and one press is one bash.
    assert_in_delta left(struck(body, from(0.0), click)).harm, 0.1, 1.0e-9
    held = Enum.scan(1..60, body, fn _, body -> step(body, click) end)
    refute Enum.any?(held, &struck?(&1, Block))
    assert pose(List.last(held)) == :block
    # It is weaker soon after the last one.
    assert [%{push: push}] = body |> step(@up) |> strikes(click, Block)
    assert push < 2.0
    assert [%{push: 9.0}] = body |> steps(@up, 40) |> strikes(click, Block)
  end

  test "a bash moves whoever it meets, and a shield stops its share" do
    click = %{@up | punching: true}

    pushed = fn target ->
      {:ok, bodies} = Step.advance([{:me, raised(), click}, {:you, target, @idle}], ground())
      {:ok, %{you: you}} = Step.advance(for({id, b} <- bodies, do: {id, b, @up}), ground())
      {left(you).harm, abs(elem(left(you).push, 2))}
    end

    {harm, push} = pushed.(%{fighter(position: {0.5, 0.0, -1.0}) | yaw: :math.pi()})
    assert_in_delta push, 9.0, 0.1
    # The look meets the head.
    assert_in_delta harm, 0.1, 1.0e-6
    # That one stands with its shield up, which covers its back in this test.
    {:ok, bodies} = Step.advance([{:me, raised(), click}, {:you, target(), @up}], ground())
    {:ok, %{you: you}} = Step.advance(for({id, b} <- bodies, do: {id, b, @up}), ground())
    assert_in_delta left(you).harm, 0.025, 1.0e-6
    refute pose(you) == :block_open
  end

  test "each press gives one attack at most, whenever it comes" do
    for raise <- 0..20, count <- 1..20, lift <- [0, 1, 3, 40] do
      # The key of the shield goes down first, and the click comes `raise` steps later. The shield is let go
      # `lift` steps after that.
      keys =
        List.duplicate(@up, raise) ++
          for at <- 1..(count + 40),
              do: %{@idle | gadget_1: at <= lift, punching: at <= count}

      bodies = Enum.scan(keys, fighter(), fn input, body -> step(body, input) end)
      {punches, bashes} = {count(bodies, Punch), count(bodies, Block)}

      expected =
        cond do
          # The press came before a gadget used the arms.
          raise == 0 -> {1, 0}
          # It is up, or has the time to come up.
          raise >= 10 or raise + lift >= 10 -> {0, 1}
          true -> {0, 0}
        end

      assert {punches, bashes} == expected, "#{raise} #{count} #{lift}"
    end
  end

  test "a shield that is knocked open bashes nobody" do
    click = %{@up | punching: true}
    open = raised() |> State.hit(from(0.0, 0.0, heavy: true)) |> step(click)
    refute struck?(open, Block)
    assert pose(open) == :block_open
    bodies = Enum.scan(1..100, open, fn _, body -> step(body, click) end)
    refute Enum.any?(bodies, &struck?(&1, Block))
  end

  test "each movement that can block has a bash of its own, and settings change one" do
    click = &%{&1 | punching: true}

    bash = fn body, input ->
      [strike] = strikes(body, click.(input), Block)
      {pose(step(body, click.(input))), strike.push, strike.aim}
    end

    jump = %{@up | forward: 1.0, jump: true}
    assert bash.(steps(fighter(), jump, 11), %{jump | jump: false}) == {:bash_air, 8.0, :look}

    run = %{@idle | forward: 1.0, running: true}
    running = steps(fighter(shield: shield(raise: 0.02)), run, 60)
    run = %{run | gadget_1: true}
    assert bash.(step(running, run), run) == {:bash_run, 13.0, :look}

    slide = %{run | sneaking: true}
    sliding = running |> steps(%{slide | gadget_1: false}, 3) |> steps(slide, 12)
    assert bash.(sliding, slide) == {:bash_slide, 6.0, :low}

    own = shield(bash: %{stand: %{push: 3.0}})
    assert [%{push: 3.0, reach: 2.0}] = strikes(raised(shield: own), click.(@up), Block)
    assert {:error, _} = Gadget.validate(shield(bash: %{stand: %{push: -1.0}}))
  end

  defp weapon(changes) do
    style = %Style{id: "test:style", abilities: [%Punch{}, %Kick{}]}
    struct!(%Weapon{id: "test:weapon", style: style, boxes: [@box]}, changes)
  end

  defp hammer, do: weapon(second_grip: [0.0, 0.2, 0.0])

  test "on the back it stops a part of what comes from behind, and nothing else" do
    for width <- [80.0, 120.0, 170.0, 360.0],
        aside <- -180..180//5,
        above <- [-80, -30, 0, 30, 80] do
      body = [shield: shield(width: width)] |> fighter() |> State.hold(hammer())
      hit = from(aside * 1.0, above * 1.0)
      ahead = Vector.dot({0.0, 0.0, 1.0}, Vector.scale(hit.way, -1.0))
      angle = :math.acos(ahead |> min(1.0) |> max(-1.0)) * 180 / :math.pi()

      # Even the widest one leaves the front open.
      if abs(angle - min(width / 2, 90.0)) > 0.01 do
        part = if angle < min(width / 2, 90.0), do: 0.6, else: 1.0

        # The key makes no difference.
        for input <- [@idle, @up], now = left(struck(body, hit, input)) do
          assert_in_delta now.harm, 0.4 * part, 1.0e-9, "#{width} #{aside} #{above}"
          assert_in_delta Vector.size(now.push), 8.0 * part, 1.0e-9
        end
      end
    end

    body = [shield: shield(back: 0.5)] |> fighter() |> State.hold(hammer())
    assert_in_delta left(struck(body, from(180.0), @idle)).harm, 0.2, 1.0e-9
    assert left(struck(body, %{from(180.0) | way: nil}, @idle)).harm == 0.4
  end

  test "a heavy hit never knocks it off the back" do
    body = fighter() |> State.hold(hammer())

    for _ <- 1..3, reduce: body do
      body ->
        body = struck(body, from(180.0, 0.0, heavy: true))
        assert_in_delta left(body).harm, 0.24, 1.0e-9
        assert body.combat.down == 0
        assert pose(body) == nil
        body
    end
  end

  test "it guards either the front or the back, from the step in which the weapon changes" do
    [front, back] = [from(0.0), from(180.0)]
    raised = raised()
    assert left(struck(raised, back)).harm == 0.4
    taken = State.hold(raised, hammer())
    assert left(struck(taken, front)).harm == 0.4
    assert_in_delta left(struck(taken, back)).harm, 0.24, 1.0e-9
    # Back on the arm it has to come up again.
    again = taken |> steps(@up, 5) |> State.hold(weapon([]))
    assert left(struck(again, front)).harm == 0.4
    assert left(struck(again, back)).harm == 0.4
    assert_in_delta left(again |> steps(@up, 12) |> struck(front)).harm, 0.1, 1.0e-9
    # Without a shield nothing is stopped.
    bare = taken |> State.wear([nil, nil, nil])
    assert left(struck(bare, back)).harm == 0.4
  end

  test "it follows the body, not where its owner looks up and down or away from a wall" do
    body = fighter() |> State.hold(hammer())
    down = %{@idle | pitch: -1.3}
    assert_in_delta left(body |> steps(down, 3) |> struck(from(180.0), down)).harm, 0.24, 1.0e-9

    around = %{@idle | yaw: :math.pi()}
    turned = steps(body, around, 3)
    assert_in_delta left(struck(turned, from(0.0), around)).harm, 0.24, 1.0e-9
    assert left(struck(turned, from(180.0), around)).harm == 0.4

    # An ability holds the body where it is, whatever the look.
    held =
      %Definition{
        body: %Body{},
        style: %Style{id: "test:fists", abilities: [%Punch{}, %Kick{}]},
        abilities: [%Walk{}, %Tally{}, %Pinned{}],
        position: {0.5, 0.0, 0.5}
      }
      |> State.new()
      |> State.wear([shield(), nil, nil])
      |> State.hold(hammer())
      |> steps(around, 2)

    assert_in_delta left(struck(held, from(180.0), around)).harm, 0.24, 1.0e-9
    assert left(struck(held, from(0.0), around)).harm == 0.4
  end

  test "it guards the back in a roll too, where nobody can raise it" do
    body = fighter() |> State.hold(hammer())
    rolling = step(body, %{@idle | rolling: true, forward: 1.0})
    assert rolling.action.owner == Roll
    assert_in_delta left(struck(rolling, from(180.0), @idle)).harm, 0.24, 1.0e-9
  end

  test "nobody raises it with something for both hands" do
    bow = %{ends: [[0, 1, 0], [0, -1, 0]], rest: [0, 0, 0], drawn: [0, 0, 1], color: [1, 2, 3]}

    for {weapon, up} <- [
          {weapon([]), true},
          {hammer(), false},
          {weapon(string: bow), false}
        ] do
      body = fighter() |> State.hold(weapon) |> steps(@up, 12)
      assert memory(body, Block).up > 0 == up
    end
  end

  test "a menu lowers it" do
    menu = %{@up | cancel_actions: true}
    assert left(struck(raised(), from(0.0), menu)).harm == 0.4
  end

  test "any creature can wear one, and the client learns of it" do
    definition = %Definition{body: %Body{}, abilities: [%Walk{}, %Tally{}], gadget: shield()}
    assert Definition.validate(definition) == :ok
    body = State.new(definition)
    assert State.snapshot(body).worn == ["test:shield", nil, nil]
    assert [%Gadget{}, nil, nil] = body.combat.worn

    assert {:error, message} = Definition.validate(%{definition | gadget: %{shield() | place: 3}})
    assert message =~ "place"
    assert {:error, _} = Definition.validate(%{definition | gadget: %{shield() | abilities: []}})
  end
end
