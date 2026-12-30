defmodule Wyram.Tabs do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :tab

  deftab Stone do
    %{
      title: "Stone",
      order: 1,
      shows: "stone",
      items: [
        "stone",
        "cobbles",
        "granite",
        "basalt",
        "slate",
        "ridge_slate",
        "limestone",
        "marble",
        "chalk",
        "flowstone",
        "steamstone",
        "sandstone",
        "ribbon_stone",
        "pale_siltstone",
        "red_rock",
        "dark_rock",
        "ironstone",
        "ochre",
        "pumice",
        "ember_crust",
        "petrified_*",
        "weathered_archwood",
        "weathered_broadmast",
        "weathered_wellheart"
      ]
    }
  end

  deftab Earth do
    %{
      title: "Earth",
      order: 2,
      shows: "forest_loam_grass",
      items: [
        "grass",
        "dirt",
        "forest_loam_grass",
        "forest_loam",
        "prairie_loam_grass",
        "prairie_loam",
        "sandy_loam_grass",
        "sandy_loam",
        "red_clay_grass",
        "red_clay",
        "flood_silt_grass",
        "flood_silt",
        "granite_gravel_grass",
        "granite_gravel",
        "frozen_loam",
        "fork_humus",
        "peat",
        "silt",
        "wet_mud",
        "*_turf",
        "*sand",
        "*gravel",
        "red_cinder",
        "salt_crust",
        "rose_salt",
        "leaf_litter",
        "needle_litter",
        "petal_fall",
        "crust_lichen",
        "cloud_lichen",
        "fen_mat"
      ]
    }
  end

  deftab Wood do
    %{
      title: "Wood",
      order: 3,
      shows: "mantle_oak_log",
      items: [
        "wood",
        "dead_wood",
        "charred_wood",
        "woven_bough",
        "*_log",
        "*_bark",
        "branch",
        "*_branch",
        "root",
        "*_root"
      ]
    }
  end

  deftab Leaves do
    %{
      title: "Leaves",
      order: 4,
      shows: "mantle_oak_leaves",
      items: ["leaves", "*_leaves", "*_fringe", "rainkeeper_leaf", "sky_leaf", "willow_carpet"]
    }
  end

  deftab Plants do
    %{
      title: "Plants",
      order: 5,
      shows: "red_poppy",
      items: [
        "woodland_grass",
        "dry_grass",
        "salt_grass",
        "cottongrass",
        "reed",
        "cane",
        "cactus",
        "bracken",
        "tree_fern",
        "birds_nest_fern",
        "red_poppy",
        "bluebell",
        "blue_flax",
        "fireweed",
        "marsh_marigold",
        "potters_star",
        "sun_orchid",
        "sun_cup",
        "ice_blossom",
        "winter_bloom",
        "frost_cotton",
        "bell_cone",
        "chalice_*",
        "*_petal",
        "river_mint",
        "red_osier",
        "red_samphire",
        "lee_broom",
        "candle_thorn",
        "compass_briar",
        "hook_scrub",
        "hookberry",
        "fallfruit",
        "scarlet_palm_fruit",
        "puffcap",
        "*_moss",
        "orchid_mat",
        "curtain_vine",
        "mist_thread"
      ]
    }
  end

  deftab Water do
    %{
      title: "Water and ice",
      order: 6,
      shows: "water",
      items: [
        "water",
        "brook",
        "mist",
        "lava",
        "*ice",
        "packed_snow",
        "snow_crust",
        "kelp",
        "kelp_blade",
        "sea_grass",
        "*_coral",
        "moon_shell",
        "rain_comb"
      ]
    }
  end

  deftab Wonders do
    %{
      title: "Wonders",
      order: 7,
      shows: "blue_crystal",
      items: [
        "blue_crystal",
        "crystal_rock",
        "violet_vein",
        "glass_chips",
        "*_sailglass",
        "lantern_strip",
        "lantern_bark",
        "*bone*",
        "trampoline"
      ]
    }
  end
end
