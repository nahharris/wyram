defmodule Wyram.WorldGen.Part do
  @moduledoc """
  A rounded, tapered piece of a structure, in blocks relative to the structure's origin.

  A part runs from `from` to `to`; `via` bends it towards a third point. `radius` is one
  number or `{start, finish}`, so equal ends give a ball or a beam and a zero finish
  gives a point. `mirror` adds a copy on the other side of the X=0 plane. `repeat`
  places the part that many times, each moved by `step` from the previous one.

  Later parts replace earlier ones. A part without a block removes them, for openings
  and hollow interiors; it never removes terrain. A thin block that stands in a liquid names
  that too, as a `Wyram.Block.Submerged`.

  A part that tapers to zero over a tiny length ends flat at its wide end: beyond the
  narrow end it has no width. Without a block it is half a ball with a flat face, which
  breaks a thick part off straight. It removes the side away from `to`.
  """
  alias Wyram.Block.{Ref, Submerged}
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
  @type block :: Ref.t() | Submerged.t() | nil
  @type segment :: {point(), point(), {number(), number()}, block()}
  @type t ::
          %__MODULE__{}
          | %{
              block: block(),
              spans: binary() | [{point(), point(), {number(), number()}}]
            }

  # A bent part becomes this many straight segments.
  @bends 8
  @block "a block, a %Wyram.Block.Submerged{} or nil"

  def new!(attrs), do: Schema.new!(__MODULE__, attrs)

  # Eight signed words per segment. Only use the grid when the decoded
  # spans match exactly. Keep integers and off-grid measurements as authored.
  @doc false
  def compact_spans(spans) do
    packed =
      for {{x, y, z}, {a, b, c}, {r, s}} <- spans,
          value <- [x, y, z, a, b, c, r, s],
          into: <<>>,
          do: <<round(value * 128)::signed-16>>

    if unpack(packed) === spans, do: packed, else: spans
  end

  defp unpack(bytes) do
    for <<x::signed-16, y::signed-16, z::signed-16, a::signed-16, b::signed-16, c::signed-16,
          r::signed-16, s::signed-16 <- bytes>>,
        do: {{x / 128, y / 128, z / 128}, {a / 128, b / 128, c / 128}, {r / 128, s / 128}}
  end

  def validate(value), do: Schema.result(problem(value) == nil)

  @doc false
  def problem(%{spans: bytes} = run) when is_binary(bytes) do
    if rem(byte_size(bytes), 16) == 0,
      do: problem(%{run | spans: unpack(bytes)}),
      else: "spans: are cut off"
  end

  def problem(%{block: block, spans: spans} = run) when map_size(run) == 2 do
    cond do
      not block?(block) -> "block: is #{Schema.show(block)}, but takes #{@block}"
      not (is_list(spans) and spans != [] and Enum.all?(spans, &span?/1)) -> "spans: are damaged"
      true -> nil
    end
  end

  def problem(value), do: Schema.problem(value, __MODULE__, &checks/1)

  defp checks(_) do
    point = "{x, y, z} with numbers from -256 to 256"

    [
      {:block, &block?/1, @block},
      {:from, &point?/1, point},
      {:to, &point?/1, point},
      {:step, &point?/1, point},
      {:via, &bend?/1, "nil or #{point}"},
      {:radius, &radius?/1, "a number from 0 to 64, or {start, finish} with two of them"},
      {:mirror, &is_boolean/1, "true or false"},
      Schema.whole(:repeat, 1, 64)
    ]
  end

  defp block?(block), do: is_nil(block) or Schema.place?(block)

  defp span?({from, to, {_, _} = radius}), do: point?(from) and point?(to) and radius?(radius)
  defp span?(_), do: false

  @doc "The straight tapered segments that make up the part."
  @spec segments(t()) :: [segment()]
  def segments(%{spans: bytes} = run) when is_binary(bytes),
    do: segments(%{run | spans: unpack(bytes)})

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
