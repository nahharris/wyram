defmodule Wyram.Engine.BlockRegistry do
  @moduledoc "Finite liquid states share packed handles with blocks and persistent logical names."
  alias Wyram.Engine.Surfaces

  def expand(blocks) do
    Enum.flat_map(blocks, fn block ->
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
    |> Enum.sort_by(& &1.id)
  end

  def tables(blocks, ids) do
    liquids =
      Map.new(Enum.filter(blocks, &Map.has_key?(&1, :state)), fn block ->
        {name, level, falling} = block.state
        config = block.descriptor.liquid

        variants =
          [ids[name] | Enum.map(1..config.max_level, &ids[name <> "#flow_#{&1}"])] ++
            [ids[name <> "#falling"]]

        {ids[block.id],
         Map.merge(config, %{
           source: ids[name],
           level: level,
           falling: falling,
           variants: variants,
           identity: name
         })}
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
           liquid: if(liquid, do: liquid.source, else: 0)
         }}
      end)

    noncolliding =
      blocks
      |> Enum.filter(&(&1.descriptor.collision.primitive == :none))
      |> Enum.map(&ids[&1.id])
      |> Enum.sort()

    textures =
      for %{descriptor: %{material: %{texture: texture}}} = block <- blocks, into: %{} do
        {ids[block.id], wire_texture(texture)}
      end

    %{
      liquids: liquids,
      render: render,
      noncolliding: noncolliding,
      connecting: connecting(blocks, ids),
      surfaces: Surfaces.table(blocks, ids),
      textures: textures,
      immersion: immersion(liquids)
    }
  end

  # Resolve names once, after every plugin and liquid variant has a handle.
  defp connecting(blocks, ids) do
    for %{descriptor: %{geometry: %{primitive: :connecting} = shape}} = block <- blocks do
      holds =
        for other <- blocks,
            Enum.any?(Map.get(other.descriptor, :tags, []), &(&1 in shape.holds)),
            do: Map.fetch!(ids, other.id)

      {Map.fetch!(ids, block.id), shape.width, holds}
    end
  end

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

    Map.merge(faces, Map.take(texture, [:upright, :motion]))
  end
end
