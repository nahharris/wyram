defmodule Wyram.Engine.CharacterGadgetTest do
  use ExUnit.Case, async: true

  alias Wyram.Ability.{Bounce, Fly, Hook, Jump, Punch, Walk}
  alias Wyram.Character.{Body, Definition, Gadget, Input, Model, State, Step, Style, Weapon}
  alias Wyram.Engine.Characters
  alias Wyram.Item
  alias Wyram.TestTerrain

  # Shows what it learns about its key.
  defmodule Lamp do
    use Wyram.Ability, state: %{steps: 0}

    @impl true
    def update(%{input: input, state: state} = turn) do
      seen = %{held: input.gadget, presses: input.gadget_request, yaw: input.gadget_yaw || 0.0}
      turn = put_in(turn.state.steps, state.steps + 1)
      Turn.show(turn, :lamp, Map.put(seen, :steps, state.steps))
    end
  end

  defmodule Bell do
    use Wyram.Ability

    @impl true
    def update(%{input: input} = turn),
      do: Turn.show(turn, :bell, %{presses: input.gadget_request, held: input.gadget})
  end

  # Holds an action for as long as it is worn.
  defmodule Statue do
    use Wyram.Ability

    @impl true
    def update(turn), do: if(turn.free, do: Turn.start(turn, :statue), else: turn)
    @impl true
    def move(turn), do: turn
  end

  @box %{center: [0.0, 0.0, 0.0], size: [0.1, 0.1, 0.1], color: [1, 2, 3]}
  @lamp %Gadget{id: "test:lamp", abilities: [struct!(Lamp)], boxes: [@box]}
  @bell %Gadget{id: "test:bell", abilities: [struct!(Bell)], boxes: [@box]}
  @statue %Gadget{id: "test:statue", abilities: [struct!(Statue)], boxes: [@box]}
  @hook %Gadget{
    id: "test:hook",
    abilities: [%Hook{}],
    poses: %{"shoot" => "test:throw"},
    boxes: [@box]
  }
  @sword %Weapon{
    id: "test:sword",
    style: %Style{id: "test:blade", abilities: [%Punch{hand: :main}]},
    boxes: [@box]
  }

  test "each slot sees its own key and no other" do
    # Every slot has a press count, a hold and a look of its own.
    keys = %{
      gadget_1_request: 1,
      gadget_2_request: 20,
      gadget_3_request: 300,
      gadget_1_yaw: 0.1,
      gadget_2_yaw: 0.2,
      gadget_3_yaw: 0.3,
      gadget_request: 4000,
      gadget: true
    }

    for lamp <- 0..2, bell <- 0..2, lamp != bell, down <- 1..3 do
      input = Input.idle() |> struct!(keys) |> Map.put(:"gadget_#{down}", true)
      slots = [nil, nil, nil] |> List.replace_at(lamp, @lamp) |> List.replace_at(bell, @bell)
      shown = creature() |> State.wear(slots) |> step(input) |> shown()
      counts = [1, 20, 300]

      assert shown.lamp == %{
               presses: Enum.at(counts, lamp),
               held: down == lamp + 1,
               yaw: Enum.at([0.1, 0.2, 0.3], lamp),
               steps: 0
             }

      assert shown.bell == %{presses: Enum.at(counts, bell), held: down == bell + 1}
    end

    # An ability that isn't in a slot reads what a creature decided.
    own = State.new(%Body{}, [struct!(Lamp), %Walk{}], {0.5, 0.0, 0.5})
    assert %{lamp: %{presses: 4000, held: true}} = own |> step(struct!(Input, keys)) |> shown()
  end

  test "a gadget works while it is worn, and starts anew in another slot" do
    worn = creature() |> State.wear([@lamp, nil, nil]) |> steps(5)
    assert %{lamp: %{steps: 4}} = shown(worn)
    # The other slots and the weapon leave it alone.
    others = worn |> State.wear([@lamp, nil, @bell]) |> State.hold(@sword) |> steps(1)
    assert %{lamp: %{steps: 5}, bell: _} = shown(others)
    assert %{lamp: %{steps: 6}} = others |> State.hold(nil) |> steps(1) |> shown()

    assert %{lamp: %{steps: 0}} = others |> State.wear([nil, @lamp, @bell]) |> steps(1) |> shown()
    bare = others |> State.wear([nil, nil, nil]) |> State.hold(nil)
    assert Enum.map(bare.abilities, & &1.ability) == Enum.map(creature().abilities, & &1.ability)
    assert shown(steps(bare, 1)) == %{}

    # A teleport resets it, and it stays in its slot.
    moved = State.teleport(others, {2.5, 0.0, 0.5}, {0.0, 0.0}, 1)
    input = struct!(Input, gadget_1_request: 7)
    assert %{lamp: %{steps: 0, presses: 7}} = moved |> step(input) |> shown()
  end

  test "taking a gadget off ends its action, and no other" do
    frozen = creature() |> State.wear([@statue, @lamp, nil]) |> steps(2)
    assert %{kind: :statue} = frozen.action
    assert %{kind: :statue} = State.wear(frozen, [@statue, nil, nil]).action
    free = State.wear(frozen, [nil, @lamp, nil])
    assert free.action == nil
    assert elem(step(free, %{Input.idle() | forward: 1.0}).velocity, 2) < 0.0
  end

  test "two gadgets with the same ability don't work together" do
    other = %{@lamp | id: "test:torch"}
    both = State.wear(creature(), [@lamp, other, nil])
    assert Enum.count(both.abilities, &(&1.ability == Lamp)) == 1
    # The second one works once the first is gone, although its slot is the same.
    alone = State.wear(both, [nil, other, nil])
    assert [%{slot: 2}] = Enum.filter(alone.abilities, &(&1.ability == Lamp))
    # Neither does one whose ability the creature has itself.
    own = State.new(%Body{}, [%Hook{}, %Walk{}], {0.5, 0.0, 0.5})
    assert State.wear(own, [@hook, nil, nil]).abilities == own.abilities
  end

  test "its abilities run as early as the others allow" do
    order = fn abilities ->
      body = State.new(%Body{}, abilities, {0.5, 0.0, 0.5})
      body |> State.wear([nil, @hook, nil]) |> Map.get(:abilities) |> Enum.map(& &1.ability)
    end

    assert order.([%Jump{}, %Walk{}]) == [Hook, Jump, Walk]
    assert order.([%Fly{}, %Bounce{}, %Jump{}, %Walk{}]) == [Fly, Bounce, Hook, Jump, Walk]
    # Where that can't work, a clear error says so.
    assert :ok = Gadget.validate_worn(@hook, [%Fly{}, %Jump{}, %Walk{}])
    assert {:error, text} = Gadget.validate_worn(@hook, [%Hook{}, %Walk{}])
    assert text =~ "more than once"
    assert {:error, text} = Gadget.validate_worn(@hook, [%Jump{late: 0.3}, %Walk{}])
    assert text =~ "late"
  end

  test "a worn hook shoots with the key of its slot, shows its pose, and ignores older presses" do
    ground = TestTerrain.build(fn {_, y, z} -> if y < 0 or z < -10, do: :stone end)
    walk = %{Input.idle() | gadget_3_request: 5}
    # The key was pressed before the hook was put on.
    worn = creature() |> State.wear([nil, nil, @hook]) |> steps(5, walk, ground)
    assert %{rope: %{state: :ready}} = shown(worn)
    others = %{walk | gadget_1_request: 1, gadget_2_request: 1, gadget_1: true}
    assert %{rope: %{state: :ready}} = worn |> steps(5, others, ground) |> shown()
    shot = steps(worn, 1, %{walk | gadget_3_request: 6}, ground)
    assert %{rope: %{state: :flying}} = shown(shot)
    assert %{id: "test:throw"} = State.snapshot(shot).pose
    held = steps(shot, 20, %{walk | gadget_3_request: 6}, ground)
    assert %{rope: %{state: :attached}} = shown(held)
    # Without the gadget the hook is gone.
    assert State.wear(held, [nil, nil, nil]) |> steps(1, walk, ground) |> shown() == %{}
  end

  describe "the player" do
    setup do
      definition = %Definition{
        id: "player",
        model: Model.fallback().id,
        position: {0.5, 0.0, 0.5},
        inventory: true,
        body: %Body{},
        abilities: [%Walk{}]
      }

      {:ok, server} =
        Characters.start_link(
          name: nil,
          tick: false,
          definitions: [definition],
          gadgets: [@bell, @lamp],
          items: for(%{id: id} <- [@bell, @lamp], do: worn(id)) ++ [worn("test:lost")],
          collision: TestTerrain.build(fn {_, y, _} -> if y < 0, do: :stone end),
          publish: fn _ -> :ok end
        )

      Characters.connect(server)
      %{server: server}
    end

    defp worn(id), do: %Item{id: id, stack: 1, traits: [%Item.Worn{gadget: id}]}

    # Puts items into the three slots by their place in the list, and tells what shows after a step.
    defp seen(server, sequence, worn, fields \\ %{}) do
      for {item, slot} <- Enum.zip(worn, 36..38), do: Characters.take(item, slot, server)
      base = %{"sequence" => sequence, "epoch" => Characters.snapshot(server).epoch}
      look = %{"forward" => 0, "right" => 0, "yaw" => 0.0, "pitch" => 0.0}
      keys = %{"running" => false, "jump" => false}
      Characters.input(Enum.reduce([look, keys, fields], base, &Map.merge(&2, &1)), server)
      send(server, :tick)
      for %{kind: kind} <- Characters.snapshot(server).shown, do: kind
    end

    test "wears what is in its slots, also with a menu open or in another place", context do
      %{server: server} = context
      assert seen(server, 1, []) == []
      assert seen(server, 2, [1, nil, nil]) == [:lamp]
      assert Enum.sort(seen(server, 3, [1, nil, 0])) == [:bell, :lamp]
      assert Enum.sort(seen(server, 4, [], %{"cancel_actions" => true})) == [:bell, :lamp]
      :ok = Characters.teleport(3.5, 1.7, 3.5, 0.0, 0.0, server)
      send(server, :tick)
      assert length(Characters.snapshot(server).shown) == 2
      # The gadget of an item can be gone.
      assert seen(server, 5, [2, nil, nil]) == []
    end

    test "wears the same in Survival", %{server: server} do
      assert seen(server, 1, [1, nil, nil]) == [:lamp]
      :ok = Characters.play_mode(:survival, server)
      assert seen(server, 2, [nil, nil, nil]) == [:lamp]
      :ok = Characters.play_mode(:creative, server)
      assert seen(server, 3, []) == [:lamp]
    end
  end

  defp creature do
    body = State.new(%Body{}, [%Fly{}, %Jump{}, %Walk{}], {0.5, 0.0, 0.5})
    %{body | grounded: true}
  end

  defp step(body, input), do: steps(body, 1, input)
  defp steps(body, count, input \\ Input.idle(), terrain \\ &flat/1)

  defp steps(body, count, input, terrain) do
    Enum.reduce(1..count, body, fn _, body ->
      {:ok, %{me: next}} = Step.advance([{:me, body, input}], terrain)
      next
    end)
  end

  defp flat(queries), do: TestTerrain.solid(fn {_, y, _} -> y < 0 end).(queries)
  defp shown(body), do: for(%{shown: {kind, data}} <- body.abilities, into: %{}, do: {kind, data})
end
