defmodule Wyram.Engine.DistantTerrainTest do
  use ExUnit.Case, async: true
  alias Wyram.Block.Ref
  alias Wyram.Engine.{DistantTerrain, DistantWire, Native, WorldGenerator}
  alias Wyram.WorldGen.{Biome, Config}

  # Chunk columns from the player at which each ring ends, with a near radius of 11.
  @ends [22, 44, 88, 176, 352]

  test "rings double the cell size and the distance" do
    assert DistantTerrain.rings(11, 0) == []
    assert DistantTerrain.rings(11, 1) == [{2, 0, 22}]
    assert DistantTerrain.rings(11, 4) == [{2, 0, 22}, {4, 22, 44}, {8, 44, 88}, {16, 88, 176}]
  end

  test "distant terrain always reaches at least 352 blocks" do
    table = Path.expand("../../../test/fixtures/rings.json", __DIR__)

    for [near, least, most] <- table |> File.read!() |> Jason.decode!() do
      assert DistantTerrain.least_rings(near) == least
      assert DistantTerrain.most_rings(near) == most

      for wish <- 0..5 do
        count = DistantTerrain.ring_count(near, to_string(wish))
        assert count == min(max(wish, least), most)
        assert near * 2 ** count <= 352
      end
    end

    for near <- 2..16, do: assert(near * 16 * 2 ** DistantTerrain.least_rings(near) >= 352)
  end

  test "three rings are the default and fewer than needed are refused" do
    for value <- [nil, "6", "far"], do: assert(DistantTerrain.ring_count(11, value) == 3)
    assert DistantTerrain.ring_count(11, "5") == 5
    assert DistantTerrain.ring_count(11, "4") == 4
    assert DistantTerrain.ring_count(11, "0") == 1
    assert DistantTerrain.ring_count(6, "1") == 2
    assert DistantTerrain.ring_count(2, nil) == 4
  end

  test "every column between the player and the horizon has a tile" do
    for count <- 1..5, {cx, cz} = center <- [{0, 0}, {-7, 45}] do
      tiles = MapSet.new(DistantTerrain.keys(center, DistantTerrain.rings(11, count)))
      last = Enum.at(@ends, count - 1)

      for {dx, dz} <- [{1, 0}, {0, -1}, {-0.7, 0.7}, {0.8, 0.6}, {-0.3, -0.95}],
          distance <- 0..(last - 1) do
        {x, z} = {cx + round(dx * distance), cz + round(dz * distance)}
        ring = Enum.find_index(@ends, &(distance < &1))
        # At the edge of a ring, the tile of either side will do.
        cells = for i <- [ring - 1, ring, ring + 1], i in 0..(count - 1), do: 2 ** (i + 1)

        assert Enum.any?(cells, fn cell ->
                 {cell, Integer.floor_div(x, 2 * cell), Integer.floor_div(z, 2 * cell)} in tiles
               end)
      end
    end
  end

  test "tiles are ordered from near to far and stay few" do
    keys = DistantTerrain.keys({3, -5}, DistantTerrain.rings(11, 4))
    distances = Enum.map(keys, &DistantTerrain.distance(&1, {3, -5}))
    assert distances == Enum.sort(distances)
    assert length(keys) < 700
    assert length(DistantTerrain.keys({3, -5}, DistantTerrain.rings(11, 1))) < 200
  end

  test "movement requests new tiles, forgets far ones and keeps the rest" do
    stream = %{DistantTerrain.new(11, 1) | limit: 64}
    fetch = fn cell, keys -> {:ok, Enum.map(keys, &{&1, <<cell>>})} end
    {stream, []} = DistantTerrain.move(stream, {0, 0})
    {stream, sent} = drain(DistantTerrain.dispatch(stream, fetch), fetch)
    assert Enum.sort(sent) == Enum.sort(DistantTerrain.keys({0, 0}, stream.rings))

    assert {^stream, []} = DistantTerrain.move(stream, {0, 0})
    {near, []} = DistantTerrain.move(stream, {1, 0})
    {_, more} = drain(DistantTerrain.dispatch(near, fetch), fetch)
    assert more != [] and MapSet.disjoint?(MapSet.new(more), MapSet.new(sent))

    {away, forgotten} = DistantTerrain.move(stream, {500, 0})
    assert Enum.sort(forgotten) == Enum.sort(sent)
    {_, back} = DistantTerrain.move(away, {0, 0})
    assert back == []
  end

  test "a new view distance keeps the tiles that both need" do
    stream = %{DistantTerrain.new(11, 2) | limit: 64}
    fetch = fn cell, keys -> {:ok, Enum.map(keys, &{&1, <<cell>>})} end
    {stream, []} = DistantTerrain.move(stream, {0, 0})
    {stream, sent} = drain(DistantTerrain.dispatch(stream, fetch), fetch)

    {fewer, forgotten} = DistantTerrain.move(DistantTerrain.resize(stream, 11, 1), {0, 0})
    assert forgotten != [] and Enum.all?(forgotten, &(elem(&1, 0) == 4))
    assert Enum.sort(forgotten) == Enum.sort(for {4, _, _} = key <- sent, do: key)
    assert {_, []} = drain(DistantTerrain.dispatch(fewer, fetch), fetch)

    {none, rest} = DistantTerrain.move(DistantTerrain.resize(fewer, 11, 0), {0, 0})
    assert length(rest) + length(forgotten) == length(sent)
    assert none.sent == MapSet.new()
  end

  test "tiles that arrive after the player left are dropped" do
    fetch = fn _, keys -> {:ok, Enum.map(keys, &{&1, <<1>>})} end
    {stream, []} = DistantTerrain.move(DistantTerrain.new(11, 1), {0, 0})
    stream = DistantTerrain.dispatch(stream, fetch)
    assert map_size(stream.tasks) == stream.limit
    {stream, []} = DistantTerrain.move(stream, {900, 0})
    assert {stream, []} = receive_tiles(stream)
    assert {%{tasks: tasks}, []} = receive_tiles(stream)
    assert tasks == %{}
  end

  test "an edit makes the tiles that show it again, once" do
    stream = %{DistantTerrain.new(11, 2) | limit: 64}
    fetch = fn cell, keys -> {:ok, Enum.map(keys, &{&1, <<cell>>})} end
    {stream, []} = DistantTerrain.move(stream, {0, 0})
    {stream, _} = drain(DistantTerrain.dispatch(stream, fetch), fetch)

    # There are no tiles this far away.
    assert DistantTerrain.changed(stream, {500, 0, 1}) == stream

    # Under the player, inside a fine tile, on the border of two, and inside a coarse one.
    stream = DistantTerrain.changed(stream, {1, 0, 1})
    stream = DistantTerrain.changed(stream, {17, 3, 1})
    stream = DistantTerrain.changed(stream, {17, 4, 1})
    stream = DistantTerrain.changed(stream, {15, 3, -6})
    stream = DistantTerrain.changed(stream, {35, 3, 2})
    assert_receive :refresh_distant, 2_000
    refute_received :refresh_distant
    stream = DistantTerrain.refresh(stream)
    {stream, again} = drain(DistantTerrain.dispatch(stream, fetch), fetch)

    assert Enum.sort(again) == [
             {2, 0, 0},
             {2, 3, -2},
             {2, 4, -2},
             {2, 4, 0},
             {4, 2, -1},
             {4, 2, 0},
             {4, 4, 0}
           ]

    assert {_, []} = drain(DistantTerrain.dispatch(DistantTerrain.refresh(stream), fetch), fetch)
  end

  test "both chunks of a fifth-ring border cell refresh the neighboring tile" do
    sent = MapSet.new([{32, -1, 0}, {32, 0, 0}])
    stream = %{DistantTerrain.new(11, 5) | sent: sent}

    for x <- [-2, -1, 0, 1] do
      assert DistantTerrain.changed(stream, {x, 0, 3}).changed == sent
    end

    assert DistantTerrain.changed(stream, {2, 0, 3}).changed == MapSet.new([{32, 0, 0}])
  end

  test "in flight the outer cover goes ahead of finer replacements only with full detail" do
    ordinary = DistantTerrain.new(11, 3)
    fine = DistantTerrain.resize(ordinary, 11, 3, 22)

    for stream <- [ordinary, fine] do
      {start, []} = DistantTerrain.move(stream, {56, 48})
      loaded = %{start | sent: MapSet.new(start.pending), pending: []}
      {moved, _} = DistantTerrain.move(loaded, {56, 38})
      cells = Enum.map(moved.pending, &elem(&1, 0))

      if stream == fine do
        assert 1 in cells and 8 in cells
        assert cells == Enum.sort(cells, :desc)
      else
        distances = Enum.map(moved.pending, &DistantTerrain.distance(&1, moved.center))
        assert distances == Enum.sort(distances)
      end
    end
  end

  test "a due edit in a single block reaches both sides of the seam during loading" do
    sent = MapSet.new([{1, -1, 0}, {1, 0, 0}])
    stream = DistantTerrain.resize(DistantTerrain.new(11, 3), 11, 3, 22)
    stream = %{stream | center: {0, 0}, sent: sent, pending: [{2, 0, 0}], limit: 1}
    due = stream |> DistantTerrain.changed({-1, 0, 0}) |> DistantTerrain.refresh()
    assert MapSet.new(due.outdated) == sent
    fetch = fn cell, keys -> {:ok, Enum.map(keys, &{&1, <<cell>>})} end
    {stream, edits} = due |> DistantTerrain.dispatch(fetch) |> receive_tiles()
    assert MapSet.new(Enum.map(edits, &elem(&1, 0))) == sent
    assert stream.pending == [{2, 0, 0}]
  end

  test "an edit during generation is not lost" do
    fetch = fn cell, keys -> {:ok, Enum.map(keys, &{&1, <<cell>>})} end
    {stream, []} = DistantTerrain.move(DistantTerrain.new(11, 1), {0, 0})
    stream = DistantTerrain.dispatch(stream, fetch)
    [%{keys: [{2, x, z} | _]} | _] = Map.values(stream.tasks)

    stream =
      stream |> DistantTerrain.changed({x * 4 + 1, 0, z * 4 + 1}) |> DistantTerrain.refresh()

    assert stream.outdated == []
    {stream, _} = drain(stream, fetch)
    stream = DistantTerrain.refresh(stream)
    assert stream.outdated == [{2, x, z}]
  end

  test "packets carry the size, place and columns of each tile" do
    config =
      Config.new!(%{
        biomes: [
          Biome.new!(%{
            id: "game:wilds",
            realm: :surface,
            surface: Ref.new!("game", "stone"),
            soil: Ref.new!("game", "stone"),
            rock: Ref.new!("game", "stone")
          })
        ]
      })

    {:ok, %{resource: resource}} =
      WorldGenerator.compile(config, 7, nil, %{"game:stone" => 42})

    assert {:ok, [{{-3, 4}, first}, {{5, 6}, second}]} =
             Native.distant_tiles(resource, 4, [{-3, 4}, {5, 6}], [], [])

    bytes =
      IO.iodata_to_binary(DistantWire.encode([{{4, -3, 4}, first}, {{4, 5, 6}, second}]))

    size = byte_size(first)

    assert <<"WYD1", 2::16, 4::8, -3::signed-32, 4::signed-32, ^size::32,
             ^first::binary-size(^size), 4::8, 5::signed-32, 6::signed-32, _::32,
             ^second::binary>> =
             bytes

    assert {:ok, [{{-1, 2}, wide}]} = Native.distant_tiles(resource, 32, [{-1, 2}], [], [])

    assert <<"WYD1", 1::16, 32, -1::signed-32, 2::signed-32, _::32, ^wide::binary>> =
             IO.iodata_to_binary(DistantWire.encode([{{32, -1, 2}, wide}]))

    assert {:error, _} = Native.distant_tiles(resource, 3, [{0, 0}], [], [])
    assert {:error, _} = Native.distant_tiles(resource, 2, List.duplicate({0, 0}, 9), [], [])
    wall = String.duplicate(<<99::little-16>>, 4096)

    assert {:ok, [{{5, 6}, changed}]} =
             Native.distant_tiles(resource, 4, [{5, 6}], [{{40, 9, 48}, wall}], [])

    assert changed != second
  end

  defp drain(stream, fetch, sent \\ [])

  defp drain(%{tasks: tasks} = stream, _, sent) when map_size(tasks) == 0,
    do: {stream, Enum.reverse(sent)}

  defp drain(stream, fetch, sent) do
    {stream, tiles} = receive_tiles(stream)
    keys = Enum.map(tiles, &elem(&1, 0))
    drain(DistantTerrain.dispatch(stream, fetch), fetch, Enum.reverse(keys) ++ sent)
  end

  defp receive_tiles(stream) do
    assert_receive {ref, {:distant, _} = result} when is_reference(ref), 1_000
    DistantTerrain.complete(stream, ref, result)
  end
end
