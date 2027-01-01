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
  include Wyram.Blocks.WoodlandTrees
  include Wyram.Blocks.WoodlandFloor
  include Wyram.Blocks.WoodlandGrassSoils
  include Wyram.Blocks.Grasslands
  include Wyram.Blocks.Needlewoods
  include Wyram.Blocks.Wetlands
  include Wyram.Blocks.Riverlands
  include Wyram.Blocks.Sinklands
  include Wyram.Blocks.Boughlands
  include Wyram.Blocks.Climates
  include Wyram.Blocks.Geology
  include Wyram.Blocks.Crust
  include Wyram.Blocks.Wonders
  include Wyram.Blocks.Lantern
  include Wyram.Blocks.AncientTrees
  include Wyram.Blocks.DeadTrees
  include Wyram.Blocks.Ocean
  include Wyram.Blocks.Liquids
  include Wyram.Blocks.Skies
  include Wyram.Blocks.CrystalDark
  include Wyram.Blocks.SealedCaverns
  include Wyram.Blocks.Surfaces
  include Wyram.Blocks.Weather
end
