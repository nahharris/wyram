defmodule Wyram.Poses.Swimming do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :pose

  # Breaststroke at the surface. The body hangs down in the water and the head stays above it.
  defpose Swim do
    %{
      loop: :blocks,
      length: 3.2,
      touching: :nothing,
      blend: 0.2,
      frames: [
        # Both arms reach ahead while the body glides.
        {0.0,
         %{
           root: 50,
           torso: 6,
           head: -50,
           left_arm: {142, 4},
           right_arm: {142, 4},
           left_lower_arm: 6,
           right_lower_arm: 6,
           left_leg: {-8, 5},
           right_leg: {-8, 5},
           left_lower_leg: -8,
           right_lower_leg: -8,
           left_foot: -45,
           right_foot: -45
         }},
        {0.2, %{left_arm: {136, 10}, right_arm: {136, 10}}},
        # They pull outward and back, which lifts the chest.
        {0.42,
         %{
           root: 42,
           torso: 0,
           head: -40,
           left_arm: {92, 62},
           right_arm: {92, 62},
           left_lower_arm: 25,
           right_lower_arm: 25,
           left_leg: {-4, 5},
           right_leg: {-4, 5},
           left_lower_leg: -20,
           right_lower_leg: -20
         }},
        {0.58,
         %{
           left_arm: {48, 24},
           right_arm: {48, 24},
           left_lower_arm: 100,
           right_lower_arm: 100,
           left_leg: {38, 26},
           right_leg: {38, 26},
           left_lower_leg: -104,
           right_lower_leg: -104,
           left_foot: 20,
           right_foot: 20
         }},
        # The legs kick apart and close while the arms shoot ahead again.
        {0.76,
         %{
           root: 48,
           left_arm: {112, 8},
           right_arm: {112, 8},
           left_lower_arm: 50,
           right_lower_arm: 50,
           left_leg: {10, 36},
           right_leg: {10, 36},
           left_lower_leg: -30,
           right_lower_leg: -30,
           left_foot: 0,
           right_foot: 0
         }}
      ]
    }
  end

  # Upright on one spot. The legs pedal and the hands push the water apart and together.
  defpose Tread do
    %{
      loop: :seconds,
      length: 1.7,
      touching: :nothing,
      blend: 0.22,
      frames: [
        {0.0,
         %{
           root: 6,
           head: -4,
           left_arm: {52, 30},
           right_arm: {52, 30},
           left_lower_arm: 38,
           right_lower_arm: 38,
           left_leg: {46, 10},
           left_lower_leg: -62,
           left_foot: -15,
           right_leg: {-6, 10},
           right_lower_leg: -30,
           right_foot: -35
         }},
        {0.25, %{left_arm: {44, 72}, right_arm: {44, 72}}},
        {0.5,
         %{
           left_arm: {52, 30},
           right_arm: {52, 30},
           left_leg: {-6, 10},
           left_lower_leg: -30,
           left_foot: -35,
           right_leg: {46, 10},
           right_lower_leg: -62,
           right_foot: -15
         }},
        {0.75, %{left_arm: {44, 72}, right_arm: {44, 72}}}
      ]
    }
  end

  # Flat below the surface, with the whole body along the look: a pull, a kick and a long glide.
  defpose Dive do
    %{
      loop: :blocks,
      length: 4.2,
      touching: :nothing,
      look: :body,
      blend: 0.3,
      frames: [
        {0.0,
         %{
           root: 88,
           head: -60,
           left_arm: {174, 4},
           right_arm: {174, 4},
           left_lower_arm: 0,
           right_lower_arm: 0,
           left_leg: {2, 3},
           right_leg: {2, 3},
           left_lower_leg: -4,
           right_lower_leg: -4,
           left_foot: -62,
           right_foot: -62
         }},
        {0.38,
         %{
           head: -56,
           left_arm: {168, 8},
           right_arm: {168, 8},
           left_leg: {-4, 3},
           right_leg: {-4, 3},
           left_lower_leg: -10,
           right_lower_leg: -10
         }},
        {0.54,
         %{left_arm: {100, 74}, right_arm: {100, 74}, left_lower_arm: 15, right_lower_arm: 15}},
        {0.68,
         %{
           head: -64,
           left_arm: {38, 40},
           right_arm: {38, 40},
           left_lower_arm: 96,
           right_lower_arm: 96,
           left_leg: {44, 28},
           right_leg: {44, 28},
           left_lower_leg: -112,
           right_lower_leg: -112,
           left_foot: 15,
           right_foot: 15
         }},
        {0.84,
         %{
           left_arm: {140, 10},
           right_arm: {140, 10},
           left_lower_arm: 44,
           right_lower_arm: 44,
           left_leg: {10, 36},
           right_leg: {10, 36},
           left_lower_leg: -24,
           right_lower_leg: -24,
           left_foot: -10,
           right_foot: -10
         }}
      ]
    }
  end

  # Resting below the surface, low enough for a gap of one block. Only hands and feet move.
  defpose Hover do
    %{
      loop: :seconds,
      length: 3.2,
      # Keep the chin tucked even when the player looks up under a low ceiling.
      look: :none,
      touching: :nothing,
      blend: 0.4,
      frames: [
        {0.0,
         %{
           root: 88,
           head: -23,
           left_arm: {66, 56},
           right_arm: {66, 56},
           left_lower_arm: 40,
           right_lower_arm: 40,
           left_leg: {14, 12},
           left_lower_leg: -40,
           left_foot: -20,
           right_leg: {-2, 12},
           right_lower_leg: -30,
           right_foot: -40
         }},
        {0.25, %{left_arm: {58, 78}, right_arm: {58, 78}}},
        {0.5,
         %{
           root: 85,
           head: -20,
           left_arm: {66, 56},
           right_arm: {66, 56},
           left_leg: {-2, 12},
           left_lower_leg: -30,
           left_foot: -40,
           right_leg: {14, 12},
           right_lower_leg: -40,
           right_foot: -20
         }},
        {0.75, %{left_arm: {58, 78}, right_arm: {58, 78}}}
      ]
    }
  end

  # Straight up: the arms push the water down past the hips and the legs flutter.
  defpose Rise do
    %{
      loop: :blocks,
      length: 2.4,
      touching: :nothing,
      blend: 0.3,
      frames: [
        {0.0,
         %{
           root: 10,
           head: -24,
           left_arm: {150, 20},
           right_arm: {150, 20},
           left_lower_arm: 20,
           right_lower_arm: 20,
           left_leg: {26, 5},
           left_lower_leg: -24,
           left_foot: -45,
           right_leg: {-16, 5},
           right_lower_leg: -16,
           right_foot: -45
         }},
        {0.25,
         %{
           left_leg: {-16, 5},
           left_lower_leg: -16,
           right_leg: {26, 5},
           right_lower_leg: -24
         }},
        {0.3, %{left_arm: {80, 72}, right_arm: {80, 72}}},
        {0.5,
         %{
           root: 6,
           left_arm: {14, 14},
           right_arm: {14, 14},
           left_lower_arm: 12,
           right_lower_arm: 12,
           left_leg: {26, 5},
           left_lower_leg: -24,
           right_leg: {-16, 5},
           right_lower_leg: -16
         }},
        {0.75,
         %{
           left_arm: {60, 12},
           right_arm: {60, 12},
           left_lower_arm: 105,
           right_lower_arm: 105,
           left_leg: {-16, 5},
           left_lower_leg: -16,
           right_leg: {26, 5},
           right_lower_leg: -24
         }}
      ]
    }
  end

  # Straight down, feet first. The hands trail above and the knees are a little bent.
  defpose Sink do
    %{
      touching: :nothing,
      length: 0.4,
      blend: 0.25,
      frames: [
        {0.0,
         %{
           root: 8,
           head: 14,
           left_arm: {60, 60},
           right_arm: {60, 60},
           left_lower_arm: 30,
           right_lower_arm: 30,
           left_leg: {34, 8},
           left_lower_leg: -50,
           left_foot: -20,
           right_leg: {12, 8},
           right_lower_leg: -34,
           right_foot: -30
         }},
        {1.0, %{left_arm: {128, 42}, right_arm: {128, 42}}}
      ]
    }
  end

  # Out of the water in an arc, with the arms ahead. The part is the way it goes: 0 straight up, a
  # half when level and 1 straight down.
  defpose Leap do
    %{
      touching: :nothing,
      blend: 0.2,
      frames: [
        {0.0,
         %{
           root: 4,
           torso: -4,
           head: -14,
           left_arm: {174, 5},
           right_arm: {174, 5},
           left_lower_arm: 4,
           right_lower_arm: 4,
           left_leg: {-2, 3},
           right_leg: {-8, 3},
           left_lower_leg: -8,
           right_lower_leg: -14,
           left_foot: -62,
           right_foot: -62
         }},
        {0.5,
         %{
           root: 66,
           torso: 6,
           head: -46,
           left_arm: {160, 8},
           right_arm: {160, 8},
           left_lower_arm: 8,
           right_lower_arm: 8,
           left_leg: {-14, 4},
           right_leg: {-4, 4},
           left_lower_leg: -34,
           right_lower_leg: -22
         }},
        {1.0,
         %{
           root: 150,
           torso: 0,
           head: -20,
           left_arm: {174, 5},
           right_arm: {174, 5},
           left_lower_arm: 0,
           right_lower_arm: 0,
           left_leg: {-2, 3},
           right_leg: {-6, 3},
           left_lower_leg: -6,
           right_lower_leg: -12
         }}
      ]
    }
  end

  # Head first through the air, along the look: hands together ahead and legs straight behind.
  defpose Plunge do
    %{
      touching: :nothing,
      look: :body,
      blend: 0.22,
      frames: [
        {0.0,
         %{
           root: 88,
           torso: 4,
           head: -26,
           left_arm: {176, -4},
           right_arm: {176, -4},
           left_lower_arm: 4,
           right_lower_arm: 4,
           left_leg: {-2, 2},
           right_leg: {-6, 2},
           left_lower_leg: -4,
           right_lower_leg: -10,
           left_foot: -66,
           right_foot: -66
         }}
      ]
    }
  end
end
