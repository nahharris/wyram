defmodule Wyram.Character.Touch do
  @moduledoc """
  The side of a block that stopped a body or a line.

  - `slipperiness` goes from 0.0, full grip, to 1.0, no grip.
  - `bounciness` is the part of its impact speed that the side gives back, from 0.0 to 0.9.
  - `hooks` says whether a grappling hook holds on to the block.
  - `slowing` is the part of its walking speed that a character loses on the block, from 0.0 to 0.9.
  - `block` is the name of the block, such as `"wyram:ice"`.
  - `side` is the side of the block: `:top` when a body stands on it, `:bottom` when it hits its
    head, and otherwise `:north`, `:south`, `:east` or `:west`. North faces -z and east +x.
  - `connecting` marks shapes whose sides may move when a neighbor changes.
  - `area` is how much of that side the body covers, in square blocks.

  A plugin sets the first two with `Wyram.Capability.Surface`. When a body meets several blocks on
  one axis, the one it covers the most of decides, and of equal ones the one with the lowest x, then
  y, then z. Later versions add fields, so read those you need by name.
  """
  defstruct block: nil,
            side: nil,
            area: 0.0,
            slipperiness: 0.0,
            bounciness: 0.0,
            hooks: true,
            slowing: 0.0,
            connecting: false

  @type side :: Wyram.Capability.Surface.side()
  @type t :: %__MODULE__{
          block: String.t() | nil,
          side: side() | nil,
          area: number(),
          slipperiness: number(),
          bounciness: number(),
          hooks: boolean(),
          slowing: number(),
          connecting: boolean()
        }

  @doc "How much of its grip a character keeps here: 1.0 on ordinary blocks, and 0.0 on none."
  @spec grip(t()) :: number()
  def grip(%__MODULE__{slipperiness: slipperiness}), do: 1.0 - slipperiness
end
