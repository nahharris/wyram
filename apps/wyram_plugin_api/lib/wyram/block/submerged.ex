defmodule Wyram.Block.Submerged do
  @moduledoc """
  A thin block together with the liquid around it, for world generation.

      %Wyram.WorldGen.Feature{
        kind: :cactus,
        block: %Wyram.Block.Submerged{block: Blocks.Kelp, liquid: Blocks.Water},
        ...
      }

  The block and the liquid may come from different plugins. The block must leave room in its
  place, as a `Wyram.Shape.Connecting`, `Wyram.Shape.Spray`, `Wyram.Shape.GroundCover` or
  `Wyram.Shape.Layer` does, and the liquid must be one. The game is refused otherwise.

  The place holds a source of the liquid. Taking the block out leaves that source behind.
  Players need nothing of this: a thin block that they put into a source keeps the liquid.
  """
  alias Wyram.Block.Ref

  @enforce_keys [:block, :liquid]
  defstruct [:block, :liquid]

  @type t :: %__MODULE__{block: Ref.t(), liquid: Ref.t()}

  @doc false
  def new!(%{block: %Ref{}, liquid: %Ref{}} = fields) when map_size(fields) == 2,
    do: struct!(__MODULE__, fields)

  def new!(_fields),
    do: raise(ArgumentError, "a submerged block needs a block: and a liquid:, and nothing else")

  @doc "The name of the block in the liquid, as saved worlds keep it."
  @spec canonical_id(t() | Ref.t()) :: String.t()
  def canonical_id(%__MODULE__{block: block, liquid: liquid}),
    do: name(Ref.canonical_id(block), Ref.canonical_id(liquid))

  # Any other block keeps its own name.
  def canonical_id(%Ref{} = ref), do: Ref.canonical_id(ref)

  @doc false
  def name(block, liquid), do: block <> "#in_" <> liquid

  @doc false
  # The blocks that a place names, one or two.
  def references(%__MODULE__{block: block, liquid: liquid}), do: [block, liquid]
  def references(ref), do: [ref]
end
