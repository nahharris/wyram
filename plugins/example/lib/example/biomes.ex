defmodule Example.Biomes do
  @moduledoc "Biomes of two realms. A game that depends on this plugin can list them in its worldgen."
  use Wyram.Plugin.Catalog, kind: :biome
  alias Wyram.WorldGen.{Air, Feature, Weather}

  defbiome AmberCaves, id: "amber_caves" do
    %{
      realm: :underworld,
      climate: %{temperature: 0.8},
      rock: Example.Blocks.Amber,
      features: [
        %Feature{
          kind: :crystal,
          block: Example.Blocks.Amber,
          accent: Example.Blocks.Amber,
          spacing: 32,
          density: 0.5,
          radius: 2,
          height: 9
        }
      ],
      structures: {Example.Coilbacks, :underworld},
      weather: %Weather{clouds: 0, rain: 0, fog: 0},
      air: %Air{haze: 4, color: {255, 205, 140}}
    }
  end

  defbiome AmberIslands, id: "amber_islands" do
    %{
      realm: :skies,
      climate: %{temperature: 0.8},
      surface: Wyram.Blocks.Grass,
      soil: Wyram.Blocks.Dirt,
      rock: Example.Blocks.Amber,
      structures: {Example.Coilbacks, :skies}
    }
  end
end
