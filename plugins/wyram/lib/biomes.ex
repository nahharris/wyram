defmodule Wyram.Biomes do
  @moduledoc "Wyram's biomes, one family for each realm."
  use Wyram.Plugin.Catalog, kind: :biome

  include Wyram.Biomes.Surface
  include Wyram.Biomes.Ocean
  include Wyram.Biomes.Underworld
  include Wyram.Biomes.Skies
end
