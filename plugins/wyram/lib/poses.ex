defmodule Wyram.Poses do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :pose

  # Each foot kicks once in 0.2 seconds: the sole lands high on the wall, pushes down, and swings back
  # up behind the other one. The palms go up the wall in turn. The body leans back a little, so
  # that the short legs reach the wall. The angles fit a body that touches it with its chest.
  defpose Scramble do
    %{
      loop: :seconds,
      length: 0.2,
      touching: :nothing,
      blend: 0.06,
      frames: [
        {0.0,
         %{
           root: {-8, -3},
           left_leg: {87, 4},
           left_lower_leg: -112,
           left_foot: 62,
           left_arm: {52, 4},
           left_lower_arm: 110,
           right_arm: {137, 4},
           right_lower_arm: 0
         }},
        {0.15,
         %{
           left_leg: {57, 4},
           left_lower_leg: -78,
           left_foot: 46,
           right_leg: {52, 4},
           right_lower_leg: -130,
           right_foot: 50
         }},
        {0.25,
         %{
           left_arm: {80, 4},
           left_lower_arm: 95,
           right_arm: {88, 4},
           right_lower_arm: 76
         }},
        {0.35, %{left_leg: {27, 4}, left_lower_leg: -27, left_foot: 22}},
        {0.5,
         %{
           root: {-8, 3},
           right_leg: {87, 4},
           right_lower_leg: -112,
           right_foot: 62,
           left_arm: {137, 4},
           left_lower_arm: 0,
           right_arm: {52, 4},
           right_lower_arm: 110
         }},
        {0.65,
         %{
           right_leg: {57, 4},
           right_lower_leg: -78,
           right_foot: 46,
           left_leg: {52, 4},
           left_lower_leg: -130,
           left_foot: 50
         }},
        {0.75,
         %{
           right_arm: {80, 4},
           right_lower_arm: 95,
           left_arm: {88, 4},
           left_lower_arm: 76
         }},
        {0.85, %{right_leg: {27, 4}, right_lower_leg: -27, right_foot: 22}}
      ]
    }
  end

  # A dwarf hangs with the edge 1.07 blocks above its feet. The angles of the arms put both hands on
  # that edge and fit only this body. docs/testing.md says how to look at them at real blocks.

  defpose Hang do
    %{
      touching: :nothing,
      frames: [
        {0.0,
         %{
           root: -4,
           left_arm: {82, 2},
           left_lower_arm: 89,
           right_arm: {82, 2},
           right_lower_arm: 89,
           left_leg: {62, 6},
           left_lower_leg: -70,
           right_leg: {15, 5},
           right_lower_leg: -30
         }}
      ]
    }
  end

  # A hand stays at its place on the edge for 0.36 blocks, and goes ahead in the rest of the loop. The
  # other one does the same half a loop later, so one of them always holds on.
  defpose HangSide do
    %{
      loop: :blocks_right,
      length: 0.6,
      touching: :nothing,
      frames: [
        {0.0,
         %{
           root: -4,
           left_leg: {48, 14},
           left_lower_leg: -60,
           right_leg: {28, 0},
           right_lower_leg: -40,
           left_arm: {82, 27},
           left_lower_arm: 83,
           right_arm: {83, 36},
           right_lower_arm: 73
         }},
        {0.1,
         %{left_arm: {83, 36}, left_lower_arm: 73, right_arm: {82, 27}, right_lower_arm: 83}},
        {0.15, %{left_arm: {102, 29}, left_lower_arm: 54}},
        {0.2, %{right_arm: {82, 15}, right_lower_arm: 88}},
        {0.3, %{left_arm: {97, 2}, left_lower_arm: 73, right_arm: {82, 2}, right_lower_arm: 89}},
        {0.4, %{right_arm: {82, -12}, right_lower_arm: 88}},
        {0.45, %{left_arm: {101, -27}, left_lower_arm: 58}},
        {0.5,
         %{
           left_leg: {48, 0},
           right_leg: {28, 14},
           left_arm: {83, -34},
           left_lower_arm: 73,
           right_arm: {82, -25},
           right_lower_arm: 84
         }},
        {0.6,
         %{left_arm: {82, -25}, left_lower_arm: 84, right_arm: {83, -34}, right_lower_arm: 73}},
        {0.65, %{right_arm: {101, -27}, right_lower_arm: 58}},
        {0.7, %{left_arm: {82, -12}, left_lower_arm: 88}},
        {0.8, %{left_arm: {82, 2}, left_lower_arm: 89, right_arm: {97, 2}, right_lower_arm: 73}},
        {0.9, %{left_arm: {82, 15}, left_lower_arm: 88}},
        {0.95, %{right_arm: {102, 29}, right_lower_arm: 54}}
      ]
    }
  end

  # The part is the height: at 0 the edge is 1.44 blocks above the feet, at 1 it is level with them.
  # The hands pull until the chest is over the edge, and then push. Bent arms turn a little, or two
  # sides of their boxes would lie in the same plane.
  defpose PullUp do
    %{
      touching: :nothing,
      blend: 0.08,
      frames: [
        {0.0,
         %{
           root: 8,
           hips: 0,
           torso: 0,
           head: 0,
           left_arm: {158, 6},
           left_lower_arm: 21,
           right_arm: {158, 6},
           right_lower_arm: 21,
           left_leg: {12, 6},
           left_lower_leg: -30,
           right_leg: {-8, 5},
           right_lower_leg: -15
         }},
        {0.134,
         %{
           root: 2,
           hips: 0,
           torso: 0,
           head: 0,
           left_arm: {135, 6},
           left_lower_arm: 28,
           right_arm: {135, 6},
           right_lower_arm: 28,
           left_leg: {40, 6},
           left_lower_leg: -55,
           right_leg: {5, 5},
           right_lower_leg: -25
         }},
        {0.26,
         %{
           root: -4,
           hips: 0,
           torso: 0,
           head: 0,
           left_arm: {82, 2},
           left_lower_arm: 89,
           right_arm: {82, 2},
           right_lower_arm: 89,
           left_leg: {62, 6},
           left_lower_leg: -70,
           right_leg: {15, 5},
           right_lower_leg: -30
         }},
        {0.342,
         %{
           root: -4,
           hips: 2,
           torso: 2,
           head: -3,
           left_arm: {62, 6},
           left_lower_arm: {110, 4},
           right_arm: {62, 6},
           right_lower_arm: {110, 4},
           left_leg: {42, 6},
           left_lower_leg: -55,
           right_leg: {47, 5},
           right_lower_leg: -65
         }},
        {0.425,
         %{
           root: -2,
           hips: 8,
           torso: 12,
           head: -13,
           left_arm: {48, 6},
           left_lower_arm: {148, 4},
           right_arm: {48, 6},
           right_lower_arm: {148, 4},
           left_leg: {26, 6},
           left_lower_leg: -40,
           right_leg: {73, 5},
           right_lower_leg: -90
         }},
        {0.501,
         %{
           root: 0,
           hips: 13,
           torso: 19,
           head: -21,
           left_arm: {24, 6},
           left_lower_arm: {153, 4},
           right_arm: {24, 6},
           right_lower_arm: {153, 4},
           left_leg: {18, 6},
           left_lower_leg: -30,
           right_leg: {93, 5},
           right_lower_leg: -110
         }},
        {0.626,
         %{
           hips: 19,
           torso: 29,
           head: -31,
           left_arm: {28, 6},
           left_lower_arm: {155, 4},
           right_arm: {28, 6},
           right_lower_arm: {155, 4},
           left_leg: {14, 6},
           left_lower_leg: -20,
           right_leg: {114, 5},
           right_lower_leg: -120
         }},
        {0.751,
         %{
           hips: 24,
           torso: 36,
           head: -39,
           left_arm: {32, 6},
           left_lower_arm: {125, 4},
           right_arm: {32, 6},
           right_lower_arm: {125, 4},
           left_leg: {16, 6},
           left_lower_leg: -20,
           right_leg: {134, 5},
           right_lower_leg: -115
         }},
        {0.861,
         %{
           hips: 27,
           torso: 41,
           head: -44,
           left_arm: {31, 6},
           left_lower_arm: 88,
           right_arm: {31, 6},
           right_lower_arm: 88,
           left_leg: {19, 6},
           left_lower_leg: -30,
           right_leg: {142, 5},
           right_lower_leg: -95
         }},
        {1.0,
         %{
           root: 0,
           hips: 28,
           torso: 44,
           head: -47,
           left_arm: {70, 6},
           left_lower_arm: 24,
           right_arm: {70, 6},
           right_lower_arm: 24,
           left_leg: {18, 6},
           left_lower_leg: -45,
           right_leg: {123, 5},
           right_lower_leg: -70
         }}
      ]
    }
  end

  # The right foot is on top first, and the left one steps past it.
  defpose GoOver do
    %{
      touching: :nothing,
      blend: 0.08,
      frames: [
        {0.0,
         %{
           hips: 28,
           torso: 44,
           head: -47,
           left_arm: {70, 6},
           left_lower_arm: 24,
           right_arm: {70, 6},
           right_lower_arm: 24,
           left_leg: {18, 6},
           left_lower_leg: -45,
           right_leg: {123, 5},
           right_lower_leg: -70
         }},
        {0.3,
         %{
           hips: 24,
           torso: 36,
           head: -39,
           left_arm: {30, 8},
           left_lower_arm: 20,
           right_arm: {30, 8},
           right_lower_arm: 20,
           left_leg: {19, 6},
           left_lower_leg: -75,
           right_leg: {94, 5},
           right_lower_leg: -70
         }},
        {0.6,
         %{
           hips: 15,
           torso: 23,
           head: -25,
           left_arm: {-5, 8},
           left_lower_arm: 25,
           right_arm: {10, 8},
           right_lower_arm: 30,
           left_leg: {55, 6},
           left_lower_leg: -110,
           right_leg: {50, 5},
           right_lower_leg: -45,
           right_foot: 0
         }},
        {1.0,
         %{
           hips: 5,
           torso: 7,
           head: -8,
           left_arm: {-25, 6},
           left_lower_arm: 35,
           right_arm: {25, 6},
           right_lower_arm: 45,
           left_leg: {55, 6},
           left_lower_leg: -55,
           right_leg: {0, 5},
           right_lower_leg: -15,
           right_foot: 15
         }}
      ]
    }
  end
end
