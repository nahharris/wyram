defmodule Wyram.StoneTrunks do
  @moduledoc """
  The oldest trees of the world: trunks up to 60 blocks wide that turned to stone.

  A site holds what is left of a few of them: trunks that still stand, stumps,
  trunks on the ground in pieces, and slabs. Every site is one of the recipes
  below, turned and sized anew at each place. All that one site holds is of one
  species, so its pieces tell which trees grew there.

  Their distance and salt are independent of the Crownbacks.
  """
  alias Wyram.Blocks
  alias Wyram.StoneTrunks.Grove
  alias Wyram.WorldGen.Structure

  # The pieces are cut from stone without a species. Each species has its own in
  # their place. Rings are the same thin dark stone in all of them, and Broadmast
  # has no heart that stands out, so both stay as they are.
  @archwood %{
    Blocks.PetrifiedBark => Blocks.PetrifiedArchwoodBark,
    Blocks.PetrifiedWood => Blocks.PetrifiedArchwoodWood,
    Blocks.PetrifiedHeart => Blocks.PetrifiedArchwoodHeart
  }
  @wellheart %{
    Blocks.PetrifiedBark => Blocks.PetrifiedWellheartBark,
    Blocks.PetrifiedWood => Blocks.PetrifiedWellheartWood,
    Blocks.PetrifiedHeart => Blocks.PetrifiedWellheartHeart
  }
  @broadmast %{
    Blocks.PetrifiedBark => Blocks.PetrifiedBroadmastBark,
    Blocks.PetrifiedWood => Blocks.PetrifiedBroadmastWood
  }

  # One for each recipe, in the same order.
  @species [
    @archwood,
    @wellheart,
    @broadmast,
    @archwood,
    @wellheart,
    @wellheart,
    @broadmast,
    @archwood,
    @broadmast,
    @archwood
  ]

  def woodland, do: [sites()]

  defp sites do
    [first | rest] =
      for {{recipe, stone}, seed} <- recipes() |> Enum.zip(@species) |> Enum.with_index(1),
          do: seed |> Grove.parts(recipe) |> Enum.map(&turn_to(&1, stone))

    %Structure{
      salt: 510,
      distance: 2400,
      # Calibrated with Crownbacks.woodland/0 for a single Surface biome.
      preference: 0.30,
      # The widest trunk measures 60 blocks at the largest size.
      scale: {0.6, 1.0},
      max_slope: 0.25,
      follow_ground: true,
      # One bed for the whole grove, including the fallen pieces and chips.
      burial: {0.72, 14},
      soil_cover: 0.56,
      sprout: Blocks.MantleOakLeaves,
      # Stone outlasts bone: the colossi of this generation have a wear of 1.
      wear: 0.3,
      parts: first,
      alternatives: rest
    }
  end

  # Only the material changes. A cut has none.
  defp turn_to(part, stone), do: %{part | block: Map.get(stone, part.block, part.block)}

  @doc "What each site holds, as recipes for `Wyram.StoneTrunks.Grove.parts/2`."
  def recipes do
    [
      # The elder, hollow, with a way in.
      [
        {:standing, 30, 150, hollow: true, scoops: 2},
        {:standing, 16, 72, []},
        {:fallen, {20, 14, []}, {17, 110, 3}},
        {:slab, 13, :flat},
        {:slab, 10, :edge},
        {:chips, 6}
      ],
      # Three that stand, each broken at another height.
      [
        {:standing, 24, 128, []},
        {:standing, 21, 96, lean: 9},
        {:standing, 17, 58, []},
        {:fallen, {14, 8, []}, {12, 80, 2}},
        {:slab, 11, :flat},
        {:chips, 5}
      ],
      # The largest of all lies on the ground, as high as a house.
      [
        {:fallen, {30, 26, []}, {24, 150, 4}},
        {:standing, 18, 84, []},
        {:slab, 14, :edge},
        {:slab, 12, :flat},
        {:slab, 9, :flat},
        {:chips, 7}
      ],
      # Only stumps are left. The widest is a yard with a gate.
      [
        {:standing, 27, 20, hollow: true, scars: 0},
        {:standing, 22, 30, scars: 0},
        {:standing, 18, 10, scars: 0},
        {:standing, 14, 16, scars: 0},
        {:fallen, {16, 9, []}, {14, 90, 3}},
        {:slab, 14, :flat},
        {:slab, 10, :edge},
        {:chips, 6}
      ],
      # A tower, split from the top.
      [
        {:standing, 25, 176, splits: 2, scoops: 2},
        {:fallen, {19, 22, []}, {16, 100, 2}},
        {:slab, 12, :edge},
        {:slab, 9, :flat},
        {:chips, 5}
      ],
      # Two that grew together.
      [
        {:standing, 23, 118, []},
        {:beside, 20, 74, []},
        {:standing, 15, 40, []},
        {:fallen, {13, 7, []}, {11, 70, 2}},
        {:slab, 12, :flat},
        {:chips, 5}
      ],
      # One leans, and has not fallen yet.
      [
        {:standing, 22, 110, lean: 13, scoops: 1},
        {:standing, 15, 50, []},
        {:fallen, {18, 12, []}, {15, 95, 3}},
        {:slab, 11, :edge},
        {:slab, 8, :flat},
        {:chips, 5}
      ],
      # A small site at the edge of the old forest.
      [
        {:standing, 19, 90, []},
        {:standing, 15, 10, scars: 0},
        {:fallen, {12, 7, []}, {11, 70, 2}},
        {:slab, 12, :flat},
        {:slab, 9, :edge},
        {:chips, 4}
      ],
      # Two lie across the land like walls.
      [
        {:fallen, {26, 18, []}, {22, 140, 3}},
        {:fallen, {20, 40, hollow: true}, {16, 100, 2}},
        {:standing, 13, 9, scars: 0},
        {:slab, 13, :flat},
        {:chips, 6}
      ],
      # A broken crown beside a hollow shell.
      [
        {:standing, 28, 140, scoops: 2, splits: 1},
        {:standing, 26, 36, hollow: true},
        {:standing, 14, 64, []},
        {:fallen, {15, 10, []}, {13, 75, 2}},
        {:slab, 13, :edge},
        {:slab, 10, :flat},
        {:chips, 6}
      ]
    ]
  end
end
