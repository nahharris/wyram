defmodule Wyram.WorldGen.Feature do
  @moduledoc """
  A seeded placement rule. Trees, boulders, crystal spires, cacti, clusters of leaning shards, kelp
  and waterfalls are native bulk primitives; block refs remain plugin-owned.

  The realm of the biome decides where features stand: on dry land, on the sea floor, on the
  floor of caves or on islands. In the underworld, `hangs: true` puts them on the ceiling.
  Those of the ocean stand in the water and end at its surface. A thin block would leave air
  around it there. Name the water with it, as a `Wyram.Block.Submerged`.

  ## Trees with roots and branches

  On land and on islands give a `:tree` both a `root` and a `branch` block. The log is
  `block` and the leaves are `accent`. Allow a radius of at least 4, a height
  of at least 10 and a support depth of at least 2 for the buried tips.
  Omit both blocks for a straight trunk with a round crown.

  On an island, roots go only where they stay inside it and out of its brooks. Near the thin
  rim a tree has fewer of them, or none. Such a tree never stands in the bed of a brook.

  ## Kelp

  A `:kelp` stalk rises from the sea floor. Use submerged blocks in the biome's water
  for the stalk (`block`) and its blades (`accent`). Set `radius` from 1 to 3.
  Each blade touches a stalk. The spacing must fit the full width and be at
  least 4. With the same spacing the first kelp feature to sprout claims the
  square. Heights up to 6 grow low fans. Taller plants bend into the current
  and spread near the surface. Height is a limit, even in deep water.

  ## Waterfalls

  A `:waterfall` belongs to the skies. Larger islands have a pond and the bed of a brook, see
  `Wyram.WorldGen.Islands`. The feature fills them with `block`, lets it fall from the edge of
  the island, and ends the fall in `accent`, its mist.

  | Field | Meaning |
  | --- | --- |
  | `density` | share of the islands whose brooks carry water |
  | `height` | the longest way that the water falls, mist included |
  | `radius` | 8 to 16, as distant terrain needs it to show the fall |
  | `spacing` | not used |

  Neither block may be a liquid. A liquid would flow on from the foot of the fall and flood
  the land below. A block that is no liquid stays where the world put it, also after the
  world was saved and opened again. The game refuses a waterfall made of a liquid.
  """
  alias Wyram.WorldGen.Schema

  @kinds [:tree, :boulder, :crystal, :cactus, :cluster, :waterfall, :kelp]

  defstruct kind: :boulder,
            block: nil,
            accent: nil,
            root: nil,
            branch: nil,
            spacing: 32,
            density: 0.3,
            radius: 3,
            height: 6,
            salt: 1,
            support_depth: 0,
            hangs: false

  @doc "The kinds of features, in the order in which the generator numbers them."
  def kinds, do: @kinds

  def new!(attrs), do: Schema.new!(__MODULE__, attrs)

  def validate(value), do: Schema.result(problem(value) == nil)

  @doc false
  def problem(value), do: Schema.problem(value, __MODULE__, &checks/1)

  defp checks(%{kind: kind} = value) do
    place = "a block or a %Wyram.Block.Submerged{}"

    [
      {:kind, &(&1 in @kinds), "one of #{Enum.map_join(@kinds, ", ", &inspect/1)}"},
      {:block, &Schema.place?/1, place},
      {:accent, &Schema.place?/1, place},
      {:hangs, &is_boolean/1, "true or false"},
      Schema.whole(:support_depth, 0, 64),
      Schema.whole(:spacing, if(kind == :kelp, do: 4, else: 16), 128),
      Schema.number(:density, 0, 1),
      Schema.whole(:radius, 1, 16),
      Schema.whole(:height, 1, 64),
      Schema.salt()
    ] ++ tree_checks(value) ++ kind_checks(value)
  end

  defp tree_checks(%{root: nil, branch: nil}), do: []

  defp tree_checks(%{kind: :tree}) do
    pair = "a block, as a tree has root: and branch: or neither"
    tree = "for a tree with root: and branch:"

    [
      {:root, &Schema.ref?/1, pair},
      {:branch, &Schema.ref?/1, pair},
      {:radius, &(&1 >= 4), "at least 4 #{tree}"},
      {:height, &(&1 >= 10), "at least 10 #{tree}"},
      {:support_depth, &(&1 >= 2), "at least 2 #{tree}"},
      {:hangs, &(not &1), "false #{tree}"}
    ]
  end

  defp tree_checks(_),
    do: for(key <- [:root, :branch], do: {key, &is_nil/1, "nil for every kind but :tree"})

  defp kind_checks(%{kind: :waterfall}) do
    [
      {:radius, &(&1 >= 8), "at least 8 for a :waterfall"},
      {:support_depth, &(&1 == 0), "0 for a :waterfall"}
    ]
  end

  defp kind_checks(%{kind: :kelp} = value) do
    wet = &is_struct(&1, Wyram.Block.Submerged)
    submerged = "a %Wyram.Block.Submerged{} for :kelp"

    [
      {:radius, &(&1 <= 3), "at most 3 for :kelp"},
      {:spacing, &(&1 > 2 * value.radius), "more than twice the radius: for :kelp"},
      {:support_depth, &(&1 == 0), "0 for :kelp"},
      {:hangs, &(not &1), "false for :kelp"},
      {:block, wet, submerged},
      {:accent, wet, submerged}
    ]
  end

  defp kind_checks(_), do: []
end
