defmodule Wyram.Crownbacks.Geometry do
  @moduledoc """
  Local frames. X points across the body, Y up, Z toward the tail.

  All bones are measured in percent of the standing length. `parts/4` turns them into blocks
  and orders them: first what an opening goes through, then the openings, then the bones
  from thin to thick, and last what is lost. So a thick joint covers the shafts that meet
  in it, and each material makes one run of segments.
  """
  alias Wyram.Blocks
  alias Wyram.WorldGen.Part

  def add({x, y, z}, {a, b, c}), do: {x + a, y + b, z + c}
  def mul({x, y, z}, k), do: {x * k, y * k, z * k}
  def sub(a, b), do: add(a, mul(b, -1))
  def mix(a, b, t), do: add(a, mul(sub(b, a), t))
  def length_of({x, y, z}), do: :math.sqrt(x * x + y * y + z * z)
  def unit(v), do: mul(v, 1 / length_of(v))

  def frame(center, yaw, roll) do
    {c, s} = {:math.cos(yaw), :math.sin(yaw)}
    {u, v} = {:math.cos(roll), :math.sin(roll)}

    fn {x, y, z} ->
      across = x * u - y * v
      add(center, {across * c + z * s, x * v + y * u, z * c - across * s})
    end
  end

  def beam(a, b, r), do: %Part{from: a, to: b, radius: r}
  def ball(a, r), do: beam(a, a, r)

  def chain(points) do
    for [{a, r}, {b, s}] <- Enum.chunk_every(points, 2, 1, :discard), do: beam(a, b, {r, s})
  end

  @doc "An opening of the animal itself. It goes only through the `core/1` around it."
  def cut(a, b, r), do: %{beam(a, b, r) | block: :cut}

  @doc "What broke away after death. It goes through every bone."
  def lost(a, b, r), do: %{beam(a, b, r) | block: :lost}

  @doc "Bones that a `cut/3` opens."
  def core(bones), do: tag(bones, :core)

  @doc "Bones that make a wall or a joint, and stay whole blocks at every size."
  def solid(bones), do: tag(bones, :solid)

  defp tag(bones, name),
    do: for(bone <- List.flatten([bones]), do: %{bone | block: bone.block || name})

  # A bone that snapped ends in one long and one short splinter.
  def splinter(from, to, r) do
    along = {x, _, z} = unit(sub(to, from))
    side = if abs(x) + abs(z) < 0.01, do: {1, 0, 0}, else: unit({z, 0, -x})
    long = add(mul(along, 1.9 * r), mul(side, 0.45 * r))
    short = sub(mul(along, 1.0 * r), mul(side, 0.6 * r))

    [
      beam(to, add(to, long), {0.72 * r, 0.12 * r}),
      beam(to, add(to, short), {0.66 * r, 0.25 * r})
    ]
  end

  # Neighbors in a row need a block of air between them. On a young skeleton there is only
  # room for every second or third.
  def every(%{grain: blocks}, spacing), do: max(1, round(2.9 / (spacing * blocks)))
  def every(_, _), do: 1

  @doc "Moves a find so that it lies around its anchor."
  def centered(bones) do
    bones = List.flatten(bones)

    ends =
      for %{from: from, to: to, radius: r, block: block} <- bones,
          block not in [:cut, :lost],
          {a, b} = if(is_tuple(r), do: r, else: {r, r}),
          end_and_radius <- [{from, a}, {to, b}],
          do: end_and_radius

    middle = fn axis ->
      low = for({p, r} <- ends, do: elem(p, axis) - r) |> Enum.min()
      high = for({p, r} <- ends, do: elem(p, axis) + r) |> Enum.max()
      (low + high) / 2
    end

    shift = {-middle.(0), 0, -middle.(2)}
    for bone <- bones, do: %{bone | from: add(bone.from, shift), to: add(bone.to, shift)}
  end

  def parts(bones, block, length, breed) do
    k = length / 100
    # At the smallest scale a thin part can pass between block centers.
    # Give it a one-block outline while keeping nasal passages open.
    minimum = if length <= 60, do: 0.66, else: 0

    # The later studies use a 1/128 block drawing grid. Keep the original
    # grazer's measurements unrounded at every scale.
    snap = fn n -> if breed == :sixpeak, do: n, else: round(n * 128) / 128 end
    point = fn {x, y, z} -> {snap.(x * k), snap.(y * k), snap.(z * k)} end

    bones
    |> List.flatten()
    |> Enum.map(fn bone ->
      {a, b} = if is_tuple(bone.radius), do: bone.radius, else: {bone.radius, bone.radius}
      {layer, made, margin, least} = material(bone.block, block, (a + b) / 2 * k, minimum)
      size = fn r -> snap.(max(r * k + margin, least)) end
      radius = if is_tuple(bone.radius), do: {size.(a), size.(b)}, else: size.(a)
      {layer, %{bone | block: made, from: point.(bone.from), to: point.(bone.to), radius: radius}}
    end)
    |> Enum.sort_by(&elem(&1, 0))
    |> Enum.map(&elem(&1, 1))
  end

  # The layer of a bone, its block, how much wider it is drawn, and the least radius.
  defp material(:core, block, _, minimum), do: {0, block, 0, minimum}
  defp material(:cut, _, _, _), do: {1, nil, 0, 0}
  defp material(:solid, block, _, minimum), do: {5, block, 0, minimum}
  defp material(:lost, _, _, _), do: {6, nil, 0, 0}

  # A young bone thinner than a block and a half takes the shape next to its true thickness.
  # Blocks of these shapes fill only the middle of their place and meet through its sides.
  # So draw the line wider by what the shape leaves free, and wide enough that the places
  # share sides: below a radius of 0.8 a slanted line falls apart at the corners.
  defp material(nil, Blocks.BrightBone, radius, _) when radius < 0.3,
    do: {2, Blocks.BrightBoneTip, 0.375, 0.75}

  defp material(nil, Blocks.BrightBone, radius, _) when radius < 0.5,
    do: {3, Blocks.BrightBoneSlender, 0.25, 0.9}

  defp material(nil, Blocks.BrightBone, radius, _) when radius < 0.75,
    do: {4, Blocks.BrightBoneShaft, 0.125, 0.9}

  defp material(nil, block, _, minimum), do: {5, block, 0, minimum}
end
