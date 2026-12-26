defmodule Wyram.Engine.ForagingTest do
  use ExUnit.Case, async: false
  alias Wyram.Block.Ref
  alias Wyram.Character.Definition
  alias Wyram.Engine.{Characters, HandUse, PluginManager, World, WorldSave}

  @tag :tmp_dir
  test "empty hand takes one configured food only when hungry, without healing", %{tmp_dir: dir} do
    food = Ref.new!("test_addon", "prism")
    id = Map.fetch!(PluginManager.blocks(), "test_addon:prism")

    definition = %{
      Definition.player()
      | food: food,
        drink: Ref.new!("wyram", "water"),
        position: {9050.5, 89.0, 9050.5},
        pitch: 0.0
    }

    :ok = WorldSave.write_player(dir, :survival, %{health: 0.4, thirst: 0.0, hunger: 0.0})

    pid =
      start_supervised!(
        {Characters,
         name: nil,
         tick: false,
         directory: dir,
         definitions: [definition],
         read_cells: fn cells ->
           cells |> HandUse.read_cells() |> Map.put({9052, 90, 9050}, "wyram:water")
         end,
         publish: fn _ -> :ok end}
      )

    Characters.connect(pid)
    place = fn -> assert {:ok, _} = World.set_block(9050, 90, 9048, id) end
    target = fn -> World.get_block(9050, 90, 9048) end
    place.()
    assert {:error, :changed} = World.harvest({9050, 90, 9048}, id + 1)
    assert target.() == id
    Characters.use_hand(1, nil, {0.0, 0.0}, pid)
    Characters.use_hand(0, id, {0.0, 0.0}, pid)
    Characters.play_mode(:creative, pid)
    Characters.use_hand(0, nil, {0.0, 0.0}, pid)
    assert Characters.snapshot(pid).hunger == 0.0
    assert target.() == id
    Characters.play_mode(:survival, pid)
    Characters.use_hand(0, nil, {0.0, 0.0}, pid)
    assert %{health: 0.4, thirst: +0.0, hunger: 1.0} = Characters.snapshot(pid)
    # Turn without a movement tick. The settled view still faces the picked plant.
    Characters.use_hand(0, nil, {:math.pi() / 2, 0.0}, pid)
    assert %{health: 0.4, thirst: 1.0, hunger: 1.0, yaw: +0.0} = Characters.snapshot(pid)
    assert target.() == 0
    assert WorldSave.read_survival(dir).hunger == 1.0
    place.()
    Characters.use_hand(0, nil, {0.0, 0.0}, pid)
    assert Characters.snapshot(pid).hunger == 1.0
    assert target.() == id
    World.set_block(9050, 90, 9048, 0)
  end
end
