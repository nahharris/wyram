defmodule Wyram.GiantTrees do
  @moduledoc """
  Two ages of woodland giants. Heights count from the ground at each joint.
  Large limbs are solid wood. Only their fingers and root tips are thin.
  """
  alias Wyram.Blocks
  alias Wyram.WorldGen.{Part, Structure}

  def woodland do
    [
      %Structure{
        salt: 511,
        distance: 1450,
        scale: {0.84, 1.0},
        wear: 0.12,
        max_slope: 0.3,
        follow_ground: true,
        parts: hollow(92, 0, false),
        alternatives: [
          hollow(84, 27, false),
          hollow(98, -65, false),
          hollow(88, 103, true),
          hollow(81, 152, false)
        ]
      },
      %Structure{
        salt: 512,
        distance: 640,
        scale: {0.8, 1.0},
        max_slope: 0.35,
        follow_ground: true,
        parts: living(0, 0),
        alternatives: [living(4, -6), living(-4, 4)]
      }
    ]
  end

  # The taller trees draw their arms in. A low fork spreads nearly sideways.
  defp living(lift, spread) do
    trunk = [
      beam(Blocks.Wood, {0, -12, 0}, {0, 16, 0}, 10, 6),
      beam(Blocks.Wood, {0, 16, 0}, {-2, 34, 1}, 6, 5),
      beam(Blocks.Wood, {-2, 34, 1}, {3, 52 + lift, -2}, 5, 3)
    ]

    # Heading, height of fork, reach, height of the outer leaves, turn.
    arms =
      for {angle, y, reach, top, turn} <- [
            {12, 20, 29, 43, 18},
            {147, 23, 32, 41, -24},
            {268, 27, 28, 47, 19},
            {76, 30, 26, 52, -16},
            {207, 34, 25, 55, 18},
            {325, 39, 22, 56, -22},
            {116, 43, 15, 61, 24},
            {243, 47, 13, 64, -15},
            {30, 51, 8, 68, 15}
          ] do
        arm(angle + lift * rem(y, 5), y, reach + spread, top + lift, turn)
      end

    List.flatten([trunk, roots(Blocks.Wood, 0), arms])
  end

  defp arm(angle, y, reach, top, turn) do
    base = {0, y, 0}
    elbow = polar(angle, reach * 0.56, y + 6)
    fork = polar(angle + turn, reach, top - 8)
    side = polar(angle - turn, reach * 0.85, top - 4)
    tip = polar(angle + turn, reach + 2, top)
    fringe = polar(angle + turn + 10, reach + 12, top - 5)

    [
      beam(Blocks.Wood, base, elbow, 4, 3),
      beam(Blocks.Wood, elbow, fork, 3, 1.75),
      beam(Blocks.Wood, elbow, side, 2, 1.25),
      beam(Blocks.Branch, fork, tip, 1.5, 1),
      beam(Blocks.Branch, side, up(side, 6), 1.25, 1),
      # Overlapping fans, with a low fringe on one side of each fork.
      beam(Blocks.Leaves, up(side, 6), tip, 6, 9),
      beam(Blocks.Leaves, tip, polar(angle + turn + 12, reach + 11, top - 3), 8, 5),
      beam(Blocks.Leaves, tip, polar(angle + turn - 18, reach + 8, top + 3), 8, 6),
      beam(Blocks.Leaves, up(tip, 2), polar(angle, reach * 0.55, top + 3), 7, 6),
      beam(Blocks.Leaves, fringe, up(fringe, -3 - rem(y, 6)), 3, 1.25)
    ]
  end

  defp roots(block, extra) do
    for {angle, reach, height, turn} <- [
          {28, 20, 14, 12},
          {84, 26, 19, -14},
          {131, 17, 9, 12},
          {195, 25, 17, 15},
          {247, 21, 12, -11},
          {306, 27, 16, 10}
        ] do
      # The hollow opens to east and west. Keep its main feet clear.
      angle = if extra > 0 and angle == 195, do: 213, else: angle
      knee = polar(angle, extra + reach * 0.65, height * 0.58)
      foot = polar(angle + turn, extra + reach, 1)
      tip = polar(angle + turn * 2, extra + reach + 5, -3)

      [
        beam(block, {0, height + extra, 0}, knee, 5 + extra / 4, 3),
        beam(block, knee, foot, 3, 2),
        beam(block, foot, up(foot, -10), 2, 1.5),
        beam(Blocks.Root, foot, tip, 1.5, 1.25),
        beam(Blocks.Root, up(foot, 1), polar(angle, extra + reach + 4, -4), 1.5, 1)
      ]
    end
  end

  # Splintered shell, with new trees taking root on the broken limbs.
  # One of the five silhouettes still feeds a living arm.
  defp hollow(height, turn, alive) do
    shell = [
      beam(Blocks.DeadWood, {0, -18, 0}, {0, height, 0}, 22, 18),
      # Take off the rounded cap before planting the rim.
      beam(nil, {0, height, 0}, {0, height - 1 / 128, 0}, 20, 0),
      beam(nil, polar(turn, 19, height), polar(turn + 12, 19, height - 28), 11, 1),
      beam(nil, polar(turn + 158, 18, height), polar(turn + 163, 18, height - 12), 9, 2)
    ]

    # Deep folds in the grain open into two crooked windows. Light from
    # above still reaches the forest floor through the central shaft.
    fissures =
      for {angle, y, length, depth} <- [
            {93, 8, 32, 4},
            {162, 23, 29, 5},
            {252, 31, 35, 4},
            {8, 43, 17, 5},
            {285, 44, 26, 7},
            {100, 54, 22, 7}
          ] do
        waist = polar(turn + angle, 14, y + div(length, 2))

        [
          beam(nil, polar(turn + angle - 9, 13, y), waist, 1, depth),
          beam(nil, waist, polar(turn + angle + 5, 14, y + length), depth, 1)
        ]
      end

    spires =
      for {angle, rise, width} <- [{40, 12, 4}, {63, 6, 3}, {119, 17, 4}, {261, 9, 4}] do
        beam(
          Blocks.DeadWood,
          polar(turn + angle, 16, height - 18),
          polar(turn + angle + 7, 19, height + rise),
          width,
          1
        )
      end

    ledges =
      for {angle, y, reach, size} <- [
            {70, height - 6, 26, 11},
            {205, height - 19, 29, 15},
            {315, height - 33, 32, 13},
            {128, 41, 36, 12}
          ] do
        ledge(turn + angle, y, reach, size)
      end

    snag = polar(turn + 23, 35, 48)

    last =
      if alive do
        arm(turn + 23, 34, 46, 59, -12)
      else
        [
          beam(Blocks.DeadWood, {0, 31, 0}, snag, 7, 3.5),
          beam(Blocks.DeadWood, snag, polar(turn + 37, 44, 61), 3.5, 1.5),
          beam(Blocks.DeadWood, snag, polar(turn + 15, 41, 51), 3, 1)
        ]
      end

    # Cut last. Even on the coarsest tile a widened limb cannot refill
    # the shaft. The opposed clefts reach below the roots and overlap it.
    cuts = [
      beam(nil, {0, -32, 0}, {0, 150, 0}, 14, 14),
      gate(1, 32),
      gate(-1, 23)
    ]

    List.flatten([shell, fissures, spires, roots(Blocks.DeadWood, 13), ledges, last, cuts])
  end

  defp gate(side, height) do
    for x <- [15, 24, 33] do
      base = {side * x, -24, 0}
      knee = {side * x, 8, 0}

      [
        beam(nil, base, knee, 9, 8),
        beam(nil, knee, {side * x, height, 2}, 8, 1)
      ]
    end
  end

  defp ledge(angle, y, reach, size) do
    elbow = polar(angle - 11, 21, y - 9)
    seat = polar(angle, reach, y)
    neighbor = polar(angle + 14, reach - 4, y - 1)
    trailing = polar(angle, reach + 4, y + 3)

    [
      beam(Blocks.DeadWood, {0, y - 21, 0}, elbow, 8, 6),
      beam(Blocks.DeadWood, elbow, seat, 6, 4.5),
      beam(Blocks.DeadWood, elbow, neighbor, 5, 3.5),
      beam(Blocks.Grass, up(seat, 3), up(neighbor, 3), 3, 2.5),
      beam(Blocks.Leaves, up(neighbor, 5), polar(angle + 19, reach, y + 4), 2, 2.5),
      beam(Blocks.Leaves, up(seat, 4), trailing, 2, 2.5),
      beam(Blocks.Leaves, trailing, up(trailing, -size + 3), 2, 1.25),
      sapling(seat, size, angle),
      sapling(neighbor, size - 4, angle + 115)
    ]
  end

  defp sapling({x, y, z} = foot, size, angle) do
    {dx, _, dz} = polar(angle, 3, 0)
    top = up(foot, size + 5)
    side = {x + dx, y + size + 2, z + dz}

    [
      beam(Blocks.Root, up(foot, 6), {x - dx, y + 2, z - dz}, 1.25, 1),
      beam(Blocks.Wood, up(foot, 4), top, 1.5, 1),
      beam(Blocks.Branch, up(top, -5), side, 1.25, 1),
      beam(Blocks.Leaves, top, up(top, 2), 4, 3),
      beam(Blocks.Leaves, side, up(side, 2), 3.5, 3)
    ]
  end

  defp up({x, y, z}, dy), do: {x, y + dy, z}

  defp polar(degrees, distance, y) do
    angle = degrees * :math.pi() / 180
    {round(distance * :math.cos(angle)), round(y), round(distance * :math.sin(angle))}
  end

  # Use the catalog's compact 1/128 grid, including for whole coordinates.
  defp beam(block, from, to, a, b) do
    point = fn {x, y, z} -> {x / 1, y / 1, z / 1} end
    %Part{block: block, from: point.(from), to: point.(to), radius: {a / 1, b / 1}}
  end
end
