defmodule Wyram.Biomes.Underworld do
  @moduledoc "Biomes of the rock and the caves below everything."
  use Wyram.Plugin.Catalog, kind: :biome
  alias Wyram.Blocks
  alias Wyram.WorldGen.{Air, Weather}

  defbiome Depths, id: "depths" do
    %{
      realm: :underworld,
      rock: Blocks.Stone,
      weather: %Weather{clouds: 0, rain: 0, fog: 0},
      air: %Air{haze: 3, color: {190, 180, 185}}
    }
  end
end
