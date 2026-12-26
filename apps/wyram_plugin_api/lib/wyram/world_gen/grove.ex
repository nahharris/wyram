defmodule Wyram.WorldGen.Grove do
  @moduledoc """
  The trees, ground and vegetation of a surface biome.

  The `profile` selects how these grow together. The default `:woodland` leaves `local`
  empty. Every other profile in `profiles/0` takes six `local` blocks in the order defined for that profile.

  A biome with a grove has exactly one feature of each kind in `Feature.grove_kinds/0`, all
  with the same `spacing`. Those features hold the wood and the leaves of the trees. The grove
  holds what lies between them. Its lists have a fixed length and order:

  | Field | Blocks |
  | --- | --- |
  | `fringe` | 7, one for each kind of tree: `:spreading_tree`, `:slender_tree`, `:stool_tree`, `:tiered_tree`, `:weeping_tree`, `:paired_tree`, `:vase_tree` |
  | `floor` | 11: bell, bracken, reed, star, fungus, thorn, grass, litter, moss, turf, puffcap |
  | `beds` | 11: sandy loam, sandstone, granite gravel, clay, slate, limestone, cobbles, sandy loam grass, wet mud, clay grass, gravel grass |
  | `lantern` | a single block |
  | `local` | empty for `:woodland`, six blocks for each other profile |

  `stands` is the noise that groups trees of a kind, and `magic` the noise that tells where the
  forest is enchanted. Give them different salts, as equal fields have the same pattern.

  A block can stand in more than one place, but none can be a `Wyram.Block.Submerged`.
  """
  alias Wyram.WorldGen.{Feature, Field, Schema}

  @profiles ~w(woodland grasslands needlewoods wetlands riverlands sinklands boughlands tundra icefields rainforests thornlands red_desert salt_basins firelands high_ranges cloud_forests chalice_fields glass_reefs winter_gardens coasts)a
  @floor ~w(bell bracken reed star fungus thorn grass litter moss turf puffcap)
  @beds [
    "sandy loam",
    "sandstone",
    "granite gravel",
    "clay",
    "slate",
    "limestone",
    "cobbles",
    "sandy loam grass",
    "wet mud",
    "clay grass",
    "gravel grass"
  ]

  defstruct stands: %Field{},
            magic: %Field{},
            fringe: [],
            floor: [],
            beds: [],
            lantern: nil,
            profile: :woodland,
            local: []

  @type t :: %__MODULE__{}

  @doc "The grove profiles in the order in which saved worlds number them."
  def profiles, do: @profiles

  def new!(attrs), do: Schema.new!(__MODULE__, attrs)

  def validate(value), do: Schema.result(problem(value) == nil)

  @doc false
  def problem(value), do: Schema.problem(value, __MODULE__, &checks/1)

  @doc false
  # Every block of a valid grove with the setting that names it, for messages.
  def named_places(value) do
    listed =
      for key <- [:fringe, :floor, :beds, :local],
          {block, slot} <- Enum.zip(Map.fetch!(value, key), slots(key)),
          do: {"#{key}: #{slot}:", block}

    listed ++ [{"lantern:", value.lantern}]
  end

  defp checks(%{profile: profile}) do
    [
      {:stands, &Field.problem/1},
      {:magic, &Field.problem/1},
      {:fringe, &blocks_problem(&1, slots(:fringe))},
      {:floor, &blocks_problem(&1, slots(:floor))},
      {:beds, &blocks_problem(&1, slots(:beds))},
      {:lantern, &Schema.ref?/1, "a block"},
      {:profile, &(&1 in @profiles), "one of #{Enum.map_join(@profiles, ", ", &inspect/1)}"},
      {:local, &blocks_problem(&1, if(profile == :woodland, do: [], else: slots(:local)))}
    ]
  end

  defp slots(:fringe), do: number(Feature.grove_kinds())
  defp slots(:floor), do: number(@floor)
  defp slots(:beds), do: number(@beds)
  defp slots(:local), do: for(i <- 1..6, do: "number #{i}")

  defp number(names),
    do: for({name, i} <- Enum.with_index(names, 1), do: "number #{i} (#{name})")

  defp blocks_problem(blocks, slots) when is_list(blocks) and length(blocks) == length(slots) do
    blocks
    |> Enum.zip(slots)
    |> Enum.find_value(fn {block, slot} ->
      if not Schema.ref?(block), do: "#{slot}: is #{Schema.show(block)}, but takes a block"
    end)
  end

  defp blocks_problem(blocks, slots) when is_list(blocks),
    do: "has #{length(blocks)} blocks, but takes #{length(slots)}"

  defp blocks_problem(value, slots),
    do: "is #{Schema.show(value)}, but takes a list of #{length(slots)} blocks"
end
