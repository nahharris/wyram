defmodule Wyram.Poses.TwinAxe do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :pose
  import Wyram.Poses.Sides

  # Attacks with a two-handed axe that has a blade on both sides. The right hand leads, and they are mirrored for the left
  # one. The other arm is on none of them, because it follows the haft by itself. On the rope that hand holds the rope.
  # In a spin the root turns the whole body, and the view stays where it was. In a slide the hips already lean 35 degrees
  # back.

  # From above the right shoulder across and down, with both blades in one line.
  defsides TwinChop, TwinChopLeft do
    %{
      length: 0.8,
      blend: 0.06,
      own_view: %{parts: [:right_arm, :left_arm], raise: 8},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-2, 0, 44},
           head: {2, 0, -42},
           right_arm: {80, -15, -45},
           right_lower_arm: 63,
           right_hand: {-14, 30, 43}
         }},
        {0.075,
         %{
           torso: {8, 0, 14},
           head: {-6, 0, -13},
           right_arm: {66, -20, -46},
           right_lower_arm: 41,
           right_hand: {-12, 40, 66}
         }},
        {0.15,
         %{
           torso: {16, 0, -10},
           head: {-12, 0, 10},
           right_arm: {68, -34, -42},
           right_lower_arm: 5,
           right_hand: {1, 33, 81}
         }},
        {0.215,
         %{
           torso: {23, 0, -29},
           head: {-17, 0, 28},
           right_arm: {58, -37, -45},
           right_lower_arm: 5,
           right_hand: {-6, 18, 81}
         }},
        {0.28,
         %{
           torso: {26, 0, -40},
           head: {-20, 0, 38},
           right_arm: {52, -39, -47},
           right_lower_arm: 5,
           right_hand: {-15, 8, 79}
         }},
        {0.42,
         %{
           torso: {26, 0, -41},
           head: {-20, 0, 39},
           right_arm: {52, -39, -48},
           right_lower_arm: 5,
           right_hand: {-17, 5, 78}
         }},
        {0.56,
         %{
           torso: {18, 0, -30},
           head: {-14, 0, 28},
           right_arm: {58, -40, -45},
           right_lower_arm: 5,
           right_hand: {1, 10, 66}
         }},
        {0.7,
         %{
           torso: {8, 0, -14},
           head: {-6, 0, 13},
           right_arm: {66, -38, -42},
           right_lower_arm: 5,
           right_hand: {15, 25, 51}
         }},
        {0.85,
         %{
           torso: {3, 0, -5},
           head: {-2, 0, 5},
           right_arm: {59, -26, -47},
           right_lower_arm: 27,
           right_hand: {-5, 48, 42}
         }},
        {1.0,
         %{
           torso: {0, 0},
           head: {0, 0},
           right_arm: {48, -10, -50},
           right_lower_arm: 58,
           right_hand: {-82, 75, 76}
         }}
      ]
    }
  end

  # The other blade comes back from the left.
  defsides TwinChopBack, TwinChopBackLeft do
    %{
      length: 0.8,
      blend: 0.06,
      own_view: %{parts: [:right_arm, :left_arm], raise: 8},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {6, 0, -46},
           head: {-4, 0, 44},
           right_arm: {68, -43, -39},
           right_lower_arm: 5,
           right_hand: {21, 31, -45}
         }},
        {0.053,
         %{
           torso: {10, 0, -24},
           head: {-8, 0, 23},
           right_arm: {68, -39, -41},
           right_lower_arm: 5,
           right_hand: {14, 41, -47}
         }},
        {0.107,
         %{
           torso: {13, 0, -5},
           head: {-10, 0, 5},
           right_arm: {67, -34, -43},
           right_lower_arm: 5,
           right_hand: {1, 53, -37}
         }},
        {0.16,
         %{
           torso: {16, 0, 10},
           head: {-12, 0, -10},
           right_arm: {65, -30, -44},
           right_lower_arm: 5,
           right_hand: {-28, 60, -9}
         }},
        {0.21,
         %{
           torso: {18, 0, 22},
           head: {-13, 0, -21},
           right_arm: {50, -16, -50},
           right_lower_arm: 33,
           right_hand: {-77, 53, 29}
         }},
        {0.26,
         %{
           torso: {19, 0, 33},
           head: {-15, 0, -31},
           right_arm: {38, -7, -53},
           right_lower_arm: 51,
           right_hand: {-102, 36, 50}
         }},
        {0.31,
         %{
           torso: {20, 0, 38},
           head: {-15, 0, -36},
           right_arm: {33, -3, -54},
           right_lower_arm: 57,
           right_hand: {-108, 25, 57}
         }},
        {0.43,
         %{
           torso: {20, 0, 39},
           head: {-15, 0, -37},
           right_arm: {33, -3, -54},
           right_lower_arm: 57,
           right_hand: {-108, 21, 58}
         }},
        {0.575,
         %{
           torso: {14, 0, 29},
           head: {-11, 0, -27},
           right_arm: {37, -3, -53},
           right_lower_arm: 65,
           right_hand: {-129, 43, 78}
         }},
        {0.72,
         %{
           torso: {6, 0, 14},
           head: {-4, 0, -13},
           right_arm: {44, -6, -51},
           right_lower_arm: 66,
           right_hand: {-148, 69, 107}
         }},
        {0.86,
         %{
           torso: {2, 0, 6},
           head: {-2, 0, -6},
           right_arm: {46, -8, -51},
           right_lower_arm: 63,
           right_hand: {-122, 75, 97}
         }},
        {1.0,
         %{
           torso: {0, 0},
           head: {0, 0},
           right_arm: {48, -10, -50},
           right_lower_arm: 58,
           right_hand: {-82, 75, 76}
         }}
      ]
    }
  end

  # The body winds up, with the axe far behind it.
  defsides SpinCharge, SpinChargeLeft do
    %{
      length: 0.3,
      blend: 0.08,
      own_view: %{parts: [:right_arm, :left_arm], raise: 14},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {2, 0, 16},
           head: {-2, 0, -15},
           right_arm: {48, -11, -51},
           right_lower_arm: 55,
           right_hand: {-43, 58, 98}
         }},
        {0.5,
         %{
           torso: {3, 0, 30},
           head: {-2, 0, -28},
           right_arm: {45, -7, -51},
           right_lower_arm: 63,
           right_hand: {-62, 60, 131}
         }},
        {1.0,
         %{
           torso: {4, 0, 44},
           head: {-3, 0, -42},
           right_arm: {43, -3, -51},
           right_lower_arm: 70,
           right_hand: {-87, 61, 169}
         }}
      ]
    }
  end

  # Once around on the feet, with the axe level and far out.
  defsides TwinSpin, TwinSpinLeft do
    %{
      length: 0.82,
      blend: 0.05,
      own_view: %{parts: [:right_arm, :left_arm], raise: 10},
      others: :move,
      look: :none,
      frames: [
        {0.0,
         %{
           torso: {4, 0, 44},
           head: {-3, 0, -42},
           right_arm: {43, -3, -51},
           right_lower_arm: 70,
           right_hand: {-87, 61, 169},
           root: 0,
           right_leg: {-8, 6},
           left_leg: {10, 6},
           left_lower_leg: -12
         }},
        {0.033,
         %{
           torso: {6, 0, 29},
           head: {-4, 0, -28},
           right_arm: {52, -15, -49},
           right_lower_arm: 48,
           right_hand: {-41, 53, 138}
         }},
        {0.067,
         %{
           torso: {7, 0, 15},
           head: {-5, 0, -15},
           right_arm: {68, -31, -43},
           right_lower_arm: 11,
           right_hand: {-5, 40, 122}
         }},
        {0.1,
         %{
           torso: {8, 0, 8},
           head: {-6, 0, -8},
           right_arm: {72, -35, -41},
           right_lower_arm: 5,
           right_hand: {5, 32, 117},
           root: {0, 0, -60},
           right_leg: {10, 12},
           right_lower_leg: -16,
           left_leg: {-6, 10},
           left_lower_leg: -14
         }},
        {0.36,
         %{
           root: {0, 0, -218},
           right_leg: {-8, 12},
           right_lower_leg: -20,
           left_leg: {12, 12},
           left_lower_leg: -24
         }},
        {0.62,
         %{
           torso: {8, 0, -10},
           head: {-6, 0, 10},
           right_arm: {71, -38, -40},
           right_lower_arm: 5,
           right_hand: {11, 17, 110},
           root: {0, 0, -360},
           right_leg: {8, 9},
           right_lower_leg: -12,
           left_leg: {-10, 8},
           left_lower_leg: -10
         }},
        {0.71,
         %{
           torso: {7, 0, -13},
           head: {-6, 0, 12},
           right_arm: {69, -39, -40},
           right_lower_arm: 5,
           right_hand: {14, 14, 87}
         }},
        {0.8,
         %{
           torso: {6, 0, -14},
           head: {-4, 0, 13},
           right_arm: {67, -39, -41},
           right_lower_arm: 5,
           right_hand: {16, 19, 56},
           root: {0, 0, -360},
           right_leg: 0,
           right_lower_leg: 0,
           left_leg: 0,
           left_lower_leg: 0
         }},
        {0.9,
         %{
           torso: {4, 0, -10},
           head: {-3, 0, 9},
           right_arm: {61, -31, -45},
           right_lower_arm: 19,
           right_hand: {1, 42, 40}
         }},
        {1.0,
         %{
           torso: {0, 0},
           head: {0, 0},
           right_arm: {48, -10, -50},
           right_lower_arm: 58,
           right_hand: {-82, 75, 76},
           root: {0, 0, -360}
         }}
      ]
    }
  end

  # Level from the side while the legs run past.
  defsides TwinPassingChop, TwinPassingChopLeft do
    %{
      length: 0.78,
      blend: 0.06,
      own_view: %{parts: [:right_arm, :left_arm], raise: 10},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {12, 0, 50},
           head: {-9, 0, -48},
           right_arm: {47, -5, -50},
           right_lower_arm: 67,
           right_hand: {117, 113, -32}
         }},
        {0.053,
         %{
           torso: {17, 0, 19},
           head: {-13, 0, -18},
           right_arm: {54, -15, -49},
           right_lower_arm: 47,
           right_hand: {152, 116, -50}
         }},
        {0.107,
         %{
           torso: {21, 0, -6},
           head: {-15, 0, 6},
           right_arm: {65, -28, -45},
           right_lower_arm: 17,
           right_hand: {185, 126, -70}
         }},
        {0.16,
         %{
           torso: {22, 0, -24},
           head: {-16, 0, 23},
           right_arm: {70, -36, -41},
           right_lower_arm: 5,
           right_hand: {196, 143, -81}
         }},
        {0.213,
         %{
           torso: {21, 0, -36},
           head: {-16, 0, 34},
           right_arm: {67, -40, -40},
           right_lower_arm: 5,
           right_hand: {195, 164, -88}
         }},
        {0.267,
         %{
           torso: {21, 0, -46},
           head: {-15, 0, 43},
           right_arm: {64, -45, -40},
           right_lower_arm: 5,
           right_hand: {192, 185, -91}
         }},
        {0.32,
         %{
           torso: {20, 0, -50},
           head: {-15, 0, 48},
           right_arm: {62, -47, -40},
           right_lower_arm: 5,
           right_hand: {192, 197, -92}
         }},
        {0.44,
         %{
           torso: {20, 0, -51},
           head: {-15, 0, 48},
           right_arm: {62, -48, -40},
           right_lower_arm: 5,
           right_hand: {193, 204, -93}
         }},
        {0.58,
         %{
           torso: {15, 0, -36},
           head: {-11, 0, 34},
           right_arm: {64, -45, -40},
           right_lower_arm: 5,
           right_hand: {205, 190, -110}
         }},
        {0.72,
         %{
           torso: {8, 0, -16},
           head: {-6, 0, 15},
           right_arm: {67, -39, -41},
           right_lower_arm: 5,
           right_hand: {207, 158, -134}
         }},
        {0.86,
         %{
           torso: {4, 0, -6},
           head: {-3, 0, 6},
           right_arm: {58, -25, -47},
           right_lower_arm: 28,
           right_hand: {179, 129, -142}
         }},
        {1.0,
         %{
           torso: {0, 0},
           head: {0, 0},
           right_arm: {48, -10, -50},
           right_lower_arm: 58,
           right_hand: {98, 105, -104}
         }}
      ]
    }
  end

  # The same out of a leap, with the legs pulled up.
  defsides LeapSpin, LeapSpinLeft do
    %{
      length: 0.82,
      blend: 0.05,
      own_view: %{parts: [:right_arm, :left_arm], raise: 10},
      others: :move,
      look: :none,
      frames: [
        {0.0,
         %{
           torso: {4, 0, 44},
           head: {-3, 0, -42},
           right_arm: {43, -3, -51},
           right_lower_arm: 70,
           right_hand: {-87, 61, 169},
           root: 0
         }},
        {0.033,
         %{
           torso: {9, 0, 29},
           head: {-7, 0, -28},
           right_arm: {53, -15, -49},
           right_lower_arm: 49,
           right_hand: {-39, 55, 139}
         }},
        {0.067,
         %{
           torso: {14, 0, 15},
           head: {-10, 0, -15},
           right_arm: {67, -30, -44},
           right_lower_arm: 17,
           right_hand: {-1, 43, 119}
         }},
        {0.1,
         %{
           torso: {16, 0, 8},
           head: {-12, 0, -8},
           right_arm: {73, -35, -40},
           right_lower_arm: 5,
           right_hand: {12, 35, 111},
           root: {0, 0, -60},
           right_leg: {46, 8},
           right_lower_leg: -84,
           left_leg: {20, 8},
           left_lower_leg: -92
         }},
        {0.62,
         %{
           torso: {16, 0, -10},
           head: {-12, 0, 10},
           right_arm: {72, -38, -40},
           right_lower_arm: 5,
           right_hand: {17, 19, 103},
           root: {0, 0, -360},
           right_leg: {20, 6},
           right_lower_leg: -40,
           left_leg: {-8, 6},
           left_lower_leg: -30
         }},
        {0.71,
         %{
           torso: {14, 0, -13},
           head: {-10, 0, 12},
           right_arm: {69, -39, -40},
           right_lower_arm: 5,
           right_hand: {18, 15, 81}
         }},
        {0.8,
         %{
           torso: {10, 0, -14},
           head: {-8, 0, 13},
           right_arm: {67, -39, -41},
           right_lower_arm: 5,
           right_hand: {18, 20, 52},
           root: {0, 0, -360}
         }},
        {0.9,
         %{
           torso: {5, 0, -10},
           head: {-4, 0, 9},
           right_arm: {61, -30, -46},
           right_lower_arm: 20,
           right_hand: {3, 43, 38}
         }},
        {1.0,
         %{
           torso: {0, 0},
           head: {0, 0},
           right_arm: {48, -10, -50},
           right_lower_arm: 58,
           right_hand: {-82, 75, 76},
           root: {0, 0, -360}
         }}
      ]
    }
  end

  # Down ahead from above the shoulder.
  defsides FallingTwinChop, FallingTwinChopLeft do
    %{
      length: 0.76,
      blend: 0.05,
      own_view: %{parts: [:right_arm, :left_arm], raise: 14},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-6, 0, 14},
           head: {4, 0, -13},
           right_arm: {103, -16, -46},
           right_lower_arm: 53,
           right_hand: {4, 43, 44}
         }},
        {0.04,
         %{
           torso: {6, 0, 6},
           head: {-4, 0, -5},
           right_arm: {83, -23, -42},
           right_lower_arm: 46,
           right_hand: {-6, 30, 25}
         }},
        {0.08,
         %{
           torso: {16, 0, -2},
           head: {-12, 0, 2},
           right_arm: {71, -27, -43},
           right_lower_arm: 30,
           right_hand: {-22, 34, 31}
         }},
        {0.12,
         %{
           torso: {24, 0, -8},
           head: {-18, 0, 7},
           right_arm: {69, -33, -42},
           right_lower_arm: 5,
           right_hand: {-30, 32, 49}
         }},
        {0.16,
         %{
           torso: {28, 0, -10},
           head: {-21, 0, 10},
           right_arm: {64, -33, -44},
           right_lower_arm: 5,
           right_hand: {-38, 27, 57}
         }},
        {0.4,
         %{
           torso: {32, 0, -10},
           head: {-24, 0, 10},
           right_arm: {60, -32, -46},
           right_lower_arm: 5,
           right_hand: {-41, 21, 60}
         }},
        {0.565,
         %{
           torso: {24, 0, -5},
           head: {-18, 0, 5},
           right_arm: {63, -32, -45},
           right_lower_arm: 5,
           right_hand: {-26, 37, 52}
         }},
        {0.73,
         %{
           torso: {12, 0},
           head: {-9, 0},
           right_arm: {59, -27, -47},
           right_lower_arm: 22,
           right_hand: {-15, 56, 37}
         }},
        {1.0,
         %{
           torso: {0, 0},
           head: {0, 0},
           right_arm: {48, -10, -50},
           right_lower_arm: 58,
           right_hand: {-82, 75, 76}
         }}
      ]
    }
  end

  # Far back over the head.
  defsides TwinDropCharge, TwinDropChargeLeft do
    %{
      length: 0.25,
      blend: 0.08,
      own_view: %{parts: [:right_arm, :left_arm], raise: -22},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {0, 0, 10},
           head: {0, 0, -10},
           right_arm: {85, -19, -43},
           right_lower_arm: 56,
           right_hand: {8, 38, 19}
         }},
        {0.5,
         %{
           torso: {-8, 0, 9},
           head: {6, 0, -9},
           right_arm: {102, -18, -44},
           right_lower_arm: 52,
           right_hand: {4, 44, 34}
         }},
        {1.0,
         %{
           torso: {-16, 0, 8},
           head: {12, 0, -8},
           right_arm: {122, -16, -51},
           right_lower_arm: 41,
           right_hand: {-9, 55, 63}
         }}
      ]
    }
  end

  # Down on whoever is below. The end holds until the ground.
  defsides TwinDrop, TwinDropLeft do
    %{
      length: 0.35,
      blend: 0.05,
      own_view: %{parts: [:right_arm, :left_arm], raise: 34},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-16, 0, 8},
           head: {12, 0, -8},
           right_arm: {122, -16, -51},
           right_lower_arm: 41,
           right_hand: {-9, 55, 63}
         }},
        {0.07,
         %{
           torso: {0, 0, 6},
           head: {0, 0, -5},
           right_arm: {91, -25, -41},
           right_lower_arm: 49,
           right_hand: {-5, 31, 28}
         }},
        {0.14,
         %{
           torso: {16, 0, 4},
           head: {-12, 0, -3},
           right_arm: {70, -28, -43},
           right_lower_arm: 40,
           right_hand: {-18, 29, 25}
         }},
        {0.21,
         %{
           torso: {29, 0, 2},
           head: {-22, 0, -2},
           right_arm: {66, -36, -42},
           right_lower_arm: 5,
           right_hand: {-22, 26, 39}
         }},
        {0.28,
         %{
           torso: {38, 0},
           head: {-29, 0},
           right_arm: {55, -33, -47},
           right_lower_arm: 5,
           right_hand: {-33, 18, 51}
         }},
        {0.35,
         %{
           torso: {42, 0},
           head: {-32, 0},
           right_arm: {51, -33, -49},
           right_lower_arm: 5,
           right_hand: {-37, 12, 56}
         }},
        {1.0,
         %{
           torso: {42, 0},
           head: {-32, 0},
           right_arm: {50, -33, -49},
           right_lower_arm: 5,
           right_hand: {-39, 10, 56}
         }}
      ]
    }
  end

  # Close to the ground at the shins.
  defsides LowTwinChop, LowTwinChopLeft do
    %{
      length: 0.78,
      blend: 0.06,
      own_view: %{parts: [:right_arm, :left_arm], raise: 8},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {28, 0, 42},
           head: {7, 0, -40},
           right_arm: {42, -7, -52},
           right_lower_arm: 54,
           right_hand: {115, 116, -30}
         }},
        {0.057,
         %{
           torso: {33, 0, 16},
           head: {2, 0, -15},
           right_arm: {51, -21, -50},
           right_lower_arm: 23,
           right_hand: {145, 128, -31}
         }},
        {0.113,
         %{
           torso: {37, 0, -6},
           head: {-2, 0, 5},
           right_arm: {58, -30, -47},
           right_lower_arm: 5,
           right_hand: {168, 139, -40}
         }},
        {0.17,
         %{
           torso: {38, 0, -20},
           head: {-3, 0, 19},
           right_arm: {57, -34, -46},
           right_lower_arm: 5,
           right_hand: {179, 152, -51}
         }},
        {0.245,
         %{
           torso: {38, 0, -32},
           head: {-3, 0, 30},
           right_arm: {55, -40, -46},
           right_lower_arm: 5,
           right_hand: {192, 177, -66}
         }},
        {0.32,
         %{
           torso: {38, 0, -38},
           head: {-3, 0, 36},
           right_arm: {53, -43, -46},
           right_lower_arm: 5,
           right_hand: {197, 195, -72}
         }},
        {0.44,
         %{
           torso: {38, 0, -39},
           head: {-3, 0, 37},
           right_arm: {53, -44, -46},
           right_lower_arm: 5,
           right_hand: {198, 199, -73}
         }},
        {0.58,
         %{
           torso: {29, 0, -28},
           head: {6, 0, 26},
           right_arm: {60, -43, -43},
           right_lower_arm: 5,
           right_hand: {209, 181, -91}
         }},
        {0.72,
         %{
           torso: {16, 0, -12},
           head: {19, 0, 11},
           right_arm: {66, -38, -42},
           right_lower_arm: 5,
           right_hand: {199, 153, -120}
         }},
        {0.86,
         %{
           torso: {7, 0, -4},
           head: {28, 0, 4},
           right_arm: {58, -27, -47},
           right_lower_arm: 21,
           right_hand: {156, 139, -124}
         }},
        {1.0,
         %{
           torso: {0, 0},
           head: {35, 0},
           right_arm: {48, -10, -50},
           right_lower_arm: 58,
           right_hand: {98, 105, -104}
         }}
      ]
    }
  end

  # Low and far behind.
  defsides TwinRiseSlideCharge, TwinRiseSlideChargeLeft do
    %{
      length: 0.25,
      blend: 0.08,
      own_view: %{parts: [:right_arm, :left_arm], raise: 14},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {26, 0, 18},
           head: {9, 0, -17},
           right_arm: {51, -23, -50},
           right_lower_arm: 22,
           right_hand: {-35, 40, 111}
         }},
        {0.5,
         %{
           torso: {30, 0, 25},
           head: {5, 0, -24},
           right_arm: {42, -11, -52},
           right_lower_arm: 45,
           right_hand: {-64, 58, 156}
         }},
        {1.0,
         %{
           torso: {34, 0, 32},
           head: {1, 0, -30},
           right_arm: {34, -1, -53},
           right_lower_arm: 64,
           right_hand: {-130, 62, 238}
         }}
      ]
    }
  end

  # Up from the ground, out of the slide.
  defsides SlidingTwinRise, SlidingTwinRiseLeft do
    %{
      length: 0.8,
      blend: 0.05,
      own_view: %{parts: [:right_arm, :left_arm], raise: -6},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {34, 0, 32},
           head: {1, 0, -30},
           right_arm: {34, -1, -53},
           right_lower_arm: 64,
           right_hand: {-130, 62, 238}
         }},
        {0.035,
         %{
           torso: {34, 0, 19},
           head: {1, 0, -18},
           right_arm: {45, -12, -51},
           right_lower_arm: 45,
           right_hand: {-54, 68, 179}
         }},
        {0.07,
         %{
           torso: {33, 0, 7},
           head: {2, 0, -7},
           right_arm: {58, -25, -47},
           right_lower_arm: 20,
           right_hand: {-5, 54, 150}
         }},
        {0.105,
         %{
           torso: {33, 0, -2},
           head: {2, 0, 2},
           right_arm: {67, -33, -43},
           right_lower_arm: 5,
           right_hand: {17, 41, 146}
         }},
        {0.14,
         %{
           torso: {32, 0, -10},
           head: {3, 0, 10},
           right_arm: {70, -35, -41},
           right_lower_arm: 5,
           right_hand: {24, 36, 147}
         }},
        {0.21,
         %{
           torso: {25, 0, -22},
           head: {10, 0, 21},
           right_arm: {75, -36, -39},
           right_lower_arm: 13,
           right_hand: {48, 37, 138}
         }},
        {0.28,
         %{
           torso: {18, 0, -28},
           head: {17, 0, 27},
           right_arm: {70, -31, -43},
           right_lower_arm: 36,
           right_hand: {63, 34, 127}
         }},
        {0.42,
         %{
           torso: {18, 0, -29},
           head: {17, 0, 28},
           right_arm: {70, -31, -43},
           right_lower_arm: 39,
           right_hand: {66, 30, 124}
         }},
        {0.536,
         %{
           torso: {17, 0, -28},
           head: {18, 0, 26},
           right_arm: {70, -31, -43},
           right_lower_arm: 38,
           right_hand: {61, 29, 118}
         }},
        {0.652,
         %{
           torso: {15, 0, -24},
           head: {20, 0, 23},
           right_arm: {71, -33, -42},
           right_lower_arm: 31,
           right_hand: {48, 27, 105}
         }},
        {0.768,
         %{
           torso: {11, 0, -18},
           head: {24, 0, 17},
           right_arm: {72, -34, -41},
           right_lower_arm: 20,
           right_hand: {26, 29, 87}
         }},
        {0.884,
         %{
           torso: {6, 0, -10},
           head: {29, 0, 10},
           right_arm: {62, -27, -46},
           right_lower_arm: 26,
           right_hand: {-18, 37, 72}
         }},
        {1.0,
         %{
           torso: {0, 0},
           head: {35, 0},
           right_arm: {48, -10, -50},
           right_lower_arm: 58,
           right_hand: {-82, 75, 76}
         }}
      ]
    }
  end

  # Short and straight down, while the knees still bend.
  defsides ShortTwinChop, ShortTwinChopLeft do
    %{
      length: 0.6,
      blend: 0.05,
      own_view: %{parts: [:right_arm, :left_arm], raise: 14},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {4, 0, 10},
           head: {-3, 0, -10},
           right_arm: {75, -19, -44},
           right_lower_arm: 54,
           right_hand: {6, 39, 14}
         }},
        {0.053,
         %{
           torso: {16, 0, 1},
           head: {-12, 0, -1},
           right_arm: {71, -26, -44},
           right_lower_arm: 31,
           right_hand: {-7, 42, 24}
         }},
        {0.107,
         %{
           torso: {26, 0, -7},
           head: {-19, 0, 7},
           right_arm: {71, -33, -42},
           right_lower_arm: 5,
           right_hand: {-17, 42, 41}
         }},
        {0.16,
         %{
           torso: {30, 0, -10},
           head: {-22, 0, 10},
           right_arm: {67, -32, -43},
           right_lower_arm: 5,
           right_hand: {-27, 38, 51}
         }},
        {0.36,
         %{
           torso: {32, 0, -10},
           head: {-24, 0, 10},
           right_arm: {65, -32, -44},
           right_lower_arm: 5,
           right_hand: {-31, 35, 53}
         }},
        {0.52,
         %{
           torso: {23, 0, -4},
           head: {-17, 0, 4},
           right_arm: {65, -32, -44},
           right_lower_arm: 5,
           right_hand: {-19, 42, 47}
         }},
        {0.68,
         %{
           torso: {10, 0, 2},
           head: {-8, 0, -2},
           right_arm: {53, -22, -49},
           right_lower_arm: 35,
           right_hand: {-21, 53, 37}
         }},
        {1.0,
         %{
           torso: {0, 0},
           head: {0, 0},
           right_arm: {48, -10, -50},
           right_lower_arm: 58,
           right_hand: {-82, 75, 76}
         }}
      ]
    }
  end

  # Low and far behind.
  defsides TwinRiseCharge, TwinRiseChargeLeft do
    %{
      length: 0.3,
      blend: 0.08,
      own_view: %{parts: [:right_arm, :left_arm], raise: 20},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {12, 0, 20},
           head: {-9, 0, -19},
           right_arm: {49, -19, -50},
           right_lower_arm: 33,
           right_hand: {-34, 56, 118}
         }},
        {0.5,
         %{
           torso: {16, 0, 29},
           head: {-12, 0, -28},
           right_arm: {42, -11, -52},
           right_lower_arm: 44,
           right_hand: {-62, 62, 178}
         }},
        {1.0,
         %{
           torso: {20, 0, 38},
           head: {-15, 0, -36},
           right_arm: {34, -5, -54},
           right_lower_arm: 52,
           right_hand: {-102, 54, 251}
         }}
      ]
    }
  end

  # Up from the ground, with the body rising behind it.
  defsides TwinRise, TwinRiseLeft do
    %{
      length: 0.84,
      blend: 0.05,
      own_view: %{parts: [:right_arm, :left_arm], raise: -4},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {20, 0, 38},
           head: {-15, 0, -36},
           right_arm: {34, -5, -54},
           right_lower_arm: 52,
           right_hand: {-102, 54, 251}
         }},
        {0.035,
         %{
           torso: {20, 0, 24},
           head: {-15, 0, -23},
           right_arm: {45, -15, -52},
           right_lower_arm: 36,
           right_hand: {-45, 69, 201}
         }},
        {0.07,
         %{
           torso: {19, 0, 11},
           head: {-14, 0, -11},
           right_arm: {60, -29, -46},
           right_lower_arm: 7,
           right_hand: {19, 59, 150}
         }},
        {0.105,
         %{
           torso: {18, 0, 1},
           head: {-13, 0, -1},
           right_arm: {65, -33, -44},
           right_lower_arm: 5,
           right_hand: {34, 44, 137}
         }},
        {0.14,
         %{
           torso: {16, 0, -8},
           head: {-12, 0, 8},
           right_arm: {68, -35, -42},
           right_lower_arm: 5,
           right_hand: {40, 35, 134}
         }},
        {0.21,
         %{
           torso: {5, 0, -22},
           head: {-3, 0, 21},
           right_arm: {73, -35, -40},
           right_lower_arm: 22,
           right_hand: {52, 28, 129}
         }},
        {0.28,
         %{
           torso: {-6, 0, -30},
           head: {4, 0, 28},
           right_arm: {75, -32, -41},
           right_lower_arm: 39,
           right_hand: {62, 24, 126}
         }},
        {0.42,
         %{
           torso: {-8, 0, -31},
           head: {6, 0, 29},
           right_arm: {78, -32, -40},
           right_lower_arm: 41,
           right_hand: {64, 22, 124}
         }},
        {0.536,
         %{
           torso: {-8, 0, -30},
           head: {6, 0, 28},
           right_arm: {77, -33, -40},
           right_lower_arm: 40,
           right_hand: {60, 19, 117}
         }},
        {0.652,
         %{
           torso: {-7, 0, -26},
           head: {5, 0, 24},
           right_arm: {76, -34, -40},
           right_lower_arm: 36,
           right_hand: {49, 15, 98}
         }},
        {0.768,
         %{
           torso: {-6, 0, -19},
           head: {4, 0, 18},
           right_arm: {74, -33, -41},
           right_lower_arm: 31,
           right_hand: {31, 21, 70}
         }},
        {0.884,
         %{
           torso: {-4, 0, -11},
           head: {3, 0, 10},
           right_arm: {64, -25, -46},
           right_lower_arm: 38,
           right_hand: {3, 44, 45}
         }},
        {1.0,
         %{
           torso: {0, 0},
           head: {0, 0},
           right_arm: {48, -10, -50},
           right_lower_arm: 58,
           right_hand: {-82, 75, 76}
         }}
      ]
    }
  end

  # Flat over the ground from the side.
  defsides FlatTwinChop, FlatTwinChopLeft do
    %{
      length: 0.72,
      blend: 0.06,
      own_view: %{parts: [:right_arm, :left_arm], raise: 8},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-22, 10, 26},
           head: {-57, 17, -22},
           right_arm: {94, -24, -41},
           right_lower_arm: 25,
           right_hand: {20, 56, 108}
         }},
        {0.09,
         %{
           torso: {-29, 4, 6},
           head: {-51, 2, -7},
           right_arm: {106, -26, -41},
           right_lower_arm: 5,
           right_hand: {22, 36, 108}
         }},
        {0.18,
         %{
           torso: {-32, 0, -8},
           head: {-48, -6, 5},
           right_arm: {107, -24, -42},
           right_lower_arm: 5,
           right_hand: {23, 15, 105}
         }},
        {0.25,
         %{
           torso: {-32, -3, -16},
           head: {-47, -10, 13},
           right_arm: {101, -22, -43},
           right_lower_arm: 16,
           right_hand: {22, -5, 101}
         }},
        {0.32,
         %{
           torso: {-32, -4, -20},
           head: {-47, -12, 16},
           right_arm: {90, -15, -45},
           right_lower_arm: 38,
           right_hand: {13, -18, 100}
         }},
        {0.46,
         %{
           torso: {-32, -4, -20},
           head: {-47, -12, 16},
           right_arm: {90, -15, -45},
           right_lower_arm: 39,
           right_hand: {13, -21, 100}
         }},
        {0.73,
         %{
           torso: {-23, -3, -14},
           head: {-56, -11, 10},
           right_arm: {101, -18, -44},
           right_lower_arm: 35,
           right_hand: {6, -11, 85}
         }},
        {1.0,
         %{
           torso: {0, 0},
           head: {-80, 0},
           right_arm: {142, -26, -57},
           right_lower_arm: 5,
           right_hand: {-11, 24, 91}
         }}
      ]
    }
  end

  # The axe goes far out to the side.
  defsides LongTwinChopCharge, LongTwinChopChargeLeft do
    %{
      length: 0.3,
      blend: 0.1,
      own_view: %{parts: [:right_arm, :left_arm], raise: 8},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-22, 0, 8},
           head: {-58, 7, -4},
           right_arm: {112, -29, -38},
           right_lower_arm: 5,
           right_hand: {7, 36, 90}
         }},
        {0.5,
         %{
           torso: {-17, 5, 19},
           head: {-62, 15, -13},
           right_arm: {97, -21, -42},
           right_lower_arm: 38,
           right_hand: {1, 50, 101}
         }},
        {1.0,
         %{
           torso: {-12, 10, 30},
           head: {-66, 24, -21},
           right_arm: {86, -17, -44},
           right_lower_arm: 58,
           right_hand: {3, 66, 111}
         }}
      ]
    }
  end

  # All the way across, with the whole body behind it.
  defsides LongTwinChop, LongTwinChopLeft do
    %{
      length: 0.76,
      blend: 0.05,
      own_view: %{parts: [:right_arm, :left_arm], raise: 8},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-12, 10, 30},
           head: {-66, 24, -21},
           right_arm: {86, -17, -44},
           right_lower_arm: 58,
           right_hand: {3, 66, 111}
         }},
        {0.08,
         %{
           torso: {-30, 6, 10},
           head: {-50, 4, -11},
           right_arm: {107, -27, -40},
           right_lower_arm: 5,
           right_hand: {19, 36, 109}
         }},
        {0.16,
         %{
           torso: {-38, 2, -6},
           head: {-42, -5, 3},
           right_arm: {105, -24, -41},
           right_lower_arm: 5,
           right_hand: {19, 11, 109}
         }},
        {0.245,
         %{
           torso: {-36, -3, -19},
           head: {-43, -11, 16},
           right_arm: {100, -22, -42},
           right_lower_arm: 15,
           right_hand: {22, -15, 104}
         }},
        {0.33,
         %{
           torso: {-34, -6, -26},
           head: {-44, -14, 23},
           right_arm: {82, -9, -46},
           right_lower_arm: 55,
           right_hand: {6, -32, 101}
         }},
        {0.47,
         %{
           torso: {-34, -6, -26},
           head: {-44, -14, 23},
           right_arm: {82, -9, -46},
           right_lower_arm: 56,
           right_hand: {6, -36, 102}
         }},
        {0.647,
         %{
           torso: {-30, -5, -23},
           head: {-49, -14, 19},
           right_arm: {87, -11, -46},
           right_lower_arm: 53,
           right_hand: {2, -31, 93}
         }},
        {0.823,
         %{
           torso: {-18, -3, -14},
           head: {-62, -11, 9},
           right_arm: {108, -18, -46},
           right_lower_arm: 38,
           right_hand: {-1, -11, 77}
         }},
        {1.0,
         %{
           torso: {0, 0},
           head: {-80, 0},
           right_arm: {142, -26, -57},
           right_lower_arm: 5,
           right_hand: {-11, 24, 91}
         }}
      ]
    }
  end

  # Across with one arm. The other hand holds the rope.
  defsides RopeTwinChop, RopeTwinChopLeft do
    %{
      length: 0.78,
      blend: 0.06,
      own_view: %{parts: [:right_arm], raise: 12},
      others: :move,
      touching: :nothing,
      frames: [
        {0.0,
         %{
           torso: {0, 0, 34},
           head: {0, 0, -32},
           right_arm: {49, 51, -21},
           right_lower_arm: 104,
           right_hand: {-46, 21, 82},
           left_arm: {186, 4},
           left_lower_arm: 12,
           left_leg: {34, 5},
           left_lower_leg: -52,
           right_leg: {8, 5},
           right_lower_leg: -34
         }},
        {0.057,
         %{
           torso: {5, 0, 6},
           head: {-4, 0, -6},
           right_arm: {60, 29, -40},
           right_lower_arm: 70,
           right_hand: {-42, 27, 103},
           left_arm: {186, 4},
           left_lower_arm: 12
         }},
        {0.113,
         %{
           torso: {9, 0, -16},
           head: {-7, 0, 15},
           right_arm: {79, -3, -47},
           right_lower_arm: 5,
           right_hand: {-13, 23, 113},
           left_arm: {186, 4},
           left_lower_arm: 12
         }},
        {0.17,
         %{
           torso: {12, 0, -30},
           head: {-9, 0, 28},
           right_arm: {74, -9, -46},
           right_lower_arm: 5,
           right_hand: {-8, 13, 113},
           left_arm: {186, 4},
           left_lower_arm: 12
         }},
        {0.245,
         %{
           torso: {15, 0, -41},
           head: {-11, 0, 39},
           right_arm: {66, -19, -46},
           right_lower_arm: 5,
           right_hand: {-1, -6, 102},
           left_arm: {186, 4},
           left_lower_arm: 12
         }},
        {0.32,
         %{
           torso: {16, 0, -46},
           head: {-12, 0, 44},
           right_arm: {61, -24, -47},
           right_lower_arm: 5,
           right_hand: {-2, -20, 93},
           left_arm: {186, 4},
           left_lower_arm: 12
         }},
        {0.44,
         %{
           torso: {16, 0, -47},
           head: {-12, 0, 45},
           right_arm: {61, -24, -47},
           right_lower_arm: 5,
           right_hand: {-3, -24, 91},
           left_arm: {186, 4},
           left_lower_arm: 12
         }},
        {1.0,
         %{
           torso: 0,
           head: 0,
           right_arm: {44, 16},
           right_lower_arm: 55,
           right_hand: {0, 0},
           left_arm: {186, 4}
         }}
      ]
    }
  end

  # The body turns away on the rope with the axe far out behind.
  defsides RopeSpinCharge, RopeSpinChargeLeft do
    %{
      length: 0.25,
      blend: 0.1,
      own_view: %{parts: [:right_arm], raise: -2},
      others: :move,
      touching: :nothing,
      frames: [
        {0.0,
         %{
           torso: {0, 0, 14},
           head: {0, 0, -13},
           right_arm: {48, 37, -33},
           right_lower_arm: 79,
           right_hand: {-19, 14, 93},
           left_arm: {186, 4},
           left_lower_arm: 12,
           left_leg: {34, 5},
           left_lower_leg: -52,
           right_leg: {8, 5},
           right_lower_leg: -34
         }},
        {0.5,
         %{
           torso: {-2, 0, 25},
           head: {2, 0, -24},
           right_arm: {32, 47, -18},
           right_lower_arm: 98,
           right_hand: {-43, 17, 113},
           left_arm: {186, 4},
           left_lower_arm: 12
         }},
        {1.0,
         %{
           torso: {-4, 0, 36},
           head: {3, 0, -34},
           right_arm: {9, 53, 9},
           right_lower_arm: 115,
           right_hand: {-64, 20, 132},
           left_arm: {186, 4},
           left_lower_arm: 12
         }}
      ]
    }
  end

  # The whole body goes once around its rope behind the axe.
  defsides RopeSpin, RopeSpinLeft do
    %{
      length: 0.74,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 10},
      touching: :nothing,
      look: :none,
      frames: [
        {0.0,
         %{
           torso: {-4, 0, 36},
           head: {3, 0, -34},
           right_arm: {9, 53, 9},
           right_lower_arm: 115,
           right_hand: {-64, 20, 132},
           left_arm: {186, 4},
           left_lower_arm: 12,
           left_leg: {34, 5},
           left_lower_leg: -52,
           right_leg: {8, 5},
           right_lower_leg: -34,
           root: 0
         }},
        {0.047,
         %{
           torso: {1, 0, 14},
           head: {-1, 0, -13},
           right_arm: {43, 40, -30},
           right_lower_arm: 87,
           right_hand: {-51, 24, 139},
           left_arm: {186, 4},
           left_lower_arm: 12
         }},
        {0.093,
         %{
           torso: {6, 0, -6},
           head: {-4, 0, 6},
           right_arm: {64, 18, -44},
           right_lower_arm: 46,
           right_hand: {-23, 25, 137},
           left_arm: {186, 4},
           left_lower_arm: 12
         }},
        {0.14,
         %{
           torso: {8, 0, -16},
           head: {-6, 0, 15},
           right_arm: {78, -1, -47},
           right_lower_arm: 5,
           right_hand: {1, 24, 133},
           left_arm: {186, 4},
           left_lower_arm: 12,
           root: {0, 0, -60}
         }},
        {0.7,
         %{
           torso: {8, 0, -30},
           head: {-6, 0, 28},
           right_arm: {78, -4, -46},
           right_lower_arm: 5,
           right_hand: {2, 20, 131},
           left_arm: {186, 4},
           left_lower_arm: 12,
           root: {0, 0, -360}
         }},
        {1.0,
         %{
           torso: 0,
           head: 0,
           right_arm: {44, 16},
           right_lower_arm: 55,
           right_hand: {0, 0},
           left_arm: {186, 4},
           root: {0, 0, -360}
         }}
      ]
    }
  end
end
