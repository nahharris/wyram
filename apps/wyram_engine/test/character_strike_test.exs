defmodule Wyram.CharacterStrikeTest do
  use ExUnit.Case, async: true
  alias Wyram.Ability.{Blow, Hang, Kick, Punch, Vector}
  alias Wyram.Character.{Body, Hit, Input, Posture, State, Step, Strike, Style, Turn, Weapon}
  alias Wyram.TestTerrain

  # Remembers every hit and does nothing about it.
  defmodule Tally do
    use Wyram.Ability, settings: [], state: []
    @impl true
    def settle(%{hits: hits, state: taken} = turn), do: %{turn | state: taken ++ hits}
  end

  # Carries the creature through the air, as a rope does.
  defmodule Rope do
    use Wyram.Ability, settings: [], state: nil
    @impl true
    def move(turn), do: Turn.move(turn, carried: true)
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

  # A body in each movement, on its way to a target in front of it or below.
  @slide %Wyram.Character.Action{kind: :slide, owner: Wyram.Ability.Slide}
  @roll %Wyram.Character.Action{kind: :roll, owner: Wyram.Ability.Roll}
  @moves [:stand, :run, :air, :slide, :crawl, :roll, :rope]

  defp moving(movement, abilities \\ [%Punch{}, %Kick{}]) do
    me = fighter(abilities)

    case movement do
      :stand ->
        me

      :run ->
        %{me | velocity: {0.0, 0.0, -9.0}}

      :air ->
        %{me | velocity: {0.0, -4.0, -2.0}, grounded: false, position: {0.5, 2.4, -0.6}}

      :slide ->
        %{me | velocity: {0.0, 0.0, -9.0}, action: @slide}

      :crawl ->
        elem(Posture.change(me, :prone), 0)

      :rope ->
        %{
          fighter([%Rope{} | abilities])
          | velocity: {0.0, 0.0, -9.0},
            carried: true,
            grounded: false
        }

      :roll ->
        %{step(%{me: %{me | action: @roll}}).me | action: nil, velocity: {0.0, 0.0, 0.0}}
    end
  end

  defp space(movement) when movement in [:air, :rope], do: TestTerrain.solid(fn _ -> false end)
  # Whoever lies stays down without room to rise.
  defp space(:crawl), do: TestTerrain.solid(fn {_, y, z} -> y < 0 or (y == 1 and z >= 0) end)
  defp space(_movement), do: ground()

  test "each movement gives its own light and heavy attack, and both land" do
    for input <- [@punch, @kick] do
      hits =
        for movement <- @moves do
          # A light kick in the air goes ahead, and a stomp goes down.
          aside = if movement == :air and input == @punch, do: {0.5, 2.2, -2.0}, else: @ahead
          terrain = space(movement)
          bodies = %{me: moving(movement), you: target(aside)}
          hit = bodies |> step(%{me: input}, terrain) |> step(%{}, terrain) |> step(%{}, terrain)
          assert [%Hit{speed: gain, push: {_, up, z}} = hit] = taken(hit.you)

          {hit.part, Float.round(hit.harm / gain, 6), Float.round(z / gain, 6),
           Float.round(up / gain, 6)}
        end

      assert length(Enum.uniq(hits)) == length(@moves)
    end
  end

  test "an attack leaves the movement alone, except for the leap of a flying kick" do
    for movement <- @moves, input <- [@punch, @kick] do
      terrain = space(movement)

      go = fn input ->
        step(step(%{me: moving(movement)}, %{me: input}, terrain), %{}, terrain).me
      end

      {still, struck} = {go.(Input.idle()), go.(input)}
      assert (struck.action && struck.action.kind) == (still.action && still.action.kind)

      if {movement, input} == {:run, @kick} do
        assert elem(struck.velocity, 1) > 0 and not struck.grounded
        assert elem(struck.velocity, 2) == elem(still.velocity, 2)
      else
        assert {struck.position, struck.velocity} == {still.position, still.velocity}
      end
    end
  end

  test "the movement alone picks the attack, by one rule for any creature" do
    pick = fn body, fields, rolled ->
      settings = struct(%Punch{run_speed: 7.0, after_roll: 0.4}, fields)
      turn = %Turn{ability: Punch, creature: body, input: Input.idle(), settings: settings}
      Blow.movement(%{turn | action: body.action}, rolled)
    end

    for movement <- @moves do
      rolled = if movement == :roll, do: 0.4, else: 0.41
      assert pick.(moving(movement), [], rolled) == movement
      # A creature without an attack for a movement strikes as if it stood.
      assert pick.(moving(movement), [moves: %{}], rolled) == :stand
    end

    run = &%{fighter() | velocity: {0.0, 0.0, &1}}
    assert pick.(run.(-6.9), [], 60.0) == :stand
    # Only running to where it looks counts.
    assert pick.(run.(9.0), [], 60.0) == :stand
    assert pick.(run.(-6.9), [run_speed: 6.5], 60.0) == :run

    # A roll ends flat on the ground. That is no crawl yet, unless the key for it is down.
    assert pick.(%{moving(:crawl) | position: {0.5, 0.0, 0.0}}, [], 0.02) == :roll

    for kind <- [:swim, :fly] do
      wet = %{moving(:air) | action: %{@slide | kind: kind}}
      assert pick.(wet, [], 0.0) == :stand
    end
  end

  test "a movement that the settings leave out strikes as if the creature stood" do
    hit = fn moves ->
      press(%{me: moving(:run, [%Punch{moves: moves}]), you: target()}, @punch)
    end

    assert [%Hit{push: {_, _, plain}, speed: gain}] = taken(hit.(%{}).you)
    assert_in_delta plain, -2.5 * gain, 1.0e-9
    # What a movement doesn't name is that of standing.
    assert [%Hit{harm: harm, push: {_, _, push}}] = taken(hit.(%{run: %{push: 9.0}}).you)
    assert_in_delta push, -9.0 * gain, 1.0e-9
    assert_in_delta harm, 0.1 * gain, 1.0e-9
  end

  test "a sweep meets the legs, wherever the creature looks up or down" do
    for pitch <- [-1.0, 0.0, 1.2] do
      hit = press(%{me: moving(:slide), you: target()}, %{@punch | pitch: pitch})
      assert [%Hit{part: :legs, push: {_, up, _}}] = taken(hit.you)
      assert up > 4
    end
  end

  test "a stomp stays ready until it lands once, on whoever is below" do
    empty = space(:air)
    below = target({0.5, 0.0, 0.5})
    me = %{moving(:air) | position: {0.5, 6.0, 0.5}, velocity: {0.0, 0.0, 0.0}}
    released = %{me: me, you: below} |> step(%{me: @kick}, empty) |> step(%{}, empty)
    assert memory(released.me, Kick).stomp != nil

    # The target would fall too, so it stays where it is.
    fallen =
      Enum.reduce(1..45, released, fn _, all ->
        you = %{all.you | position: below.position, velocity: below.velocity}
        step(%{all | you: you}, %{}, empty)
      end)

    assert elem(fallen.me.position, 1) < 0
    # The head is the first that the boots meet, and falling makes it harder.
    assert [%Hit{part: :head, speed: gain}] = taken(fallen.you)
    assert gain > 1.0
    assert memory(fallen.me, Kick).stomp == nil
  end

  test "the ground, a rope and a menu end a stomp" do
    empty = space(:air)
    stomping = step(step(%{me: moving(:air)}, %{me: @kick}, empty), %{}, empty).me
    {x, y, z} = stomping.position
    # Someone right below, whom a stomp meets.
    below = target({x, y - 1.9, z})
    assert [_] = step(%{me: stomping, you: below}, %{}, empty).me.combat.landed

    for {me, input} <- [
          {%{stomping | grounded: true}, Input.idle()},
          {%{stomping | carried: true}, Input.idle()},
          {stomping, %{Input.idle() | cancel_actions: true}}
        ] do
      ended = step(%{me: me, you: below}, %{me: input}, empty).me
      assert memory(ended, Kick).stomp == nil and ended.combat.landed == []
    end
  end

  test "a press during a roll waits for its end and gives the attack out of a roll" do
    rolls = fn all -> put_in(all.me.action, @roll) end
    ended = fn all -> put_in(all.me.action, nil) end

    for {input, lift} <- [{@punch, 7.0}, {@kick, 3.6}] do
      pressed = %{me: fighter(), you: target()} |> rolls.() |> step(%{me: input})
      later = pressed |> rolls.() |> step() |> rolls.() |> step()
      assert taken(later.you) == []
      assert [%Hit{push: {_, up, _}}] = taken(steps(ended.(later), 4).you)
      assert_in_delta up, lift, 1.0e-6
    end

    # A key held all the way through begins its charge after the roll.
    charging = step(%{me: fighter(), you: target()}, %{me: @kick})
    held = charging |> rolls.() |> step(%{me: @kick})
    assert %{charged: nil, waits: true} = memory(held.me, Kick)
    assert memory(step(ended.(held), %{me: @kick}).me, Kick).charged == 0.0
  end

  test "each attack asks for its own poses, on both sides" do
    entry = fn me, %ability{} -> Enum.find(me.abilities, &(&1.ability == ability)) end

    names = fn ability, input ->
      for movement <- @moves, x <- 1..12 do
        terrain = space(movement)
        %{position: {_, y, z}} = me = moving(movement, [ability])
        pressed = step(%{me: %{me | position: {x / 97, y, z}}}, %{me: input}, terrain).me
        released = step(%{me: pressed}, %{}, terrain).me
        for me <- [pressed, released], pose = entry.(me, ability).pose, do: elem(pose, 0)
      end
      |> List.flatten()
      |> Enum.uniq()
      |> Enum.sort()
    end

    assert names.(%Punch{}, @punch) ==
             ~w(air_kick air_kick_left crawl_punch crawl_punch_left leg_sweep leg_sweep_left punch rope_kick rope_kick_left
                shoulder shoulder_left uppercut uppercut_left)a

    assert names.(%Kick{}, @kick) ==
             ~w(crawl_kick crawl_kick_charge crawl_kick_charge_left crawl_kick_left
                flying_kick flying_kick_charge flying_kick_charge_left flying_kick_left kick kick_charge kick_charge_left
                kick_left rising_kick rising_kick_charge rising_kick_charge_left rising_kick_left
                stomp stomp_charge stomp_charge_left stomp_left swing_kick swing_kick_charge
                swing_kick_charge_left swing_kick_left two_foot_kick two_foot_kick_charge
                two_foot_kick_charge_left two_foot_kick_left)a
  end

  test "settings for movements are checked by name and by value" do
    assert %Punch{} = Wyram.Ability.new!(Punch, %{moves: %{run: %{push: 9.0}, air: %{}}})
    assert %Kick{} = Wyram.Ability.new!(Kick, %{moves: %{run: %{leap: 2.0}}})

    for moves <- [
          %{fall: %{}},
          %{run: %{speed: 1.0}},
          %{run: %{push: -1.0}},
          %{run: %{aim: :up}},
          %{run: %{leap: 2.0}},
          %{run: 3},
          [run: %{}],
          nil
        ] do
      assert_raise ArgumentError, ~r/moves must be a map with some of :rope/, fn ->
        Wyram.Ability.new!(Punch, %{moves: moves})
      end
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
        [
          :punch,
          :rope_kick,
          :rope_kick_left,
          :leg_sweep,
          :leg_sweep_left,
          :kick_charge,
          :kick_charge_left,
          :kick,
          :kick_left
        ],
        &{"#{&1}", "test:#{&1}"}
      )

    me = %{fighter() | poses: poses}
    assert State.snapshot(step(%{me: me}, %{me: @punch}).me).pose.id == "test:punch"

    charging = step(%{me: me}, %{me: @kick})
    assert %{id: "test:kick_charge" <> side, part: +0.0} = State.snapshot(charging.me).pose
    assert State.snapshot(step(charging).me).pose.id == "test:kick" <> side

    assert "test:rope_kick" <> _ =
             State.snapshot(step(%{me: %{me | carried: true, grounded: false}}, %{me: @punch}).me).pose.id

    # The slide is an action of someone else, and the sweep shows all the same.
    sliding = step(%{me: %{me | action: @slide}}, %{me: @punch}).me
    assert sliding.action != nil and State.snapshot(sliding).pose.id =~ "test:leg_sweep"
  end

  test "a heavier weapon shows its strikes for longer, and lands them just as soon" do
    poses = Map.new([:punch, :kick_charge, :kick], &{"#{&1}", "test:#{&1}"})

    [light, heavy] =
      for weight <- [1.0, 2.0] do
        abilities = [%Punch{hand: :main, weight: weight}, %Kick{hand: :main, weight: weight}]
        me = %{fighter(abilities) | poses: poses}
        punched = step(%{me: me, you: target()}, %{me: @punch})
        kicked = step(step(%{me: me, you: target()}, %{me: @kick}))

        for all <- [punched, kicked] do
          assert all.me.combat.landed != []
          State.snapshot(all.me).pose
        end
      end

    for {short, long} <- Enum.zip(light, heavy) do
      assert short.id == long.id
      assert_in_delta long.seconds, 2 * short.seconds, 1.0e-9
    end
  end

  test "a charge that begins shows at once, also right after a light strike" do
    poses = Map.new([:punch, :kick_charge], &{"#{&1}", "test:#{&1}"})
    abilities = [%Punch{hand: :main, weight: 4.0}, %Kick{hand: :main}]
    punched = step(%{me: %{fighter(abilities) | poses: poses}}, %{me: @punch})
    assert State.snapshot(punched.me).pose.id == "test:punch"
    assert State.snapshot(step(punched, %{me: @kick}).me).pose.id == "test:kick_charge"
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

  test "a level spin hits everybody around once, wherever the look goes, and pushes them away" do
    spin = %Kick{
      charge: 0.02,
      harm: 0.5,
      push: 8.0,
      reach: 2.75,
      width: 0.45,
      arc: 360.0,
      aim: :level
    }

    around = for at <- 0..23, do: {at, at * :math.pi() / 12}

    ring = fn far, up ->
      Map.new(around, fn {at, turn} ->
        {at, target({0.5 + far * :math.sin(turn), up, 0.5 - far * :math.cos(turn)})}
      end)
    end

    spun = fn bodies, terrain, yaw, pitch ->
      kick = %{@kick | yaw: yaw, pitch: pitch}
      bodies = Map.put(bodies, :me, fighter([spin]))
      bodies = Enum.reduce(1..2, bodies, fn _, bodies -> step(bodies, %{me: kick}, terrain) end)
      released = %{Input.idle() | yaw: yaw, pitch: pitch}
      bodies |> step(%{me: released}, terrain) |> step(%{}, terrain) |> step(%{}, terrain)
    end

    for yaw <- [0.0, 2.0, -3.1], pitch <- [-1.5, 0.0, 1.5], far <- [0.7, 3.0], up <- [0.0, 0.9] do
      bodies = spun.(ring.(far, up), ground(), yaw, pitch)

      for {at, turn} <- around do
        assert [%Hit{part: part, push: {x, _, z}}] = taken(bodies[at])
        assert part != :head
        assert_in_delta x, 8.0 * :math.sin(turn), 1.0e-6
        assert_in_delta z, -8.0 * :math.cos(turn), 1.0e-6
      end
    end

    # Nobody who is too far away, and nobody behind a wall in the north.
    assert Enum.all?(around, fn {at, _} ->
             taken(spun.(ring.(4.0, 0.0), ground(), 0.0, 0.0)[at]) == []
           end)

    wall = TestTerrain.solid(fn {x, y, z} -> y < 0 or (z == -1 and y < 3 and x in -3..3) end)
    bodies = spun.(ring.(2.8, 0.0), wall, 0.0, 0.0)
    struck = for {at, _} <- around, taken(bodies[at]) != [], do: at
    assert 12 in struck and 6 in struck and 18 in struck
    assert Enum.all?([0, 1, 2, 22, 23], &(&1 not in struck))
  end

  test "a full charge of all health kills at the body, and anything less doesn't" do
    # Below the eyes, so that no weak spot helps.
    low = fn body -> %{body | pitch: -0.35} end

    for charge <- [0.3, 0.8, 1.0, 1.7], cooldown <- [0.6, 1.3], weakest <- [0.1, 0.2, 0.3] do
      kick = %Kick{harm: 1.0, reach: 3.5, charge: charge, cooldown: cooldown, weakest: weakest}
      victim = %{State.new(%Body{}, [], {0.5, 0.0, -1.5}) | grounded: true, play_mode: :mortal}
      kick_low = %{@kick | pitch: -0.35}
      start = %{me: low.(fighter([kick])), you: victim}
      full = ceil(charge / 0.02) + 1

      release = fn held ->
        start
        |> then(&Enum.reduce(1..held, &1, fn _, all -> step(all, %{me: kick_low}) end))
        |> step(%{me: %{Input.idle() | pitch: -0.35}})
        |> step()
      end

      killed = release.(full).you
      assert killed.respawn != nil or killed.epoch > victim.epoch
      alive = release.(full - 5).you
      assert alive.respawn == nil and alive.epoch == victim.epoch
      assert alive.survival.health < 0.5
    end
  end

  describe "a strike that leaves its creature open when it lands on nobody" do
    @lunge %Kick{charge: 0.02, cooldown: 0.4, miss: 0.5}

    defp duel(kick, at \\ @ahead) do
      %{me: fighter([%Punch{cooldown: 0.4}, kick]), you: %{target(at) | combat: anchored()}}
      |> steps(5)
    end

    defp anchored, do: State.new(%Body{}, [], {0.0, 0.0, 0.0}).combat

    defp lunge(bodies),
      do: bodies |> step(%{me: @kick}) |> step(%{me: @kick}) |> step() |> put_ahead(@ahead)

    defp put_ahead(bodies, at),
      do: put_in(bodies.you, %{target(at) | combat: anchored()})

    # What the next strike does after some more steps.
    defp next(bodies, wait, input) do
      ready = bodies |> steps(wait) |> put_ahead(@ahead)
      ready = if input.kicking, do: step(ready, %{me: input}) |> step(%{me: input}), else: ready
      struck = if input.kicking, do: ready |> step() |> step(), else: press(ready, input)
      harm(struck.you)
    end

    test "is open for that time after a miss, and not after a hit" do
      far = {0.5, 0.0, -9.0}
      assert lunge(duel(@lunge, far)).me.combat.open > 0.45
      assert lunge(duel(@lunge)).me.combat.open == 0.0
      assert lunge(duel(%{@lunge | miss: 0.0}, far)).me.combat.open == 0.0

      # A wall in the way is a miss too.
      wall = TestTerrain.solid(fn {x, y, z} -> y < 0 or {x, y, z} == {0, 1, -1} end)
      behind = duel(@lunge, {0.5, 0.0, -1.7})
      held = behind |> step(%{me: @kick}, wall) |> step(%{me: @kick}, wall)
      assert step(held, %{}, wall).me.combat.open == 0.5
    end

    test "is at its weakest until then, and as strong as ever half a second later" do
      far = {0.5, 0.0, -9.0}
      {missed, hit} = {lunge(duel(@lunge, far)), lunge(duel(@lunge))}

      for wait <- [0, 10, 20], do: assert_in_delta(next(missed, wait, @punch), 0.02, 1.0e-9)
      assert_in_delta next(hit, 0, @punch), 0.1, 1.0e-9
      assert_in_delta next(missed, 31, @punch), 0.1, 1.0e-9

      # The next lunge recovers half a second later than after a hit.
      assert_in_delta next(hit, 24, @kick), 0.4, 1.0e-9
      assert next(missed, 20, @kick) <= 0.081
      assert next(missed, 32, @kick) < 0.39
      assert_in_delta next(missed, 55, @kick), 0.4, 1.0e-9
    end

    test "neither another weapon nor more clicks end it, and moving still works" do
      open = lunge(duel(@lunge, {0.5, 0.0, -9.0}))
      left = open.me.combat.open
      style = %Style{id: "test:other", abilities: [%Punch{cooldown: 0.02}]}

      other = %Weapon{
        id: "test:other",
        style: style,
        boxes: [%{center: [0, 0, 0], size: [1, 1, 1], color: [1, 2, 3]}]
      }

      # The hands it fought with before are gone, as with any style.
      bare =
        update_in(open.me.abilities, fn all ->
          Enum.reject(all, &(&1.ability in [Punch, Kick]))
        end)

      switched = update_in(bare.me, &State.hold(&1, other))
      assert switched.me.combat.open == left
      assert_in_delta next(step(switched), 10, @punch), 0.02, 1.0e-9
      assert_in_delta next(step(switched), 31, @punch), 0.1, 1.0e-9

      walk = %{Input.idle() | forward: 1.0}

      moving = %{
        open.me
        | abilities: open.me.abilities ++ fighter([%Wyram.Ability.Walk{}]).abilities
      }

      assert {_, _, z} = step(%{me: moving}, %{me: walk}).me.velocity
      assert z < 0.0

      assert State.teleport(open.me, {0.5, 0.0, 0.5}, {0.0, 0.0}, 1).combat.open == 0.0
    end

    test "never harms more than without it, however it clicks" do
      :rand.seed(:exsss, {7, 8, 9})
      heavy = %Body{weight: 100.0}

      for _ <- 1..8 do
        start = fn miss ->
          you = %{State.new(heavy, [%Tally{}], {0.5, 0.0, -1.9}) | grounded: true, pitch: 0.0}
          %{me: fighter([%Punch{cooldown: 0.3}, %{@lunge | miss: miss}]), you: you}
        end

        {plain, open} =
          Enum.reduce(1..90, {start.(0.0), start.(0.5)}, fn _, {plain, open} ->
            press = Enum.random([@punch, @kick, @kick, Input.idle(), Input.idle()])
            # Some of them look away, and miss.
            press = %{press | yaw: Enum.random([0.0, 0.0, 2.0])}
            {plain |> step(%{me: press}) |> stay(), open |> step(%{me: press}) |> stay()}
          end)

        assert harm(open.you) <= harm(plain.you) + 1.0e-9
        assert length(taken(open.you)) == length(taken(plain.you))
      end
    end

    # Whoever is pushed further away is not hit as often.
    defp stay(bodies),
      do: %{bodies | you: %{bodies.you | position: {0.5, 0.0, -1.9}, velocity: {0.0, 0.0, 0.0}}}

    test "is refused with a wrong time, also for one movement" do
      assert {:error, _} = Weapon.validate(armed(%Kick{miss: -1.0}))

      assert {:error, _} =
               Weapon.validate(armed(%Kick{moves: %{run: %{miss: 99.0}}}))

      assert :ok = Weapon.validate(armed(%Punch{moves: %{run: %{miss: 0.5}}}))
      refute Strike.valid?(%Strike{miss: nil})
    end

    defp armed(ability) do
      %Weapon{
        id: "test:armed",
        style: %Style{id: "test:armed", abilities: [ability]},
        boxes: [%{center: [0, 0, 0], size: [1, 1, 1], color: [1, 2, 3]}]
      }
    end
  end
end
