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

  def validate(value) do
    Schema.result(
      Schema.complete?(value, __MODULE__) and value.kind in @kinds and
        Schema.place?(value.block) and Schema.place?(value.accent) and valid_placement?(value) and
        valid_tree?(value) and valid_kind?(value)
    )
  end

  defp valid_kind?(%{kind: :waterfall} = value),
    do: value.radius >= 8 and value.support_depth == 0

  defp valid_kind?(%{kind: :kelp} = value) do
    value.radius <= 3 and value.spacing > 2 * value.radius and
      value.support_depth == 0 and not value.hangs and
      is_struct(value.block, Wyram.Block.Submerged) and
      is_struct(value.accent, Wyram.Block.Submerged)
  end

  defp valid_kind?(_), do: true

  defp valid_tree?(%{root: nil, branch: nil}), do: true

  defp valid_tree?(value) do
    value.kind == :tree and Schema.ref?(value.root) and Schema.ref?(value.branch) and
      value.radius >= 4 and value.height >= 10 and value.support_depth >= 2 and not value.hangs
  end

  defp valid_placement?(value) do
    is_boolean(value.hangs) and Schema.integer?(value.support_depth, 0, 64) and
      Schema.integer?(value.spacing, if(value.kind == :kelp, do: 4, else: 16), 128) and
      Schema.number?(value.density, 0, 1) and Schema.integer?(value.radius, 1, 16) and
      Schema.integer?(value.height, 1, 64) and Schema.integer?(value.salt, 0, 4_294_967_295)
  end
end
