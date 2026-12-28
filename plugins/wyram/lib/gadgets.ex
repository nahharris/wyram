defmodule Wyram.Gadgets do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :gadget
  alias Wyram.{Poses, Units}

  # Four iron claws around a shaft that hangs from a rope.
  defgadget GrapplingHook do
    %{
      abilities: [%Wyram.Ability.Hook{}],
      poses: %{shoot: Poses.Shoot, swing: Poses.Swing, reel: Poses.Reel},
      boxes: [
        # The shaft and its ring.
        %{
          center: [0.0, Units.pixels(1.2), 0.0],
          size: [Units.pixels(1.2), Units.pixels(5.6), Units.pixels(1.2)],
          color: [124, 132, 142]
        },
        %{
          center: [0.0, Units.pixels(-1.4), 0.0],
          size: [Units.pixels(1.4), Units.pixels(0.6), Units.pixels(1.4)],
          color: [176, 184, 192]
        },
        # Four claws leave its top and bend back to their points.
        %{
          center: [Units.pixels(1.6), Units.pixels(4.0), 0.0],
          size: [Units.pixels(3.2), Units.pixels(1.2), Units.pixels(1.2)],
          color: [124, 132, 142]
        },
        %{
          center: [Units.pixels(-1.6), Units.pixels(4.0), 0.0],
          size: [Units.pixels(3.2), Units.pixels(1.2), Units.pixels(1.2)],
          color: [124, 132, 142]
        },
        %{
          center: [0.0, Units.pixels(4.0), Units.pixels(1.6)],
          size: [Units.pixels(1.2), Units.pixels(1.2), Units.pixels(3.2)],
          color: [124, 132, 142]
        },
        %{
          center: [0.0, Units.pixels(4.0), Units.pixels(-1.6)],
          size: [Units.pixels(1.2), Units.pixels(1.2), Units.pixels(3.2)],
          color: [124, 132, 142]
        },
        %{
          center: [Units.pixels(2.9), Units.pixels(2.9), 0.0],
          size: [Units.pixels(1.2), Units.pixels(2.4), Units.pixels(1.2)],
          color: [176, 184, 192]
        },
        %{
          center: [Units.pixels(-2.9), Units.pixels(2.9), 0.0],
          size: [Units.pixels(1.2), Units.pixels(2.4), Units.pixels(1.2)],
          color: [176, 184, 192]
        },
        %{
          center: [0.0, Units.pixels(2.9), Units.pixels(2.9)],
          size: [Units.pixels(1.2), Units.pixels(2.4), Units.pixels(1.2)],
          color: [176, 184, 192]
        },
        %{
          center: [0.0, Units.pixels(2.9), Units.pixels(-2.9)],
          size: [Units.pixels(1.2), Units.pixels(2.4), Units.pixels(1.2)],
          color: [176, 184, 192]
        },
        # The end of the rope.
        %{
          center: [0.0, Units.pixels(-2.2), 0.0],
          size: [Units.pixels(2.0), Units.pixels(1.2), Units.pixels(2.0)],
          color: [176, 140, 88]
        },
        %{
          center: [0.0, Units.pixels(-3.2), 0.0],
          size: [Units.pixels(1.2), Units.pixels(1.2), Units.pixels(1.2)],
          color: [176, 140, 88]
        }
      ]
    }
  end

  # A small iron shield, which is quick and covers little.
  defgadget Buckler do
    %{
      place: :arm,
      abilities: [%Wyram.Ability.Block{width: 80.0, raise: 0.1, pace: 3.0, cooldown: 0.5}],
      poses: %{
        block: Poses.Block,
        block_left: Poses.BlockLeft,
        block_run: Poses.BlockRun,
        block_run_left: Poses.BlockRunLeft,
        block_air: Poses.BlockAir,
        block_air_left: Poses.BlockAirLeft,
        block_slide: Poses.BlockSlide,
        block_slide_left: Poses.BlockSlideLeft,
        block_crawl: Poses.BlockCrawl,
        block_crawl_left: Poses.BlockCrawlLeft,
        block_rope: Poses.BlockRope,
        block_rope_left: Poses.BlockRopeLeft,
        block_open: Poses.BlockOpen,
        block_open_left: Poses.BlockOpenLeft,
        bash: Poses.Bash,
        bash_left: Poses.BashLeft,
        bash_run: Poses.BashRun,
        bash_run_left: Poses.BashRunLeft,
        bash_air: Poses.BashAir,
        bash_air_left: Poses.BashAirLeft,
        bash_slide: Poses.BashSlide,
        bash_slide_left: Poses.BashSlideLeft,
        bash_crawl: Poses.BashCrawl,
        bash_crawl_left: Poses.BashCrawlLeft,
        bash_rope: Poses.BashRope,
        bash_rope_left: Poses.BashRopeLeft
      },
      boxes: [
        %{
          center: [Units.pixels(0.95), 0.0, 0.0],
          size: [Units.pixels(0.3), Units.pixels(3.8), Units.pixels(1.71)],
          color: [176, 184, 192]
        },
        %{
          center: [Units.pixels(0.94), 0.0, 0.0],
          size: [Units.pixels(0.3), Units.pixels(1.71), Units.pixels(3.8)],
          color: [176, 184, 192]
        },
        %{
          center: [Units.pixels(0.93), 0.0, 0.0],
          size: [Units.pixels(0.3), Units.pixels(2.61), Units.pixels(2.61)],
          color: [176, 184, 192]
        },
        %{
          center: [Units.pixels(1.15), 0.0, 0.0],
          size: [Units.pixels(0.4), Units.pixels(2.9), Units.pixels(1.3)],
          color: [124, 132, 142]
        },
        %{
          center: [Units.pixels(1.14), 0.0, 0.0],
          size: [Units.pixels(0.4), Units.pixels(1.3), Units.pixels(2.9)],
          color: [124, 132, 142]
        },
        %{
          center: [Units.pixels(1.13), 0.0, 0.0],
          size: [Units.pixels(0.4), Units.pixels(2.0), Units.pixels(2.0)],
          color: [124, 132, 142]
        },
        %{
          center: [Units.pixels(1.5), 0.0, 0.0],
          size: [Units.pixels(0.8), Units.pixels(1.3), Units.pixels(1.3)],
          color: [176, 184, 192]
        },
        %{
          center: [Units.pixels(0.75), 0.0, 0.0],
          size: [Units.pixels(0.5), Units.pixels(0.9), Units.pixels(1.9)],
          color: [88, 64, 42]
        }
      ]
    }
  end

  # Wood with an iron rim and boss.
  defgadget RoundShield do
    %{
      place: :arm,
      abilities: [%Wyram.Ability.Block{width: 120.0, raise: 0.2}],
      poses: %{
        block: Poses.Block,
        block_left: Poses.BlockLeft,
        block_run: Poses.BlockRun,
        block_run_left: Poses.BlockRunLeft,
        block_air: Poses.BlockAir,
        block_air_left: Poses.BlockAirLeft,
        block_slide: Poses.BlockSlide,
        block_slide_left: Poses.BlockSlideLeft,
        block_crawl: Poses.BlockCrawl,
        block_crawl_left: Poses.BlockCrawlLeft,
        block_rope: Poses.BlockRope,
        block_rope_left: Poses.BlockRopeLeft,
        block_open: Poses.BlockOpen,
        block_open_left: Poses.BlockOpenLeft,
        bash: Poses.Bash,
        bash_left: Poses.BashLeft,
        bash_run: Poses.BashRun,
        bash_run_left: Poses.BashRunLeft,
        bash_air: Poses.BashAir,
        bash_air_left: Poses.BashAirLeft,
        bash_slide: Poses.BashSlide,
        bash_slide_left: Poses.BashSlideLeft,
        bash_crawl: Poses.BashCrawl,
        bash_crawl_left: Poses.BashCrawlLeft,
        bash_rope: Poses.BashRope,
        bash_rope_left: Poses.BashRopeLeft
      },
      boxes: [
        %{
          center: [Units.pixels(1.05), 0.0, 0.0],
          size: [Units.pixels(0.4), Units.pixels(6.2), Units.pixels(2.79)],
          color: [124, 132, 142]
        },
        %{
          center: [Units.pixels(1.04), 0.0, 0.0],
          size: [Units.pixels(0.4), Units.pixels(2.79), Units.pixels(6.2)],
          color: [124, 132, 142]
        },
        %{
          center: [Units.pixels(1.03), 0.0, 0.0],
          size: [Units.pixels(0.4), Units.pixels(4.43), Units.pixels(4.43)],
          color: [124, 132, 142]
        },
        %{
          center: [Units.pixels(1.25), 0.0, 0.0],
          size: [Units.pixels(0.5), Units.pixels(5.3), Units.pixels(2.38)],
          color: [150, 108, 66]
        },
        %{
          center: [Units.pixels(1.24), 0.0, 0.0],
          size: [Units.pixels(0.5), Units.pixels(2.38), Units.pixels(5.3)],
          color: [150, 108, 66]
        },
        %{
          center: [Units.pixels(1.23), 0.0, 0.0],
          size: [Units.pixels(0.5), Units.pixels(3.78), Units.pixels(3.78)],
          color: [150, 108, 66]
        },
        %{
          center: [Units.pixels(1.45), Units.pixels(-1.3), 0.0],
          size: [Units.pixels(0.15), Units.pixels(0.25), Units.pixels(4.6)],
          color: [118, 82, 50]
        },
        %{
          center: [Units.pixels(1.45), Units.pixels(1.3), 0.0],
          size: [Units.pixels(0.15), Units.pixels(0.25), Units.pixels(4.6)],
          color: [118, 82, 50]
        },
        %{
          center: [Units.pixels(1.7), 0.0, 0.0],
          size: [Units.pixels(0.9), Units.pixels(1.6), Units.pixels(1.6)],
          color: [176, 184, 192]
        },
        %{
          center: [Units.pixels(0.75), 0.0, 0.0],
          size: [Units.pixels(0.5), Units.pixels(0.9), Units.pixels(1.9)],
          color: [88, 64, 42]
        }
      ]
    }
  end

  # Planks as tall as a chest and a head, which take long to raise.
  defgadget TowerShield do
    %{
      place: :arm,
      abilities: [%Wyram.Ability.Block{width: 170.0, raise: 0.35, pace: 1.2, cooldown: 1.0}],
      poses: %{
        block: Poses.Block,
        block_left: Poses.BlockLeft,
        block_run: Poses.BlockRun,
        block_run_left: Poses.BlockRunLeft,
        block_air: Poses.BlockAir,
        block_air_left: Poses.BlockAirLeft,
        block_slide: Poses.BlockSlide,
        block_slide_left: Poses.BlockSlideLeft,
        block_crawl: Poses.BlockCrawl,
        block_crawl_left: Poses.BlockCrawlLeft,
        block_rope: Poses.BlockRope,
        block_rope_left: Poses.BlockRopeLeft,
        block_open: Poses.BlockOpen,
        block_open_left: Poses.BlockOpenLeft,
        bash: Poses.Bash,
        bash_left: Poses.BashLeft,
        bash_run: Poses.BashRun,
        bash_run_left: Poses.BashRunLeft,
        bash_air: Poses.BashAir,
        bash_air_left: Poses.BashAirLeft,
        bash_slide: Poses.BashSlide,
        bash_slide_left: Poses.BashSlideLeft,
        bash_crawl: Poses.BashCrawl,
        bash_crawl_left: Poses.BashCrawlLeft,
        bash_rope: Poses.BashRope,
        bash_rope_left: Poses.BashRopeLeft
      },
      boxes: [
        %{
          center: [Units.pixels(1.15), 0.0, Units.pixels(1.2)],
          size: [Units.pixels(0.5), Units.pixels(5.4), Units.pixels(8.0)],
          color: [124, 132, 142]
        },
        %{
          center: [Units.pixels(1.3), Units.pixels(-1.6), Units.pixels(1.2)],
          size: [Units.pixels(0.5), Units.pixels(1.5), Units.pixels(7.2)],
          color: [150, 108, 66]
        },
        %{
          center: [Units.pixels(1.3), 0.0, Units.pixels(1.2)],
          size: [Units.pixels(0.5), Units.pixels(1.5), Units.pixels(7.2)],
          color: [118, 82, 50]
        },
        %{
          center: [Units.pixels(1.3), Units.pixels(1.6), Units.pixels(1.2)],
          size: [Units.pixels(0.5), Units.pixels(1.5), Units.pixels(7.2)],
          color: [150, 108, 66]
        },
        %{
          center: [Units.pixels(1.5), 0.0, Units.pixels(-1.1)],
          size: [Units.pixels(0.5), Units.pixels(5.0), Units.pixels(0.6)],
          color: [124, 132, 142]
        },
        %{
          center: [Units.pixels(1.5), 0.0, Units.pixels(3.5)],
          size: [Units.pixels(0.5), Units.pixels(5.0), Units.pixels(0.6)],
          color: [124, 132, 142]
        },
        %{
          center: [Units.pixels(1.7), 0.0, Units.pixels(1.2)],
          size: [Units.pixels(0.9), Units.pixels(1.4), Units.pixels(1.4)],
          color: [176, 184, 192]
        },
        %{
          center: [Units.pixels(0.75), 0.0, 0.0],
          size: [Units.pixels(0.5), Units.pixels(0.9), Units.pixels(1.9)],
          color: [88, 64, 42]
        }
      ]
    }
  end
end
