defmodule Wyram.Engine.CollisionProbeTest do
  @moduledoc """
  The obligation: when native reports a contact, the explanation names the cell native chose, with the
  owner and revision of the very bytes native read. When terrain was missing, it names no contact.

  The decisive case is a body in chunk 0 stopped by cell -1. Its own chunk, a truncating division or a
  second read of the world would each name a wrong owner or revision.
  """
  use ExUnit.Case, async: false

  alias Wyram.Ability.Walk
  alias Wyram.Character.Definition
  alias Wyram.Engine.{Characters, Collision, CollisionProbe, Native, PluginManager, Trace, World}
  alias Wyram.TestTerrain

  @tables %{
    noncolliding: [9],
    connecting: [],
    surfaces: %{},
    immersion: %{fills: [], kinds: %{}}
  }
  @back {{0.5, 0.0, 0.5}, {-1.0, 0.0, 0.0}, 0.25, 0.75}

  # Every chunk gets a revision that no other chunk has.
  defp snapshots(block, area \\ {-1..0, -1..0, -1..0}) do
    for {{x, y, z} = key, data} <- TestTerrain.chunks(block, area),
        do: {key, %{data: data, revision: 100 + 9 * x + 3 * y + z}}
  end

  defp explain(snapshots, query, tables \\ @tables) do
    chunks = for {key, chunk} <- snapshots, do: {key, chunk.data}
    {:ok, [result]} = Collision.sweep(chunks, [query], tables)
    CollisionProbe.explain(query, result, snapshots, tables)
  end

  test "a hit behind a negative seam has the owner and revision of the cell, not of the body" do
    wall = snapshots(&if(&1 == {-1, 0, 0}, do: 1, else: 0))

    assert %{
             outcome: "blocked",
             missing: nil,
             sweep: %{position: [0.25, +0.0, 0.5], blocked: [true, false, false]},
             contacts: [
               %{
                 reason: "solid",
                 axis: "x",
                 side: :east,
                 cell: [-1, 0, 0],
                 chunk: [-1, 0, 0],
                 local: [15, 0, 0],
                 owner: [-1, 0],
                 revision: 91,
                 id: 1,
                 seam: "region"
               }
             ]
           } = explain(wall, @back)
  end

  test "the same move tells solid, passable and missing terrain apart" do
    air = snapshots(fn _ -> 0 end)
    assert %{outcome: "clear", contacts: [], missing: nil} = explain(air, @back)
    grass = snapshots(&if(&1 == {-1, 0, 0}, do: 9, else: 0))
    assert %{outcome: "clear"} = explain(grass, @back)

    assert %{
             outcome: "unavailable",
             contacts: [],
             sweep: %{unavailable: true, position: [0.5, +0.0, 0.5]},
             missing: %{
               reason: "chunk_missing",
               cell: [-1, 0, 0],
               chunk: [-1, 0, 0],
               owner: [-1, 0]
             }
           } = explain(List.keydelete(air, {-1, 0, 0}, 0), @back)
  end

  test "a body inside a block and the end of the world are neither hits nor missing" do
    rock = snapshots(fn _ -> 1 end)

    assert %{outcome: "blocked", contacts: [%{reason: "inside", axis: nil, cell: [0, 0, 0]}]} =
             explain(rock, @back)

    edge = {{999_999.5, 0.0, 0.5}, {1.0, 0.0, 0.0}, 0.25, 0.75}
    air = for x <- 62_499..62_500, z <- -1..0, do: {{x, 0, z}, %{data: <<0, 0>>, revision: 0}}

    assert %{outcome: "blocked", contacts: [%{reason: "world_edge", axis: "x"}]} =
             explain(air, edge)
  end

  test "a connecting block that needs a missing neighbor names the neighbor" do
    tables = %{@tables | connecting: [{2, 4, [2]}]}
    query = {{-0.5, 0.0, 0.5}, {0.0, 0.0, -0.1}, 0.125, 0.25}
    all = snapshots(&if(&1 == {-1, 0, 0}, do: 2, else: 0))
    half = List.keydelete(all, {0, 0, 0}, 0)

    assert %{outcome: "unavailable", missing: %{reason: "chunk_missing", chunk: [0, 0, 0]}} =
             explain(half, query, tables)
  end

  # Native answers with a handle. In a second world of the same shape every cell has a handle of its
  # own, so native itself says which cell it chose, also between equal ones.
  for kind <- [:cube, :connecting, :layer] do
    test "the named #{kind} cell is the one native chose, on every axis and across seams" do
      :rand.seed(:exsss, {163, 11, 2})
      compare_named_cells(unquote(kind))
    end
  end

  defp shapes(:cube, _), do: {[], []}
  defp shapes(:connecting, ids), do: {[{1, 4, [1]}], for(id <- ids, do: {id, 4, ids})}
  defp shapes(:layer, ids), do: {[{1, 18, []}], for(id <- ids, do: {id, 18, []})}

  defp compare_named_cells(kind) do
    cells = for x <- -3..2, y <- -3..2, z <- -3..2, do: {x, y, z}
    handles = cells |> Enum.with_index(1) |> Map.new()
    ids = Map.values(handles)
    by_handle = Map.new(handles, fn {cell, id} -> {id, Tuple.to_list(cell)} end)

    {connecting, each} = shapes(kind, ids)

    tables = %{@tables | noncolliding: [], connecting: connecting}

    seen =
      for _ <- 1..12, reduce: MapSet.new() do
        seen ->
          sample_cells(seen, cells, handles, tables, each, by_handle)
      end

    # Without contacts on each axis at seams the comparison would say nothing.
    assert {"x", "region"} in seen and {"z", "region"} in seen and {"y", "chunk"} in seen
  end

  defp sample_cells(seen, cells, handles, tables, each, by_handle) do
    solid = MapSet.new(Enum.filter(cells, fn _ -> :rand.uniform() < 0.3 end))
    plain = snapshots(&if(&1 in solid, do: 1, else: 0))

    unique =
      TestTerrain.chunks(&if(&1 in solid, do: handles[&1], else: 0))

    queries = for _ <- 1..60, do: random_query()
    chunks = for {key, chunk} <- plain, do: {key, chunk.data}
    {:ok, results} = Collision.sweep(chunks, queries, tables)
    {:ok, chosen} = Native.sweep_packed(unique, queries, [], each)

    Enum.zip([queries, results, chosen])
    |> Enum.reduce(seen, fn entry, acc ->
      collect_seams(entry, acc, plain, tables, by_handle)
    end)
  end

  defp collect_seams({query, result, {_, _, _, touched}}, seen, plain, tables, by_handle) do
    %{contacts: contacts} = CollisionProbe.explain(query, result, plain, tables)

    named =
      for %{reason: "solid", axis: axis, cell: cell} <- contacts,
          into: %{},
          do: {axis, cell}

    expected =
      for {axis, {id, _, _}} <- Enum.zip(~w(x y z), Tuple.to_list(touched)),
          into: %{},
          do: {axis, by_handle[id]}

    assert named == expected
    refute Enum.any?(contacts, &(&1.reason == "unidentified"))
    seams = for %{seam: seam, axis: axis} <- contacts, do: {axis, seam}
    MapSet.union(seen, MapSet.new(seams))
  end

  defp random_query do
    # Quarters make equal areas and exact contacts common.
    at = fn -> Enum.random(-8..8) / 4 end
    by = fn -> Enum.random(-6..6) / 4 end
    {{at.(), at.(), at.()}, {by.(), by.(), by.()}, 0.25, Enum.random([0.25, 1.5])}
  end

  # A wall at x=64 between two regions, in the air. Returns the revision of the last edit.
  defp wall(z, floor \\ []) do
    block = PluginManager.placeable() |> Map.values() |> Enum.min()
    for x <- floor, dz <- -1..1, do: {:ok, _} = World.set_block(x, 199, z + dz, block)
    for y <- 201..204, dz <- -1..1, do: {:ok, _} = World.set_block(64, y, z + dz, block)
    {:ok, revision} = World.set_block(64, 200, z, block)
    {block, revision}
  end

  defp request(z), do: %{"op" => "sweep", "from" => [63.5, 200, z + 0.5], "by" => [1, 0, 0]}

  test "a deliberate sweep reads the world once and links its batch" do
    {block, revision} = wall(1_000)
    first = CollisionProbe.run(request(1_000))

    assert %{
             ok: true,
             outcome: "blocked",
             batch: %{status: "ok", bodies: 1, rays: 0, chunks: chunks, id: id},
             contacts: [
               %{cell: [64, 200, 1_000], owner: [1, 15] = owner, id: ^block, revision: ^revision}
             ]
           } = first

    assert length(first.chunks) == chunks
    assert [{pid, _}] = Registry.lookup(Wyram.Engine.RegionRegistry, List.to_tuple(owner))
    assert pid == World.region_pid(4, 62)

    again = CollisionProbe.run(request(1_000))
    assert again.input_sha256 == first.input_sha256
    assert again.batch.id != id
    assert Map.drop(again, [:batch]) == Map.drop(first, [:batch])

    {:ok, _} = World.set_block(64, 200, 1_000, 0)
    {:ok, later} = World.set_block(64, 201, 1_000, 0)
    clear = CollisionProbe.run(request(1_000))
    assert clear.outcome == "clear" and clear.input_sha256 != first.input_sha256
    assert %{revision: ^later} = Enum.find(clear.chunks, &(&1.chunk == [4, 12, 62]))
    assert {:ok, _} = Jason.encode(first)
    assert byte_size(Jason.encode!(first)) < 8_192
  end

  test "a region that does not answer is unavailable, and solid again once it does" do
    wall(2_000)
    pid = World.region_pid(4, 125)
    :sys.suspend(pid)

    try do
      assert %{
               ok: true,
               outcome: "unavailable",
               contacts: [],
               sweep: nil,
               missing: %{reason: "owner_unavailable", owner: [1, 31], cell: nil},
               batch: %{status: "not_called"}
             } = answer = CollisionProbe.run(request(2_000))

      assert {:ok, _} = Jason.encode(answer)
    after
      :sys.resume(pid)
    end

    assert %{outcome: "blocked"} = CollisionProbe.run(request(2_000))
  end

  test "malformed and oversized requests are refused before any region is asked" do
    count = Registry.count(Wyram.Engine.RegionRegistry)
    good = request(40_000)

    for change <- [
          %{"from" => [1, 2]},
          %{"from" => "here"},
          %{"from" => [1.0e9, 0, 0]},
          %{"by" => [9, 0, 0]},
          %{"by" => [nil, 0, 0]},
          %{"by" => nil},
          %{"radius" => 0},
          %{"radius" => 3},
          %{"height" => "tall"},
          %{"height" => 9}
        ] do
      assert CollisionProbe.run(Map.merge(good, change)) == %{ok: false, error: "invalid_request"}
    end

    assert CollisionProbe.run(nil) == %{ok: false, error: "invalid_request"}
    assert Registry.count(Wyram.Engine.RegionRegistry) == count
  end

  defp events do
    %{events: events} = Trace.read(0, "collision", nil)
    events
  end

  defp walker(z) do
    player = %{
      Definition.player()
      | position: {62.5, 200.0, z + 0.5},
        abilities: [%Walk{}]
    }

    owner =
      start_supervised!(
        {Characters, name: nil, tick: false, definitions: [player], publish: fn _ -> :ok end}
      )

    Characters.connect(owner)

    fn sequence, forward ->
      packet = %{
        "epoch" => 0,
        "sequence" => sequence,
        "forward" => forward,
        "right" => 0.0,
        "yaw" => :math.pi() / 2,
        "pitch" => 0.0,
        "running" => false,
        "jump" => false
      }

      Characters.input(packet, owner)
      send(owner, :tick)
      Characters.snapshot(owner)
    end
  end

  test "a character that walks into the seam leaves an event, and standing leaves none" do
    {_, revision} = wall(3_000, 61..63)
    Trace.open(64)
    step = walker(3_000)

    for sequence <- 1..10, do: step.(sequence, 0.0)
    for sequence <- 11..60, do: step.(sequence, 1.0)
    assert events() == []

    assert %{ok: true} = Trace.capture("collision")
    standing = for sequence <- 61..90, do: step.(sequence, 1.0)
    %{feet: [x, 200.0, _]} = List.last(standing)
    assert_in_delta x, 64 - Definition.player().body.radius, 1.0e-6

    assert [%{batch: %{status: "ok", id: _}, moves: [move | _]} | _] = found = events()
    assert %{sweep: %{position: [^x, 200.0, _]}, outcome: "blocked", query: 0} = move

    assert %{owner: [1, 46], revision: ^revision, seam: "region", cell: [64, 200, 3_000]} =
             Enum.find(move.contacts, &(&1.axis == "x"))

    # The same contact on every step does not push older history out.
    assert length(found) <= 3

    :ok = stop_supervised(Characters)
  end

  test "watching changes no result and keeps events small" do
    wall(4_000)
    query = {{63.5, 200.0, 4_000.5}, {1.0, 0.0, 0.0}, 0.25, 1.75}
    ray = {:ray, {63.5, 200.5, 4_000.5}, {1.0, 0.0, 0.0}}
    down = {{63.5, 206.0, 4_000.5}, {0.0, -1.0, 0.0}, 0.25, 1.75}
    queries = [ray, down | List.duplicate(query, 254)]
    Trace.open(8)
    plain = Collision.sweep(queries)
    Trace.capture("collision")
    assert Collision.sweep(queries) == plain

    assert [%{batch: %{bodies: 255, rays: 1}, moves: moves, omitted: 250} = event] = events()
    assert Enum.map(moves, & &1.query) == [2, 3, 4, 5]
    assert byte_size(Jason.encode!(event)) < 8_192
  end

  test "a live region that stops answering keeps its error and leaves its owner behind" do
    wall(5_000)
    pid = World.region_pid(4, 312)
    Trace.open(8)
    Trace.capture("collision")
    :sys.suspend(pid)

    try do
      query = {{63.5, 200.0, 5_000.5}, {1.0, 0.0, 0.0}, 0.25, 1.75}
      assert Collision.sweep([query]) == {:error, :terrain_unavailable}
    after
      :sys.resume(pid)
    end

    assert [
             %{
               batch: %{status: "not_called"},
               moves: [%{outcome: "unavailable", missing: missing}]
             }
           ] =
             events()

    assert %{reason: "owner_unavailable", owner: [1, 78]} = missing
  end
end
