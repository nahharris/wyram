defmodule Wyram.StoneTrunks.Pieces do
  @moduledoc """
  The pieces of a site: standing trunks, fallen ones, slabs and chips.

  A trunk is a stack of layers around one axis: bark, pale wood, dark rings and
  the heart. Each layer is one part and replaces the inside of the one before,
  so a break or a spade meets them in that order. Sizes are those of the
  largest site. Places are whole blocks, and heights count from the ground.

  A piece is `%{solid: [{layer, part}], cuts: [part]}`. A cut removes whatever
  it reaches, also of other pieces, so `Wyram.StoneTrunks.Grove` keeps them apart.
  """
  alias Wyram.Blocks
  alias Wyram.WorldGen.Part

  # At the smallest site a ring is still one block wide.
  @ring 1.8
  # The farthest terrain draws every part at least 11.4 blocks in radius, and a
  # cut no wider than it is. That is 19 here at the smallest site.
  @widest 19
  @full 2 * :math.pi()

  @doc "The layers of a trunk from the bark inward, as `{block, radius}`."
  def layers(radius, seed) do
    bark = max(@ring, radius * 0.085)
    heart = max(1.6, radius * 0.15)
    wood = radius - bark
    count = max(0, trunc((wood - heart - 2) / 5))
    step = (wood - heart) / (count + 1)

    rings =
      for k <- 1..count//1 do
        # Good and bad years: no two rings are the same distance apart.
        middle = wood - k * step + (draw(seed, {:ring, k}) - 0.5) * 1.2
        [{Blocks.PetrifiedRing, middle + @ring / 2}, {Blocks.PetrifiedWood, middle - @ring / 2}]
      end

    [{Blocks.PetrifiedBark, radius}, {Blocks.PetrifiedWood, wood}] ++
      List.flatten(rings) ++ [{Blocks.PetrifiedHeart, heart}]
  end

  @doc """
  A trunk that still stands, `height` blocks tall. Its roots flare at the foot
  and its top is broken off. Options: `lean` moves the top sideways by that
  many blocks, `hollow: true` empties it and opens a cleft at the foot, and
  `scoops`, `splits` and `scars` set how often the top is torn, the side is
  split and the bark has come off.
  """
  def standing({x, z} = at, radius, height, seed, options \\ []) do
    {lx, lz} = polar(Keyword.get(options, :lean, 0), turn(seed, :lean))
    foot = {x, -round(radius * 0.35 + 6), z}
    top = {x + round(lx), height, z + round(lz)}
    # Tall trunks get thinner toward the break.
    narrow = 1 - 0.1 * min(1, height / (5 * radius))
    crown = radius * narrow
    door = if options[:hollow], do: turn(seed, :door)
    count = fn name, most -> Keyword.get(options, name, trunc(draw(seed, name) * (most + 1))) end

    # The trunk ends at its highest break, and that cut reaches around its
    # rounded end, also where distant terrain draws a thin trunk wider.
    # Otherwise a dome would stay above the break.
    cuts =
      [flat(top, {0, 1, 0}, max(crown + 2, @widest))] ++
        scoops(top, crown, height, seed, Keyword.get(options, :scoops, 1 + count.(:scoop, 1))) ++
        splits(at, top, radius, crown, seed, count.(:splits, 2)) ++
        scars(at, radius, height, seed, count.(:scars, 2)) ++
        hollow(foot, top, radius, crown, door)

    %{
      solid: layered(foot, top, radius, narrow, seed) ++ roots(at, radius, seed, door),
      cuts: cuts
    }
  end

  @doc """
  A trunk on the ground from one place to another, sunk in a little and broken
  into `gaps + 1` pieces. Both ends and every break show the rings.
  """
  def fallen({ax, az}, {bx, bz}, radius, seed, gaps) do
    {ux, uz} = unit({bx - ax, bz - az})
    narrow = 0.86
    from = {ax, round(radius * 0.78), az}
    to = {bx, round(radius * narrow * 0.78), bz}
    along = fn t -> {ax + (bx - ax) * t, az + (bz - az) * t} end

    breaks =
      for k <- 1..gaps//1 do
        t = (k + (draw(seed, {:gap, k}) - 0.5) * 0.5) / (gaps + 1)
        skew = (draw(seed, {:skew, k}) - 0.5) * 0.7
        gap(along.(t), turned({-uz, ux}, skew), radius, 4 + 7 * draw(seed, {:width, k}))
      end

    cracks =
      for k <- 0..gaps//1, draw(seed, {:crack, k}) < 0.7 do
        {cx, cz} = along.((k + 0.35 + 0.3 * draw(seed, {:at, k})) / (gaps + 1))
        side = if draw(seed, {:side, k}) < 0.5, do: 1, else: -1
        {qx, qz} = {-uz * side, ux * side}
        high = {round(cx - qx * radius * 0.3), round(radius * 1.8), round(cz - qz * radius * 0.3)}
        low = {round(cx + qx * (radius + 1)), round(radius * 0.4), round(cz + qz * (radius + 1))}
        cut(high, low, {2.2, 0.8})
      end

    ends = [flat(from, {-ux, 0, -uz}, radius + 2), flat(to, {ux, 0, uz}, radius * narrow + 2)]

    %{
      solid: layered(from, to, radius, narrow, seed),
      cuts: ends ++ List.flatten(breaks) ++ cracks
    }
  end

  @doc """
  A disc broken out of a trunk. `:flat` lies on the ground with its rings up.
  A number is the direction its face looks in, and it stands on its rim, half
  sunk in and leaning back.
  """
  def slab({x, z}, radius, seed, lie) do
    thick = max(4, round(radius * 0.36))

    {center, normal} =
      case lie do
        :flat ->
          {{x, thick / 2 - 1, z}, {0, 1, 0}}

        angle ->
          {nx, nz} = polar(1, angle)
          back = 0.15 + 0.25 * draw(seed, :back)
          flat = :math.cos(back)
          {{x, round(radius * 0.5), z}, {nx * flat, :math.sin(back), nz * flat}}
      end

    face = fn side -> add(center, scale(normal, side * thick / 2)) end

    %{
      solid: layered(center, center, radius, 1, seed),
      cuts: [
        flat(face.(1), normal, radius + 2),
        flat(face.(-1), scale(normal, -1), radius + 2)
      ]
    }
  end

  @doc "A lump that broke off: bark on most sides, pale wood where it split."
  def chip({x, z}, radius, seed) do
    {ox, oz} = polar(1, turn(seed, :face))
    y = round(radius * 0.4)
    wood = {x + round(ox), y + 1, z + round(oz)}

    %{
      solid: [
        {0, beam(Blocks.PetrifiedBark, {x, y, z}, {x, y, z}, radius)},
        {1, beam(Blocks.PetrifiedWood, wood, wood, radius - 0.8)}
      ],
      cuts: []
    }
  end

  @doc "A number from 0 to 1 that depends on nothing but the seed and the name."
  def draw(seed, name), do: :erlang.phash2({seed, name}, 1_048_576) / 1_048_576

  def turn(seed, name), do: draw(seed, name) * @full
  def polar(length, angle), do: {length * :math.cos(angle), length * :math.sin(angle)}

  defp layered(from, to, radius, narrow, seed) do
    for {{block, r}, layer} <- Enum.with_index(layers(radius, seed)) do
      {layer, beam(block, from, to, if(narrow == 1, do: r, else: {r, r * narrow}))}
    end
  end

  # Buttresses run down the trunk and out into the ground. Their bark has wood
  # inside, like the trunk.
  defp roots({x, z}, radius, seed, door) do
    count = radius |> Kernel./(3.6) |> round() |> max(4) |> min(8)
    bark = max(@ring, radius * 0.085)

    for k <- 1..count,
        angle = (k + (draw(seed, {:root, k}) - 0.5) * 0.6) * @full / count,
        is_nil(door) or :math.cos(angle - door) < 0.9,
        part <- root({x, z}, radius, bark, angle, {seed, k}) do
      part
    end
  end

  defp root({x, z}, radius, bark, angle, seed) do
    reach = radius * (1.9 + 0.4 * draw(seed, :reach))
    bend = angle + (draw(seed, :bend) - 0.5) * 0.5

    at = fn length, direction, y ->
      {dx, dz} = polar(length, direction)
      {x + round(dx), round(y), z + round(dz)}
    end

    high = at.(radius * 0.45, angle, radius * (0.7 + 0.35 * draw(seed, :rise)))
    knee = at.(radius * 0.45 + (reach - radius * 0.45) * 0.5, angle, radius * 0.16)
    tip = at.(reach, bend, -radius * 0.12 - 1)
    {thick, thin, last} = {radius * 0.38, radius * 0.22, max(1.6, radius * 0.08)}

    [
      {0, beam(Blocks.PetrifiedBark, high, knee, {thick, thin})},
      {0, beam(Blocks.PetrifiedBark, knee, tip, {thin, last})},
      {1, beam(Blocks.PetrifiedWood, high, knee, {thick - bark, thin - bark})}
    ]
  end

  # A ball from above and beside tears the top off at a slant and leaves a
  # crest on the far side.
  defp scoops({tx, ty, tz}, crown, height, seed, count) do
    for k <- 1..count//1 do
      {ox, oz} = polar(crown * (0.6 + 0.15 * draw(seed, {:off, k})), turn(seed, {:scoop, k}))
      radius = crown * (1.4 + 0.15 * draw(seed, {:wide, k}))

      drop =
        min(crown * (0.5 + 0.8 * draw(seed, {:drop, k})), max(2, min(height * 0.45, height - 4)))

      center = {tx + round(ox), round(ty + radius - drop), tz + round(oz)}
      cut(center, center, radius)
    end
  end

  # The trunk has split from the break downward.
  defp splits({x, z}, {tx, ty, tz}, radius, crown, seed, count) do
    for k <- 1..count//1 do
      angle = turn(seed, {:split, k})
      {ax, az} = polar(crown * 0.95, angle)
      {bx, bz} = polar(radius * 1.02, angle)
      deep = ty * (0.25 + 0.35 * draw(seed, {:deep, k}))
      from = {tx + round(ax), ty + 1, tz + round(az)}
      cut(from, {x + round(bx), round(ty - deep), z + round(bz)}, {radius * 0.18 + 1, 0.6})
    end
  end

  # Bark has come off in a strip, down to the pale wood.
  defp scars({x, z}, radius, height, seed, count) do
    bark = max(@ring, radius * 0.085)

    for k <- 1..count//1, height > radius * 2.4 do
      {dx, dz} = polar(radius + 4.5, turn(seed, {:scar, k}))
      low = radius * 1.1 + (height - radius * 2.4) * 0.8 * draw(seed, {:low, k})
      long = 12 + min(30, height * 0.25) * draw(seed, {:long, k})
      place = fn y -> {x + round(dx), round(y), z + round(dz)} end
      cut(place.(low), place.(min(low + long, height - 4)), {bark + 5.5, bark + 4.2})
    end
  end

  defp hollow(_foot, _top, _radius, _crown, nil), do: []

  defp hollow({x, _, z} = foot, {tx, ty, tz}, radius, crown, door) do
    {dx, dz} = polar(1, door)
    place = fn length, y -> {x + round(dx * length), round(y), z + round(dz * length)} end

    [
      cut(foot, {tx, ty + 4, tz}, {radius * 0.6, crown * 0.58}),
      # The way in: a cleft that is wide at the ground and closes above.
      cut(place.(radius * 0.8, -2), place.(radius * 0.9, radius * 1.15), {radius * 0.24, 1})
    ]
  end

  # A row of upright cuts takes a slice out of a fallen trunk. Upright cuts
  # stay upright on any ground, and the faces they leave are flat to within
  # three quarters of a block.
  defp gap({cx, cz}, {qx, qz}, radius, width) do
    half = radius + 3
    count = ceil(2 * half / (2 * :math.sqrt(width * 0.75 - 0.5625)))

    for k <- 0..count do
      s = -half + 2 * half * k / count
      {x, z} = {round(cx + qx * s), round(cz + qz * s)}
      cut({x, -8, z}, {x, round(radius * 2 + 8), z}, width / 2)
    end
  end

  # Half a ball with a flat face through `point`: it removes what lies within
  # `radius` on the side `toward`. A cut that tapers to nothing over a hundredth
  # of a block ends at its wide end, because beyond the narrow end it has no
  # width at all. The face of a break shows the rings.
  defp flat({x, y, z}, {a, b, c}, radius) do
    {x, y, z} = from = {tidy(x), tidy(y), tidy(z)}
    # An upright face keeps both ends in one column, so no slope can turn it over.
    cut(from, {tidy(x - a * 0.01, 5), tidy(y - b * 0.01, 5), tidy(z - c * 0.01, 5)}, {radius, 0})
  end

  defp cut(from, to, radius), do: beam(nil, from, to, radius)

  defp beam(block, from, to, {a, b}),
    do: %Part{block: block, from: from, to: to, radius: {tidy(a), tidy(b)}}

  defp beam(block, from, to, radius),
    do: %Part{block: block, from: from, to: to, radius: tidy(radius)}

  # Whole numbers take the least room in the catalog.
  defp tidy(value, digits \\ 3)
  defp tidy(value, _digits) when is_integer(value), do: value

  defp tidy(value, digits) do
    rounded = Float.round(value, digits)
    if rounded == trunc(rounded), do: trunc(rounded), else: rounded
  end

  defp add({a, b, c}, {x, y, z}), do: {a + x, b + y, c + z}
  defp scale({a, b, c}, k), do: {a * k, b * k, c * k}

  defp unit({x, z}) do
    length = :math.sqrt(x * x + z * z)
    {x / length, z / length}
  end

  defp turned({x, z}, angle) do
    {c, s} = {:math.cos(angle), :math.sin(angle)}
    {x * c - z * s, x * s + z * c}
  end
end
