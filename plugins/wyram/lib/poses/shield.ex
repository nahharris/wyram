defmodule Wyram.Poses.Shield do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :pose
  import Wyram.Poses.Sides

  # A shield on the left arm, next to a main hand on the right, and mirrored for the other one. Apart from
  # the last pose, the part of a pose says how far up the shield is. The first frame is how the client draws
  # an arm that only carries a shield. In a slide the hips already lean 35 degrees back.

  # The left shoulder goes ahead, and the forearm lies across the chest behind the shield.
  defsides Block, BlockLeft do
    %{
      length: 0.2,
      blend: 0.08,
      own_view: %{parts: [:left_arm], raise: 8},
      others: :move,
      frames: [
        {0.0, %{torso: 0, head: 0, left_arm: {14, 12}, left_lower_arm: 78}},
        {1.0,
         %{torso: {8, 0, 36}, head: {-6, 0, -34}, left_arm: {35, -12, -44}, left_lower_arm: 63}}
      ]
    }
  end

  # The body leans into it, and the shield is higher.
  defsides BlockRun, BlockRunLeft do
    %{
      length: 0.2,
      blend: 0.08,
      own_view: %{parts: [:left_arm], raise: 8},
      others: :move,
      frames: [
        {0.0, %{torso: {8, 0, 0}, head: -6, left_arm: {14, 12}, left_lower_arm: 78}},
        {1.0,
         %{torso: {18, 0, 38}, head: {-14, 0, -36}, left_arm: {66, -23, -34}, left_lower_arm: 37}}
      ]
    }
  end

  # Curled up behind it, with the shield ahead of the knees.
  defsides BlockAir, BlockAirLeft do
    %{
      length: 0.2,
      blend: 0.08,
      own_view: %{parts: [:left_arm], raise: 16},
      others: :move,
      frames: [
        {0.0, %{torso: 0, head: 0, left_arm: {14, 12}, left_lower_arm: 78}},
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

  # The hips lean back, and the shield is over the shins.
  defsides BlockSlide, BlockSlideLeft do
    %{
      length: 0.2,
      blend: 0.08,
      own_view: %{parts: [:left_arm], raise: -6},
      others: :move,
      frames: [
        {0.0, %{torso: 0, head: 20, left_arm: {14, 12}, left_lower_arm: 78}},
        {1.0,
         %{torso: {34, 0, 22}, head: {0, 0, -21}, left_arm: {31, -28, -53}, left_lower_arm: 50}}
      ]
    }
  end

  # Lying down. The left shoulder leads, and the shield stands ahead of the face with its long side level, so that a
  # tall one stays off the ground too. The hips already lean 80 degrees ahead.
  defsides BlockCrawl, BlockCrawlLeft do
    %{
      length: 0.2,
      blend: 0.1,
      own_view: %{parts: [:left_arm], raise: 8},
      others: :move,
      frames: [
        {0.0, %{torso: 0, head: {-80, 0}, left_arm: {80, 10}, left_lower_arm: 40}},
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

  # The hand keeps the rope, and the elbow comes down ahead of the face.
  defsides BlockRope, BlockRopeLeft do
    %{
      length: 0.2,
      blend: 0.08,
      own_view: %{parts: [:left_arm], raise: 0},
      touching: :nothing,
      frames: [
        {0.0,
         %{
           torso: 0,
           head: 0,
           left_arm: {186, 4},
           left_lower_arm: 0,
           right_leg: {34, 5},
           right_lower_leg: -52,
           left_leg: {8, 5},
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

  # The shield is knocked out to the side, and the body turns with it.
  defsides BlockOpen, BlockOpenLeft do
    %{
      length: 0.6,
      blend: 0.05,
      own_view: %{parts: [:left_arm], raise: 8},
      others: :move,
      frames: [
        {0.0,
         %{torso: {4, 0, 14}, head: {-3, 0, -13}, left_arm: {36, -31, -62}, left_lower_arm: 60}},
        {0.16,
         %{torso: {-14, 0, -34}, head: {8, 0, 30}, left_arm: {64, 72, 10}, left_lower_arm: 24}},
        {0.5,
         %{torso: {-8, 0, -26}, head: {4, 0, 24}, left_arm: {40, 66, 8}, left_lower_arm: 34}},
        {1.0, %{torso: 0, head: 0, left_arm: {14, 12}, left_lower_arm: 78}}
      ]
    }
  end
end
