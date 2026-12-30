defmodule Wyram.Items do
  @moduledoc """
  The blocks whose name isn't just their ID. All others are items without a declaration.
  """
  use Wyram.Plugin.Catalog, kind: :item
  alias Wyram.Blocks
  alias Wyram.Item.Places

  defitem BirdsNestFern do
    %{name: "Bird's Nest Fern", traits: [%Places{block: Blocks.BirdsNestFern}]}
  end

  defitem BrightBoneSlender do
    %{name: "Slender Bright Bone", traits: [%Places{block: Blocks.BrightBoneSlender}]}
  end

  defitem Cobbles do
    %{name: "Cobblestone", traits: [%Places{block: Blocks.Cobbles}]}
  end

  defitem FloodSiltGrass do
    %{name: "Grassy Flood Silt", traits: [%Places{block: Blocks.FloodSiltGrass}]}
  end

  defitem ForestLoamGrass do
    %{name: "Grassy Forest Loam", traits: [%Places{block: Blocks.ForestLoamGrass}]}
  end

  defitem GraniteGravelGrass do
    %{name: "Grassy Granite Gravel", traits: [%Places{block: Blocks.GraniteGravelGrass}]}
  end

  defitem LanternStrip do
    %{name: "Strip of Lantern Bark", traits: [%Places{block: Blocks.LanternStrip}]}
  end

  defitem PetrifiedArchwoodWood do
    %{name: "Petrified Archwood", traits: [%Places{block: Blocks.PetrifiedArchwoodWood}]}
  end

  defitem PetrifiedBroadmastWood do
    %{name: "Petrified Broadmast", traits: [%Places{block: Blocks.PetrifiedBroadmastWood}]}
  end

  defitem PetrifiedHeart do
    %{name: "Petrified Heartwood", traits: [%Places{block: Blocks.PetrifiedHeart}]}
  end

  defitem PetrifiedWellheartWood do
    %{name: "Petrified Wellheart", traits: [%Places{block: Blocks.PetrifiedWellheartWood}]}
  end

  defitem SeaGrass do
    %{name: "Seagrass", traits: [%Places{block: Blocks.SeaGrass}]}
  end
end
