defmodule Wyram.Poses do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :pose

  # Braking hard: the body leans back, one heel digs in ahead and the arms fly forward.
  defpose Skid do
    %{
      length: 0.3,
      blend: 0.09,
      frames: [
        {0.0,
         %{
           root: -14,
           left_leg: 26,
           left_lower_leg: -8,
           left_foot: -14,
           right_leg: 26,
           right_lower_leg: -58,
           right_foot: 18,
           torso: {0, 0, -10},
           head: {10, 0, 10},
           left_arm: {40, 35},
           left_lower_arm: 30,
           right_arm: {20, 45},
           right_lower_arm: 30
         }},
        {1.0,
         %{
           root: -22,
           left_leg: 32,
           left_lower_leg: -10,
           left_foot: -26,
           right_leg: 38,
           right_lower_leg: -86,
           right_foot: 26,
           torso: {2, 0, -14},
           head: {16, 0, 14},
           left_arm: {62, 45},
           right_arm: {42, 60}
         }}
      ]
    }
  end

  # Sliding on backward after turning around, already pushing off the other way.
  defpose SkidBack do
    %{
      length: 0.3,
      blend: 0.09,
      frames: [
        {0.0,
         %{
           root: 18,
           left_leg: 52,
           left_lower_leg: -58,
           left_foot: 24,
           right_leg: -14,
           right_lower_leg: -10,
           right_foot: 24,
           torso: {10, 0, 12},
           head: {-18, 0, -12},
           left_arm: {-50, 25},
           left_lower_arm: 55,
           right_arm: {45, 25},
           right_lower_arm: 70
         }},
        {1.0,
         %{
           root: 25,
           left_leg: 74,
           left_lower_leg: -84,
           left_foot: 35,
           right_leg: -20,
           right_lower_leg: -6,
           right_foot: 28,
           torso: {14, 0, 16}
         }}
      ]
    }
  end

  # Sideways the outer leg reaches out and the inner knee bends below the body.
  defpose SkidLeft do
    %{
      length: 0.3,
      blend: 0.09,
      frames: [
        {0.0,
         %{
           root: {4, 13},
           left_leg: {8, 26},
           left_lower_leg: -8,
           left_foot: {0, -28},
           right_leg: {40, 2},
           right_lower_leg: -70,
           right_foot: {28, 8},
           torso: {10, 5, 10},
           head: {-6, -12, -10},
           left_arm: {10, 60},
           left_lower_arm: 25,
           right_arm: {30, 35},
           right_lower_arm: 60
         }},
        {1.0,
         %{
           root: {4, 20},
           left_leg: {8, 32},
           left_foot: {0, -42},
           right_leg: {52, 2},
           right_lower_leg: -94,
           right_foot: {40, 14},
           left_arm: {10, 75}
         }}
      ]
    }
  end

  defpose SkidRight do
    %{
      length: 0.3,
      blend: 0.09,
      frames: [
        {0.0,
         %{
           root: {4, -13},
           right_leg: {8, 26},
           right_lower_leg: -8,
           right_foot: {0, -28},
           left_leg: {40, 2},
           left_lower_leg: -70,
           left_foot: {28, 8},
           torso: {10, -5, -10},
           head: {-6, 12, 10},
           right_arm: {10, 60},
           right_lower_arm: 25,
           left_arm: {30, 35},
           left_lower_arm: 60
         }},
        {1.0,
         %{
           root: {4, -20},
           right_leg: {8, 32},
           right_foot: {0, -42},
           left_leg: {52, 2},
           left_lower_leg: -94,
           left_foot: {40, 14},
           right_arm: {10, 75}
         }}
      ]
    }
  end

  # The arms fly up, the body drops deep onto one hand, holds a moment and rises again. A creature
  # that goes on leaves it while it is still low.
  defpose HeavyLanding do
    %{
      length: 0.5,
      blend: 0.06,
      touching: :feet,
      frames: [
        {0.0,
         %{
           left_leg: 40,
           left_lower_leg: -60,
           left_foot: 20,
           right_leg: 20,
           right_lower_leg: -60,
           right_foot: 40,
           torso: 12,
           head: -8,
           left_arm: {30, 75},
           left_lower_arm: 40,
           right_arm: {30, 75},
           right_lower_arm: 40
         }},
        {0.2,
         %{
           left_leg: 88,
           left_lower_leg: -112,
           left_foot: 24,
           right_leg: 34,
           right_lower_leg: -118,
           right_foot: 62,
           torso: {42, 0, -16},
           head: {-26, 0, 12},
           left_arm: {-50, 55},
           left_lower_arm: 15,
           right_arm: {38, 8},
           right_lower_arm: 6
         }},
        {0.45,
         %{
           left_leg: 84,
           left_lower_leg: -106,
           left_foot: 22,
           right_leg: 34,
           right_lower_leg: -112,
           right_foot: 58,
           torso: {40, 0, -14},
           left_arm: {-45, 45},
           right_arm: {38, 8}
         }},
        {1.0,
         %{
           left_leg: 12,
           left_lower_leg: -18,
           left_foot: 6,
           right_leg: 4,
           right_lower_leg: -14,
           right_foot: 10,
           torso: {4, 0, -2},
           head: 0,
           left_arm: {0, 8},
           left_lower_arm: 14,
           right_arm: {2, 8},
           right_lower_arm: 14
         }}
      ]
    }
  end

  # Over one shoulder, in a tight ball, and up into a run again.
  defpose RollingLanding do
    %{
      length: 0.4,
      blend: 0.05,
      look: :none,
      frames: [
        {0.0,
         %{
           root: 24,
           left_leg: 62,
           left_lower_leg: -88,
           right_leg: 44,
           right_lower_leg: -92,
           torso: {34, 14},
           head: 20,
           left_arm: {105, 10},
           left_lower_arm: 25,
           right_arm: {90, 10},
           right_lower_arm: 45
         }},
        {0.25,
         %{
           root: 125,
           left_leg: 112,
           left_lower_leg: -128,
           right_leg: 104,
           right_lower_leg: -122,
           torso: {58, 14},
           head: 42,
           left_arm: {60, 0},
           left_lower_arm: 85,
           right_arm: {52, 0},
           right_lower_arm: 90
         }},
        {0.65,
         %{
           root: 290,
           left_leg: 112,
           left_lower_leg: -128,
           right_leg: 100,
           right_lower_leg: -122,
           torso: {52, 14},
           head: 30
         }},
        {1.0,
         %{
           root: 360,
           left_leg: 72,
           left_lower_leg: -86,
           left_foot: 6,
           right_leg: -8,
           right_lower_leg: -52,
           right_foot: 34,
           torso: 12,
           head: -6,
           left_arm: {-40, 14},
           left_lower_arm: 60,
           right_arm: {40, 14},
           right_lower_arm: 80
         }}
      ]
    }
  end

  defpose RollingLandingBack do
    %{
      length: 0.4,
      blend: 0.05,
      look: :none,
      frames: [
        {0.0,
         %{
           root: -24,
           left_leg: 62,
           left_lower_leg: -88,
           right_leg: 44,
           right_lower_leg: -92,
           torso: 34,
           head: 20,
           left_arm: {105, 10},
           left_lower_arm: 25,
           right_arm: {90, 10},
           right_lower_arm: 45
         }},
        {0.25,
         %{
           root: -125,
           left_leg: 112,
           left_lower_leg: -128,
           right_leg: 104,
           right_lower_leg: -122,
           torso: 58,
           head: 42,
           left_arm: {60, 0},
           left_lower_arm: 85,
           right_arm: {52, 0},
           right_lower_arm: 90
         }},
        {0.65,
         %{
           root: -290,
           left_leg: 112,
           left_lower_leg: -128,
           right_leg: 100,
           right_lower_leg: -122,
           torso: 52,
           head: 30
         }},
        {1.0,
         %{
           root: -360,
           left_leg: 72,
           left_lower_leg: -86,
           left_foot: 6,
           right_leg: -8,
           right_lower_leg: -52,
           right_foot: 34,
           torso: 12,
           head: -6,
           left_arm: {-40, 14},
           left_lower_arm: 60,
           right_arm: {40, 14},
           right_lower_arm: 80
         }}
      ]
    }
  end

  defpose RollingLandingLeft do
    %{
      length: 0.4,
      blend: 0.05,
      look: :none,
      frames: [
        {0.0,
         %{
           root: {0, -24},
           left_leg: 62,
           left_lower_leg: -88,
           right_leg: 44,
           right_lower_leg: -92,
           torso: 34,
           head: 20,
           left_arm: {105, 10},
           left_lower_arm: 25,
           right_arm: {90, 10},
           right_lower_arm: 45
         }},
        {0.25,
         %{
           root: {0, -125},
           left_leg: 112,
           left_lower_leg: -128,
           right_leg: 104,
           right_lower_leg: -122,
           torso: 58,
           head: 42,
           left_arm: {60, 0},
           left_lower_arm: 85,
           right_arm: {52, 0},
           right_lower_arm: 90
         }},
        {0.65,
         %{
           root: {0, -290},
           left_leg: 112,
           left_lower_leg: -128,
           right_leg: 100,
           right_lower_leg: -122,
           torso: 52,
           head: 30
         }},
        {1.0,
         %{
           root: {0, -360},
           left_leg: 72,
           left_lower_leg: -86,
           left_foot: 6,
           right_leg: -8,
           right_lower_leg: -52,
           right_foot: 34,
           torso: 12,
           head: -6,
           left_arm: {-40, 14},
           left_lower_arm: 60,
           right_arm: {40, 14},
           right_lower_arm: 80
         }}
      ]
    }
  end

  defpose RollingLandingRight do
    %{
      length: 0.4,
      blend: 0.05,
      look: :none,
      frames: [
        {0.0,
         %{
           root: {0, 24},
           left_leg: 62,
           left_lower_leg: -88,
           right_leg: 44,
           right_lower_leg: -92,
           torso: 34,
           head: 20,
           left_arm: {105, 10},
           left_lower_arm: 25,
           right_arm: {90, 10},
           right_lower_arm: 45
         }},
        {0.25,
         %{
           root: {0, 125},
           left_leg: 112,
           left_lower_leg: -128,
           right_leg: 104,
           right_lower_leg: -122,
           torso: 58,
           head: 42,
           left_arm: {60, 0},
           left_lower_arm: 85,
           right_arm: {52, 0},
           right_lower_arm: 90
         }},
        {0.65,
         %{
           root: {0, 290},
           left_leg: 112,
           left_lower_leg: -128,
           right_leg: 100,
           right_lower_leg: -122,
           torso: 52,
           head: 30
         }},
        {1.0,
         %{
           root: {0, 360},
           left_leg: 72,
           left_lower_leg: -86,
           left_foot: 6,
           right_leg: -8,
           right_lower_leg: -52,
           right_foot: 34,
           torso: 12,
           head: -6,
           left_arm: {-40, 14},
           left_lower_arm: 60,
           right_arm: {40, 14},
           right_lower_arm: 80
         }}
      ]
    }
  end
end
