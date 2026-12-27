defmodule Wyram.Engine.ShapeTest do
  use ExUnit.Case, async: true

  alias Wyram.Ability.{Hook, Walk}
  alias Wyram.Character.{Body, Input, State, Step}
  alias Wyram.Engine.{BlockRegistry, Collision, PlayerEdit, Submerged}
  alias Wyram.TestTerrain

  defp registry do
    blocks = [
      block("test:stone", %{primitive: :cube}, :cube),
      block("test:reed", %{primitive: :spray}, :none),
      block("test:litter", %{primitive: :ground_cover}, :none),
      block("test:mud", %{primitive: :layer, height: 7}, :layer),
      block("test:turf", %{primitive: :layer, height: 2}, :layer),
      block("test:brine", %{primitive: :cube}, :none)
      |> put_in([:descriptor, :liquid], %{flow_ms: 200, max_level: 3})
    ]

    states = BlockRegistry.expand(blocks)
    ids = states |> Enum.map(& &1.id) |> Enum.with_index(1) |> Map.new()
    {ids, BlockRegistry.tables(states, ids)}
  end

  defp block(id, geometry, collision) do
    material = %{color: {1, 2, 3}, mode: :opaque}
    descriptor = %{geometry: geometry, collision: %{primitive: collision}, material: material}
    %{id: id, descriptor: descriptor}
  end

  test "every shape has its code, in air and in a liquid" do
    {ids, tables} = registry()
    codes = Map.new(tables.connecting, fn {id, code, holds} -> {id, {code, holds}} end)

    for {name, code} <- [{"reed", 8}, {"litter", 9}, {"mud", 23}, {"turf", 18}],
        suffix <- ["", "#in_test:brine"],
        do: assert(codes[ids["test:" <> name <> suffix]] == {code, []})

    assert map_size(codes) == 8
    assert ids["test:litter"] in tables.noncolliding
    assert ids["test:litter#in_test:brine"] in tables.noncolliding
    assert ids["test:reed"] in tables.noncolliding
    assert ids["test:reed#in_test:brine"] in tables.noncolliding
    refute ids["test:mud"] in tables.noncolliding
  end

  test "a reed, litter and mud go into still liquid and leave it behind" do
    {ids, %{liquids: liquids}} = registry()
    brine = ids["test:brine"]

    for name <- ["test:reed", "test:litter", "test:mud"] do
      wet = Submerged.put(ids[name], brine, liquids)
      assert wet == ids[name <> "#in_test:brine"]
      assert Submerged.put(0, wet, liquids) == brine
    end
  end

  test "a dwarf wades through reeds, stands on mud and hooks what is behind a reed" do
    {ids, tables} = registry()

    terrain =
      terrain(tables, fn
        {_, y, _} when y < 0 -> ids["test:stone"]
        {x, 0, _} when x < 3 -> ids["test:mud"]
        {3, 0, _} -> ids["test:reed"]
        {4, 0, _} -> ids["test:litter"]
        {5, 0, _} -> ids["test:stone"]
        _ -> 0
      end)

    walk = %{Input.idle() | yaw: :math.pi() / 2, forward: 1.0}
    body = State.new(%Body{radius: 0.375}, [%Walk{}], {0.5, 0.875, 0.5})
    body = Enum.reduce(1..5, body, fn _, body -> step(body, Input.idle(), terrain) end)
    assert body.grounded and elem(body.position, 1) == 0.875
    body = Enum.reduce(1..60, body, fn _, body -> step(body, walk, terrain) end)
    # Off the mud, through the reeds and up to the stone.
    assert {4.625, +0.0, _} = body.position

    assert {:ok, [{{5.0, 0.25, 0.5}, {%{block: "test:stone"}, {5, 0, 0}}, false}]} =
             terrain.([{:ray, {3.1, 0.25, 0.5}, {4.0, 0.0, 0.0}}])
  end

  test "a hook holds on to the top of a layer" do
    {ids, tables} = registry()

    terrain =
      terrain(tables, fn
        {_, -1, _} -> ids["test:stone"]
        {_, 0, z} when z < -2 -> ids["test:mud"]
        _ -> 0
      end)

    down = %{Input.idle() | gadget_request: 1, pitch: -0.2}
    body = State.new(%Body{}, [%Hook{}, %Walk{}], {0.5, 0.0, 0.5})
    body = Enum.reduce(1..12, body, fn _, body -> step(body, down, terrain) end)
    assert [%{shown: {:rope, %{state: :attached, hook: {_, 0.875, _}}}} | _] = body.abilities
  end

  test "a body in the liquid around a layer is as deep as it stands" do
    {ids, tables} = registry()
    wet = ids["test:mud#in_test:brine"]
    terrain = terrain(tables, fn {_, y, _} -> if y == 0, do: wet, else: 0 end)

    assert {:ok, [{{{_, 0.875, _}, {false, true, false}, false, _}, %{depth: 0.125}}]} =
             terrain.([{{0.5, 2.0, 0.5}, {0.0, -2.0, 0.0}, 0.25, 1.0}])
  end

  test "nothing is put over a reed before it is taken out" do
    {ids, tables} = registry()
    feet = [0.5, 64.0, 0.5]
    still = [0.0, 0.0, 0.0]
    size = %{radius: 0.28, height: 1.8, feet: feet, velocity: still}
    player = Map.merge(size, %{id: "player", x: 0.5, y: 65.62, z: 0.5})

    check = fn put, current ->
      noncolliding = tables.noncolliding
      put = Map.get(ids, put, 0)
      PlayerEdit.check({3, 64, 0}, put, ids[current], [player], noncolliding, tables.connecting)
    end

    for current <- ["test:reed", "test:reed#in_test:brine", "test:litter", "test:mud"] do
      assert {:error, :occupied} = check.("test:stone", current)
      assert :ok = check.(nil, current)
    end

    assert :ok = check.("test:reed", "test:brine")
    assert :ok = check.("test:stone", "test:brine#flow_1")
  end

  defp terrain(tables, block) do
    chunks = TestTerrain.chunks(block)
    &Collision.sweep(chunks, &1, tables)
  end

  defp step(body, input, terrain) do
    {:ok, %{one: next}} = Step.advance([{:one, body, input}], terrain)
    next
  end
end
