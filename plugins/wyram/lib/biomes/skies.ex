defmodule Wyram.Biomes.Skies do
  @moduledoc "Biomes of the floating islands."
  use Wyram.Plugin.Catalog, kind: :biome
  alias Wyram.Blocks
  alias Wyram.WorldGen.{Feature, Weather}

  defbiome SkyMeadow, id: "sky_meadow" do
    %{
      realm: :skies,
      surface: Blocks.Grass,
      soil: Blocks.Dirt,
      rock: Blocks.Stone,
      features: [
        %Feature{
          kind: :boulder,
          block: Blocks.Stone,
          accent: Blocks.Stone,
          spacing: 64,
          density: 0.2,
          radius: 4,
          height: 6,
          support_depth: 16,
          salt: 109
        }
      ],
      weather: %Weather{clouds: 0.2, rain: 0.05, fog: 0.1}
    }
  end
end
