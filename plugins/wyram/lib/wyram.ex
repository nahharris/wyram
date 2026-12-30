defmodule Wyram do
  @moduledoc "The default creative voxel game, authored through the public plugin API."
  use Wyram.Plugin,
    tags: [
      "log",
      "root",
      "soil",
      "bone",
      "branch",
      "leaves",
      "lantern_strip",
      "kelp",
      "kelp_blade",
      "sea_grass",
      "coral"
    ]

  catalog Wyram.Blocks
  catalog Wyram.Biomes
  catalog Wyram.Models
  catalog Wyram.Poses
  catalog Wyram.Poses.Swimming
  catalog Wyram.Poses.Attacks
  catalog Wyram.Poses.Blade
  catalog Wyram.Poses.Polearm
  catalog Wyram.Poses.Heavy
  catalog Wyram.Poses.Fencing
  catalog Wyram.Poses.Greatsword
  catalog Wyram.Poses.Axe
  catalog Wyram.Poses.TwinAxe
  catalog Wyram.Poses.Club
  catalog Wyram.Poses.Staff
  catalog Wyram.Poses.Knife
  catalog Wyram.Poses.Shield
  catalog Wyram.Poses.Bashing
  catalog Wyram.Poses.Crawling
  catalog Wyram.Poses.Archery
  catalog Wyram.Poses.Crossbow
  catalog Wyram.Projectiles
  catalog Wyram.Styles
  catalog Wyram.Weapons
  catalog Wyram.Gadgets
  catalog Wyram.Items
  catalog Wyram.Tabs
  catalog Wyram.Characters
  catalog Wyram.WorldGen

  game Wyram.GameSetup
end
