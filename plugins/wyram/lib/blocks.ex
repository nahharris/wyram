defmodule Wyram.Blocks do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :block

  include Wyram.Blocks.Templates
  include Wyram.Blocks.Ground
  include Wyram.Blocks.Desert
  include Wyram.Blocks.Remains
  include Wyram.Blocks.Petrified
  include Wyram.Blocks.Wooden
  include Wyram.Blocks.Trees
  include Wyram.Blocks.Woodland
  include Wyram.Blocks.DeadTrees
  include Wyram.Blocks.Ocean
  include Wyram.Blocks.Liquids
  include Wyram.Blocks.Skies
  include Wyram.Blocks.CrystalDark
  include Wyram.Blocks.SealedCaverns
  include Wyram.Blocks.Surfaces
end
