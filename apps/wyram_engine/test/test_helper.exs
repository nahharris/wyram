ExUnit.start()

defmodule Wyram.TestCreature do
  alias Wyram.Character.{Definition, State}

  # The standard creature. `without:` leaves abilities out by module, and `with:` gives others
  # different settings.
  def new(position, changes \\ []) do
    %{body: body, abilities: abilities} = Definition.player()
    changed = Map.new(Keyword.get(changes, :with, []), &{&1.__struct__, &1})
    kept = Enum.reject(abilities, &(&1.__struct__ in Keyword.get(changes, :without, [])))
    State.new(body, Enum.map(kept, &Map.get(changed, &1.__struct__, &1)), position)
  end
end

defmodule Wyram.TestTerrain do
  # Small terrain with liquids, for the real native collision. `block` gives the name of the block
  # in a cell, or nil: `:stone`, `:water` and `:lava`, `{:water, level}` for one that flows and
  # `{:water, :falling}`. It covers 48 blocks around the origin, except the chunks in `missing:`.
  alias Wyram.Engine.{BlockRegistry, Collision}
  alias Wyram.Playground.Course

  def build(block, options \\ []) do
    %{handles: handles, tables: tables} = registry(Keyword.get(options, :liquids, %{}))
    missing = Keyword.get(options, :missing, [])

    chunks =
      for cx <- -2..1, cy <- -2..1, cz <- -2..1, {cx, cy, cz} not in missing do
        data =
          for y <- 0..15, z <- 0..15, x <- 0..15, into: <<>> do
            name = block.({cx * 16 + x, cy * 16 + y, cz * 16 + z})
            <<Map.fetch!(handles, name)::little-16>>
          end

        {{cx, cy, cz}, data}
      end

    &Collision.sweep(chunks, &1, tables)
  end

  # What the native collision answers where no terrain is loaded.
  def missing(queries), do: {:ok, Enum.map(queries, &nothing/1)}

  defp nothing({:ray, from, _}), do: {from, nil, true}

  defp nothing({from, _, _, _}),
    do: {from, {false, false, false}, true, {nil, nil, nil}}

  # The same for a course of the playground. `name` turns the names of its blocks into those here.
  def course(course, name, options \\ []) do
    %{handles: handles, tables: tables} = registry(Keyword.get(options, :liquids, %{}))
    chunks = Course.terrain(course, &Map.fetch!(handles, name.(&1)))
    &Collision.sweep(chunks, &1, tables)
  end

  # `changes` holds other settings for a liquid.
  defp registry(changes) do
    liquids = %{
      water: %{flow_ms: 200, max_level: 7, thickness: 1.0, buoyancy: 1.0},
      lava: %{flow_ms: 800, max_level: 3, thickness: 3.0, buoyancy: 1.2}
    }

    solid = %{id: "test:stone", descriptor: descriptor(:cube)}

    blocks =
      for {name, liquid} <- liquids do
        liquid = Map.merge(liquid, Map.get(changes, name, %{}))
        %{id: "test:#{name}", descriptor: Map.put(descriptor(:none), :liquid, liquid)}
      end

    expanded = BlockRegistry.expand([solid | blocks])
    ids = expanded |> Enum.map(& &1.id) |> Enum.with_index(1) |> Map.new()

    handles =
      for {"test:" <> name, id} <- ids, into: %{nil: 0} do
        case String.split(name, ["#flow_", "#"]) do
          [name] -> {String.to_atom(name), id}
          [name, "falling"] -> {{String.to_atom(name), :falling}, id}
          [name, level] -> {{String.to_atom(name), String.to_integer(level)}, id}
        end
      end

    %{handles: handles, tables: BlockRegistry.tables(expanded, ids)}
  end

  defp descriptor(collision) do
    %{
      geometry: %{primitive: :cube},
      collision: %{primitive: collision},
      material: %{color: {1, 2, 3}, mode: :opaque}
    }
  end
end
