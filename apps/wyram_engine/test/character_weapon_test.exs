defmodule Wyram.CharacterWeaponTest do
  use ExUnit.Case, async: true
  alias Wyram.Ability.{Kick, Punch, Roll, Vector, Walk}
  alias Wyram.Character.{Body, Definition, Hit, Input, Model, State, Step, Strike, Style, Weapon}
  alias Wyram.Engine.Characters
  alias Wyram.Item
  alias Wyram.TestTerrain

  # Remembers every hit.
  defmodule Tally do
    use Wyram.Ability, settings: [], state: []
    @impl true
    def settle(%{hits: hits, state: taken} = turn), do: %{turn | state: taken ++ hits}
  end

  # A light strike of a plugin's own, which acts for as long as it swings.
  defmodule Whip do
    use Wyram.Ability, settings: [], state: %{drawn: false}, drawn: %{drawn: true}
    @impl true
    def update(turn),
      do: if(turn.input.punching, do: Turn.start(turn, :whip, duration: 1.0), else: turn)
  end

  @punch %{Input.idle() | punching: true}
  @kick %{Input.idle() | kicking: true}
  @box %{center: [0.0, 0.5, 0.0], size: [0.1, 1.0, 0.1], color: [200, 200, 200]}
  @hands %Style{
    id: "test:hands",
    abilities: [%Punch{}, %Kick{}],
    poses: %{"punch" => "test:punch"}
  }
  @carried %{arm: [[48, -10, -50], [58, 0, 0], [-82, 75, 76]], raise: 6}
  @string %{ends: [[0, 1, 0], [0, -1, 0]], rest: [0, 0, 0], drawn: [0, 0, 1], color: [1, 2, 3]}
  @sword %Weapon{
    id: "test:sword",
    boxes: [@box],
    style: %Style{
      id: "test:blade",
      abilities: [
        %Punch{
          hand: :main,
          reach: 2.75,
          width: 0.15,
          arc: 90.0,
          kind: :cut,
          harm: 0.25,
          moves: %{},
          cooldown: 0.5
        },
        %Kick{hand: :main, reach: 2.75, arc: 120.0, kind: :cut, harm: 0.5, moves: %{}}
      ],
      poses: %{
        "punch" => "test:slash",
        "punch_left" => "test:slash_left",
        "punch_back" => "test:slash_back",
        "punch_back_left" => "test:slash_back_left"
      }
    }
  }

  defp whip,
    do: %Weapon{
      id: "test:whip",
      boxes: [@box],
      style: %Style{id: "test:lash", abilities: [struct!(Whip)]}
    }

  defp ground, do: TestTerrain.solid(fn {_, y, _} -> y < 0 end)

  defp fighter(weapon \\ nil) do
    creature = %{definition() | abilities: [%Tally{}, %Walk{}], weapon: weapon}
    %{State.new(creature) | grounded: true}
  end

  defp definition,
    do: %Definition{body: %Body{}, style: @hands, position: {0.5, 0.0, 0.5}, pitch: 0.0}

  defp target(position),
    do: %{State.new(%Body{}, [%Tally{}], position) | grounded: true, pitch: 0.0}

  defp step(bodies, inputs \\ %{}) do
    entries = for {id, body} <- bodies, do: {id, body, Map.get(inputs, id, Input.idle())}
    {:ok, next} = Step.advance(entries, ground())
    next
  end

  defp steps(bodies, count, inputs \\ %{}),
    do: Enum.reduce(1..count//1, bodies, fn _, bodies -> step(bodies, inputs) end)

  defp press(bodies, input), do: bodies |> step(%{me: input}) |> step()
  defp taken(body), do: Enum.find(body.abilities, &(&1.ability == Tally)).state
  defp memory(body, ability), do: Enum.find(body.abilities, &(&1.ability == ability)).state
  defp rested(body), do: steps(%{me: body}, 60).me
  defp pose(body), do: State.snapshot(body).pose[:id]

  test "the floor and a wall that a body touches are no cover for it" do
    size = %{radius: 0.375, height: 1.375, eye_height: 1.125}
    terrain = TestTerrain.solid(fn {x, y, _} -> y < 0 or x > 0 end)
    you = Map.merge(target({0.625, 0.0, 0.5}), size)
    strike = %Strike{reach: 2.75, width: 0.15}

    # Steeply down through the feet, and ahead into the wall right behind the body.
    for {from, yaw, pitch} <- [
          {{0.625, 1.12, 0.16}, :math.pi(), -1.4524},
          {{-0.9, 0.0, 0.3}, :math.pi() / 2, 0.0}
        ] do
      me = %{Map.merge(fighter(), size) | position: from, yaw: yaw, pitch: pitch}

      for shape <- [strike, %{strike | aim: :low}], shape.aim == :look or pitch == 0.0 do
        {eyes, look} = Strike.line(shape, me, you)
        {x, y, z} = point = Strike.touch(shape, eyes, look, you)
        assert x > 0.25 and x < 1.0 and y > 0.0 and z > 0.125
        ray = {:ray, eyes, Vector.sub(point, eyes)}
        assert {:ok, [{_, nil, false}]} = terrain.([ray])
      end
    end
  end

  # Somebody at this angle to the right, seen from the fighter.
  defp at(degrees, far) do
    angle = degrees * :math.pi() / 180
    {0.5 + :math.sin(angle) * far, 0.0, 0.5 - :math.cos(angle) * far}
  end

  test "a slash hits everyone in its arc once, and nobody else" do
    bodies = %{
      me: rested(fighter(@sword)),
      ahead: target(at(0, 2.0)),
      right: target(at(40, 2.0)),
      left: target(at(-40, 2.0)),
      beside: target(at(90, 1.5)),
      behind: target(at(180, 1.5)),
      far: target(at(20, 4.0))
    }

    hit = press(bodies, @punch)

    assert for({id, body} <- hit, taken(body) != [], do: id) |> Enum.sort() == [
             :ahead,
             :left,
             :right
           ]

    assert [%Hit{kind: :cut, part: :head, harm: harm}] = taken(hit.ahead)
    assert_in_delta harm, 0.5, 1.0e-9
    assert length(taken(steps(hit, 30).ahead)) == 1
  end

  test "an arc is the thrust along the line in it that comes closest to a target" do
    :rand.seed(:exsss, {1, 2, 3})

    for _ <- 1..800 do
      arc = Enum.random([0.0, 30.0, 90.0, 200.0, 360.0])
      yaw = :rand.uniform() * 40 - 20
      me = %{fighter() | yaw: yaw, pitch: :rand.uniform() - 0.5}
      you = target(at(:rand.uniform() * 360, 0.6 + :rand.uniform() * 3))
      strike = %Strike{reach: 2.5, width: 0.2, arc: arc, harm: 0.1}
      {from, look} = Strike.line(strike, me, you)
      assert_in_delta Vector.size(look), 1.0, 1.0e-9
      half = arc / 2 * :math.pi() / 180

      # What thrusts at many angles in the arc say, up to the distance between two of them.
      gaps =
        for part <- -50..50 do
          way = Vector.look(yaw + half * part / 50, me.pitch)
          {way, middle_gap(from, way, you)}
        end

      {_, best} = Enum.min_by(gaps, &elem(&1, 1))
      assert middle_gap(from, look, you) <= best + 1.0e-9
      # And it stays inside of the arc.
      {ahead, side} = turned(look, yaw)
      assert abs(:math.atan2(side, ahead)) <= half + 1.0e-6
    end
  end

  defp turned({x, _, z}, yaw) do
    {:math.sin(yaw) * x - :math.cos(yaw) * z, :math.cos(yaw) * x + :math.sin(yaw) * z}
  end

  # The angle between a direction and the middle of a body, seen from above.
  defp middle_gap({x, _, z}, {way_x, _, way_z}, %{position: {to_x, _, to_z}}) do
    {dx, dz} = {to_x - x, to_z - z}
    -(way_x * dx + way_z * dz) / :math.sqrt(way_x * way_x + way_z * way_z)
  end

  test "slashes that land in a row swing back and forth from the main hand" do
    bodies = %{me: rested(fighter(@sword)), you: %{target(at(0, 1.5)) | combat: anchored()}}

    for {left, forth, back} <- [
          {false, "test:slash", "test:slash_back"},
          {true, "test:slash_left", "test:slash_back_left"}
        ] do
      press = %{@punch | left_handed: left}

      {poses, _} =
        Enum.map_reduce(1..4, bodies, fn _, bodies ->
          struck = step(bodies, %{me: press})
          near = put_in(steps(struck, 30).you.position, at(0, 1.5))
          {pose(struck.me), put_in(near.you.velocity, {0.0, 0.0, 0.0})}
        end)

      assert poses == [forth, back, forth, back]
    end

    # Without a hit each begins from the front again.
    alone = %{me: bodies.me}
    missed = alone |> step(%{me: @punch}) |> steps(30) |> step(%{me: @punch})
    assert pose(missed.me) == "test:slash"
  end

  defp anchored, do: State.new(%Body{}, [], {0.0, 0.0, 0.0}).combat

  test "a weapon that was just drawn begins on its cooldown, and so do the hands after it" do
    bodies = %{me: rested(fighter()), you: target(at(0, 1.5))}
    full = fn weapon -> bodies.me |> State.hold(weapon) |> rested() end
    harm = fn me -> press(%{bodies | me: me}, @punch).you |> taken() |> hd() |> Map.get(:harm) end

    # A key can only come up in the step after the draw, and one step of the cooldown passes in it.
    drawn = fn me, weapon -> step(%{me: State.hold(me, weapon)}).me end
    assert_in_delta harm.(drawn.(bodies.me, @sword)), 0.2 * harm.(full.(@sword)), 0.003
    assert_in_delta harm.(drawn.(full.(@sword), nil)), 0.2 * harm.(bodies.me), 0.003

    # Holding the same one again changes nothing at all.
    armed = full.(@sword)
    assert State.hold(armed, @sword) == armed
    assert State.hold(bodies.me, nil) == bodies.me
  end

  test "no order of switches and presses beats staying with the weapon" do
    :rand.seed(:exsss, {4, 5, 6})
    sum = fn bodies -> bodies.you |> taken() |> Enum.map(& &1.harm) |> Enum.sum() end
    stone = %Body{weight: 100.0}

    you = %{State.new(stone, [%Tally{}], at(0, 1.2)) | grounded: true, pitch: 0.0}
    start = %{me: rested(fighter(@sword)), you: you}

    for _ <- 1..15 do
      {switching, staying} =
        Enum.reduce(1..50, {start, start}, fn _, {switching, staying} ->
          input = %{me: Enum.random([@punch, Input.idle(), Input.idle()])}
          weapon = Enum.random([@sword, @sword, @sword, @sword, nil])
          switched = update_in(switching.me, &State.hold(&1, weapon))
          {step(switched, input), step(staying, input)}
        end)

      # A drawn sword takes no key that is still down, so the other one can only be ahead.
      assert sum.(step(switching)) <= sum.(step(staying)) + 1.0e-9
    end
  end

  test "switching drops a charge, and its key has to come up first" do
    bodies = %{me: rested(fighter(@sword)), you: target(at(0, 1.5))}
    charged = steps(bodies, 45, %{me: @kick})
    assert memory(charged.me, Kick).charged == 0.8

    switched = update_in(charged.me, &State.hold(&1, nil))
    held = steps(switched, 20, %{me: @kick})
    assert memory(held.me, Kick).charged == nil
    assert held |> steps(3) |> Map.fetch!(:you) |> taken() == []

    again = held |> step() |> step(%{me: @kick})
    assert memory(again.me, Kick).charged == 0.0
  end

  test "a style of a plugin takes the place of the hands, and its action ends with it" do
    armed = State.hold(rested(fighter()), whip())
    assert Enum.map(armed.abilities, & &1.ability) == [Whip, Tally, Walk]
    assert memory(armed, Whip) == %{drawn: true}
    swings = step(%{me: armed}, %{me: @punch}).me
    assert %{kind: :whip, owner: Whip} = swings.action

    sheathed = State.hold(swings, nil)
    assert sheathed.action == nil
    assert Enum.map(sheathed.abilities, & &1.ability) == [Punch, Kick, Tally, Walk]

    # What the creature does by itself goes on.
    rolling = put_in(swings.action.owner, Roll)
    assert State.hold(rolling, @sword).action == rolling.action
  end

  test "a creature shows what it holds and its poses, and keeps both somewhere else" do
    assert State.snapshot(fighter()).weapon == nil
    armed = fighter(@sword)
    assert State.snapshot(armed).weapon == "test:sword"
    assert pose(step(%{me: rested(fighter())}, %{me: @punch}).me) == "test:punch"
    assert pose(step(%{me: rested(armed)}, %{me: @punch}).me) == "test:slash"

    moved = State.teleport(armed, {3.0, 0.0, 3.0}, {0.0, 0.0}, 1)
    assert State.snapshot(moved).weapon == "test:sword"
    assert memory(moved, Punch) == %{memory(moved, Punch) | since: 60.0, held: false}
    assert State.hold(moved, nil).abilities |> hd() |> Map.fetch!(:settings) == %Punch{}
  end

  test "wrong weapons and styles say what is wrong" do
    assert Weapon.validate(@sword) == :ok
    assert Weapon.validate(%{@sword | second_grip: [0, -0.2, 0]}) == :ok
    assert Weapon.validate(%{@sword | string: @string}) == :ok
    assert Weapon.validate(%{@sword | carried: @carried}) == :ok
    assert Definition.validate(%{definition() | weapon: @sword}) == :ok

    for {weapon, message} <- [
          {%{@sword | boxes: []}, "1 to 16 boxes"},
          {%{@sword | boxes: [%{@box | size: [0, 1, 1]}]}, "1 to 16 boxes"},
          {%{@sword | second_grip: [0, 9, 0]}, "second grip"},
          {%{@sword | second_grip: 1}, "second grip"},
          {%{@sword | carried: %{arm: [[1, 2, 3]], raise: 0}}, "carried"},
          {%{@sword | carried: %{arm: [[1, 2, 3], [1, 2, 3], [1, 2]], raise: 0}}, "carried"},
          {%{@sword | carried: %{arm: @carried.arm, raise: 99}}, "carried"},
          {%{@sword | string: %{@string | ends: [[0, 1, 0]]}}, "string"},
          {%{@sword | string: %{@string | drawn: [0, 0, 9]}}, "string"},
          {%{@sword | string: %{@string | color: [1, 2, 300]}}, "string"},
          {%{@sword | string: Map.put(@string, :more, 1)}, "string"},
          {%{@sword | style: nil}, "invalid style"},
          {put_in(@sword.style.abilities, [%Punch{arc: 400.0}]), "arc"},
          {put_in(@sword.style.abilities, [%Punch{}, %Punch{}]), "more than once"},
          {put_in(@sword.style.poses, %{punch: "x"}), "poses"}
        ] do
      assert {:error, text} = Weapon.validate(weapon)
      assert text =~ message
    end

    both = %{definition() | abilities: [%Punch{}]}
    assert {:error, text} = Definition.validate(both)
    assert text =~ "more than once"
    assert {:error, _} = Definition.validate(%{both | style: nil, weapon: @sword})
  end

  describe "the player" do
    setup do
      test = self()

      options = [
        name: nil,
        tick: false,
        definitions: [
          %{definition() | id: "player", model: Model.fallback().id, inventory: true}
        ],
        weapons: [@sword, whip()],
        blocks: %{"test:stone" => 7},
        items: [
          %Item{id: "test:sword", stack: 1, traits: [%Item.Strikes{weapon: "test:sword"}]},
          %Item{id: "test:whip", stack: 1, traits: [%Item.Strikes{weapon: "test:whip"}]},
          %Item{id: "test:stone", traits: [%Item.Places{block: "test:stone"}]}
        ],
        allowed: fn _, _, _ -> :ok end,
        collision: ground(),
        edit: fn position, id, _ -> send(test, {:edit, position, id}) end,
        publish: fn _ -> :ok end
      ]

      {:ok, server} = Characters.start_link(options)
      Characters.connect(server)
      # The sword, the whip and the block lie in the slots 1, 2 and 3. The one before is empty.
      for item <- 0..2, do: Characters.take(item, item + 1, server)
      %{server: server}
    end

    defp send_input(server, sequence, fields) do
      base = %{"sequence" => sequence, "epoch" => Characters.snapshot(server).epoch}
      look = %{"forward" => 0, "right" => 0, "yaw" => 0.0, "pitch" => 0.0}
      keys = %{"running" => false, "jump" => false}
      Characters.input(Enum.reduce([look, keys, fields], base, &Map.merge(&2, &1)), server)
    end

    defp held(server) do
      send(server, :tick)
      Characters.snapshot(server).weapon
    end

    test "holds what is in the selected slot, also with a menu open or in another place",
         context do
      %{server: server} = context
      assert held(server) == nil
      send_input(server, 1, %{"slot" => 1})
      assert held(server) == "test:sword"
      send_input(server, 2, %{"slot" => 1, "cancel_actions" => true})
      assert held(server) == "test:sword"
      :ok = Characters.teleport(3.5, 1.7, 3.5, 0.0, 0.0, server)
      assert held(server) == "test:sword"
      send_input(server, 3, %{"slot" => 2})
      assert held(server) == "test:whip"

      # A packet without sense changes nothing.
      for {slot, sequence} <- Enum.zip([9, -1, "1", nil], 4..7),
          do: send_input(server, sequence, %{"slot" => slot})

      assert held(server) == "test:whip"
      # The slot decides, whatever comes into it.
      Characters.move(2, 1, server)
      assert held(server) == "test:sword"
      send_input(server, 8, %{"slot" => 3})
      assert held(server) == nil
    end

    test "changes no block with a weapon in the hand", %{server: server} do
      Characters.edit({0, 0, -1}, nil, server)
      assert_receive {:edit, {0, 0, -1}, 0}

      # From the moment the client says so, whether or not a step came in between.
      send_input(server, 1, %{"slot" => 1})
      for slot <- [nil, 1, 3], do: Characters.edit({0, 0, -1}, slot, server)
      held(server)
      for slot <- [nil, 1, 3], do: Characters.edit({0, 0, -1}, slot, server)
      send_input(server, 2, %{})
      Characters.edit({5, 0, 0}, 3, server)
      assert_receive {:edit, {5, 0, 0}, 7}
      refute_received {:edit, _, _}
    end
  end
end
