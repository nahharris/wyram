defmodule Wyram.Engine.HandUse do
  @moduledoc "Resolve an empty-hand use along the click direction from the settled player's eyes."
  alias Wyram.Ability.Vector
  alias Wyram.Block.Ref
  alias Wyram.Engine.{PluginManager, World}

  @reach 3.0

  def read_cells(cells) do
    liquids = PluginManager.liquids()
    blocks = PluginManager.blocks()
    puddle = blocks["wyram:puddle"]
    full = blocks["wyram:filled_catcher"]

    for {cell, id} <- World.get_blocks(cells), id != 0, into: %{} do
      {cell,
       case liquids[id] do
         nil when id == puddle -> "wyram:water"
         nil when id == full -> {:catcher, id, blocks["wyram:rain_catcher"]}
         nil -> {:block, id}
         liquid -> liquid.identity
       end}
    end
  end

  def food_id(definitions) do
    case Enum.find(definitions, &(&1.id == "player")) do
      %{food: %Ref{} = ref} ->
        PluginManager.blocks()[Ref.canonical_id(ref)]

      _ ->
        nil
    end
  end

  def apply_to(%{survival: %{thirst: 1.0, hunger: 1.0}}, _, _, _), do: :miss

  def apply_to(body, {yaw, pitch}, read, food) do
    {x, y, z} = body.position
    origin = {x, y + body.eye_height, z}
    direction = Vector.look(yaw, pitch)
    cells = ray(origin, direction)
    blocks = read.(cells)
    drink = body.liquids.drink

    case Enum.find(cells, &blocks[&1]) do
      nil ->
        :miss

      cell ->
        case blocks[cell] do
          ^drink when is_binary(drink) and body.survival.thirst < 1.0 ->
            {:ok, %{body.survival | thirst: 1.0}}

          target ->
            consume(target, cell, food, body.survival)
        end
    end
  catch
    :exit, _ -> :miss
  end

  defp consume({:catcher, full, empty}, cell, _, %{thirst: thirst} = survival)
       when thirst < 1.0 do
    case World.empty_catcher(cell, full, empty) do
      {:ok, _} -> {:ok, %{survival | thirst: 1.0}}
      _ -> :miss
    end
  end

  defp consume({:block, id}, cell, id, %{hunger: hunger} = survival)
       when hunger < 1.0 and is_integer(id) do
    with {:ok, _} <- World.harvest(cell, id), do: {:ok, %{survival | hunger: 1.0}}
  end

  defp consume(_, _, _, _), do: :miss

  # Split at every crossed voxel face. A fixed sampling stride could skip a
  # corner of a wall and let the player drink through it.
  defp ray(origin, direction) do
    axes = Enum.zip(Tuple.to_list(origin), Tuple.to_list(direction))

    crossings =
      for {at, speed} <- axes,
          speed != 0,
          face <- floor(at - @reach)..ceil(at + @reach),
          t = (face - at) / speed,
          t > 0 and t < @reach,
          do: t

    [0.0, @reach | crossings]
    |> Enum.sort()
    |> Enum.dedup()
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.map(fn [a, b] ->
      axes |> Enum.map(fn {at, speed} -> floor(at + speed * ((a + b) / 2)) end) |> List.to_tuple()
    end)
  end
end
