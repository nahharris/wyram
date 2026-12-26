defmodule Wyram.Engine.CharacterLipTest do
  use ExUnit.Case, async: true

  alias Wyram.Character.{Input, Step}
  alias Wyram.Engine.{BlockRegistry, Collision}
  alias Wyram.{TestCreature, TestTerrain}

  # Walks east, along x.
  @walk %{Input.idle() | forward: 1.0, yaw: :math.pi() / 2}
  @run %{@walk | running: true}
  @sneak %{@walk | sneaking: true}
  @crawl %{@walk | crawling: true}

  test "every gait steps onto low layers without stopping or leaving the ground" do
    for layer <- [1, 2], input <- [@walk, @run, @sneak, @crawl] do
      # The terrain ends at 16.
      path =
        floor_then({:layer, layer})
        |> walk({0.5, 0.0, 0.5}, input, 200)
        |> Enum.take_while(&(elem(&1.position, 0) < 12.0))

      assert Enum.all?(path, & &1.grounded)
      assert Enum.all?(path, &(&1.action == nil))
      assert height(List.last(path)) == layer / 8
      speeds = Enum.map(path, &elem(&1.velocity, 0))
      # It never gets slower on the way.
      assert speeds == Enum.sort(speeds)
    end
  end

  test "it steps out of mud, onto leaves next to it too, and up low stairs" do
    out = &if &1 < 2, do: {:layer, 7}, else: :stone
    assert_ends(row(out), 0.875, 1.0)

    # From 7/8 to a layer of 1/8 on the next block is a quarter.
    leaves = terrain(fn {x, y, _} -> step_to(x, y, {:layer, 7}, {:layer, 1}) end)
    assert_ends(leaves, 0.875, 1.125)

    stairs =
      &cond do
        &1 < 2 -> nil
        &1 < 4 -> {:layer, 2}
        true -> {:layer, 4}
      end

    assert_ends(row(stairs), 0.0, 0.5)
  end

  test "anything higher than a quarter stops it as before, and asks nothing more" do
    for {from, to} <- [{nil, {:layer, 3}}, {nil, :stone}, {{:layer, 5}, :stone}] do
      start = if from, do: 0.625, else: 0.0
      terrain = row(&if &1 < 2, do: from, else: to)
      path = walk(terrain, {0.5, start, 0.5}, @walk, 60)
      last = List.last(path)
      assert height(last) == start
      assert elem(last.position, 0) == 2.0 - last.radius
      assert calls(terrain, last, @walk) == calls(row(fn _ -> from end), last, @walk)
    end
  end

  test "a low ceiling stops it, and one with just enough room doesn't" do
    # The body is 1.8 high, and the ceiling 2 above the floor.
    for {layer, height} <- [{1, 0.125}, {2, 0.0}] do
      terrain =
        terrain(fn
          {_, y, _} when y < 0 or y == 2 -> :stone
          {x, 0, _} when x >= 2 -> {:layer, layer}
          _ -> nil
        end)

      last = terrain |> walk({0.5, 0.0, 0.5}, @walk, 60) |> List.last()
      assert height(last) == height
      if height == 0.0, do: assert(elem(last.position, 0) == 2.0 - last.radius)
    end
  end

  test "it steps up while it slides along a wall" do
    terrain =
      terrain(fn
        {_, y, _} when y < 0 -> :stone
        {_, _, z} when z >= 1 -> :stone
        {x, 0, _} when x >= 2 -> {:layer, 1}
        _ -> nil
      end)

    last = terrain |> walk({0.5, 0.0, 0.5}, %{@walk | right: 0.5}, 60) |> List.last()
    assert height(last) == 0.125
    assert elem(last.position, 0) > 3.0
    assert elem(last.position, 2) == 1.0 - last.radius
  end

  test "only walking on dry ground steps up" do
    lip = floor_then({:layer, 1})
    at = %{creature({1.7, 0.0, 0.5}) | velocity: {5.0, 0.0, 0.0}}
    assert height(step(at, @walk, lip)) == 0.125
    # In the air, and with what carries it.
    assert height(step(%{at | grounded: false}, @walk, lip)) == 0.0

    # An action keeps its own way of meeting a lip.
    slide = %{@run | sneaking: true}
    slid = walk(lip, {1.0, 0.0, 0.5}, slide, 40, {9.0, 0.0, 0.0})
    assert hd(slid).action.kind == :slide
    assert height(Enum.find(slid, &elem(&1.contact.blocked, 0))) == 0.0

    # A jump still leaves the ground.
    assert elem(step(at, %{@walk | jump: true, jump_request: 1}, lip).velocity, 1) > 0

    wet =
      terrain(fn
        {_, y, _} when y < 0 -> :stone
        {x, 0, _} when x >= 2 -> {:layer, 1}
        {_, 0, _} -> :water
        _ -> nil
      end)

    assert height(step(at, @walk, wet)) == 0.0
  end

  test "clear ground asks nothing more, and a lip costs two batches for all creatures" do
    flat = row(fn _ -> nil end)
    lip = floor_then({:layer, 1})
    at = %{creature({1.7, 0.0, 0.5}) | velocity: {5.0, 0.0, 0.0}}
    clear = %{at | position: {0.0, 0.0, 0.5}}
    before = calls(flat, at, @walk)
    assert calls(lip, clear, @walk) == before
    assert length(calls(lip, at, @walk)) == length(before) + 2

    many = for id <- 1..5, do: {id, at, @walk}
    sizes = sizes(lip, [{:clear, clear, @walk} | many])
    assert Enum.take(sizes, -2) == [5, 5]
    assert length(sizes) == length(before) + 2
  end

  test "missing terrain above keeps it where the lip stopped it" do
    lip = floor_then({:layer, 1})
    at = %{creature({1.7, 0.0, 0.5}) | velocity: {5.0, 0.0, 0.0}}

    partly = fn queries ->
      if Enum.any?(queries, &match?({_, {_, up, _}, _, _} when up > 0, &1)),
        do: TestTerrain.missing(queries),
        else: lip.(queries)
    end

    next = step(at, @walk, partly)
    refute next.unavailable
    assert next.position == {2.0 - at.radius, 0.0, 0.5}
  end

  defp assert_ends(terrain, from, to) do
    path = walk(terrain, {0.5, from, 0.5}, @walk, 80)
    assert Enum.all?(path, & &1.grounded)
    assert height(List.last(path)) == to
  end

  defp step_to(_x, y, _low, _high) when y < 0, do: :stone
  defp step_to(x, 0, low, _high) when x < 2, do: low
  defp step_to(_x, 0, _low, _high), do: :stone
  defp step_to(x, 1, _low, high) when x >= 2, do: high
  defp step_to(_x, _y, _low, _high), do: nil

  defp floor_then(block), do: row(&if &1 < 2, do: nil, else: block)

  # Stone with a row of blocks on top that depends on x.
  defp row(block) do
    terrain(fn
      {_, y, _} when y < 0 -> :stone
      {x, 0, _} -> block.(x)
      _ -> nil
    end)
  end

  defp creature(at), do: %{TestCreature.new(at) | grounded: true}
  defp height(body), do: elem(body.position, 1)

  defp walk(terrain, at, input, steps, velocity \\ {0.0, 0.0, 0.0}) do
    {path, _} =
      Enum.map_reduce(1..steps, %{creature(at) | velocity: velocity}, fn _, body ->
        next = step(body, input, terrain)
        {next, next}
      end)

    path
  end

  defp step(body, input, terrain) do
    {:ok, %{one: next}} = Step.advance([{:one, body, input}], terrain)
    next
  end

  defp calls(terrain, body, input), do: sizes(terrain, [{:one, body, input}])

  # How many questions each terrain call of one step had.
  defp sizes(terrain, entries) do
    me = self()
    mark = make_ref()

    count = fn queries ->
      send(me, {mark, length(queries)})
      terrain.(queries)
    end

    {:ok, _} = Step.advance(entries, count)
    received(mark)
  end

  defp received(mark) do
    receive do
      {^mark, size} -> [size | received(mark)]
    after
      0 -> []
    end
  end

  defp terrain(block) do
    layers = for height <- 1..7, do: {{:layer, height}, "test:layer_#{height}"}
    names = Map.new([{:stone, "test:stone"}, {:water, "test:water"} | layers])

    blocks =
      for {key, name} <- names do
        case key do
          {:layer, height} -> block(name, %{primitive: :layer, height: height}, :layer)
          :stone -> block(name, %{primitive: :cube}, :cube)
          :water -> name |> block(%{primitive: :cube}, :none) |> liquid()
        end
      end

    states = BlockRegistry.expand(blocks)
    ids = states |> Enum.map(& &1.id) |> Enum.with_index(1) |> Map.new()
    tables = BlockRegistry.tables(states, ids)

    chunks =
      TestTerrain.chunks(fn cell ->
        case block.(cell) do
          nil -> 0
          key -> ids[names[key]]
        end
      end)

    &Collision.sweep(chunks, &1, tables)
  end

  defp liquid(block) do
    liquid = %{flow_ms: 200, max_level: 7, thickness: 1.0, buoyancy: 1.0}
    put_in(block, [:descriptor, :liquid], liquid)
  end

  defp block(id, geometry, collision) do
    material = %{color: {1, 2, 3}, mode: :opaque}
    descriptor = %{geometry: geometry, collision: %{primitive: collision}, material: material}
    %{id: id, descriptor: descriptor}
  end
end
