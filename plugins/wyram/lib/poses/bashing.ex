defmodule Wyram.Poses.Bashing do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :pose
  import Wyram.Poses.Sides

  # A raised shield on the left arm hits somebody, and mirrored for the other arm. It draws back a bit first, and each ends as
  # the shield is held up in `Wyram.Poses.Shield`.

  # The shoulder drives the shield ahead.
  defsides Bash, BashLeft do
    %{
      length: 0.4,
      blend: 0.05,
      own_view: %{parts: [:left_arm], raise: 8},
      others: :move,
      frames: [
        {0.0,
         %{torso: {4, 0, 16}, head: {-6, 0, -15}, left_arm: {20, -25, -66}, left_lower_arm: 59}},
        {0.16,
         %{torso: {26, 0, 56}, head: {-21, 0, -53}, left_arm: {87, -20, -27}, left_lower_arm: 10}},
        {0.42,
         %{torso: {26, 0, 56}, head: {-21, 0, -53}, left_arm: {87, -20, -27}, left_lower_arm: 10}},
        {1.0,
         %{torso: {8, 0, 36}, head: {-6, 0, -34}, left_arm: {35, -12, -44}, left_lower_arm: 63}}
      ]
    }
  end

  # The whole body behind it.
  defsides BashRun, BashRunLeft do
    %{
      length: 0.4,
      blend: 0.05,
      own_view: %{parts: [:left_arm], raise: 8},
      others: :move,
      frames: [
        {0.0,
         %{torso: {14, 0, 18}, head: {-14, 0, -17}, left_arm: {34, -24, -62}, left_lower_arm: 61}},
        {0.16,
         %{torso: {32, 0, 58}, head: {-26, 0, -55}, left_arm: {110, -25, -22}, left_lower_arm: 0}},
        {0.42,
         %{torso: {32, 0, 58}, head: {-26, 0, -55}, left_arm: {110, -25, -22}, left_lower_arm: 0}},
        {1.0,
         %{torso: {18, 0, 38}, head: {-14, 0, -36}, left_arm: {66, -23, -34}, left_lower_arm: 37}}
      ]
    }
  end

  # The body opens up, and the shield goes ahead and down.
  defsides BashAir, BashAirLeft do
    %{
      length: 0.4,
      blend: 0.05,
      own_view: %{parts: [:left_arm], raise: 16},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {20, 0, -2},
           head: {-19, 0, 2},
           left_arm: {18, -42, -84},
           left_lower_arm: 47,
           right_arm: {20, 40}
         }},
        {0.16,
         %{
           torso: {34, 0, 46},
           head: {-27, 0, -44},
           left_arm: {101, -32, -13},
           left_lower_arm: 0,
           right_arm: {20, 40}
         }},
        {0.42,
         %{
           torso: {34, 0, 46},
           head: {-27, 0, -44},
           left_arm: {101, -32, -13},
           left_lower_arm: 0,
           right_arm: {20, 40}
         }},
        {1.0,
         %{
           torso: {24, 0, 18},
           head: {-19, 0, -17},
           left_arm: {46, -45, -47},
           left_lower_arm: 39,
           right_arm: {20, 40}
         }}
      ]
    }
  end

  # The chest comes up from the slide behind the shield.
  defsides BashSlide, BashSlideLeft do
    %{
      length: 0.4,
      blend: 0.05,
      own_view: %{parts: [:left_arm], raise: -6},
      others: :move,
      frames: [
        {0.0,
         %{torso: {30, 0, 2}, head: {0, 0, -2}, left_arm: {8, -35, -77}, left_lower_arm: 56}},
        {0.16,
         %{torso: {62, 0, 46}, head: {-22, 0, -44}, left_arm: {102, -32, -20}, left_lower_arm: 0}},
        {0.42,
         %{torso: {62, 0, 46}, head: {-22, 0, -44}, left_arm: {102, -32, -20}, left_lower_arm: 0}},
        {1.0,
         %{torso: {34, 0, 22}, head: {0, 0, -21}, left_arm: {31, -28, -53}, left_lower_arm: 50}}
      ]
    }
  end

  # The chest slides ahead, and the shield goes ahead over the ground.
  defsides BashCrawl, BashCrawlLeft do
    %{
      length: 0.4,
      blend: 0.05,
      own_view: %{parts: [:left_arm], raise: 8},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-32, 20, 22},
           head: {-44, 15, -21},
           left_arm: {67, -19, -55},
           left_lower_arm: 135
         }},
        {0.16,
         %{
           torso: {-42, 24, 62},
           head: {-40, 18, -62},
           left_arm: {82, 15, -31},
           left_lower_arm: 135
         }},
        {0.42,
         %{
           torso: {-42, 24, 62},
           head: {-40, 18, -62},
           left_arm: {82, 15, -31},
           left_lower_arm: 135
         }},
        {1.0,
         %{
           torso: {-38, 20, 42},
           head: {-44, 15, -44},
           left_arm: {88, -15, -40},
           left_lower_arm: 127
         }}
      ]
    }
  end

  # The body swings into it below the hand.
  defsides BashRope, BashRopeLeft do
    %{
      length: 0.4,
      blend: 0.05,
      own_view: %{parts: [:left_arm], raise: 0},
      touching: :nothing,
      frames: [
        {0.0,
         %{
           torso: {4, 0, 14},
           head: {-3, 0, -13},
           left_arm: {146, -45, 46},
           left_lower_arm: 0,
           right_leg: {56, 5},
           right_lower_leg: -52,
           left_leg: {36, 5},
           left_lower_leg: -34
         }},
        {0.16,
         %{
           torso: {18, 0, 36},
           head: {-14, 0, -34},
           left_arm: {156, -29, 31},
           left_lower_arm: 0,
           right_leg: {-14, 5},
           right_lower_leg: -52,
           left_leg: {-26, 5},
           left_lower_leg: -34
         }},
        {0.42,
         %{
           torso: {18, 0, 36},
           head: {-14, 0, -34},
           left_arm: {156, -29, 31},
           left_lower_arm: 0,
           right_leg: {-14, 5},
           right_lower_leg: -52,
           left_leg: {-26, 5},
           left_lower_leg: -34
         }},
        {1.0,
         %{
           torso: {4, 0, 14},
           head: {-3, 0, -13},
           left_arm: {146, -45, 46},
           left_lower_arm: 0,
           right_leg: {34, 5},
           right_lower_leg: -52,
           left_leg: {8, 5},
           left_lower_leg: -34
         }}
      ]
    }
  end
end
