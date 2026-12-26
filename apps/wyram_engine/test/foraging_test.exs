defmodule Wyram.Engine.ForagingTest do
  use ExUnit.Case, async: false
  alias Wyram.Block.Ref
  alias Wyram.Character.Definition
  alias Wyram.Engine.{Characters, PluginManager, World, WorldSave}

  @tag :tmp_dir
  test "empty hand takes one configured food only when hungry, without healing", %{tmp_dir: dir} do
    food = Ref.new!("test_addon", "prism")
    id = Map.fetch!(PluginManager.blocks(), "test_addon:prism")
    definition = %{Definition.player() | food: food, position: {9050.5, 89.0, 9050.5}, pitch: 0.0}
    :ok = WorldSave.write_player(dir, :survival, %{health: 0.4, thirst: 0.0, hunger: 0.0})

    pid =
      start_supervised!(
        {Characters,
         name: nil,
         tick: false,
         directory: dir,
         definitions: [definition],
         publish: fn _ -> :ok end}
      )

    Characters.connect(pid)
    place = fn -> assert {:ok, _} = World.set_block(9050, 90, 9048, id) end
    target = fn -> World.get_block(9050, 90, 9048) end
    place.()
    assert {:error, :changed} = World.harvest({9050, 90, 9048}, id + 1)
    assert target.() == id
    Characters.use_hand(1, nil, pid)
    Characters.use_hand(0, id, pid)
    Characters.play_mode(:creative, pid)
    Characters.use_hand(0, nil, pid)
    assert Characters.snapshot(pid).hunger == 0.0
    assert target.() == id
    Characters.play_mode(:survival, pid)
    Characters.use_hand(0, nil, pid)
    assert %{health: 0.4, thirst: +0.0, hunger: 1.0} = Characters.snapshot(pid)
    assert target.() == 0
    assert WorldSave.read_survival(dir).hunger == 1.0
    place.()
    Characters.use_hand(0, nil, pid)
    assert Characters.snapshot(pid).hunger == 1.0
    assert target.() == id
    World.set_block(9050, 90, 9048, 0)
  end
end
