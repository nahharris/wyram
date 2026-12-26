defmodule Wyram.GiantTrees do
  @moduledoc """
  Two ages of woodland giants. Heights count from the ground at each joint.
  Large limbs are solid wood. Only their fingers and root tips are thin.

  Every form belongs to one of the three ancient species, from its roots to its
  last living leaf. The little trees on a hollow one are ordinary mantle oaks.
  """
  alias Wyram.Blocks
  alias Wyram.WorldGen.{Part, Structure}

  # `dead` is what a hollow tree still stands on. The rest is alive.
  @archwood %{
    dead: Blocks.WeatheredArchwood,
    log: Blocks.ArchwoodLog,
    root: Blocks.ArchwoodRoot,
    branch: Blocks.ArchwoodBranch,
    leaves: Blocks.ArchwoodLeaves
  }
  @wellheart %{
    dead: Blocks.WeatheredWellheart,
    log: Blocks.WellheartLog,
    root: Blocks.WellheartRoot,
    branch: Blocks.WellheartBranch,
    leaves: Blocks.WellheartLeaves
  }
  @broadmast %{
    dead: Blocks.WeatheredBroadmast,
    log: Blocks.BroadmastLog,
    root: Blocks.BroadmastRoot,
    branch: Blocks.BroadmastBranch,
    leaves: Blocks.BroadmastLeaves
  }

  def woodland do
    [
      %Structure{
        salt: 511,
        distance: 1450,
        # Store half-size parts so the vertical cut fits the 256-block
        # coordinate limit even above a high ridge. Placement doubles them.
        scale: {1.68, 2.0},
        wear: 0.04,
        max_slope: 0.3,
        follow_ground: true,
        # Rim height, direction of lean, and the remaining forks.
        # Each fork gives its heading, shoulder height, reach, break and twist.
        parts:
          hollow(@archwood, 79, 75, [
            {74, 70, 35, 114, 15},
            {228, 57, 48, 78, -18},
            {334, 44, 42, 65, 22}
          ]),
        alternatives: [
          # Two shelves that face away from each other.
          hollow(@broadmast, 63, 178, [{159, 55, 48, 95, -14}, {315, 47, 45, 85, 12}]),
          hollow(@wellheart, 91, 296, [
            {296, 85, 29, 127, 13},
            {145, 62, 39, 99, 19},
            {24, 40, 46, 58, -21}
          ]),
          hollow(
            @wellheart,
            76,
            230,
            [{225, 66, 38, 114, -16}, {32, 56, 46, 83, 19}, {303, 38, 42, 62, -13}],
            true
          ),
          hollow(@archwood, 69, 35, [
            {39, 61, 47, 99, 18},
            {135, 54, 37, 79, -18},
            {256, 33, 48, 55, 14}
          ])
        ]
      },
      %Structure{
        salt: 512,
        distance: 640,
        scale: {0.8, 1.0},
        max_slope: 0.35,
        follow_ground: true,
        parts: living(@archwood, 0, 0),
        alternatives: [living(@wellheart, 4, -6), living(@broadmast, -4, 4)]
      }
    ]
  end

  # The taller trees draw their arms in. A low fork spreads nearly sideways.
  defp living(wood, lift, spread) do
    trunk = [
      beam(wood.log, {0, -12, 0}, {0, 16, 0}, 10, 6),
      beam(wood.log, {0, 16, 0}, {-2, 34, 1}, 6, 5),
      beam(wood.log, {-2, 34, 1}, {3, 52 + lift, -2}, 5, 3)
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
        arm(wood, angle + lift * rem(y, 5), y, reach + spread, top + lift, turn)
      end

    List.flatten([trunk, roots(wood), arms])
  end

  defp arm(wood, angle, y, reach, top, turn) do
    base = {0, y, 0}
    elbow = polar(angle, reach * 0.56, y + 6)
    fork = polar(angle + turn, reach, top - 8)
    side = polar(angle - turn, reach * 0.85, top - 4)
    tip = polar(angle + turn, reach + 2, top)
    fringe = polar(angle + turn + 10, reach + 12, top - 5)

    [
      beam(wood.log, base, elbow, 4, 3),
      beam(wood.log, elbow, fork, 3, 1.75),
      beam(wood.log, elbow, side, 2, 1.25),
      beam(wood.branch, fork, tip, 1.5, 1),
      beam(wood.branch, side, up(side, 6), 1.25, 1),
      # Overlapping fans, with a low fringe on one side of each fork.
      beam(wood.leaves, up(side, 6), tip, 6, 9),
      beam(wood.leaves, tip, polar(angle + turn + 12, reach + 11, top - 3), 8, 5),
      beam(wood.leaves, tip, polar(angle + turn - 18, reach + 8, top + 3), 8, 6),
      beam(wood.leaves, up(tip, 2), polar(angle, reach * 0.55, top + 3), 7, 6),
      beam(wood.leaves, fringe, up(fringe, -3 - rem(y, 6)), 3, 1.25)
    ]
  end

  defp roots(wood) do
    for {angle, reach, height, turn} <- [
          {28, 20, 14, 12},
          {84, 26, 19, -14},
          {131, 17, 9, 12},
          {195, 25, 17, 15},
          {247, 21, 12, -11},
          {306, 27, 16, 10}
        ] do
      knee = polar(angle, reach * 0.65, height * 0.58)
      foot = polar(angle + turn, reach, 1)
      tip = polar(angle + turn * 2, reach + 5, -3)

      [
        beam(wood.log, {0, height, 0}, knee, 5, 3),
        beam(wood.log, knee, foot, 3, 2),
        beam(wood.log, foot, up(foot, -10), 2, 1.5),
        beam(wood.root, foot, tip, 1.5, 1.25),
        beam(wood.root, up(foot, 1), polar(angle, reach + 4, -4), 1.5, 1)
      ]
    end
  end

  # The shell bends around a plumb shaft. A long split on the low side
  # leaves the collar of the highest limb standing above the other side.
  defp hollow(wood, height, lean, forks, alive \\ false) do
    waist = polar(lean - 75, 2, 30)
    crown = polar(lean, 3, height)

    shell = [
      beam(wood.dead, {0, -12, 0}, waist, 29, 20),
      beam(wood.dead, waist, crown, 20, 19),
      beam(nil, crown, up(crown, -1 / 128), 21, 0),
      beam(nil, polar(lean + 165, 17, height + 1), polar(lean + 184, 18, height - 26), 17, 3),
      beam(nil, polar(lean + 85, 17, height), polar(lean + 92, 17, height - 13), 11, 1),
      beam(nil, polar(lean - 62, 19, height), polar(lean - 71, 18, height - 19), 8, 1)
    ]

    # Pairs of long, twisting flutes between the high folds of bark.
    fissures =
      for {angle, y, length, depth} <- [
            {162, 24, 25, 6},
            {252, 22, 26, 4},
            {285, 39, 24, 7},
            {100, 42, 22, 7}
          ] do
        center = polar(lean + angle, 17, y + div(length, 2))

        [
          beam(nil, polar(lean + angle - 9, 16, y), center, 1, depth),
          beam(nil, center, polar(lean + angle + 5, 17, y + length), depth, 1)
        ]
      end

    limbs = Enum.map(forks, &broken_arm(wood, &1))
    last = if alive, do: arm(wood, 126, 34, 46, 59, -12), else: []

    # The nearest 16-wide cell samples within 11.314 blocks. The smallest
    # shaft radius is 14 * 0.84 = 11.76. No later part can grow back inside.
    cuts = [
      gate(1, 32),
      gate(-1, 23),
      beam(nil, {0, -32, 0}, {0, 510, 0}, 14, 14)
    ]

    List.flatten([
      shell,
      buttresses(wood, height),
      fissures,
      limbs,
      last,
      grove(wood, height, lean, forks),
      cuts
    ])
    |> Enum.map(&half_size/1)
  end

  defp half_size(%Part{from: a, to: b, radius: {r, s}} = part) do
    half = fn {x, y, z} -> {x / 2, y / 2, z / 2} end
    %{part | from: half.(a), to: half.(b), radius: {r / 2, s / 2}}
  end

  # Each fold rises from a buried heel, turns inwards and runs up the trunk.
  # The two paths into the hollow lie along the X axis.
  defp buttresses(wood, height) do
    for {angle, reach, turn, rise} <- [
          {37, 42, 17, 48},
          {85, 36, -17, 34},
          {139, 45, -11, 57},
          {218, 39, 16, 39},
          {259, 46, 12, 52},
          {319, 38, -19, 63}
        ] do
      heel = polar(angle, reach, -6)
      knee = polar(angle + turn, 26, 12)
      ridge = polar(angle + turn, 19, 29)

      [
        beam(wood.dead, heel, knee, 4, 7),
        beam(wood.dead, knee, ridge, 7, 6),
        beam(wood.dead, ridge, polar(angle + 2 * turn, 18, min(rise, height - 6)), 6, 2),
        beam(wood.root, polar(angle, reach - 6, 0), polar(angle - turn, reach + 4, -5), 2, 1.25)
      ]
    end
  end

  defp broken_arm(wood, {angle, y, reach, top, turn}) do
    shoulder = polar(angle, 22, y)
    elbow = polar(angle + turn, reach - 6, y + div(top - y, 2))
    tip = polar(angle + turn, reach, top)
    tine = polar(angle - turn, reach + 3, top - 9)

    [
      beam(wood.dead, polar(angle, 14, y - 22), shoulder, 11, 9),
      beam(wood.dead, shoulder, elbow, 9, 6),
      beam(wood.dead, elbow, tip, 6, 3),
      beam(wood.dead, shoulder, tine, 6, 3),
      beam(wood.dead, up(tip, -3), polar(angle + turn + 5, reach, top + 10), 3, 0.75),
      beam(wood.dead, tip, polar(angle + turn - 5, reach + 5, top + 4), 2.5, 1),
      beam(wood.dead, tine, polar(angle - turn, reach + 7, top + 2), 3, 0.75)
    ]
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

  # Paint the beds together, then the saplings and trailing leaves. Only the seat
  # belongs to the giant. What took root in it is mantle oak.
  # This order also packs consecutive spans of one block into a single run.
  defp grove(wood, height, lean, forks) do
    beds = [
      {polar(lean - 31, 19, height - 1), lean, 17},
      {polar(lean + 34, 17, height - 2), lean + 60, 9}
      | Enum.flat_map(forks, fn {angle, y, reach, top, turn} ->
          # The sheltered crotch collects soil. Some of the little trees
          # grow here in the lee of a splinter, others right out at the break.
          inside = polar(angle, 26, y + 6)
          end_of_fork = polar(angle - turn, reach + 3, top - 7)

          case rem(y, 3) do
            0 -> [{inside, angle, 15}, {end_of_fork, angle - turn, 8}]
            1 -> [{inside, angle, 11}]
            2 -> [{end_of_fork, angle, 13}, {inside, angle - turn, 7}]
          end
        end)
    ]

    growth =
      for {{seat, angle, size}, i} <- Enum.with_index(beds) do
        {x, y, z} = seat
        {dx, _, dz} = polar(angle + 90, 4, 0)
        neighbor = {x + dx, y - 1, z + dz}
        fringe = {x - dx, y + 1, z - dz}

        [
          beam(wood.dead, up(seat, -4), up(neighbor, -2), 4, 3),
          beam(Blocks.ForestLoamGrass, seat, neighbor, 3, 2.5),
          beam(Blocks.MantleOakLeaves, up(seat, 2), fringe, 2, 2.5),
          beam(Blocks.MantleOakLeaves, fringe, up(fringe, -size - 2), 2.5, 1.25),
          sapling(up(seat, -3), size, angle),
          if(i > 0 and size > 8, do: sapling(up(neighbor, -3), size - 5, angle + 85), else: [])
        ]
      end

    layers = growth |> List.flatten() |> Enum.group_by(& &1.block)

    for block <- [
          wood.dead,
          Blocks.ForestLoamGrass,
          Blocks.MantleOakRoot,
          Blocks.MantleOakLeaves,
          Blocks.MantleOakBranch,
          Blocks.MantleOakLog
        ],
        do: Map.fetch!(layers, block)
  end

  defp sapling({x, y, z} = foot, size, angle) do
    {dx, _, dz} = polar(angle, 3, 0)
    top = up(foot, size + 5)
    side = {x + dx, y + size + 2, z + dz}

    [
      beam(Blocks.MantleOakRoot, up(foot, 6), {x - dx, y + 2, z - dz}, 1.25, 1),
      beam(Blocks.MantleOakLog, up(foot, 4), top, 1.5, 1),
      beam(Blocks.MantleOakBranch, up(top, -5), side, 1.25, 1),
      beam(Blocks.MantleOakLeaves, top, up(top, 2), 4, 3),
      beam(Blocks.MantleOakLeaves, side, up(side, 2), 3.5, 3)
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
