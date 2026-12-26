defmodule Wyram.Playground.Course do
  @moduledoc """
  A small piece of terrain for trying one move, as plain data.

  A course is written in its own coordinates. The ground's top is `y = 0`, a character
  looks along `-Z` and `X` runs to its right. The world and the tests both build their
  terrain from the same course.

  `boxes` are `{xs, ys, zs, block}`: inclusive ranges of cells filled with a block name,
  or with `:air` to dig into the ground. Where boxes overlap, the last one wins.

  `starts` names the places to begin from, as feet positions. The first one is used when
  no name is given.

  `creatures` are `{id, creature, feet, yaw}`. Each has its own ID, and the creature is one that an
  installed plugin declares, such as `"test_playground:light_dummy"`.
  """
  alias Wyram.Engine.{ChunkData, WorldGenerator}

  @enforce_keys [:id, :starts, :boxes]
  defstruct [:id, :starts, :boxes, creatures: []]

  @type block :: String.t() | :air
  @type box :: {Range.t(), Range.t(), Range.t(), block()}
  @type position :: {float(), float(), float()}
  @type creature :: {String.t(), String.t(), position(), float()}
  @type t :: %__MODULE__{
          id: String.t(),
          starts: [{term(), position()}],
          boxes: [box()],
          creatures: [creature()]
        }
  @type key :: {integer(), integer(), integer()}

  @ground ["wyram:grass", "wyram:dirt", "wyram:stone"]

  @doc "The feet position of a named start, or of the first one."
  @spec start(t()) :: position()
  def start(%__MODULE__{starts: [{_, position} | _]}), do: position

  @spec start(t(), term()) :: position()
  def start(%__MODULE__{starts: starts}, name) do
    {_, position} = List.keyfind!(starts, name, 0)
    position
  end

  @doc "The same course moved by whole blocks."
  @spec move(t(), key()) :: t()
  def move(course, {dx, dy, dz}) do
    %{
      course
      | starts:
          Enum.map(course.starts, fn {name, {x, y, z}} -> {name, {x + dx, y + dy, z + dz}} end),
        boxes:
          Enum.map(course.boxes, fn {xs, ys, zs, block} ->
            {Range.shift(xs, dx), Range.shift(ys, dy), Range.shift(zs, dz), block}
          end),
        creatures:
          Enum.map(course.creatures, fn {id, creature, {x, y, z}, yaw} ->
            {id, creature, {x + dx, y + dy, z + dz}, yaw}
          end)
    }
  end

  @doc "The columns from the leftmost to the rightmost cell of a course."
  @spec width(t()) :: Range.t()
  def width(course), do: span(course, 0)

  @doc """
  The course and the ground around it as packed chunks, ready for the native collision.

  `ids` turns a block name into its handle. By default every block is a solid `1`.
  """
  @spec terrain(t(), (String.t() -> non_neg_integer())) :: [{key(), binary()}]
  def terrain(course, ids \\ fn _ -> 1 end) do
    [xs, ys, zs] = for axis <- 0..2, do: chunks_of(span(course, axis), 1)
    build([course], for(x <- xs, y <- ys, z <- zs, do: {x, y, z}), ids)
  end

  @doc "Only the chunks that differ from the bare ground, for a whole set of courses."
  @spec changed_chunks([t()], (String.t() -> non_neg_integer())) :: [{key(), binary()}]
  def changed_chunks(courses, ids) do
    keys =
      for course <- courses,
          {xs, ys, zs, _} <- course.boxes,
          x <- chunks_of(xs, 0),
          y <- chunks_of(ys, 0),
          z <- chunks_of(zs, 0),
          uniq: true,
          do: {x, y, z}

    build(courses, keys, ids)
  end

  @doc "The endless flat ground that every course stands on."
  @spec ground(key(), (String.t() -> non_neg_integer())) :: WorldGenerator.description()
  def ground(spawn, ids), do: WorldGenerator.flat(Enum.map(@ground, ids), spawn)

  defp build(courses, keys, ids) do
    {:ok, ground} = {0, 0, 0} |> ground(ids) |> WorldGenerator.open(0)

    # Later boxes win, so look for the last one first.
    boxes =
      courses
      |> Enum.flat_map(& &1.boxes)
      |> Enum.map(fn {xs, ys, zs, block} -> {xs, ys, zs, handle(block, ids)} end)
      |> Enum.reverse()

    for {key, data} <- WorldGenerator.chunks(ground, keys), do: {key, fill(key, data, boxes)}
  end

  defp handle(:air, _), do: 0
  defp handle(block, ids), do: ids.(block)

  defp fill({cx, cy, cz}, data, boxes) do
    [xs, ys, zs] = for at <- [cx, cy, cz], do: (at * 16)..(at * 16 + 15)

    inside =
      Enum.reject(boxes, fn {bx, by, bz, _} ->
        Range.disjoint?(bx, xs) or Range.disjoint?(by, ys) or Range.disjoint?(bz, zs)
      end)

    handles = for <<id::little-16 <- ChunkData.full(data)>>, do: id
    cells = for y <- ys, z <- zs, x <- xs, do: {x, y, z}

    for {cell, id} <- Enum.zip(cells, handles),
        into: <<>>,
        do: <<block(inside, cell, id)::little-16>>
  end

  defp block(boxes, {x, y, z}, ground) do
    Enum.find_value(boxes, ground, fn {xs, ys, zs, id} ->
      if x in xs and y in ys and z in zs, do: id
    end)
  end

  defp span(course, axis) do
    cells = Enum.map(course.starts, fn {_, position} -> floor(elem(position, axis)) end)
    edges = Enum.flat_map(course.boxes, &[elem(&1, axis).first, elem(&1, axis).last])
    {low, high} = Enum.min_max(cells ++ edges)
    low..high
  end

  defp chunks_of(low..high//_, margin),
    do: (Integer.floor_div(low, 16) - margin)..(Integer.floor_div(high, 16) + margin)
end
