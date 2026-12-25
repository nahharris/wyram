defmodule Wyram.WorldGen.Part do
  @moduledoc """
  A rounded, tapered piece of a structure, in blocks relative to the structure's origin.

  A part runs from `from` to `to`; `via` bends it towards a third point. `radius` is one
  number or `{start, finish}`, so equal ends give a ball or a beam and a zero finish
  gives a point. `mirror` adds a copy on the other side of the X=0 plane. `repeat`
  places the part that many times, each moved by `step` from the previous one.

  Later parts replace earlier ones. A part without a block removes them, for openings
  and hollow interiors; it never removes terrain.

  A part that tapers to zero over a tiny length ends flat at its wide end: beyond the
  narrow end it has no width. Without a block it is half a ball with a flat face, which
  breaks a thick part off straight. It removes the side away from `to`.
  """
  alias Wyram.WorldGen.Schema

  defstruct block: nil,
            from: {0, 0, 0},
            to: {0, 0, 0},
            via: nil,
            radius: 1,
            mirror: false,
            repeat: 1,
            step: {0, 0, 0}

  @type point :: {number(), number(), number()}
  @type segment :: {point(), point(), {number(), number()}, Wyram.Block.Ref.t() | nil}
  @type t ::
          %__MODULE__{}
          | %{block: Wyram.Block.Ref.t() | nil, spans: [{point(), point(), {number(), number()}}]}

  # A bent part becomes this many straight segments.
  @bends 8

  def new!(attrs), do: Schema.new!(__MODULE__, attrs)

  def validate(%{block: block, spans: spans} = run) when map_size(run) == 2 do
    Schema.result(
      (is_nil(block) or Schema.ref?(block)) and is_list(spans) and spans != [] and
        Enum.all?(spans, fn
          {from, to, {a, b}} -> point?(from) and point?(to) and radius?({a, b})
          _ -> false
        end)
    )
  end

  def validate(value) do
    Schema.result(
      Schema.complete?(value, __MODULE__) and (is_nil(value.block) or Schema.ref?(value.block)) and
        Enum.all?([value.from, value.to, value.step], &point?/1) and bend?(value.via) and
        radius?(value.radius) and is_boolean(value.mirror) and
        Schema.integer?(value.repeat, 1, 64)
    )
  end

  @doc "The straight tapered segments that make up the part."
  @spec segments(t()) :: [segment()]
  def segments(%{block: block, spans: spans}), do: for({a, b, r} <- spans, do: {a, b, r, block})

  def segments(part) do
    for index <- 0..(part.repeat - 1),
        side <- if(part.mirror, do: [1, -1], else: [1]),
        {from, to, radius} <- bend(part) do
      place = fn point ->
        {x, y, z} = move(point, part.step, index)
        {x * side, y, z}
      end

      {place.(from), place.(to), radius, part.block}
    end
  end

  defp bend(%{via: nil} = part), do: [{part.from, part.to, ends(part.radius)}]

  defp bend(part) do
    {first, last} = ends(part.radius)

    at = fn index ->
      t = index / @bends
      point = mix(mix(part.from, part.via, t), mix(part.via, part.to, t), t)
      {point, first + (last - first) * t}
    end

    for index <- 0..(@bends - 1) do
      {{from, start}, {to, finish}} = {at.(index), at.(index + 1)}
      {from, to, {start, finish}}
    end
  end

  defp mix({ax, ay, az}, {bx, by, bz}, t),
    do: {ax + (bx - ax) * t, ay + (by - ay) * t, az + (bz - az) * t}

  defp move({x, y, z}, {dx, dy, dz}, times), do: {x + dx * times, y + dy * times, z + dz * times}

  defp ends({_, _} = radius), do: radius
  defp ends(radius), do: {radius, radius}

  defp bend?(via), do: is_nil(via) or point?(via)

  defp point?({x, y, z}), do: Enum.all?([x, y, z], &Schema.number?(&1, -256, 256))
  defp point?(_), do: false

  defp radius?({a, b}), do: Schema.number?(a, 0, 64) and Schema.number?(b, 0, 64)
  defp radius?(value), do: Schema.number?(value, 0, 64)
end
