defmodule Wyram.CharacterStrikeTest do
  use ExUnit.Case, async: true
  alias Wyram.Ability.{Hang, Kick, Punch, Vector}
  alias Wyram.Character.{Body, Hit, Input, State, Step, Strike}
  alias Wyram.TestTerrain

  # Remembers every hit and does nothing about it.
  defmodule Tally do
    use Wyram.Ability, settings: [], state: []
    @impl true
    def settle(%{hits: hits, state: taken} = turn), do: %{turn | state: taken ++ hits}
  end

  @punch %{Input.idle() | punching: true}
  @kick %{Input.idle() | kicking: true}
  @ahead {0.5, 0.0, -1.0}

  defp ground, do: TestTerrain.solid(fn {_, y, _} -> y < 0 end)

  defp fighter(abilities \\ [%Punch{}, %Kick{}], position \\ {0.5, 0.0, 0.5}),
    do: %{State.new(%Body{}, abilities ++ [%Tally{}], position) | grounded: true, pitch: 0.0}

  defp target(position \\ @ahead), do: fighter([], position)

  # Bodies by name. `inputs` says what some of them press.
  defp step(bodies, inputs \\ %{}, terrain \\ ground()) do
    entries = for {id, body} <- bodies, do: {id, body, Map.get(inputs, id, Input.idle())}
    {:ok, next} = Step.advance(entries, terrain)
    next
  end

  defp taken(body), do: Enum.find(body.abilities, &(&1.ability == Tally)).state
  defp memory(body, ability), do: Enum.find(body.abilities, &(&1.ability == ability)).state
  defp harm(body), do: body |> taken() |> Enum.map(& &1.harm) |> Enum.sum()

  defp steps(bodies, count),
    do: Enum.reduce(1..count//1, bodies, fn _, bodies -> step(bodies) end)

  # One press of a key by `me`, and the step in which the others take what it did.
  defp press(bodies, input, terrain \\ ground()),
    do: bodies |> step(%{me: input}, terrain) |> step(%{}, terrain)

  defp look(body, {x, y, z}) do
    {a, b, c} = body.position
    {dx, dy, dz} = {x - a, y - b - body.eye_height, z - c}

    %{
      Input.idle()
      | yaw: :math.atan2(dx, -dz),
        pitch: :math.atan2(dy, :math.sqrt(dx * dx + dz * dz))
    }
  end

  test "a punch and a kick each land once on whoever stands in front" do
    hit = press(%{me: fighter(), you: target()}, @punch)

    assert [%Hit{kind: :blunt, part: :head, speed: 1.0, harm: harm, push: {x, up, z}}] =
             taken(hit.you)

    # The eyes of two creatures of one size are level, so a strike straight ahead meets the head.
    assert_in_delta harm, 0.1, 1.0e-9
    assert abs(x) < 1.0e-9 and up == 1.0 and z == -2.5
    assert taken(hit.me) == []
    assert length(taken(steps(hit, 20).you)) == 1

    charging = step(%{me: fighter(), you: target()}, %{me: @kick})
    assert taken(step(charging, %{me: @kick}).you) == []
    assert [%Hit{}] = charging |> step() |> step() |> Map.fetch!(:you) |> taken()
  end

  test "holding the key of a punch strikes once" do
    held =
      Enum.reduce(1..30, %{me: fighter(), you: target()}, fn _, all ->
        step(all, %{me: @punch})
      end)

    assert length(taken(held.you)) == 1
  end

  test "a strike reaches everyone it touches and nobody else" do
    bodies = %{
      me: fighter([%Punch{reach: 4.0}]),
      near: target({0.5, 0.0, -1.0}),
      behind_it: target({0.6, 0.0, -2.5}),
      too_far: target({0.5, 0.0, -4.5}),
      beside: target({1.6, 0.0, -1.0}),
      at_the_back: target({0.5, 0.0, 1.6})
    }

    hit = press(bodies, @punch)
    assert for({id, body} <- hit, taken(body) != [], do: id) |> Enum.sort() == [:behind_it, :near]
  end

  test "terrain in the way stops a strike, and terrain beside it doesn't" do
    wall = fn cells -> TestTerrain.solid(fn {_, y, _} = cell -> y < 0 or cell in cells end) end
    bodies = %{me: fighter([%Punch{reach: 3.0}]), you: target({0.5, 0.0, -1.7})}
    # The eyes are at 1.62, so the block at the feet leaves the line clear.
    assert taken(press(bodies, @punch, wall.([{0, 1, -1}])).you) == []
    assert [_] = taken(press(bodies, @punch, wall.([{0, 0, -1}])).you)
    assert [_] = taken(press(bodies, @punch, wall.([{1, 1, -1}, {-1, 1, -1}])).you)

    water = TestTerrain.build(fn {_, y, _} -> if(y < 0, do: :stone, else: :water) end)
    assert [_] = taken(press(bodies, @punch, water).you)
  end

  test "both land when two strike each other in one step" do
    turned = %{@punch | yaw: :math.pi()}
    both = %{me: fighter(), you: fighter([%Punch{}], @ahead)}
    hit = both |> step(%{me: @punch, you: turned}) |> step()
    assert [%Hit{harm: harm}] = taken(hit.me)
    assert [%Hit{harm: ^harm}] = taken(hit.you)
  end

  test "whoever dies is not struck at the start in the same step" do
    fallen = %{
      fighter([%Wyram.Ability.Land{}], {6.5, 0.1, 0.5})
      | play_mode: :survival,
        velocity: {0.0, -40.0, 0.0},
        grounded: false,
        start: @ahead
    }

    after_death = step(%{me: fighter(), you: fallen}, %{me: @punch})
    assert after_death.you.epoch == fallen.epoch + 1
    assert Vector.size(Vector.sub(after_death.you.position, @ahead)) < 0.1
    assert after_death.you.combat.hits == []
    assert after_death.me.combat.landed == []
  end

  test "whoever waits to come back neither strikes nor is struck" do
    # The start has no room, so the wait goes on.
    tomb = TestTerrain.solid(fn {x, y, _} -> y < 0 or x > 4 end)
    waiting = %{fighter() | respawn: 0, play_mode: :survival, start: {6.5, 0.0, 0.5}}
    you = %{waiting | position: @ahead}
    turned = %{@punch | yaw: :math.pi()}

    hit = step(%{me: fighter(), you: you}, %{me: @punch, you: turned}, tomb)
    assert hit.you.respawn
    assert hit.you.combat.hits == [] and hit.me.combat.hits == []
  end

  test "a press waits for terrain that is missing, and strikes once" do
    bodies = %{me: fighter(), you: target()}
    waiting = step(bodies, %{me: @punch}, &TestTerrain.missing/1)
    assert waiting.me.combat.strikes == []
    hit = waiting |> step(%{me: @punch}) |> step(%{me: @punch})
    assert [_] = taken(hit.you)
  end

  test "an early punch is weaker, down to a fifth" do
    press_after = fn wait ->
      first = press(%{me: fighter(), you: target()}, @punch)
      # Put the target back, so that only the wait makes a difference.
      again = %{steps(first, wait) | you: target()}
      harm(press(again, @punch).you)
    end

    [soon, later, rested] = Enum.map([0, 5, 12], press_after)
    assert soon >= 0.02 and soon < 0.03
    assert later > soon and later < rested
    assert_in_delta rested, 0.1, 1.0e-9
  end

  test "a longer charge hits harder up to a limit" do
    after_steps = fn count ->
      charged =
        Enum.reduce(1..count, %{me: fighter(), you: target()}, fn _, all ->
          step(all, %{me: @kick})
        end)

      harm(charged |> step() |> step() |> Map.fetch!(:you))
    end

    [tap, half, full, longer] = Enum.map([1, 20, 41, 90], after_steps)
    assert_in_delta tap, 0.16, 1.0e-9
    assert half > tap and half < full
    assert_in_delta full, 0.4, 1.0e-9
    assert_in_delta longer, full, 1.0e-9
  end

  test "a menu or an edge in the hands drops the charge, and the key has to come up first" do
    bodies = step(%{me: fighter(), you: target()}, %{me: @kick})
    menu = %{Input.idle() | cancel_actions: true}
    stopped = bodies |> step(%{me: menu}) |> step() |> step()
    assert taken(stopped.you) == []

    hanging = %Wyram.Character.Action{kind: :hang, owner: Hang, phase: :hang}
    held = put_in(bodies.me.action, hanging) |> step(%{me: @kick})
    held = put_in(held.me.action, nil) |> step(%{me: @kick})
    assert memory(held.me, Kick).charged == nil
    assert taken(held |> step() |> step() |> Map.fetch!(:you)) == []
  end

  test "the part of the body that the look meets decides how much a strike counts" do
    bodies = %{me: fighter(), you: target({0.5, 0.0, -0.4})}

    parts =
      for height <- [1.6, 0.9, 0.2] do
        input = look(bodies.me, {0.5, height, -0.4 + 0.2})

        assert [%Hit{part: part, harm: harm}] =
                 taken(press(bodies, %{input | punching: true}).you)

        {part, Float.round(harm, 6)}
      end

    assert parts == [head: 0.1, body: 0.05, legs: 0.05]
  end

  test "a body names its own parts, and only sensible ones" do
    parts = %{tail: {0, 0.5}, shell: {0.4, 0.1}}
    body = Body.new!(%{parts: parts})

    assert for(at <- [-0.1, 0.0, 0.39, 0.4, 1.0], do: elem(Body.part(body, at), 0)) ==
             [:tail, :tail, :tail, :shell, :shell]

    for wrong <- [%{}, %{head: {0.5, 1}}, %{a: {0, 1}, b: {0.0, 1}}, %{a: {0, 9}}, %{a: 1}, []] do
      assert_raise ArgumentError, ~r/parts must have/, fn -> Body.new!(%{parts: wrong}) end
    end
  end

  test "speed counts by how fast the two close, whoever moves" do
    aim = {0.5, 1.62, 0.5}
    strike = %Strike{reach: 2.0, harm: 0.1, push: 2.0}

    gain = fn mine, yours ->
      me = %{fighter() | velocity: {0.0, 0.0, -mine}}
      you = %{target() | velocity: {0.0, 0.0, yours}}
      point = Strike.touch(strike, aim, {0.0, 0.0, -1.0}, you)
      Strike.hit(strike, me, aim, {0.0, 0.0, -1.0}, you, point)
    end

    assert gain.(5.0, 0.0).speed == 1.0
    assert gain.(17.5, 0.0).speed == 1.5
    assert gain.(0.0, 17.5).speed == 1.5
    assert gain.(10.0, 7.5).speed == 1.5
    assert gain.(60.0, 60.0).speed == 2.0
    # Running away from a strike never makes it weaker than it is.
    assert gain.(0.0, -30.0).speed == 1.0
    assert gain.(17.5, 0.0).harm == 0.1 * 2.0 * 1.5
    assert {_, _, -3.0} = gain.(17.5, 0.0).push
  end

  test "both strikes land while running, falling and swinging, and leave the movement alone" do
    air = TestTerrain.solid(fn _ -> false end)
    swing = %Wyram.Character.Action{kind: :swing, owner: Wyram.Ability.Swing, phase: :swing}

    for {velocity, action, terrain} <- [
          {{0.0, 0.0, -7.0}, nil, ground()},
          {{0.0, -12.0, 0.0}, nil, air},
          {{4.0, -3.0, -4.0}, swing, air}
        ],
        input <- [@punch, @kick] do
      me = %{fighter() | velocity: velocity, action: action, grounded: action == nil}
      bodies = %{me: me, you: target({0.5, 0.0, -1.0})}
      hit = bodies |> step(%{me: input}, terrain) |> step(%{}, terrain) |> step(%{}, terrain)
      assert [%Hit{}] = taken(hit.you)

      still = step(%{me: me}, %{}, terrain).me
      struck = step(%{me: me}, %{me: input}, terrain).me
      assert {struck.position, struck.velocity} == {still.position, still.velocity}
      assert (struck.action && struck.action.kind) == (still.action && still.action.kind)
    end
  end

  test "punches that land in a row switch arms, and a miss or a pause begins again" do
    side = fn all -> memory(all.me, Punch).side end
    # The target comes back to its place each time.
    again = fn all, input -> press(%{all | you: target()}, input) |> steps(8) end

    for {hand, main, other} <- [{false, :right, :left}, {true, :left, :right}] do
      punch = %{@punch | left_handed: hand}
      away = %{punch | yaw: :math.pi()}
      one = again.(%{me: fighter(), you: target()}, punch)
      two = again.(one, punch)
      three = again.(two, punch)
      assert Enum.map([one, two, three], side) == [main, other, main]

      missed = again.(two, away)
      assert side.(missed) == main
      assert side.(again.(missed, punch)) == main
      assert side.(again.(steps(one, 60), punch)) == main
    end
  end

  test "a kick comes more often from the main side, and the side changes nothing" do
    kicks =
      for x <- 1..400 do
        me = fighter([%Kick{}], {x / 97, 0.0, 0.5})
        charging = step(%{me: me, you: target({x / 97, 0.0, -1.0})}, %{me: @kick})
        side = memory(charging.me, Kick).side
        # The same side all the way.
        held = step(charging, %{me: @kick})
        assert memory(held.me, Kick).side == side
        [%Hit{} = hit] = held |> step() |> step() |> Map.fetch!(:you) |> taken()
        {side, {hit.part, Float.round(hit.harm, 9), hit.speed}}
      end

    right = Enum.count(kicks, &match?({:right, _}, &1))
    assert right in 220..310
    assert kicks |> Enum.map(&elem(&1, 1)) |> Enum.uniq() |> length() == 1
  end

  test "the poses follow the strike, also during the action of another ability" do
    poses =
      Map.new(
        [:punch, :kick_charge, :kick_charge_left, :kick, :kick_left],
        &{"#{&1}", "test:#{&1}"}
      )

    me = %{fighter() | poses: poses}
    assert State.snapshot(step(%{me: me}, %{me: @punch}).me).pose.id == "test:punch"

    charging = step(%{me: me}, %{me: @kick})
    assert %{id: "test:kick_charge" <> side, part: +0.0} = State.snapshot(charging.me).pose
    assert State.snapshot(step(charging).me).pose.id == "test:kick" <> side

    swing = %Wyram.Character.Action{kind: :swing, owner: Wyram.Ability.Swing, phase: :swing}

    assert State.snapshot(step(%{me: %{me | action: swing}}, %{me: @punch}).me).pose.id ==
             "test:punch"
  end

  test "a strike touches a body exactly when a point of the line comes that close" do
    :rand.seed(:exsss, {2026, 12, 26})
    between = fn low, high -> low + :rand.uniform() * (high - low) end
    from = {0.0, 0.0, 0.0}

    outcomes =
      for _ <- 1..3000 do
        strike = %Strike{reach: between.(0.1, 4.0), width: between.(0.0, 0.5)}
        look = Vector.look(between.(-3.1, 3.1), between.(-1.5, 1.5))

        you = %{
          target({between.(-2.0, 2.0), between.(-2.5, 1.0), between.(-2.0, 2.0)})
          | height: between.(0.6, 1.8)
        }

        point = Strike.touch(strike, from, look, you)

        nearest =
          Enum.min(for(n <- 0..400, do: gap(Vector.scale(look, strike.reach * n / 400), you)))

        cond do
          nearest <= strike.width -> assert point
          nearest > strike.width + 0.011 -> refute point
          true -> :edge
        end

        if point, do: assert(gap(point, you) <= 1.0e-9)
        point != nil
      end

    assert Enum.count(outcomes, & &1) in 200..2800
  end

  # How far a point is outside of a body, along the axis where that is most.
  defp gap({a, b, c}, %{position: {x, y, z}, radius: r, height: h}),
    do: Enum.max([abs(a - x) - r, abs(c - z) - r, y - b, b - y - h, 0.0])
end
