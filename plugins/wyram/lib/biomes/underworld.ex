defmodule Wyram.Biomes.Underworld do
  @moduledoc "Biomes of the rock and the caves below everything."
  use Wyram.Plugin.Catalog, kind: :biome
  alias Wyram.Blocks
  alias Wyram.WorldGen.{Air, Cover, Feature, Field, Rooms, Sealed, Weather}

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
        entrances: 0.35,
        # The largest halls lie behind solid rock. Violet veins lead to them, and the crystals
        # that nobody ever broke have grown to the size of towers.
        sealed: %Sealed{
          distance: 160,
          trail: Blocks.VioletVein,
          reach: 60,
          salt: 601,
          features: [
            %Feature{
              kind: :cluster,
              block: Blocks.BlueCrystal,
              accent: Blocks.BlueCrystal,
              spacing: 44,
              density: 0.8,
              radius: 14,
              height: 44,
              salt: 611
            },
            %Feature{
              kind: :cluster,
              block: Blocks.BlueCrystal,
              accent: Blocks.BlueCrystal,
              spacing: 36,
              density: 0.75,
              radius: 10,
              height: 30,
              hangs: true,
              salt: 612
            }
          ]
        }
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
          spacing: 40,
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
          spacing: 18,
          density: 0.65,
          radius: 3,
          height: 8,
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
      structures: {Wyram.Remains, :underworld},
      weather: %Weather{clouds: 0, rain: 0, fog: 0.3},
      air: %Air{haze: 3, color: {150, 180, 235}}
    }
  end
end
