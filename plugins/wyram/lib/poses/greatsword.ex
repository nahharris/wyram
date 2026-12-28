defmodule Wyram.Poses.Greatsword do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :pose
  import Wyram.Poses.Sides

  # Attacks with a two-handed sword that the right hand leads, and mirrored for the left one. The other arm is on none of
  # them, because it follows the grip by itself. On the rope that hand holds the rope. The edge leads in every cut. Many
  # frames lie on one curve, which keeps the hands at the grip between them. In a slide the hips already lean 35 degrees
  # back.

  # From above the right shoulder down across the whole body.
  defsides GreatSlash, GreatSlashLeft do
    %{
      length: 0.78,
      blend: 0.06,
      own_view: %{parts: [:right_arm, :left_arm], raise: 8},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-2, 0, 46},
           head: {2, 0, -44},
           right_arm: {71, -12, -46},
           right_lower_arm: 66,
           right_hand: {-29, 37, 60}
         }},
        {0.075,
         %{
           torso: {9, 0, 12},
           head: {-7, 0, -12},
           right_arm: {64, -19, -46},
           right_lower_arm: 41,
           right_hand: {-24, 43, 94}
         }},
        {0.15,
         %{
           torso: {16, 0, -14},
           head: {-12, 0, 13},
           right_arm: {68, -34, -43},
           right_lower_arm: 5,
           right_hand: {-2, 33, 101}
         }},
        {0.197,
         %{
           torso: {18, 0, -28},
           head: {-13, 0, 27},
           right_arm: {62, -37, -44},
           right_lower_arm: 5,
           right_hand: {1, 20, 96}
         }},
        {0.243,
         %{
           torso: {19, 0, -40},
           head: {-15, 0, 38},
           right_arm: {56, -41, -45},
           right_lower_arm: 5,
           right_hand: {-1, 3, 91}
         }},
        {0.29,
         %{
           torso: {20, 0, -46},
           head: {-15, 0, 44},
           right_arm: {52, -43, -46},
           right_lower_arm: 5,
           right_hand: {-5, -6, 88}
         }},
        {0.42,
         %{
           torso: {20, 0, -47},
           head: {-15, 0, 45},
           right_arm: {52, -43, -47},
           right_lower_arm: 5,
           right_hand: {-7, -10, 87}
         }},
        {0.56,
         %{
           torso: {14, 0, -33},
           head: {-11, 0, 31},
           right_arm: {58, -43, -44},
           right_lower_arm: 5,
           right_hand: {8, -2, 75}
         }},
        {0.7,
         %{
           torso: {6, 0, -14},
           head: {-4, 0, 13},
           right_arm: {65, -38, -42},
           right_lower_arm: 5,
           right_hand: {15, 21, 57}
         }},
        {0.85,
         %{
           torso: {2, 0, -5},
           head: {-2, 0, 5},
           right_arm: {58, -26, -47},
           right_lower_arm: 27,
           right_hand: {-8, 48, 45}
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

  # The next one comes back up from the left.
  defsides GreatSlashBack, GreatSlashBackLeft do
    %{
      length: 0.78,
      blend: 0.06,
      own_view: %{parts: [:right_arm, :left_arm], raise: 8},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {16, 0, -46},
           head: {-12, 0, 44},
           right_arm: {58, -40, -45},
           right_lower_arm: 5,
           right_hand: {4, 38, -95}
         }},
        {0.05,
         %{
           torso: {15, 0, -27},
           head: {-11, 0, 25},
           right_arm: {62, -37, -44},
           right_lower_arm: 5,
           right_hand: {11, 48, -92}
         }},
        {0.1,
         %{
           torso: {13, 0, -9},
           head: {-9, 0, 9},
           right_arm: {66, -34, -43},
           right_lower_arm: 5,
           right_hand: {12, 59, -87}
         }},
        {0.15,
         %{
           torso: {10, 0, 6},
           head: {-8, 0, -6},
           right_arm: {63, -26, -46},
           right_lower_arm: 20,
           right_hand: {-2, 71, -78}
         }},
        {0.2,
         %{
           torso: {6, 0, 21},
           head: {-4, 0, -20},
           right_arm: {55, -11, -49},
           right_lower_arm: 56,
           right_hand: {-66, 87, -37}
         }},
        {0.25,
         %{
           torso: {1, 0, 34},
           head: {0, 0, -32},
           right_arm: {55, -2, -48},
           right_lower_arm: 79,
           right_hand: {-56, 103, -73}
         }},
        {0.3,
         %{
           torso: {-2, 0, 40},
           head: {2, 0, -38},
           right_arm: {57, -1, -47},
           right_lower_arm: 87,
           right_hand: {-80, 112, -64}
         }},
        {0.42,
         %{
           torso: {-2, 0, 41},
           head: {2, 0, -39},
           right_arm: {59, -1, -47},
           right_lower_arm: 88,
           right_hand: {-85, 117, -63}
         }},
        {0.57,
         %{
           torso: {0, 0, 30},
           head: {0, 0, -28},
           right_arm: {51, -2, -49},
           right_lower_arm: 85,
           right_hand: {-51, 117, -58}
         }},
        {0.72,
         %{
           torso: {2, 0, 14},
           head: {-2, 0, -13},
           right_arm: {46, -6, -50},
           right_lower_arm: 71,
           right_hand: {3, 107, -55}
         }},
        {0.86,
         %{
           torso: {2, 0, 6},
           head: {-1, 0, -6},
           right_arm: {47, -8, -50},
           right_lower_arm: 64,
           right_hand: {55, 102, -81}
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

  # The blade goes up over the right shoulder and down behind the back.
  defsides CleaveCharge, CleaveChargeLeft do
    %{
      length: 0.3,
      blend: 0.08,
      own_view: %{parts: [:right_arm, :left_arm], raise: -22},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {0, 0, 16},
           head: {0, 0, -15},
           right_arm: {80, -20, -43},
           right_lower_arm: 55,
           right_hand: {4, 32, 24}
         }},
        {0.5,
         %{
           torso: {-5, 0, 18},
           head: {4, 0, -17},
           right_arm: {95, -19, -44},
           right_lower_arm: 53,
           right_hand: {6, 36, 38}
         }},
        {1.0,
         %{
           torso: {-10, 0, 20},
           head: {8, 0, -19},
           right_arm: {113, -16, -48},
           right_lower_arm: 45,
           right_hand: {2, 48, 63}
         }}
      ]
    }
  end

  # Straight down through everything, with the whole body.
  defsides OverheadCleave, OverheadCleaveLeft do
    %{
      length: 0.9,
      blend: 0.05,
      own_view: %{parts: [:right_arm, :left_arm], raise: 16},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-10, 0, 20},
           head: {8, 0, -19},
           right_arm: {113, -16, -48},
           right_lower_arm: 45,
           right_hand: {2, 48, 63}
         }},
        {0.03,
         %{
           torso: {4, 0, 11},
           head: {-3, 0, -10},
           right_arm: {100, -27, -40},
           right_lower_arm: 32,
           right_hand: {4, 29, 33}
         }},
        {0.06,
         %{
           torso: {16, 0, 3},
           head: {-12, 0, -3},
           right_arm: {94, -33, -36},
           right_lower_arm: 14,
           right_hand: {-5, 32, 27}
         }},
        {0.09,
         %{
           torso: {26, 0, -3},
           head: {-20, 0, 3},
           right_arm: {87, -35, -37},
           right_lower_arm: 5,
           right_hand: {-15, 37, 35}
         }},
        {0.12,
         %{
           torso: {34, 0, -6},
           head: {-26, 0, 6},
           right_arm: {78, -34, -39},
           right_lower_arm: 5,
           right_hand: {-21, 39, 42}
         }},
        {0.18,
         %{
           torso: {44, 0, -8},
           head: {-33, 0, 8},
           right_arm: {64, -32, -44},
           right_lower_arm: 5,
           right_hand: {-19, 43, 45}
         }},
        {0.44,
         %{
           torso: {45, 0, -8},
           head: {-34, 0, 8},
           right_arm: {64, -32, -44},
           right_lower_arm: 5,
           right_hand: {-20, 43, 46}
         }},
        {0.59,
         %{
           torso: {33, 0, -4},
           head: {-25, 0, 4},
           right_arm: {65, -33, -44},
           right_lower_arm: 5,
           right_hand: {-13, 46, 43}
         }},
        {0.74,
         %{
           torso: {16, 0},
           head: {-12, 0},
           right_arm: {59, -27, -47},
           right_lower_arm: 21,
           right_hand: {-17, 55, 40}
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

  # Level from the side while the legs run past.
  defsides GreatPassingSlash, GreatPassingSlashLeft do
    %{
      length: 0.76,
      blend: 0.06,
      own_view: %{parts: [:right_arm, :left_arm], raise: 10},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {12, 0, 52},
           head: {-9, 0, -49},
           right_arm: {47, -6, -50},
           right_lower_arm: 66,
           right_hand: {111, 119, -21}
         }},
        {0.053,
         %{
           torso: {17, 0, 20},
           head: {-13, 0, -19},
           right_arm: {55, -14, -49},
           right_lower_arm: 49,
           right_hand: {145, 118, -44}
         }},
        {0.107,
         %{
           torso: {21, 0, -7},
           head: {-16, 0, 7},
           right_arm: {65, -26, -45},
           right_lower_arm: 26,
           right_hand: {180, 125, -72}
         }},
        {0.16,
         %{
           torso: {22, 0, -26},
           head: {-16, 0, 25},
           right_arm: {73, -36, -40},
           right_lower_arm: 5,
           right_hand: {195, 142, -85}
         }},
        {0.213,
         %{
           torso: {21, 0, -39},
           head: {-16, 0, 37},
           right_arm: {72, -41, -39},
           right_lower_arm: 5,
           right_hand: {195, 164, -90}
         }},
        {0.267,
         %{
           torso: {19, 0, -49},
           head: {-14, 0, 47},
           right_arm: {70, -46, -37},
           right_lower_arm: 5,
           right_hand: {195, 186, -93}
         }},
        {0.32,
         %{
           torso: {18, 0, -54},
           head: {-14, 0, 51},
           right_arm: {68, -49, -36},
           right_lower_arm: 5,
           right_hand: {196, 198, -92}
         }},
        {0.44,
         %{
           torso: {18, 0, -55},
           head: {-14, 0, 52},
           right_arm: {68, -50, -36},
           right_lower_arm: 5,
           right_hand: {198, 205, -91}
         }},
        {0.58,
         %{
           torso: {14, 0, -38},
           head: {-11, 0, 36},
           right_arm: {68, -46, -38},
           right_lower_arm: 5,
           right_hand: {206, 191, -110}
         }},
        {0.72,
         %{
           torso: {8, 0, -16},
           head: {-6, 0, 15},
           right_arm: {68, -40, -40},
           right_lower_arm: 5,
           right_hand: {206, 160, -133}
         }},
        {0.86,
         %{
           torso: {4, 0, -6},
           head: {-3, 0, 5},
           right_arm: {58, -25, -47},
           right_lower_arm: 30,
           right_hand: {177, 130, -142}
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

  # The same out of a leap, with the body folded over it.
  defsides LeapingCleave, LeapingCleaveLeft do
    %{
      length: 0.9,
      blend: 0.05,
      own_view: %{parts: [:right_arm, :left_arm], raise: 16},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-10, 0, 20},
           head: {8, 0, -19},
           right_arm: {113, -16, -48},
           right_lower_arm: 45,
           right_hand: {2, 48, 63}
         }},
        {0.035,
         %{
           torso: {6, 0, 11},
           head: {-4, 0, -10},
           right_arm: {103, -27, -40},
           right_lower_arm: 31,
           right_hand: {8, 31, 32}
         }},
        {0.07,
         %{
           torso: {20, 0, 3},
           head: {-15, 0, -3},
           right_arm: {99, -33, -36},
           right_lower_arm: 13,
           right_hand: {3, 34, 23}
         }},
        {0.105,
         %{
           torso: {31, 0, -3},
           head: {-23, 0, 3},
           right_arm: {92, -35, -35},
           right_lower_arm: 5,
           right_hand: {-6, 41, 28}
         }},
        {0.14,
         %{
           torso: {40, 0, -6},
           head: {-30, 0, 6},
           right_arm: {83, -34, -38},
           right_lower_arm: 5,
           right_hand: {-13, 44, 34}
         }},
        {0.21,
         %{
           torso: {52, 0, -8},
           head: {-39, 0, 8},
           right_arm: {67, -33, -43},
           right_lower_arm: 5,
           right_hand: {-12, 48, 40}
         }},
        {0.46,
         %{
           torso: {52, 0, -8},
           head: {-39, 0, 8},
           right_arm: {66, -33, -43},
           right_lower_arm: 5,
           right_hand: {-14, 46, 41}
         }},
        {0.61,
         %{
           torso: {37, 0, -4},
           head: {-28, 0, 4},
           right_arm: {66, -33, -43},
           right_lower_arm: 5,
           right_hand: {-10, 48, 40}
         }},
        {0.76,
         %{
           torso: {16, 0},
           head: {-12, 0},
           right_arm: {59, -27, -47},
           right_lower_arm: 21,
           right_hand: {-17, 55, 40}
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

  # Down ahead from above the shoulder.
  defsides FallingGreatSlash, FallingGreatSlashLeft do
    %{
      length: 0.74,
      blend: 0.05,
      own_view: %{parts: [:right_arm, :left_arm], raise: 14},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-8, 0, 30},
           head: {6, 0, -28},
           right_arm: {97, -17, -44},
           right_lower_arm: 54,
           right_hand: {-3, 26, 37}
         }},
        {0.053,
         %{
           torso: {6, 0, 12},
           head: {-4, 0, -11},
           right_arm: {77, -21, -44},
           right_lower_arm: 45,
           right_hand: {-21, 31, 48}
         }},
        {0.107,
         %{
           torso: {17, 0, -4},
           head: {-13, 0, 3},
           right_arm: {72, -30, -42},
           right_lower_arm: 18,
           right_hand: {-25, 30, 68}
         }},
        {0.16,
         %{
           torso: {24, 0, -14},
           head: {-18, 0, 13},
           right_arm: {68, -34, -42},
           right_lower_arm: 5,
           right_hand: {-26, 25, 78}
         }},
        {0.34,
         %{
           torso: {34, 0, -30},
           head: {-26, 0, 28},
           right_arm: {55, -36, -47},
           right_lower_arm: 5,
           right_hand: {-34, 15, 73}
         }},
        {0.44,
         %{
           torso: {34, 0, -30},
           head: {-26, 0, 28},
           right_arm: {55, -36, -47},
           right_lower_arm: 5,
           right_hand: {-35, 13, 74}
         }},
        {0.59,
         %{
           torso: {25, 0, -19},
           head: {-19, 0, 18},
           right_arm: {60, -37, -45},
           right_lower_arm: 5,
           right_hand: {-15, 25, 61}
         }},
        {0.74,
         %{
           torso: {12, 0, -6},
           head: {-9, 0, 6},
           right_arm: {66, -35, -43},
           right_lower_arm: 5,
           right_hand: {1, 45, 45}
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

  # The body leans back, and both hands wait under the chin with the point down.
  defsides GreatPlungeCharge, GreatPlungeChargeLeft do
    %{
      length: 0.28,
      blend: 0.1,
      own_view: %{parts: [:right_arm, :left_arm], raise: 2},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {0, 0, 6},
           head: {0, 0, -6},
           right_arm: {68, -30, -43},
           right_lower_arm: 5,
           right_hand: {-35, 23, 54}
         }},
        {0.5,
         %{
           torso: {-6, 0, 3},
           head: {4, 0, -3},
           right_arm: {66, -31, -44},
           right_lower_arm: 5,
           right_hand: {-55, -7, 54}
         }},
        {1.0,
         %{
           torso: {-12, 0},
           head: {9, 0},
           right_arm: {65, -34, -43},
           right_lower_arm: 5,
           right_hand: {-83, -36, 41}
         }}
      ]
    }
  end

  # Straight down with all the weight. The end holds until the ground.
  defsides GreatPlunge, GreatPlungeLeft do
    %{
      length: 0.35,
      blend: 0.05,
      own_view: %{parts: [:right_arm, :left_arm], raise: 28},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-12, 0},
           head: {9, 0},
           right_arm: {65, -34, -43},
           right_lower_arm: 5,
           right_hand: {-83, -36, 41}
         }},
        {0.35,
         %{
           torso: {38, 0},
           head: {-28, 0},
           right_arm: {55, -35, -47},
           right_lower_arm: 5,
           right_hand: {-56, -10, 55}
         }},
        {1.0,
         %{
           torso: {38, 0},
           head: {-28, 0},
           right_arm: {54, -35, -48},
           right_lower_arm: 5,
           right_hand: {-55, -11, 56}
         }}
      ]
    }
  end

  # Close to the ground, from the left to the right.
  defsides GreatLowSweep, GreatLowSweepLeft do
    %{
      length: 0.78,
      blend: 0.06,
      own_view: %{parts: [:right_arm, :left_arm], raise: 8},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {28, 0, -42},
           head: {7, 0, 40},
           right_arm: {58, -41, -44},
           right_lower_arm: 5,
           right_hand: {8, 31, -58}
         }},
        {0.053,
         %{
           torso: {33, 0, -22},
           head: {2, 0, 21},
           right_arm: {58, -37, -45},
           right_lower_arm: 5,
           right_hand: {-1, 36, -59}
         }},
        {0.107,
         %{
           torso: {37, 0, -4},
           head: {-2, 0, 4},
           right_arm: {59, -33, -46},
           right_lower_arm: 5,
           right_hand: {-10, 45, -53}
         }},
        {0.16,
         %{
           torso: {38, 0, 10},
           head: {-3, 0, -10},
           right_arm: {59, -29, -47},
           right_lower_arm: 5,
           right_hand: {-27, 53, -36}
         }},
        {0.21,
         %{
           torso: {37, 0, 22},
           head: {-2, 0, -21},
           right_arm: {52, -20, -50},
           right_lower_arm: 20,
           right_hand: {-67, 58, -4}
         }},
        {0.26,
         %{
           torso: {37, 0, 33},
           head: {-2, 0, -31},
           right_arm: {39, -3, -52},
           right_lower_arm: 55,
           right_hand: {-118, 52, 29}
         }},
        {0.31,
         %{
           torso: {36, 0, 38},
           head: {-1, 0, -36},
           right_arm: {34, 2, -52},
           right_lower_arm: 66,
           right_hand: {-138, 45, 42}
         }},
        {0.43,
         %{
           torso: {36, 0, 39},
           head: {-1, 0, -37},
           right_arm: {34, 3, -52},
           right_lower_arm: 68,
           right_hand: {-144, 41, 46}
         }},
        {0.575,
         %{
           torso: {28, 0, 28},
           head: {7, 0, -26},
           right_arm: {39, -1, -52},
           right_lower_arm: 66,
           right_hand: {-155, 57, 73}
         }},
        {0.72,
         %{
           torso: {16, 0, 12},
           head: {19, 0, -11},
           right_arm: {46, -8, -51},
           right_lower_arm: 58,
           right_hand: {-126, 72, 72}
         }},
        {0.86,
         %{
           torso: {8, 0, 5},
           head: {27, 0, -4},
           right_arm: {47, -10, -51},
           right_lower_arm: 54,
           right_hand: {-97, 60, 58}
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

  # Low and far behind.
  defsides GreatRiseSlideCharge, GreatRiseSlideChargeLeft do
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
           right_lower_arm: 46,
           right_hand: {-62, 61, 150}
         }},
        {1.0,
         %{
           torso: {34, 0, 32},
           head: {1, 0, -30},
           right_arm: {34, -1, -53},
           right_lower_arm: 66,
           right_hand: {-143, 69, 242}
         }}
      ]
    }
  end

  # Up from the ground across the body.
  defsides SlidingGreatRise, SlidingGreatRiseLeft do
    %{
      length: 0.78,
      blend: 0.05,
      own_view: %{parts: [:right_arm, :left_arm], raise: -6},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {34, 0, 32},
           head: {1, 0, -30},
           right_arm: {34, -1, -53},
           right_lower_arm: 66,
           right_hand: {-143, 69, 242}
         }},
        {0.035,
         %{
           torso: {34, 0, 19},
           head: {1, 0, -18},
           right_arm: {44, -11, -52},
           right_lower_arm: 48,
           right_hand: {-51, 76, 169}
         }},
        {0.07,
         %{
           torso: {33, 0, 7},
           head: {2, 0, -7},
           right_arm: {55, -22, -48},
           right_lower_arm: 25,
           right_hand: {-3, 61, 141}
         }},
        {0.105,
         %{
           torso: {32, 0, -3},
           head: {4, 0, 3},
           right_arm: {66, -32, -44},
           right_lower_arm: 5,
           right_hand: {16, 47, 141}
         }},
        {0.14,
         %{
           torso: {30, 0, -12},
           head: {5, 0, 11},
           right_arm: {69, -34, -42},
           right_lower_arm: 5,
           right_hand: {20, 39, 145}
         }},
        {0.21,
         %{
           torso: {22, 0, -29},
           head: {13, 0, 27},
           right_arm: {79, -40, -36},
           right_lower_arm: 5,
           right_hand: {38, 33, 140}
         }},
        {0.28,
         %{
           torso: {16, 0, -38},
           head: {19, 0, 36},
           right_arm: {88, -43, -31},
           right_lower_arm: 5,
           right_hand: {59, 33, 130}
         }},
        {0.42,
         %{
           torso: {16, 0, -39},
           head: {19, 0, 37},
           right_arm: {90, -43, -30},
           right_lower_arm: 5,
           right_hand: {63, 31, 129}
         }},
        {0.565,
         %{
           torso: {15, 0, -36},
           head: {20, 0, 35},
           right_arm: {89, -43, -31},
           right_lower_arm: 5,
           right_hand: {56, 29, 122}
         }},
        {0.71,
         %{
           torso: {12, 0, -29},
           head: {23, 0, 27},
           right_arm: {84, -42, -34},
           right_lower_arm: 5,
           right_hand: {33, 27, 104}
         }},
        {0.855,
         %{
           torso: {7, 0, -16},
           head: {28, 0, 16},
           right_arm: {71, -35, -41},
           right_lower_arm: 11,
           right_hand: {-8, 32, 81}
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

  # The hands go straight ahead behind the point.
  defsides GreatShortStab, GreatShortStabLeft do
    %{
      length: 0.56,
      blend: 0.05,
      own_view: %{parts: [:right_arm, :left_arm], raise: 12},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {6, 0, 20},
           head: {-4, 0, -19},
           right_arm: {41, -21, -54},
           right_lower_arm: 49,
           right_hand: {-19, 8, 66}
         }},
        {0.15,
         %{
           torso: {30, 0, -18},
           head: {-22, 0, 17},
           right_arm: {77, -33, -40},
           right_lower_arm: 5,
           right_hand: {-12, 32, 71}
         }},
        {0.36,
         %{
           torso: {30, 0, -18},
           head: {-22, 0, 17},
           right_arm: {77, -33, -40},
           right_lower_arm: 5,
           right_hand: {-12, 32, 71}
         }},
        {0.68,
         %{
           torso: {8, 0, 8},
           head: {-6, 0, -8},
           right_arm: {51, -24, -50},
           right_lower_arm: 33,
           right_hand: {-20, 28, 55}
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
  defsides GreatRiseCharge, GreatRiseChargeLeft do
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
           right_lower_arm: 45,
           right_hand: {-63, 66, 175}
         }},
        {1.0,
         %{
           torso: {20, 0, 38},
           head: {-15, 0, -36},
           right_arm: {34, -3, -54},
           right_lower_arm: 56,
           right_hand: {-115, 59, 255}
         }}
      ]
    }
  end

  # Up from the ground, with the body rising behind it.
  defsides GreatRise, GreatRiseLeft do
    %{
      length: 0.82,
      blend: 0.05,
      own_view: %{parts: [:right_arm, :left_arm], raise: -4},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {20, 0, 38},
           head: {-15, 0, -36},
           right_arm: {34, -3, -54},
           right_lower_arm: 56,
           right_hand: {-115, 59, 255}
         }},
        {0.035,
         %{
           torso: {20, 0, 24},
           head: {-15, 0, -23},
           right_arm: {44, -12, -52},
           right_lower_arm: 41,
           right_hand: {-50, 78, 199}
         }},
        {0.07,
         %{
           torso: {18, 0, 11},
           head: {-14, 0, -10},
           right_arm: {55, -23, -49},
           right_lower_arm: 22,
           right_hand: {23, 65, 137}
         }},
        {0.105,
         %{
           torso: {16, 0, -1},
           head: {-12, 0},
           right_arm: {65, -33, -44},
           right_lower_arm: 5,
           right_hand: {39, 48, 130}
         }},
        {0.14,
         %{
           torso: {14, 0, -10},
           head: {-10, 0, 10},
           right_arm: {68, -35, -42},
           right_lower_arm: 5,
           right_hand: {41, 38, 131}
         }},
        {0.21,
         %{
           torso: {2, 0, -27},
           head: {-2, 0, 26},
           right_arm: {82, -41, -35},
           right_lower_arm: 5,
           right_hand: {54, 28, 127}
         }},
        {0.28,
         %{
           torso: {-8, 0, -36},
           head: {6, 0, 34},
           right_arm: {83, -38, -36},
           right_lower_arm: 25,
           right_hand: {60, 25, 124}
         }},
        {0.42,
         %{
           torso: {-10, 0, -37},
           head: {8, 0, 35},
           right_arm: {86, -37, -35},
           right_lower_arm: 27,
           right_hand: {61, 25, 125}
         }},
        {0.565,
         %{
           torso: {-10, 0, -35},
           head: {7, 0, 33},
           right_arm: {85, -38, -35},
           right_lower_arm: 26,
           right_hand: {55, 21, 115}
         }},
        {0.71,
         %{
           torso: {-8, 0, -27},
           head: {6, 0, 26},
           right_arm: {82, -38, -36},
           right_lower_arm: 22,
           right_hand: {39, 18, 88}
         }},
        {0.855,
         %{
           torso: {-5, 0, -16},
           head: {4, 0, 15},
           right_arm: {69, -30, -43},
           right_lower_arm: 30,
           right_hand: {7, 36, 54}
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
  defsides CrawlingGreatSlash, CrawlingGreatSlashLeft do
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
           right_arm: {101, -30, -37},
           right_lower_arm: 5,
           right_hand: {30, 56, 109}
         }},
        {0.09,
         %{
           torso: {-29, 4, 6},
           head: {-51, 2, -7},
           right_arm: {104, -25, -41},
           right_lower_arm: 5,
           right_hand: {23, 36, 108}
         }},
        {0.18,
         %{
           torso: {-32, 0, -8},
           head: {-48, -6, 5},
           right_arm: {104, -23, -42},
           right_lower_arm: 5,
           right_hand: {24, 15, 106}
         }},
        {0.25,
         %{
           torso: {-32, -3, -16},
           head: {-47, -10, 13},
           right_arm: {102, -24, -41},
           right_lower_arm: 5,
           right_hand: {28, -5, 101}
         }},
        {0.32,
         %{
           torso: {-32, -4, -20},
           head: {-47, -12, 16},
           right_arm: {91, -16, -44},
           right_lower_arm: 30,
           right_hand: {18, -18, 100}
         }},
        {0.46,
         %{
           torso: {-32, -4, -20},
           head: {-47, -12, 16},
           right_arm: {90, -16, -44},
           right_lower_arm: 31,
           right_hand: {18, -21, 100}
         }},
        {0.73,
         %{
           torso: {-23, -3, -14},
           head: {-56, -11, 10},
           right_arm: {100, -18, -44},
           right_lower_arm: 32,
           right_hand: {8, -11, 85}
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

  # Both hands draw the sword back beside the chest.
  defsides CrawlingGreatStabCharge, CrawlingGreatStabChargeLeft do
    %{
      length: 0.3,
      blend: 0.1,
      own_view: %{parts: [:right_arm, :left_arm], raise: 4},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-22, 0, 6},
           head: {-58, 5, -3},
           right_arm: {90, -17, -44},
           right_lower_arm: 41,
           right_hand: {-3, 19, 73}
         }},
        {1.0,
         %{
           torso: {-14, 8, 26},
           head: {-65, 20, -18},
           right_arm: {72, -24, -44},
           right_lower_arm: 53,
           right_hand: {18, 1, 64}
         }}
      ]
    }
  end

  # Both arms drive the point ahead.
  defsides CrawlingGreatStab, CrawlingGreatStabLeft do
    %{
      length: 0.7,
      blend: 0.05,
      own_view: %{parts: [:right_arm, :left_arm], raise: 8},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-14, 8, 26},
           head: {-65, 20, -18},
           right_arm: {72, -24, -44},
           right_lower_arm: 53,
           right_hand: {18, 1, 64}
         }},
        {0.15,
         %{
           torso: {-42, -10, -10},
           head: {-39, 2, 14},
           right_arm: {108, -18, -46},
           right_lower_arm: 5,
           right_hand: {-3, 3, 106}
         }},
        {0.44,
         %{
           torso: {-42, -10, -10},
           head: {-39, 2, 14},
           right_arm: {108, -18, -46},
           right_lower_arm: 5,
           right_hand: {-3, 3, 106}
         }},
        {0.74,
         %{
           torso: {-26, 0},
           head: {-54, 0},
           right_arm: {110, -28, -39},
           right_lower_arm: 5,
           right_hand: {5, 18, 76}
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
  defsides RopeGreatSlash, RopeGreatSlashLeft do
    %{
      length: 0.76,
      blend: 0.06,
      own_view: %{parts: [:right_arm], raise: 12},
      others: :move,
      touching: :nothing,
      frames: [
        {0.0,
         %{
           torso: {0, 0, 36},
           head: {0, 0, -34},
           right_arm: {22, 49, -9},
           right_lower_arm: 101,
           right_hand: {-43, 30, 108},
           left_arm: {186, 4},
           left_lower_arm: 12,
           left_leg: {34, 5},
           left_lower_leg: -52,
           right_leg: {8, 5},
           right_lower_leg: -34
         }},
        {0.057,
         %{
           torso: {5, 0, 5},
           head: {-4, 0, -5},
           right_arm: {52, 30, -38},
           right_lower_arm: 69,
           right_hand: {-40, 35, 122},
           left_arm: {186, 4},
           left_lower_arm: 12
         }},
        {0.113,
         %{
           torso: {10, 0, -19},
           head: {-7, 0, 18},
           right_arm: {76, -1, -47},
           right_lower_arm: 9,
           right_hand: {-10, 33, 124},
           left_arm: {186, 4},
           left_lower_arm: 12
         }},
        {0.17,
         %{
           torso: {12, 0, -34},
           head: {-9, 0, 32},
           right_arm: {76, -9, -46},
           right_lower_arm: 5,
           right_hand: {0, 22, 119},
           left_arm: {186, 4},
           left_lower_arm: 12
         }},
        {0.245,
         %{
           torso: {13, 0, -44},
           head: {-10, 0, 41},
           right_arm: {69, -20, -45},
           right_lower_arm: 5,
           right_hand: {11, -3, 111},
           left_arm: {186, 4},
           left_lower_arm: 12
         }},
        {0.32,
         %{
           torso: {14, 0, -48},
           head: {-10, 0, 46},
           right_arm: {63, -26, -46},
           right_lower_arm: 5,
           right_hand: {13, -22, 106},
           left_arm: {186, 4},
           left_lower_arm: 12
         }},
        {0.44,
         %{
           torso: {14, 0, -49},
           head: {-10, 0, 47},
           right_arm: {63, -26, -46},
           right_lower_arm: 5,
           right_hand: {13, -27, 105},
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

  # The body turns away on the rope with the blade far out behind.
  defsides RoundCutCharge, RoundCutChargeLeft do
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
           right_arm: {33, 47, -18},
           right_lower_arm: 98,
           right_hand: {-42, 18, 110},
           left_arm: {186, 4},
           left_lower_arm: 12
         }},
        {1.0,
         %{
           torso: {-4, 0, 36},
           head: {3, 0, -34},
           right_arm: {10, 53, 9},
           right_lower_arm: 115,
           right_hand: {-60, 23, 126},
           left_arm: {186, 4},
           left_lower_arm: 12
         }}
      ]
    }
  end

  # The whole body goes once around its rope behind the blade.
  defsides RoundCut, RoundCutLeft do
    %{
      length: 0.72,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 10},
      touching: :nothing,
      look: :none,
      frames: [
        {0.0,
         %{
           torso: {-4, 0, 36},
           head: {3, 0, -34},
           right_arm: {10, 53, 9},
           right_lower_arm: 115,
           right_hand: {-60, 23, 126},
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
           right_arm: {44, 40, -30},
           right_lower_arm: 87,
           right_hand: {-49, 26, 136},
           left_arm: {186, 4},
           left_lower_arm: 12
         }},
        {0.093,
         %{
           torso: {6, 0, -6},
           head: {-4, 0, 6},
           right_arm: {64, 18, -44},
           right_lower_arm: 46,
           right_hand: {-23, 26, 136},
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
