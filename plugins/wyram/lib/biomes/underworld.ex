defmodule Wyram.Biomes.Underworld do
  @moduledoc "Biomes of the rock and the caves below everything."
  use Wyram.Plugin.Catalog, kind: :biome
  alias Wyram.Blocks
  alias Wyram.WorldGen.{Air, Cover, Feature, Field, Rooms, Weather}

  # Halls of dark rock, lit by nothing but the crystals that grow in them.
  defbiome CrystalDark, id: "crystal_dark" do
    %{
      realm: :underworld,
      rock: Blocks.DarkRock,
      rooms: %Rooms{
        density: 0.75,
        radius: {18, 48},
        height: {16, 60},
        passages: 0.55,
        ramps: 0.4,
        entrances: 0.35
      },
      cover: [
        %Cover{
          on: :ceiling,
          block: Blocks.CrystalRock,
          field: %Field{scale: 16.0, octaves: 3, salt: 311},
          threshold: 0.62,
          depth: 2
        },
        %Cover{
          on: :floor,
          block: Blocks.CrystalRock,
          field: %Field{scale: 24.0, octaves: 3, salt: 312},
          threshold: 0.64
        }
      ],
      features: [
        # large clusters, seen from one end of a hall to the other
        %Feature{
          kind: :cluster,
          block: Blocks.BlueCrystal,
          accent: Blocks.BlueCrystal,
          spacing: 48,
          density: 0.7,
          radius: 7,
          height: 21,
          salt: 301
        },
        %Feature{
          kind: :cluster,
          block: Blocks.BlueCrystal,
          accent: Blocks.BlueCrystal,
          spacing: 40,
          density: 0.6,
          radius: 5,
          height: 15,
          hangs: true,
          salt: 302
        },
        # small ones between them
        %Feature{
          kind: :cluster,
          block: Blocks.BlueCrystal,
          accent: Blocks.BlueCrystal,
          spacing: 20,
          density: 0.45,
          radius: 3,
          height: 6,
          salt: 303
        },
        # stone that dripped for ages
        %Feature{
          kind: :crystal,
          block: Blocks.DarkRock,
          accent: Blocks.DarkRock,
          spacing: 24,
          density: 0.6,
          radius: 3,
          height: 12,
          salt: 304
        },
        %Feature{
          kind: :crystal,
          block: Blocks.DarkRock,
          accent: Blocks.DarkRock,
          spacing: 20,
          density: 0.7,
          radius: 3,
          height: 16,
          hangs: true,
          salt: 305
        }
      ],
      weather: %Weather{clouds: 0, rain: 0, fog: 0.3},
      air: %Air{haze: 3, color: {150, 180, 235}}
    }
  end
end
