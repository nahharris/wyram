defmodule Wyram.Engine.CharacterRayTest do
  use ExUnit.Case, async: true
  import ExUnit.CaptureLog
  alias Wyram.Character.{Body, Input, State, Step}
  alias Wyram.Engine.{Native, Surfaces}
  alias Wyram.Plugin.Providers.Surface
  alias Wyram.TestTerrain

  # Looks along a line and shows what it found, as an ability of a plugin could.
  defmodule Look do
    use Wyram.Ability,
      settings: [
        way: {:forward, {:one_of, [:forward, :down, :cell, :far, :away]}},
        length: {6.0, {:number, 0.0, 8.0}}
      ]

    @impl true
    def queries(%{settings: %{way: way, length: length}, creature: creature} = turn) do
      {x, y, z} = creature.position

      case way do
        :forward -> %{ahead: Query.ray(turn, {0.0, 0.0, -length})}
        :down -> %{ahead: Query.ray(turn, {0, -length, 0}, from: {x + 2, y + 3, z})}
        :cell -> %{ahead: Query.block(turn, {floor(x), floor(y) - 1, floor(z)})}
        :far -> %{ahead: Query.ray(turn, {0.0, 0.0, -8.1})}
        :away -> %{ahead: Query.ray(turn, {0.0, 0.0, -1.0}, from: {x + 65, y, z})}
      end
    end

    @impl true
    def update(%{answers: %{ahead: ray}} = turn) do
      seen = [position: ray.position, distance: ray.distance, unavailable: ray.unavailable]

      case ray.touch do
        nil ->
          Turn.show(turn, :nothing, seen)

        touch ->
          felt = [block: touch.block || "", side: touch.side || :inside, hooks: touch.hooks]
          Turn.show(turn, :block, [cell: ray.cell] ++ felt ++ seen)
      end
    end
  end

  defmodule Feel do
    use Wyram.Ability

    @impl true
    def queries(turn), do: %{floor: Query.support(turn), ahead: Query.ray(turn, {0.0, 0.0, -5.0})}

    @impl true
    def update(%{answers: %{floor: floor, ahead: ray}} = turn),
      do: Turn.show(turn, :both, grounded: floor.grounded, found: ray.touch != nil)
  end

  # A floor, and a wall three blocks north of the origin.
  @chunks (for cx <- -1..0, cy <- -1..0, cz <- -1..0 do
             data =
               for y <- 0..15, z <- 0..15, _x <- 0..15, into: <<>> do
                 filled = cy * 16 + y < 0 or cz * 16 + z == -4
                 <<if(filled, do: 1, else: 0)::little-16>>
               end

             {{cx, cy, cz}, data}
           end)

  test "an ability can ask which block is on a line, on which side and where" do
    assert {:block, seen} = look(%Look{})
    assert %{cell: {0, 1, -4}, side: :south, unavailable: false} = seen
    # From the eyes, unless it asks from somewhere else.
    assert seen.position == {0.5, 1.62, -3.0}
    assert_in_delta seen.distance, 3.5, 1.0e-9

    assert {:block, %{cell: {2, -1, 0}, side: :top, position: {2.5, +0.0, 0.5}}} =
             look(%Look{way: :down})
  end

  test "a line that meets nothing says where it ended" do
    assert {:nothing, %{position: {0.5, 1.62, -2.5}, distance: 3.0, unavailable: false}} =
             look(%Look{length: 3.0})
  end

  test "an ability can ask whether a block refuses hooks" do
    block = &%{id: &1, descriptor: %{surface: &2}}
    sides = Map.new(Surface.sides(), &{&1, 0.0})
    blocks = [block.("test:slick", %{slipperiness: sides, hooks: false})]
    table = Surfaces.table(blocks, %{"test:slick" => 1})
    collision = &Native.sweep_bodies(@chunks, &1, [], table)

    assert {:block, %{block: "test:slick", hooks: false}} =
             look(%Look{}, {0.5, 0.0, 0.5}, collision)

    # Also from inside of it, where no side is met.
    assert {:block, %{block: "test:slick", hooks: false}} =
             look(%Look{way: :cell}, {0.5, 0.0, 0.5}, collision)

    assert {:block, %{hooks: true}} = look(%Look{})
  end

  test "an ability can ask for the block in one cell" do
    assert {:block, %{cell: {0, -1, 0}, side: :inside, distance: +0.0}} = look(%Look{way: :cell})
    assert {:nothing, %{unavailable: false}} = look(%Look{way: :cell}, {0.5, 3.0, 0.5})
  end

  test "missing terrain on the way finds nothing, and what is in front of it is still found" do
    without = Enum.reject(@chunks, fn {{_, _, cz}, _} -> cz == -1 end)
    collision = &Native.sweep_bodies(without, &1)
    assert {:nothing, %{unavailable: true}} = look(%Look{}, {0.5, 0.0, 0.5}, collision)

    assert {:block, %{unavailable: false}} =
             look(%Look{way: :down}, {0.5, 0.0, 0.5}, collision)
  end

  test "lines and sweeps of many creatures share one terrain call for each phase" do
    test = self()

    collision = fn batch ->
      send(test, {:batch, length(batch)})
      Native.sweep_bodies(@chunks, batch)
    end

    entries = for id <- 1..5, do: {id, creature(%Feel{}, {0.5, 0.0, 0.5}), Input.idle()}
    assert {:ok, moved} = Step.advance(entries, collision)

    for {_, creature} <- moved,
        do: assert([%{shown: {:both, %{grounded: true, found: true}}}] = creature.abilities)

    assert_received {:batch, 10}
    assert_received {:batch, 5}
    refute_received {:batch, _}
  end

  test "a line goes through a liquid, and sweeps next to it still say how deep the body is" do
    pool =
      TestTerrain.build(fn
        {_, y, _} when y < 0 -> :stone
        {_, _, -4} -> :stone
        {_, 0, _} -> :water
        _ -> nil
      end)

    for ability <- [%Look{}, %Feel{}] do
      {:ok, %{me: creature}} =
        Step.advance([{:me, creature(ability, {0.5, 0.0, 0.5}), Input.idle()}], pool)

      assert %{liquid: "test:water"} = creature.contact.immersion
      assert [%{shown: {kind, data}}] = creature.abilities
      assert kind == if(ability == %Look{}, do: :block, else: :both)
      assert Map.get(data, :found, true) and Map.get(data, :grounded, true)
    end
  end

  test "a line that is too long or too far away is invalid" do
    for way <- [:far, :away] do
      log = capture_log(fn -> assert look(%Look{way: way}) == nil end)
      assert log =~ "queries/1 failed"
    end
  end

  defp look(ability, position \\ {0.5, 0.0, 0.5}, collision \\ &Native.sweep_bodies(@chunks, &1)) do
    entries = [{:me, creature(ability, position), Input.idle()}]
    {:ok, %{me: creature}} = Step.advance(entries, collision)
    [%{shown: shown}] = creature.abilities
    shown
  end

  defp creature(ability, position), do: State.new(%Body{}, [ability], position)
end
