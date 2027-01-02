defmodule Wyram.Engine.BlockRegistry do
  @moduledoc """
  Finite liquid states share packed handles with blocks and persistent logical names. So do
  blocks that share their place with a liquid, see `Wyram.Engine.Submerged`.
  """
  alias Wyram.Block
  alias Wyram.Engine.Surfaces

  def expand(blocks) do
    blocks
    |> Enum.flat_map(fn block ->
      case block.descriptor do
        %{liquid: %{max_level: max}} ->
          [
            Map.put(block, :state, {block.id, 0, false})
            | Enum.map(1..max, fn level ->
                block
                |> Map.put(:id, block.id <> "#flow_#{level}")
                |> Map.put(:state, {block.id, level, false})
              end)
          ] ++
            [
              block
              |> Map.put(:id, block.id <> "#falling")
              |> Map.put(:state, {block.id, max + 1, true})
            ]

        _ ->
          [block]
      end
    end)
    |> Enum.concat(submerged(blocks))
    |> Enum.sort_by(& &1.id)
  end

  # Every block that leaves room in its place, in every liquid. It keeps what a body meets.
  # The state and the material are those of the source.
  defp submerged(blocks) do
    for %{descriptor: %{liquid: %{} = settings}} = liquid <- blocks,
        block <- blocks,
        thin?(block.descriptor) do
      descriptor = %{block.descriptor | material: liquid.descriptor.material}

      block
      |> Map.put(:id, Block.Submerged.name(block.id, liquid.id))
      |> Map.put(:state, {liquid.id, 0, false})
      |> Map.put(:submerged, block.id)
      |> Map.put(:descriptor, Map.put(descriptor, :liquid, settings))
    end
  end

  defp thin?(%{geometry: %{primitive: primitive}}), do: primitive != :cube
  defp thin?(_), do: false

  def flow_palette(name, ids) do
    with falling when is_integer(falling) <- ids[name <> "#falling"],
         [_ | _] = levels <- for(i <- 1..7, id = ids[name <> "#flow_#{i}"], do: id) do
      [[Map.fetch!(ids, name) | levels] ++ [falling]]
    else
      _ -> []
    end
  end

  def tables(blocks, ids) do
    # The blocks that a source can hold, with their handles in it.
    held =
      Enum.group_by(
        Enum.filter(blocks, &Map.has_key?(&1, :submerged)),
        fn %{state: {liquid, _, _}} -> liquid end,
        &{ids[&1.submerged], ids[&1.id]}
      )

    liquids =
      Map.new(Enum.filter(blocks, &Map.has_key?(&1, :state)), fn block ->
        {name, level, falling} = block.state
        config = block.descriptor.liquid

        variants =
          [ids[name] | Enum.map(1..config.max_level, &ids[name <> "#flow_#{&1}"])] ++
            [ids[name <> "#falling"]]

        state = %{
          source: ids[name],
          level: level,
          falling: falling,
          variants: variants,
          identity: name
        }

        # Only the source has the list, as every region keeps a copy of this table.
        state =
          if block.id == name,
            do: Map.put(state, :submerged, Map.new(Map.get(held, name, []))),
            else: state

        {ids[block.id], Map.merge(config, state)}
      end)

    render =
      Map.new(blocks, fn block ->
        id = ids[block.id]
        material = block.descriptor.material
        liquid = liquids[id]

        height =
          if liquid, do: fill(liquid), else: 1.0

        {id,
         %{
           opacity: Map.get(material, :opacity, 255),
           emissive: material.mode == :emissive,
           height: height,
           liquid: if(liquid, do: liquid.source, else: 0),
           # What stands in the liquid.
           block: Map.get(ids, block[:submerged], 0)
         }}
      end)

    noncolliding =
      blocks
      |> Enum.filter(&(&1.descriptor.collision.primitive == :none))
      |> Enum.map(&ids[&1.id])
      |> Enum.sort()

    textures =
      for %{descriptor: %{material: %{texture: texture}}} = block <- blocks,
          # Clients draw the block and the liquid with the drawings of each.
          not is_map_key(block, :submerged),
          into: %{},
          do: {ids[block.id], wire_texture(texture)}

    %{
      liquids: liquids,
      render: render,
      noncolliding: noncolliding,
      connecting: shapes(blocks, ids),
      surfaces: Surfaces.table(blocks, ids),
      passages: Surfaces.passages(blocks, ids),
      textures: textures,
      immersion: immersion(liquids)
    }
  end

  # Every block that leaves room in its place, as native/crates/wyram_core/src/shape.rs reads it:
  # its handle, a code for its shape and the handles that it holds on to. Codes up to 7 are the
  # widths of connecting blocks, as before there were other shapes.
  defp shapes(blocks, ids) do
    for %{descriptor: %{geometry: %{primitive: primitive} = shape}} = block <- blocks,
        primitive != :cube do
      {code, holds} = shape(shape, blocks, ids)
      {Map.fetch!(ids, block.id), code, holds}
    end
  end

  # Resolve names once, after every plugin and liquid variant has a handle. A submerged block
  # has the tags of the block, so it connects as in air.
  defp shape(%{primitive: :connecting} = shape, blocks, ids) do
    holds =
      for other <- blocks,
          Enum.any?(Map.get(other.descriptor, :tags, []), &(&1 in shape.holds)),
          do: Map.fetch!(ids, other.id)

    {shape.width, holds}
  end

  defp shape(%{primitive: :spray}, _blocks, _ids), do: {8, []}
  defp shape(%{primitive: :ground_cover}, _blocks, _ids), do: {9, []}
  defp shape(%{primitive: :layer, height: height}, _blocks, _ids), do: {16 + height, []}

  # How much of its cell a liquid fills from below.
  defp fill(%{level: level, falling: falling, max_level: max}),
    do: if(level > 0 and not falling, do: (max + 1 - level) / (max + 1), else: 1.0)

  # What characters need to know: the liquid of each block and how much of the cell it fills, and
  # how each liquid treats what is in it.
  defp immersion(liquids) do
    %{
      fills: for({id, liquid} <- liquids, do: {id, liquid.source, fill(liquid)}),
      kinds:
        for {id, %{source: id} = liquid} <- liquids, into: %{} do
          {id,
           %{
             liquid: liquid.identity,
             thickness: Map.get(liquid, :thickness, 1.0),
             buoyancy: Map.get(liquid, :buoyancy, 1.0)
           }}
        end
    }
  end

  defp wire_texture(texture) do
    faces =
      Map.new([:top, :side, :bottom], fn face ->
        {face,
         Enum.map(texture[face], fn {weight, pixels} -> [weight, Base.encode64(pixels)] end)}
      end)

    texture
    |> Map.take([:upright, :motion])
    |> Map.merge(faces)
    |> Map.merge(wire_afterglow(texture))
  end

  defp wire_afterglow(%{afterglow: colors}),
    do: %{afterglow: Enum.map(colors, &Tuple.to_list/1)}

  defp wire_afterglow(_), do: %{}
end
