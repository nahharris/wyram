defmodule Wyram.Engine.SubmergedTest do
  use ExUnit.Case, async: true

  alias Wyram.Engine.{BlockRegistry, Collision, LiquidFlow, Submerged, Surfaces}
  alias Wyram.TestTerrain

  # A rail and a post of one plugin, and two liquids of another. Neither knows the other.
  defp blocks do
    solid = %{
      geometry: %{primitive: :cube},
      collision: %{primitive: :cube},
      material: %{color: {9, 8, 7}, mode: :opaque, texture: texture()}
    }

    rail = %{
      solid
      | geometry: %{primitive: :connecting, width: 4, holds: ["rails:rail"]},
        collision: %{primitive: :connecting}
    }

    liquid = fn color, mode, opacity, levels ->
      %{
        geometry: %{primitive: :cube},
        collision: %{primitive: :none},
        material: %{color: color, mode: mode, opacity: opacity},
        liquid: %{flow_ms: 200, max_level: levels, thickness: 1.0, buoyancy: 1.0}
      }
    end

    [
      %{id: "rails:stone", descriptor: solid},
      %{
        id: "rails:rail",
        descriptor: Map.merge(rail, %{tags: ["rails:rail"], surface: slick()})
      },
      %{id: "sea:brine", descriptor: liquid.({1, 2, 3}, :blended, 160, 7)},
      %{id: "sea:magma", descriptor: liquid.({200, 80, 1}, :emissive, 255, 3)}
    ]
  end

  defp texture do
    face = [{1, :binary.copy(<<1>>, 192)}]
    %{top: face, side: face, bottom: face, upright: false, motion: 0.0}
  end

  defp slick do
    sides = Map.new([:top, :bottom, :north, :south, :east, :west], &{&1, 0.5})
    %{slipperiness: sides, bounciness: sides, hooks: false}
  end

  defp registry do
    states = BlockRegistry.expand(blocks())
    ids = states |> Enum.map(& &1.id) |> Enum.with_index(1) |> Map.new()
    {ids, BlockRegistry.tables(states, ids)}
  end

  test "every thin block gets one more state for each liquid, and others get none" do
    {ids, _} = registry()
    submerged = for name <- Map.keys(ids), name =~ "#in_", do: name
    assert Enum.sort(submerged) == ["rails:rail#in_sea:brine", "rails:rail#in_sea:magma"]
  end

  test "a submerged place is the source for liquids and the block for solids" do
    {ids, tables} = registry()
    rail = ids["rails:rail"]

    for name <- ["sea:brine", "sea:magma"] do
      source = ids[name]
      wet = ids["rails:rail#in_" <> name]

      assert %{source: ^source, level: 0, falling: false} = tables.liquids[wet]
      assert tables.liquids[wet].variants == tables.liquids[source].variants
      assert tables.render[wet] == Map.put(tables.render[source], :block, rail)
      assert {wet, source, 1.0} in tables.immersion.fills

      refute wet in tables.noncolliding
      refute is_map_key(tables.textures, wet)
      assert {wet, 4, holds} = List.keyfind(tables.connecting, wet, 0)
      assert {rail, 4, holds} == List.keyfind(tables.connecting, rail, 0)
      assert wet in holds and rail in holds
      assert tables.surfaces[wet] == tables.surfaces[rail]
      assert wet in Surfaces.refusing_hooks(tables.surfaces)
    end

    assert tables.render[rail].block == 0

    assert tables.immersion.kinds |> Map.keys() |> Enum.sort() == [
             ids["sea:brine"],
             ids["sea:magma"]
           ]
  end

  # `Registry` in `verification/lean/Submerged.lean` takes no more than this for granted.
  test "the tables are what the proofs take for granted" do
    {ids, %{liquids: table}} = registry()
    refute is_map_key(table, 0)

    for {id, liquid} <- table do
      assert id > 0 and liquid.level >= 0
      source = table[liquid.source]
      assert %{level: 0, source: at, submerged: held} = source
      assert at == liquid.source

      # Every state of a liquid has the same settings, so flow can't tell them apart.
      same = [:source, :variants, :identity, :max_level]
      assert Map.take(liquid, same) == Map.take(source, same)
      if liquid.level == 0, do: refute(liquid.falling)
      # The states that flow, and the falling one, are the variants after the source.
      if liquid.level > 0, do: assert(Enum.at(source.variants, liquid.level) == id)

      for {thin, wet} <- held do
        refute is_map_key(table, thin)
        assert wet != at and wet != 0
        assert %{level: 0, source: ^at} = table[wet]
      end
    end

    # Level 0 is a source or a block in it, and nothing else.
    resting = for {id, %{level: 0}} <- table, do: id
    held = for {_, %{submerged: held}} <- table, wet <- Map.values(held), do: wet
    sources = for {id, %{source: id}} <- table, do: id
    assert Enum.sort(resting) == Enum.sort(sources ++ held)
    assert map_size(table) == 2 + 2 + (7 + 1) + (3 + 1)
    assert map_size(ids) == map_size(table) + 2
  end

  test "putting a thin block into a source and taking it out gives back the source" do
    {ids, %{liquids: table}} = registry()
    rail = ids["rails:rail"]

    for name <- ["sea:brine", "sea:magma"] do
      source = ids[name]
      wet = Submerged.put(rail, source, table)
      assert wet == ids["rails:rail#in_" <> name]
      assert Submerged.put(0, wet, table) == source
      assert Submerged.put(0, source, table) == 0
      # Another thin block in its place keeps the liquid, a full one or a liquid doesn't.
      assert Submerged.put(rail, wet, table) == wet
      assert Submerged.put(ids["rails:stone"], wet, table) == ids["rails:stone"]
      assert Submerged.put(ids["sea:brine"], wet, table) == ids["sea:brine"]
    end
  end

  test "no edit makes a source where none was" do
    {ids, %{liquids: table}} = registry()
    blocks = Enum.map(["rails:rail", "rails:stone"], &ids[&1])

    for {_, old} <- [{nil, 0} | Enum.to_list(ids)], new <- [0 | blocks] do
      after_edit = Submerged.put(new, old, table)
      was = match?(%{level: 0}, table[old])
      is = match?(%{level: 0}, table[after_edit])
      assert was or not is
      if is, do: assert(table[after_edit].source == table[old].source)
      # In air and in what flows, the block takes the whole place.
      unless was, do: assert(after_edit == new)
    end
  end

  test "liquid flows out of a submerged place as out of its source, and never takes it" do
    {ids, %{liquids: table}} = registry()
    all = [0 | Map.values(ids)]
    # What each place would be without the thin block in it.
    bare = fn id -> if table[id] && table[id].level == 0, do: table[id].source, else: id end

    for id <- all, above <- all, side <- all, below <- all do
      next = LiquidFlow.next(id, above, [{side, below}], table)
      dry = LiquidFlow.next(bare.(id), bare.(above), [{bare.(side), bare.(below)}], table)
      assert bare.(next) == dry
      if bare.(id) != id, do: assert(next == id)
    end
  end

  test "the flow writes only over air and what flows, and only air and what flows" do
    {ids, %{liquids: table}} = registry()
    flows = fn id -> id == 0 or match?(%{level: level} when level > 0, table[id]) end

    for old <- [0 | Map.values(ids)], new <- [0 | Map.values(ids)] do
      assert LiquidFlow.may_write?(old, new, table) == (flows.(old) and flows.(new))
    end

    for name <- ["sea:brine", "rails:rail#in_sea:brine", "rails:rail", "rails:stone"] do
      refute LiquidFlow.may_write?(ids[name], 0, table)
      refute LiquidFlow.may_write?(ids[name], ids["sea:brine#falling"], table)
      refute LiquidFlow.may_write?(0, ids[name], table)
    end
  end

  test "by any play, a place holds only a source that was there or was poured" do
    {ids, %{liquids: table}} = registry()
    rest = fn id -> if match?(%{level: 0}, table[id]), do: table[id].source end
    all = [0 | Map.values(ids)]
    placeable = for name <- ~w(rails:rail rails:stone sea:brine sea:magma), do: ids[name]
    :rand.seed(:exsss, {1, 3, 1})

    for first <- all do
      Enum.reduce(1..200, {first, [rest.(first)]}, fn _, {old, known} ->
        put = Enum.random([0 | placeable])

        {new, known} =
          if :rand.uniform(2) == 1 do
            {Submerged.put(put, old, table), [rest.(put) | known]}
          else
            around = for _ <- 1..4, do: {Enum.random(all), Enum.random(all)}
            next = LiquidFlow.next(old, Enum.random(all), around, table)
            {if(LiquidFlow.may_write?(old, next, table), do: next, else: old), known}
          end

        assert rest.(new) in [nil | known]
        {new, known}
      end)
    end
  end

  test "a body beside a submerged rail swims, and the rail stops it" do
    {ids, tables} = registry()
    wet = ids["rails:rail#in_sea:brine"]
    brine = ids["sea:brine"]

    # A rail along x at z = 0, in brine up to the top of y = 1.
    chunks =
      TestTerrain.chunks(fn
        {_, 0, 0} -> wet
        {_, y, _} when y in 0..1 -> brine
        {_, y, _} when y < 0 -> ids["rails:stone"]
        _ -> 0
      end)

    queries = [
      {{-0.5, 0.0, 0.05}, {0.0, 0.0, 0.0}, 0.1, 0.9},
      {{-0.5, 0.0, -0.5}, {0.0, 0.0, 1.0}, 0.1, 0.9},
      {:ray, {-0.5, 0.5, -0.5}, {0.0, 0.0, 2.0}}
    ]

    assert {:ok, [{_, inside}, {stopped, _}, ray]} = Collision.sweep(chunks, queries, tables)
    # The whole place around the rail is wet, without a pocket of air.
    assert inside.liquid == "sea:brine" and inside.depth == 0.9
    assert {{_, _, z}, {false, false, true}, false, _} = stopped
    assert_in_delta z, 0.15, 1.0e-6
    assert {{_, _, 0.25}, {touch, {-1, 0, 0}}, false} = ray
    assert touch.block == "rails:rail" and touch.connecting
  end
end
