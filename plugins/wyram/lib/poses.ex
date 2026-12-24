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

  # The right arm throws the hook ahead, whatever the rest of the body does.
  defpose Shoot do
    %{
      length: 0.35,
      blend: 0.06,
      others: :move,
      frames: [
        {0.0, %{right_arm: {120, 14}, right_lower_arm: 55}},
        {0.3, %{right_arm: {92, 4}, right_lower_arm: 2}},
        {0.6, %{right_arm: {88, 4}, right_lower_arm: 4}},
        {1.0, %{right_arm: {55, 6}, right_lower_arm: 30}}
      ]
    }
  end

  # On a rope, with both hands above the head, the right one higher. The part says where the hook is.
  # At 1 it is ahead, so the body leans to it and the legs trail. At 0 the creature is past it, leans
  # back and kicks its legs ahead.
  defpose Swing do
    %{
      touching: :nothing,
      blend: 0.12,
      frames: [
        {0.0,
         %{
           root: -48,
           torso: -6,
           head: 24,
           left_arm: {196, 4},
           left_lower_arm: 14,
           right_arm: {202, 4},
           right_lower_arm: 2,
           left_leg: {62, 5},
           left_lower_leg: -18,
           right_leg: {48, 5},
           right_lower_leg: -34
         }},
        {0.5,
         %{
           root: 0,
           torso: 0,
           head: 6,
           left_arm: {166, 4},
           left_lower_arm: 22,
           right_arm: {176, 4},
           right_lower_arm: 4,
           left_leg: {34, 5},
           left_lower_leg: -52,
           right_leg: {8, 5},
           right_lower_leg: -34
         }},
        {1.0,
         %{
           root: 46,
           torso: 6,
           head: -26,
           left_arm: {136, 4},
           left_lower_arm: 22,
           right_arm: {146, 4},
           right_lower_arm: 4,
           left_leg: {-14, 5},
           left_lower_leg: -30,
           right_leg: {-30, 5},
           right_lower_leg: -46
         }}
      ]
    }
  end

  # Pulled by the rope: the right arm is stretched to the hook and the body follows it in one line, with
  # the legs together. The left hand works the reel at the belt. The part says where the hook is, as for
  # a swing.
  defpose Reel do
    %{
      touching: :nothing,
      blend: 0.1,
      frames: [
        {0.0,
         %{
           root: -56,
           torso: -4,
           head: 26,
           left_arm: {8, 14},
           left_lower_arm: 96,
           right_arm: {206, 4},
           right_lower_arm: 2,
           left_leg: {30, 3},
           left_lower_leg: -26,
           right_leg: {18, 3},
           right_lower_leg: -34
         }},
        {0.5,
         %{
           root: 2,
           torso: 0,
           head: 14,
           left_arm: {12, 14},
           left_lower_arm: 98,
           right_arm: {178, 4},
           right_lower_arm: 2,
           left_leg: {10, 3},
           left_lower_leg: -26,
           right_leg: {0, 3},
           right_lower_leg: -14
         }},
        {1.0,
         %{
           root: 66,
           torso: 4,
           head: -44,
           left_arm: {16, 14},
           left_lower_arm: 98,
           right_arm: {160, 4},
           right_lower_arm: 2,
           left_leg: {-6, 3},
           left_lower_leg: -12,
           right_leg: {-16, 3},
           right_lower_leg: -26
         }}
      ]
    }
  end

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
  # Bend at the hips so the belt follows the shirt. Counter that bend in each thigh.
  defpose HeavyLanding do
    %{
      length: 0.5,
      blend: 0.06,
      touching: :feet,
      frames: [
        {0.0,
         %{
           left_leg: 52,
           left_lower_leg: -60,
           left_foot: 20,
           right_leg: 32,
           right_lower_leg: -60,
           right_foot: 40,
           hips: 12,
           head: -8,
           left_arm: {30, 75},
           left_lower_arm: 40,
           right_arm: {30, 75},
           right_lower_arm: 40
         }},
        {0.2,
         %{
           left_leg: 130,
           left_lower_leg: -112,
           left_foot: 24,
           right_leg: 76,
           right_lower_leg: -118,
           right_foot: 62,
           hips: {42, 0, -16},
           head: {-26, 0, 12},
           left_arm: {-50, 55},
           left_lower_arm: 15,
           right_arm: {38, 8},
           right_lower_arm: 6
         }},
        {0.45,
         %{
           left_leg: 124,
           left_lower_leg: -106,
           left_foot: 22,
           right_leg: 74,
           right_lower_leg: -112,
           right_foot: 58,
           hips: {40, 0, -14},
           left_arm: {-45, 45},
           right_arm: {38, 8}
         }},
        {1.0,
         %{
           left_leg: 16,
           left_lower_leg: -18,
           left_foot: 6,
           right_leg: 8,
           right_lower_leg: -14,
           right_foot: 10,
           hips: {4, 0, -2},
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
