defmodule Wyram.Biomes.Skies do
  @moduledoc "Biomes of the floating islands."
  use Wyram.Plugin.Catalog, kind: :biome
  alias Wyram.Blocks
  alias Wyram.WorldGen.{Air, Feature, Weather}

  defbiome HighMeadows, id: "high_meadows" do
    %{
      realm: :skies,
      surface: Blocks.Grass,
      soil: Blocks.Dirt,
      rock: Blocks.Stone,
      features: [
        # Not every brook still runs. The dry beds are what is left of the others.
        %Feature{
          kind: :waterfall,
          block: Blocks.Brook,
          accent: Blocks.Mist,
          density: 0.6,
          radius: 12,
          height: 64,
          salt: 401
        },
        %Feature{
          kind: :tree,
          block: Blocks.Wood,
          accent: Blocks.Leaves,
          root: Blocks.Root,
          branch: Blocks.Branch,
          spacing: 32,
          density: 0.35,
          radius: 8,
          height: 12,
          support_depth: 4,
          salt: 402
        },
        # Bushes stay low, out of the wind, and stand closer together than the trees.
        %Feature{
          kind: :boulder,
          block: Blocks.Leaves,
          accent: Blocks.Leaves,
          spacing: 18,
          density: 0.35,
          radius: 2,
          height: 2,
          support_depth: 4,
          salt: 404
        },
        %Feature{
          kind: :boulder,
          block: Blocks.Stone,
          accent: Blocks.Stone,
          spacing: 64,
          density: 0.2,
          radius: 3,
          height: 4,
          support_depth: 4,
          salt: 403
        }
      ],
      structures: {Wyram.Remains, :skies},
      weather: %Weather{clouds: 0.2, rain: 0.05, fog: 0.1},
      # Thin and clear, with a cold blue far away.
      air: %Air{haze: 0.6, color: {208, 228, 255}}
    }
  end
end
