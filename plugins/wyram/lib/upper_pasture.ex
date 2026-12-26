defmodule Wyram.UpperPasture do
  @moduledoc """
  Two living giants carry a meadow across a shaft of sunlight. Walk up the
  long root on either bank, around the trunk and out over the valley.
  """
  alias Wyram.Blocks
  alias Wyram.WorldGen.{Part, Structure}

  @broadmast %{
    log: Blocks.BroadmastLog,
    branch: Blocks.BroadmastBranch,
    root: Blocks.BroadmastRoot,
    leaves: Blocks.BroadmastLeaves
  }
  @archwood %{
    log: Blocks.ArchwoodLog,
    branch: Blocks.ArchwoodBranch,
    root: Blocks.ArchwoodRoot,
    leaves: Blocks.ArchwoodLeaves
  }

  def grove do
    [
      %Structure{
        salt: 516,
        spacing: 208,
        density: 0.85,
        max_slope: 0.48,
        follow_ground: true,
        parts: pasture(32, @broadmast, 3, 44),
        alternatives: [pasture(27, @archwood, 22, 41)]
      }
    ]
  end

  # The paired Broadmasts meet in a high saddle. The second span bows out
  # beyond the Archwood's front roots, with the birches together on one bank.
  defp pasture(half, east, bow, crest) do
    west_bed = {10 - half, 39, 12}
    east_bed = {half - 10, 39, 10}

    arch = [
      {-half, 36, 10},
      west_bed,
      {-8, crest - 1, div(bow + 9, 2)},
      {0, crest, bow},
      {8, crest - 1, div(bow + 14, 2)},
      east_bed,
      {half, 36, 10}
    ]

    layers = [
      giant(@broadmast, -1, half, 0),
      giant(east, 1, half, if(east == @archwood, do: 9, else: -6)),
      meadow(arch),
      curtains(arch, east),
      birch(move(west_bed, 0, 5, -3), 11, -1),
      if(east == @archwood,
        do: birch(move(west_bed, 0, 5, 3), 7, 1),
        else: birch(move(east_bed, 0, 5, 3), 9, 1)
      )
    ]

    # Paint the beds last so they have a continuous top even where the two
    # arms overlap. Group each material for the catalog's packed spans.
    by_block = layers |> List.flatten() |> Enum.group_by(& &1.block)

    [
      @broadmast.leaves,
      @archwood.leaves,
      @broadmast.branch,
      @archwood.branch,
      @broadmast.root,
      @archwood.root,
      @broadmast.log,
      @archwood.log,
      Blocks.WovenBough,
      Blocks.ForkHumus,
      Blocks.SunOrchid,
      Blocks.ForestLoamGrass,
      Blocks.WhiteBirchLeaves,
      Blocks.WhiteBirchRoot,
      Blocks.WhiteBirchBranch,
      Blocks.WhiteBirchLog
    ]
    |> Enum.flat_map(&Map.get(by_block, &1, []))
  end

  # In the local frame positive X points out of the valley, positive Z
  # toward the crossing. Only the outer shelves reach far into the light.
  defp giant(wood, side, half, lift) do
    trunk = [
      beam(wood.log, {0, -13, 0}, {0, 17, 0}, 10, 7),
      beam(wood.log, {0, 17, 0}, {-1, 36, -1}, 7, 6),
      beam(wood.log, {-1, 36, -1}, {3, 52, -2}, 6, 4.5),
      beam(wood.log, {3, 52, -2}, {1, 68 + lift, -4}, 4.5, 2.5)
    ]

    fins =
      for {x, z, height, curl} <- [
            {-18, -10, 16, 5},
            {-9, 19, 12, -4},
            {15, -16, 19, -6},
            {11, 13, 14, 5}
          ] do
        knee = {div(x, 2), div(height, 2), div(z, 2) + curl}
        foot = {x, 0, z}

        [
          beam(wood.log, {0, height, 0}, knee, 5, 3.75),
          beam(wood.log, knee, foot, 3.75, 2.5),
          beam(wood.root, foot, {x + curl, -6, z - curl}, 2.5, 1)
        ]
      end

    shelves =
      for {x, y, z, turn} <- [
            {-20, 57, -16, 7},
            {27, 61, -12, -9},
            {17, 64, 21, 8},
            {-9, 70, 15, -7},
            {6, 75, -8, 8}
          ] do
        top = y + lift
        elbow = {div(x, 2), top - 8, div(z, 2)}
        tip = {x, top, z}
        fork = {x - turn, top - 2, z + turn}

        [
          beam(wood.log, {2, top - 14, -2}, elbow, 3.5, 2.5),
          beam(wood.log, elbow, tip, 2.5, 1.5),
          beam(wood.branch, elbow, fork, 2, 1.25),
          beam(wood.leaves, fork, tip, 5.5, 7.5),
          beam(wood.leaves, tip, {x + turn, top + 2, z + div(turn, 2)}, 7, 5)
        ]
      end

    parts = List.flatten([trunk, fins, shelves, ascent(wood)])

    for part <- parts do
      place = fn {x, y, z} -> {side * (half + x), y, z} end
      %{part | from: place.(part.from), to: place.(part.to)}
    end
  end

  defp ascent(wood) do
    # The foot starts under the ground. The outer root curls back on itself
    # around an open pocket before it joins the meadow in front of the trunk.
    path = [{13, -7, -48}, {29, 4, -31}, {31, 14, -10}, {24, 24, 9}, {11, 30, 14}, {0, 36, 10}]

    [
      beam(wood.log, {0, 15, 0}, {12, 22, 1}, 5, 4),
      beam(wood.log, {12, 22, 1}, {24, 24, 9}, 4, 3.5),
      beam(wood.log, {0, 26, 0}, {0, 36, 10}, 6, 5),
      beam(wood.log, {0, 31, 0}, {-10, 39, 11}, 5, 4),
      beam(wood.log, {25, -6, -14}, {31, 14, -10}, 4, 3),
      course(path, wood.log, 4.5, 0, 0),
      course(path, Blocks.ForestLoamGrass, 2.25, 4, 0)
    ]
  end

  # Each lane of sod and the humus under it share X/Z endpoints. That
  # keeps the bed together when the placement follows a sloping valley.
  defp meadow(arch) do
    [
      course(arch, Blocks.WovenBough, 5.75, 0, 0),
      for(z <- [-3, 3], do: course(arch, Blocks.WovenBough, 3, 1.5, z)),
      for z <- [-3, 0, 3] do
        [
          course(arch, Blocks.ForkHumus, 2.5, 4, z),
          course(arch, Blocks.ForestLoamGrass, 1.875, 5.5, z)
        ]
      end,
      for {i, side} <- [{1, 3}, {2, -3}, {4, 3}, {5, -3}] do
        flower = move(Enum.at(arch, i), 0, 7.625, side)
        beam(Blocks.SunOrchid, flower, flower, 0.875, 0.875)
      end
    ]
  end

  defp course(path, block, radius, lift, side) do
    for [a, b] <- Enum.chunk_every(path, 2, 1, :discard) do
      beam(block, move(a, 0, lift, side), move(b, 0, lift, side), radius, radius)
    end
  end

  defp curtains(arch, east) do
    for {i, side, drop} <- [
          {0, 1, 10},
          {1, -1, 17},
          {1, 1, 8},
          {2, 1, 14},
          {3, -1, 6},
          {4, 1, 9},
          {5, 1, 20},
          {6, -1, 12}
        ] do
      wood = if i < 4, do: @broadmast, else: east
      shoulder = move(Enum.at(arch, i), 0, 2, side * 3)
      lip = move(shoulder, rem(drop, 5) - 2, -3, side * 3)

      [
        beam(wood.leaves, shoulder, lip, 2.5, 1.75),
        beam(wood.leaves, lip, move(lip, 0, -drop, 0), 1.75, 1)
      ]
    end
  end

  defp birch(foot, height, side) do
    top = move(foot, 1, height + 2, 0)
    tip = move(foot, -2, height - 1, side * 2)

    [
      beam(Blocks.WhiteBirchRoot, move(foot, 0, 3, 0), move(foot, -2, 0, 0), 1.25, 1),
      beam(Blocks.WhiteBirchLog, foot, top, 1.25, 1),
      beam(Blocks.WhiteBirchBranch, move(foot, 0, height - 3, 0), tip, 1.25, 1),
      beam(Blocks.WhiteBirchLeaves, tip, move(tip, 0, 1, 0), 2, 1.5),
      beam(Blocks.WhiteBirchLeaves, top, move(top, 0, 1, 0), 2.75, 2)
    ]
  end

  defp move({x, y, z}, dx, dy, dz), do: {x + dx, y + dy, z + dz}

  defp beam(block, from, to, a, b) do
    point = fn {x, y, z} -> {x / 1, y / 1, z / 1} end
    %Part{block: block, from: point.(from), to: point.(to), radius: {a / 1, b / 1}}
  end
end
