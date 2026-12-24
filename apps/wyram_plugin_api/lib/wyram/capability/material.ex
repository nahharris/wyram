defmodule Wyram.Capability.Material do
  @moduledoc """
  Visual material configuration for a block.

  A block needs a `color`, a `texture`, or both. With a texture, `color` only stands for
  the block where there is no room for the drawings, and defaults to their average.
  `icon` is its picture in the inventory.
  """
  @type t :: %__MODULE__{
          color: {0..255, 0..255, 0..255} | nil,
          texture: Wyram.Block.Texture.t() | nil,
          icon: Wyram.Block.Icon.t() | nil,
          mode: :opaque | :blended | :emissive,
          opacity: 1..255
        }
  defstruct [:color, :texture, :icon, mode: :opaque, opacity: 255]
end
