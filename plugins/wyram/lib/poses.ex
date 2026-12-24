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
end
