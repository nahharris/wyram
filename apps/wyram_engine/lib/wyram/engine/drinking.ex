defmodule Wyram.Engine.Drinking do
  @moduledoc "Resolve an empty-hand use along the settled player's sight line."
  alias Wyram.Ability.Vector
  alias Wyram.Engine.{PluginManager, World}

  @reach 3.0

  def read_cells(cells) do
    liquids = PluginManager.liquids()

    for {cell, id} <- World.get_blocks(cells), id != 0, into: %{} do
      {cell,
       case liquids[id] do
         nil -> :solid
         liquid -> liquid.identity
       end}
    end
  end

  def water?(body, read) do
    {x, y, z} = body.position
    origin = {x, y + body.eye_height, z}
    direction = Vector.look(body.yaw, body.pitch)
    cells = ray(origin, direction)
    blocks = read.(cells)
    Enum.find_value(cells, &blocks[&1]) == "wyram:water"
  catch
    :exit, _ -> false
  end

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
