defmodule Wyram.Engine.CarriedTest do
  @moduledoc "A player that places blocks in the real world, which stops between any two saves."
  use ExUnit.Case, async: false
  alias Wyram.Character.Definition
  alias Wyram.Engine.{Characters, PluginManager, World, WorldSave}
  alias Wyram.Item

  @moduletag :tmp_dir
  @prism %Item{id: "test_addon:prism", traits: [%Item.Places{block: "test_addon:prism"}]}
  @egg %Item{id: "test:egg", stack: 16, look: "egg"}
  @cape %Item{id: "test:cape", stack: 1, traits: [%Item.Worn{gadget: "test:cape"}]}

  # Each test has regions of its own.
  defp open(dir, x, options \\ []) do
    definition = %{Definition.player() | position: {x + 0.5, 89.0, 9_250.5}, pitch: 0.0}

    defaults = [
      name: nil,
      tick: false,
      directory: dir,
      definitions: [definition],
      items: [@prism, @egg, @cape],
      blocks: PluginManager.placeable(),
      publish: fn _ -> :ok end
    ]

    child =
      Supervisor.child_spec({Characters, Keyword.merge(defaults, options)}, restart: :temporary)

    pid = start_supervised!(child)
    Characters.connect(pid)
    pid
  end

  defp slots(pid) do
    {slots, _} = Characters.inventory(-1, :sys.get_state(pid).table)

    for {[number, amount], slot} <- Enum.with_index(slots),
        into: %{},
        do: {slot, {number, amount}}
  end

  # The last thing that it did is over.
  defp settled(pid), do: Characters.snapshot(pid)

  # The supervisor of the regions ends all of them after a few quick crashes, and a crash of another test
  # must not count here.
  defp kill(pid) do
    :sys.replace_state(Wyram.Engine.RegionSupervisor, &%{&1 | restarts: []})
    monitor = Process.monitor(pid)
    Process.exit(pid, :kill)
    assert_receive {:DOWN, ^monitor, :process, ^pid, :killed}
  end

  # Enough for one stack, in Survival.
  defp supplied(dir, x, options \\ []) do
    pid = open(dir, x, options)
    Characters.take(0, 2, pid)
    Characters.play_mode(:survival, pid)
    assert slots(pid) == %{2 => {0, 128}}
    pid
  end

  defp eventually(check, tries \\ 100) do
    cond do
      check.() -> true
      tries == 0 -> false
      true -> Process.sleep(50) && eventually(check, tries - 1)
    end
  end

  test "the picker supplies one and survival splits only what is owned", %{tmp_dir: dir} do
    pid = open(dir, 9_251)
    for _ <- 1..5, do: Characters.take_amount(0, 1, 1, pid)
    Characters.take_amount(1, 5, 17, pid)
    assert slots(pid) == %{1 => {0, 5}}
    Characters.take_amount(1, 5, 14, pid)
    Characters.take_amount(1, 5, 4, pid)
    assert slots(pid)[5] == {1, 16}
    Characters.take_amount(nil, 5, 8, pid)
    assert slots(pid)[5] == {1, 8}
    Characters.take(nil, 5, pid)
    Characters.play_mode(:survival, pid)
    Characters.take_amount(0, 3, 1, pid)
    Characters.take_amount(nil, 1, 2, pid)
    Characters.move_amount(1, 9, 3, pid)
    assert slots(pid) == %{1 => {0, 2}, 9 => {0, 3}}
  end

  test "both modes share one inventory that is back after a restart", %{tmp_dir: dir} do
    pid = open(dir, 9_250)
    for {item, slot} <- [{0, 0}, {1, 20}, {2, 37}], do: Characters.take(item, slot, pid)
    # Neither an item nor a slot that doesn't exist, nor what nobody can wear.
    for {item, slot} <- [{3, 1}, {-1, 1}, {0, 39}, {"0", 1}, {0, nil}, {1, 36}],
        do: Characters.take(item, slot, pid)

    full = %{0 => {0, 128}, 20 => {1, 16}, 37 => {2, 1}}
    assert slots(pid) == full
    Characters.play_mode(:survival, pid)
    assert slots(pid) == full
    # Nothing comes from nowhere in Survival, and nothing goes there.
    Characters.take(0, 1, pid)
    Characters.take(nil, 0, pid)
    assert slots(pid) == full
    Characters.move(0, 8, pid)
    Characters.move(37, 0, pid)
    Characters.move(20, 38, pid)
    moved = %{8 => {0, 128}, 20 => {1, 16}, 0 => {2, 1}}
    assert slots(pid) == moved
    stop_supervised!(Characters)
    pid = open(dir, 9_250)
    assert slots(pid) == moved
    Characters.play_mode(:creative, pid)
    Characters.take(nil, 8, pid)
    assert slots(pid) == Map.delete(moved, 8)
  end

  test "a placed block costs one piece in Survival, and a refused one none", %{tmp_dir: dir} do
    pid = supplied(dir, 9_350)
    prism = PluginManager.blocks()["test_addon:prism"]
    Characters.edit({9_350, 90, 9_247}, 2, pid)
    assert slots(pid) == %{2 => {0, 127}}
    assert World.get_block(9_350, 90, 9_247) == prism

    # Occupied, out of reach, in the own body, an empty slot and one that isn't at hand.
    for {place, slot} <- [
          {{9_350, 90, 9_247}, 2},
          {{9_350, 90, 9_200}, 2},
          {{9_350, 89, 9_250}, 2},
          {{9_350, 90, 9_248}, 3},
          {{9_350, 90, 9_248}, -1}
        ],
        do: Characters.edit(place, slot, pid)

    assert slots(pid) == %{2 => {0, 127}}
    assert World.get_block(9_350, 90, 9_248) == 0
    Characters.play_mode(:creative, pid)
    Characters.edit({9_350, 90, 9_248}, 2, pid)
    assert slots(pid) == %{2 => {0, 127}}
    assert World.get_block(9_350, 90, 9_248) == prism
    for z <- 9_247..9_248, do: Characters.edit({9_350, 90, z}, nil, pid)
    settled(pid)
    assert World.get_block(9_350, 90, 9_247) == 0
  end

  test "a region that refuses a block takes no piece", %{tmp_dir: dir} do
    pid = supplied(dir, 9_450, edit: fn _, _, {_, 0, _} -> {:error, :invalid_block} end)
    Characters.edit({9_450, 90, 9_247}, 2, pid)
    assert slots(pid) == %{2 => {0, 128}}
    stop_supervised!(Characters)
    assert slots(open(dir, 9_450)) == %{2 => {0, 128}}
  end

  test "without a save of the player there is no block", %{tmp_dir: dir} do
    pid = supplied(dir, 9_550)
    File.write!(Path.join(dir, "player.json"), "damaged")
    Characters.edit({9_550, 90, 9_247}, 2, pid)
    assert slots(pid) == %{2 => {0, 128}}
    assert World.get_block(9_550, 90, 9_247) == 0
    assert File.read!(Path.join(dir, "player.json")) == "damaged"
  end

  test "a stop after the player is saved and before the block exists loses nothing", context do
    %{tmp_dir: dir} = context
    pid = supplied(dir, 9_650, edit: fn _, _, _ -> Process.exit(self(), :kill) end)
    monitor = Process.monitor(pid)
    Characters.edit({9_650, 90, 9_247}, 2, pid)
    assert_receive {:DOWN, ^monitor, :process, ^pid, :killed}, 5_000
    assert %{"slots" => [[2, _, 127, _]], "pending" => [_]} = WorldSave.read_carried(dir)
    pid = open(dir, 9_650)
    assert slots(pid) == %{2 => {0, 128}}
    assert World.get_block(9_650, 90, 9_247) == 0
  end

  test "a stop before the region is saved takes the block and gives back the piece", context do
    %{tmp_dir: dir} = context
    pid = supplied(dir, 9_750)
    place = {9_750, 90, 9_247}
    Characters.edit(place, 2, pid)
    assert slots(pid) == %{2 => {0, 127}}
    # The game is gone at once, with the region first or last.
    owner = World.owner_at(place)
    kill(pid)
    kill(owner)
    pid = open(dir, 9_750)
    assert slots(pid) == %{2 => {0, 128}}
    assert World.get_block(9_750, 90, 9_247) == 0
  end

  test "a stop after the region is saved keeps the block and the price", %{tmp_dir: dir} do
    pid = supplied(dir, 9_850)
    prism = PluginManager.blocks()["test_addon:prism"]
    Characters.edit({9_850, 90, 9_247}, 2, pid)
    settled(pid)
    # The player doesn't hear of the save anymore.
    :sys.suspend(pid)
    assert :ok = World.save()
    kill(pid)
    assert %{"pending" => [_]} = WorldSave.read_carried(dir)
    kill(World.owner_at({9_850, 90, 9_247}))
    pid = open(dir, 9_850)
    assert slots(pid) == %{2 => {0, 127}}
    assert World.get_block(9_850, 90, 9_247) == prism
    stop_supervised!(Characters)
    assert %{"pending" => []} = WorldSave.read_carried(dir)
  end

  test "a player that starts again finds its blocks in a region that never stopped", context do
    %{tmp_dir: dir} = context
    pid = supplied(dir, 9_950)
    Characters.edit({9_950, 90, 9_247}, 2, pid)
    settled(pid)
    kill(pid)
    pid = open(dir, 9_950)
    assert slots(pid) == %{2 => {0, 127}}
    assert World.get_block(9_950, 90, 9_247) != 0
    # It hears of the save although another process paid.
    assert eventually(fn -> :sys.get_state(pid).carried.pending == [] end)
  end

  test "a region that is lost while the player goes on gives back its piece", %{tmp_dir: dir} do
    pid = supplied(dir, 10_050)
    place = {10_050, 90, 9_247}
    Characters.edit(place, 2, pid)
    assert slots(pid) == %{2 => {0, 127}}
    kill(World.owner_at(place))
    assert eventually(fn -> slots(pid) == %{2 => {0, 128}} end)
    assert World.get_block(10_050, 90, 9_247) == 0
  end

  test "a block placed before the player notices that the region is lost costs one piece",
       context do
    %{tmp_dir: dir} = context
    pid = supplied(dir, 10_250)
    [first, second] = for z <- [9_247, 9_248], do: {10_250, 90, z}
    Characters.edit(first, 2, pid)
    settled(pid)
    :sys.suspend(pid)
    Characters.edit(second, 2, pid)
    kill(World.owner_at(first))
    :sys.resume(pid)
    # The second one is refused, and the first one comes back.
    assert eventually(fn -> slots(pid) == %{2 => {0, 128}} end)
    Characters.edit(second, 2, pid)
    assert slots(pid) == %{2 => {0, 127}}
    assert World.get_block(10_250, 90, 9_247) == 0
    assert World.get_block(10_250, 90, 9_248) != 0
  end

  test "pieces without a plugin or a place wait for both", %{tmp_dir: dir} do
    pid = open(dir, 10_150)
    for slot <- 0..35, do: Characters.take(1, slot, pid)
    Characters.take(2, 36, pid)
    full = slots(pid)
    stop_supervised!(Characters)

    # The eggs got smaller stacks, and the cape is gone.
    pid = open(dir, 10_150, items: [@prism, %{@egg | stack: 10}])
    assert slots(pid) == Map.new(0..35, &{&1, {1, 10}})
    # A session without a change leaves the file as it was.
    for mode <- [:survival, :creative], do: Characters.play_mode(mode, pid)
    stop_supervised!(Characters)
    assert %{"owed" => owed} = WorldSave.read_carried(dir)
    eggs = for ["test:egg", amount, _] <- owed, do: amount
    assert Enum.sum(eggs) == 36 * 6
    pid = open(dir, 10_150)
    assert Enum.sum(for {_, {1, amount}} <- slots(pid), do: amount) == 36 * 16
    assert map_size(full) == 37
    Characters.take(nil, 0, pid)
    stop_supervised!(Characters)
    assert {2, 1} in Map.values(slots(open(dir, 10_150)))
  end
end
