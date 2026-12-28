defmodule Wyram.Poses.Staff do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :pose
  import Wyram.Poses.Sides

  # Attacks with a long staff that the right hand leads, and mirrored for the left one. The other arm is on none of them,
  # because it follows the staff by itself. On the rope that hand holds the rope, and in the vault it swings free. In a spin the root turns the whole body,
  # and the view stays where it was. In a slide the hips already lean 35 degrees back.

  # The long end sweeps across from the right.
  defsides StaffSweep, StaffSweepLeft do
    %{
      length: 0.5,
      blend: 0.05,
      own_view: %{parts: [:right_arm, :left_arm], raise: 8},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {4, 0, 42},
           head: {-3, 0, -40},
           right_arm: {49, -4, -49},
           right_lower_arm: 67,
           right_hand: {94, 116, -30},
           root: 0
         }},
        {0.085,
         %{
           torso: {9, 0, 3},
           head: {-7, 0, -2},
           right_arm: {56, -16, -48},
           right_lower_arm: 43,
           right_hand: {117, 118, -33}
         }},
        {0.17,
         %{
           torso: {12, 0, -24},
           head: {-9, 0, 23},
           right_arm: {67, -29, -44},
           right_lower_arm: 12,
           right_hand: {139, 118, -39},
           root: {0, 0, -24}
         }},
        {0.32,
         %{
           torso: {14, 0, -46},
           head: {-10, 0, 44},
           right_arm: {66, -35, -43},
           right_lower_arm: 5,
           right_hand: {141, 118, -39},
           root: {0, 0, -34}
         }},
        {0.43,
         %{
           torso: {14, 0, -47},
           head: {-10, 0, 45},
           right_arm: {66, -35, -43},
           right_lower_arm: 5,
           right_hand: {141, 120, -40},
           root: {0, 0, -34}
         }},
        {0.575,
         %{
           torso: {11, 0, -33},
           head: {-8, 0, 31},
           right_arm: {66, -34, -43},
           right_lower_arm: 5,
           right_hand: {153, 117, -66}
         }},
        {0.72,
         %{
           torso: {6, 0, -14},
           head: {-4, 0, 13},
           right_arm: {58, -26, -47},
           right_lower_arm: 26,
           right_hand: {152, 113, -101},
           root: {0, 0, -12}
         }},
        {0.86,
         %{
           torso: {3, 0, -5},
           head: {-2, 0, 5},
           right_arm: {51, -17, -50},
           right_lower_arm: 44,
           right_hand: {133, 109, -110}
         }},
        {1.0,
         %{
           torso: {0, 0},
           head: {0, 0},
           right_arm: {48, -10, -50},
           right_lower_arm: 58,
           right_hand: {98, 105, -104},
           root: 0
         }}
      ]
    }
  end

  # The next one drives the other end up and ahead, while the long end goes back over the shoulder.
  defsides StaffSweepBack, StaffSweepBackLeft do
    %{
      length: 0.5,
      blend: 0.05,
      own_view: %{parts: [:right_arm, :left_arm], raise: 8},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {12, 0, -22},
           head: {-9, 0, 21},
           right_arm: {68, -37, -41},
           right_lower_arm: 5,
           right_hand: {14, 25, 40}
         }},
        {0.057,
         %{
           torso: {11, 0, -7},
           head: {-8, 0, 7},
           right_arm: {72, -35, -41},
           right_lower_arm: 17,
           right_hand: {38, 16, 24}
         }},
        {0.113,
         %{
           torso: {10, 0, 6},
           head: {-8, 0, -5},
           right_arm: {69, -25, -44},
           right_lower_arm: 45,
           right_hand: {51, 17, 22}
         }},
        {0.17,
         %{
           torso: {10, 0, 16},
           head: {-8, 0, -15},
           right_arm: {70, -17, -46},
           right_lower_arm: 58,
           right_hand: {68, 28, 20}
         }},
        {0.235,
         %{
           torso: {13, 0, 26},
           head: {-10, 0, -25},
           right_arm: {72, -7, -46},
           right_lower_arm: 66,
           right_hand: {100, 45, 4}
         }},
        {0.3,
         %{
           torso: {16, 0, 32},
           head: {-12, 0, -30},
           right_arm: {73, -3, -46},
           right_lower_arm: 68,
           right_hand: {129, 50, -16}
         }},
        {0.43,
         %{
           torso: {16, 0, 33},
           head: {-12, 0, -31},
           right_arm: {73, -3, -46},
           right_lower_arm: 68,
           right_hand: {133, 50, -19}
         }},
        {0.575,
         %{
           torso: {11, 0, 24},
           head: {-8, 0, -23},
           right_arm: {70, -10, -46},
           right_lower_arm: 69,
           right_hand: {74, 39, -1}
         }},
        {0.72,
         %{
           torso: {4, 0, 12},
           head: {-3, 0, -11},
           right_arm: {65, -17, -46},
           right_lower_arm: 59,
           right_hand: {22, 44, -3}
         }},
        {0.86,
         %{
           torso: {1, 0, 5},
           head: {-1, 0, -5},
           right_arm: {57, -14, -48},
           right_lower_arm: 57,
           right_hand: {-10, 63, 9}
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

  # The body winds up, with the staff level behind it.
  defsides StaffSpinCharge, StaffSpinChargeLeft do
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
           right_arm: {46, -7, -51},
           right_lower_arm: 62,
           right_hand: {-67, 61, 135}
         }},
        {1.0,
         %{
           torso: {4, 0, 44},
           head: {-3, 0, -42},
           right_arm: {44, -3, -51},
           right_lower_arm: 69,
           right_hand: {-97, 61, 179}
         }}
      ]
    }
  end

  # Once around on the feet, with the staff level and far out.
  defsides StaffSpin, StaffSpinLeft do
    %{
      length: 0.72,
      blend: 0.05,
      own_view: %{parts: [:right_arm, :left_arm], raise: 10},
      others: :move,
      look: :none,
      frames: [
        {0.0,
         %{
           torso: {4, 0, 44},
           head: {-3, 0, -42},
           right_arm: {44, -3, -51},
           right_lower_arm: 69,
           right_hand: {-97, 61, 179},
           root: 0,
           right_leg: {-8, 6},
           left_leg: {10, 6},
           left_lower_leg: -12
         }},
        {0.1,
         %{
           torso: {12, 0, 24},
           head: {-9, 0, -23},
           right_arm: {57, -13, -48},
           right_lower_arm: 46,
           right_hand: {-77, 62, 173},
           root: {0, 0, -60},
           right_leg: {10, 14},
           right_lower_leg: -24,
           left_leg: {-6, 14},
           left_lower_leg: -22
         }},
        {0.36,
         %{
           root: {0, 0, -218},
           right_leg: {-4, 14},
           right_lower_leg: -26,
           left_leg: {14, 14},
           left_lower_leg: -32
         }},
        {0.62,
         %{
           torso: {12, 0, 10},
           head: {-9, 0, -10},
           right_arm: {59, -17, -48},
           right_lower_arm: 40,
           right_hand: {-66, 65, 163},
           root: {0, 0, -360},
           right_leg: {8, 10},
           right_lower_leg: -16,
           left_leg: {-10, 10},
           left_lower_leg: -14
         }},
        {0.71,
         %{
           torso: {10, 0, -1},
           head: {-7, 0, 1},
           right_arm: {58, -20, -48},
           right_lower_arm: 36,
           right_hand: {-49, 65, 126}
         }},
        {0.8,
         %{
           torso: {6, 0, -10},
           head: {-4, 0, 10},
           right_arm: {54, -20, -49},
           right_lower_arm: 38,
           right_hand: {-49, 67, 94},
           root: {0, 0, -360},
           right_leg: 0,
           right_lower_leg: 0,
           left_leg: 0,
           left_lower_leg: 0
         }},
        {0.9,
         %{
           torso: {3, 0, -8},
           head: {-2, 0, 8},
           right_arm: {50, -15, -50},
           right_lower_arm: 49,
           right_hand: {-73, 72, 89}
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
  defsides StaffPassingSweep, StaffPassingSweepLeft do
    %{
      length: 0.54,
      blend: 0.05,
      own_view: %{parts: [:right_arm, :left_arm], raise: 10},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {12, 0, 46},
           head: {-9, 0, -44},
           right_arm: {48, -4, -50},
           right_lower_arm: 66,
           right_hand: {94, 116, -7}
         }},
        {0.053,
         %{
           torso: {16, 0, 16},
           head: {-12, 0, -15},
           right_arm: {53, -12, -49},
           right_lower_arm: 52,
           right_hand: {115, 111, -18}
         }},
        {0.107,
         %{
           torso: {19, 0, -9},
           head: {-14, 0, 9},
           right_arm: {59, -20, -47},
           right_lower_arm: 36,
           right_hand: {142, 109, -40}
         }},
        {0.16,
         %{
           torso: {20, 0, -28},
           head: {-15, 0, 27},
           right_arm: {66, -28, -44},
           right_lower_arm: 17,
           right_hand: {162, 111, -57}
         }},
        {0.32,
         %{
           torso: {18, 0, -60},
           head: {-14, 0, 57},
           right_arm: {69, -36, -41},
           right_lower_arm: 5,
           right_hand: {170, 115, -71}
         }},
        {0.44,
         %{
           torso: {18, 0, -61},
           head: {-14, 0, 58},
           right_arm: {69, -36, -41},
           right_lower_arm: 5,
           right_hand: {173, 116, -73}
         }},
        {0.58,
         %{
           torso: {14, 0, -44},
           head: {-11, 0, 42},
           right_arm: {69, -36, -41},
           right_lower_arm: 5,
           right_hand: {181, 115, -98}
         }},
        {0.72,
         %{
           torso: {8, 0, -20},
           head: {-6, 0, 19},
           right_arm: {58, -25, -47},
           right_lower_arm: 32,
           right_hand: {164, 110, -119}
         }},
        {0.86,
         %{
           torso: {4, 0, -8},
           head: {-3, 0, 7},
           right_arm: {52, -17, -50},
           right_lower_arm: 47,
           right_hand: {134, 107, -116}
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

  # The long end comes down ahead, ready to be planted.
  defsides VaultCharge, VaultChargeLeft do
    %{
      length: 0.3,
      blend: 0.08,
      own_view: %{parts: [:right_arm], raise: 16},
      others: :move,
      look: :none,
      frames: [
        {0.0,
         %{
           torso: {6, 0},
           head: {-4, 0},
           right_arm: {33, 30, -37},
           right_lower_arm: 75,
           right_hand: {-34, -15, 67},
           left_arm: {-24, 20},
           left_lower_arm: 50
         }},
        {1.0,
         %{
           torso: {10, 0, -6},
           head: {-8, 0, 6},
           right_arm: {21, 39, -28},
           right_lower_arm: 85,
           right_hand: {-68, -34, 34},
           left_arm: {-24, 20},
           left_lower_arm: 50
         }}
      ]
    }
  end

  # The staff stands on the ground, and the body flies over it with both feet ahead.
  defsides StaffVault, StaffVaultLeft do
    %{
      length: 0.86,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: -34},
      others: :move,
      look: :none,
      frames: [
        {0.0,
         %{
           torso: {10, 0, -6},
           head: {-8, 0, 6},
           right_arm: {21, 39, -28},
           right_lower_arm: 85,
           right_hand: {-68, -34, 34},
           left_arm: {-30, 48},
           left_lower_arm: 24,
           root: {0, 0}
         }},
        {0.13,
         %{
           torso: {2, 0},
           head: {18, 0},
           right_arm: {36, 43, -24},
           right_lower_arm: 96,
           right_hand: {-164, -38, -35},
           left_arm: {-30, 48},
           left_lower_arm: 24,
           root: {-22, 0},
           right_leg: {62, 4},
           right_lower_leg: -70,
           left_leg: {50, 4},
           left_lower_leg: -76
         }},
        {0.3,
         %{
           torso: {-4, 0, 4},
           head: {43, 0, -4},
           right_arm: {30, 47, -18},
           right_lower_arm: 104,
           right_hand: {-200, -1, -55},
           left_arm: {-30, 48},
           left_lower_arm: 24,
           root: {-44, 0},
           right_leg: {70, 4},
           right_lower_leg: -4,
           left_leg: {60, 4},
           left_lower_leg: -8
         }},
        {0.5,
         %{
           torso: {-4, 0, 4},
           head: {43, 0, -4},
           right_arm: {25, 45, -18},
           right_lower_arm: 102,
           right_hand: {-198, -2, -53},
           left_arm: {-30, 48},
           left_lower_arm: 24,
           root: {-44, 0},
           right_leg: {70, 4},
           right_lower_leg: -6,
           left_leg: {60, 4},
           left_lower_leg: -10
         }},
        {0.64,
         %{
           torso: {4, 0, 2},
           head: {21, 0, -2},
           right_arm: {19, 40, -26},
           right_lower_arm: 92,
           right_hand: {-135, -44, -17},
           left_arm: {-30, 48},
           left_lower_arm: 24,
           root: {-27, 0}
         }},
        {0.78,
         %{
           torso: {12, 0},
           head: {-4, 0},
           right_arm: {31, 31, -36},
           right_lower_arm: 75,
           right_hand: {-44, -15, 45},
           left_arm: {10, 24},
           left_lower_arm: 40,
           root: {-6, 0},
           right_leg: {24, 4},
           right_lower_leg: -34,
           left_leg: {-6, 4},
           left_lower_leg: -30
         }},
        {0.89,
         %{
           torso: {9, 0},
           head: {-5, 0},
           right_arm: {40, 20, -44},
           right_lower_arm: 74,
           right_hand: {-45, 23, 54},
           left_arm: {-30, 48},
           left_lower_arm: 24,
           root: {-2, 0}
         }},
        {1.0,
         %{
           torso: {0, 0},
           head: {0, 0},
           right_arm: {48, -10, -50},
           right_lower_arm: 58,
           right_hand: {-82, 75, 76},
           left_arm: {34, 10},
           left_lower_arm: 60,
           root: {0, 0},
           right_leg: 0,
           right_lower_leg: 0,
           left_leg: 0,
           left_lower_leg: 0
         }}
      ]
    }
  end

  # Down ahead from above the shoulder.
  defsides FallingStaffStrike, FallingStaffStrikeLeft do
    %{
      length: 0.5,
      blend: 0.05,
      own_view: %{parts: [:right_arm, :left_arm], raise: 14},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-6, 0, 10},
           head: {4, 0, -10},
           right_arm: {97, -17, -44},
           right_lower_arm: 54,
           right_hand: {-3, 37, 36}
         }},
        {0.053,
         %{
           torso: {7, 0, -14},
           head: {-6, 0, 13},
           right_arm: {78, -21, -43},
           right_lower_arm: 43,
           right_hand: {-28, 45, 27}
         }},
        {0.107,
         %{
           torso: {18, 0, -34},
           head: {-14, 0, 32},
           right_arm: {66, -23, -45},
           right_lower_arm: 31,
           right_hand: {-71, 49, 70}
         }},
        {0.16,
         %{
           torso: {24, 0, -44},
           head: {-18, 0, 42},
           right_arm: {66, -29, -44},
           right_lower_arm: 12,
           right_hand: {-80, 39, 93}
         }},
        {0.4,
         %{
           torso: {28, 0, -52},
           head: {-21, 0, 49},
           right_arm: {63, -32, -44},
           right_lower_arm: 5,
           right_hand: {-80, 31, 102}
         }},
        {0.565,
         %{
           torso: {22, 0, -37},
           head: {-16, 0, 35},
           right_arm: {62, -31, -45},
           right_lower_arm: 9,
           right_hand: {-78, 51, 99}
         }},
        {0.73,
         %{
           torso: {12, 0, -16},
           head: {-9, 0, 15},
           right_arm: {52, -20, -49},
           right_lower_arm: 39,
           right_hand: {-84, 72, 92}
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
  defsides StaffSlamCharge, StaffSlamChargeLeft do
    %{
      length: 0.25,
      blend: 0.08,
      own_view: %{parts: [:right_arm, :left_arm], raise: -20},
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
  defsides StaffSlam, StaffSlamLeft do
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
        {0.058,
         %{
           torso: {-3, 0, 6},
           head: {2, 0, -6},
           right_arm: {98, -24, -41},
           right_lower_arm: 46,
           right_hand: {-4, 33, 33}
         }},
        {0.117,
         %{
           torso: {11, 0, 4},
           head: {-8, 0, -4},
           right_arm: {78, -28, -41},
           right_lower_arm: 41,
           right_hand: {-15, 27, 25}
         }},
        {0.175,
         %{
           torso: {23, 0, 3},
           head: {-17, 0, -3},
           right_arm: {69, -32, -43},
           right_lower_arm: 22,
           right_hand: {-23, 26, 33}
         }},
        {0.233,
         %{
           torso: {33, 0, 1},
           head: {-25, 0, -1},
           right_arm: {64, -35, -43},
           right_lower_arm: 5,
           right_hand: {-30, 21, 44}
         }},
        {0.292,
         %{
           torso: {40, 0},
           head: {-30, 0},
           right_arm: {57, -33, -47},
           right_lower_arm: 5,
           right_hand: {-37, 13, 52}
         }},
        {0.35,
         %{
           torso: {42, 0},
           head: {-32, 0},
           right_arm: {54, -33, -48},
           right_lower_arm: 5,
           right_hand: {-40, 9, 55}
         }},
        {1.0,
         %{
           torso: {42, 0},
           head: {-32, 0},
           right_arm: {54, -33, -48},
           right_lower_arm: 5,
           right_hand: {-42, 6, 56}
         }}
      ]
    }
  end

  # Close to the ground at the feet.
  defsides LowStaffSweep, LowStaffSweepLeft do
    %{
      length: 0.52,
      blend: 0.05,
      own_view: %{parts: [:right_arm, :left_arm], raise: 8},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {28, 0, 42},
           head: {7, 0, -40},
           right_arm: {43, -6, -51},
           right_lower_arm: 56,
           right_hand: {98, 115, -17}
         }},
        {0.057,
         %{
           torso: {32, 0, 15},
           head: {3, 0, -15},
           right_arm: {53, -18, -49},
           right_lower_arm: 28,
           right_hand: {123, 124, -18}
         }},
        {0.113,
         %{
           torso: {35, 0, -8},
           head: {0, 0, 7},
           right_arm: {61, -28, -46},
           right_lower_arm: 5,
           right_hand: {142, 128, -21}
         }},
        {0.17,
         %{
           torso: {36, 0, -26},
           head: {-1, 0, 25},
           right_arm: {61, -30, -45},
           right_lower_arm: 5,
           right_hand: {146, 130, -23}
         }},
        {0.32,
         %{
           torso: {36, 0, -58},
           head: {-1, 0, 55},
           right_arm: {61, -34, -45},
           right_lower_arm: 5,
           right_hand: {146, 126, -27}
         }},
        {0.44,
         %{
           torso: {36, 0, -59},
           head: {-1, 0, 56},
           right_arm: {61, -34, -45},
           right_lower_arm: 5,
           right_hand: {147, 127, -28}
         }},
        {0.58,
         %{
           torso: {28, 0, -43},
           head: {7, 0, 41},
           right_arm: {63, -34, -44},
           right_lower_arm: 5,
           right_hand: {159, 122, -67}
         }},
        {0.72,
         %{
           torso: {16, 0, -20},
           head: {19, 0, 19},
           right_arm: {60, -29, -46},
           right_lower_arm: 18,
           right_hand: {153, 121, -106}
         }},
        {0.86,
         %{
           torso: {8, 0, -8},
           head: {27, 0, 8},
           right_arm: {51, -19, -50},
           right_lower_arm: 39,
           right_hand: {119, 127, -109}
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

  # Low and far to the side.
  defsides StaffFlickCharge, StaffFlickChargeLeft do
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
           right_arm: {43, -12, -52},
           right_lower_arm: 45,
           right_hand: {-58, 59, 149}
         }},
        {1.0,
         %{
           torso: {34, 0, 32},
           head: {1, 0, -30},
           right_arm: {35, -2, -53},
           right_lower_arm: 63,
           right_hand: {-126, 69, 231}
         }}
      ]
    }
  end

  # The long end flicks up from the ground.
  defsides StaffFlick, StaffFlickLeft do
    %{
      length: 0.66,
      blend: 0.05,
      own_view: %{parts: [:right_arm, :left_arm], raise: -4},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {34, 0, 32},
           head: {1, 0, -30},
           right_arm: {35, -2, -53},
           right_lower_arm: 63,
           right_hand: {-126, 69, 231}
         }},
        {0.047,
         %{
           torso: {33, 0, 2},
           head: {2, 0, -2},
           right_arm: {46, -12, -51},
           right_lower_arm: 48,
           right_hand: {-75, 75, 193}
         }},
        {0.093,
         %{
           torso: {32, 0, -22},
           head: {3, 0, 21},
           right_arm: {56, -22, -48},
           right_lower_arm: 29,
           right_hand: {-33, 72, 166}
         }},
        {0.14,
         %{
           torso: {30, 0, -36},
           head: {5, 0, 34},
           right_arm: {66, -30, -44},
           right_lower_arm: 13,
           right_hand: {-13, 71, 161}
         }},
        {0.21,
         %{
           torso: {23, 0, -46},
           head: {12, 0, 43},
           right_arm: {74, -33, -41},
           right_lower_arm: 13,
           right_hand: {49, 69, 104}
         }},
        {0.28,
         %{
           torso: {18, 0, -50},
           head: {17, 0, 48},
           right_arm: {77, -36, -39},
           right_lower_arm: 16,
           right_hand: {70, 50, 83}
         }},
        {0.42,
         %{
           torso: {18, 0, -51},
           head: {17, 0, 48},
           right_arm: {78, -36, -38},
           right_lower_arm: 17,
           right_hand: {69, 44, 82}
         }},
        {0.536,
         %{
           torso: {17, 0, -49},
           head: {18, 0, 46},
           right_arm: {79, -37, -38},
           right_lower_arm: 15,
           right_hand: {64, 45, 82}
         }},
        {0.652,
         %{
           torso: {15, 0, -42},
           head: {20, 0, 40},
           right_arm: {81, -37, -37},
           right_lower_arm: 8,
           right_hand: {47, 48, 82}
         }},
        {0.768,
         %{
           torso: {11, 0, -32},
           head: {24, 0, 30},
           right_arm: {76, -35, -40},
           right_lower_arm: 9,
           right_hand: {13, 49, 85}
         }},
        {0.884,
         %{
           torso: {6, 0, -18},
           head: {29, 0, 17},
           right_arm: {60, -24, -47},
           right_lower_arm: 29,
           right_hand: {-36, 46, 81}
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

  # The end goes straight at the chest.
  defsides StaffPoke, StaffPokeLeft do
    %{
      length: 0.46,
      blend: 0.05,
      own_view: %{parts: [:right_arm, :left_arm], raise: 12},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {6, 0, -14},
           head: {-4, 0, 13},
           right_arm: {44, -10, -52},
           right_lower_arm: 56,
           right_hand: {-86, 45, 108}
         }},
        {0.08,
         %{
           torso: {18, 0, -40},
           head: {-14, 0, 38},
           right_arm: {71, -30, -43},
           right_lower_arm: 5,
           right_hand: {-60, 48, 98}
         }},
        {0.16,
         %{
           torso: {24, 0, -52},
           head: {-18, 0, 49},
           right_arm: {74, -30, -42},
           right_lower_arm: 5,
           right_hand: {-61, 48, 92}
         }},
        {0.36,
         %{
           torso: {24, 0, -52},
           head: {-18, 0, 49},
           right_arm: {74, -30, -42},
           right_lower_arm: 5,
           right_hand: {-61, 48, 92}
         }},
        {0.68,
         %{
           torso: {8, 0, -14},
           head: {-6, 0, 13},
           right_arm: {48, -15, -51},
           right_lower_arm: 46,
           right_hand: {-74, 56, 90}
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

  # Low and far to the side.
  defsides StaffRiseCharge, StaffRiseChargeLeft do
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
           right_arm: {43, -11, -52},
           right_lower_arm: 47,
           right_hand: {-53, 65, 164}
         }},
        {1.0,
         %{
           torso: {20, 0, 38},
           head: {-15, 0, -36},
           right_arm: {36, -4, -53},
           right_lower_arm: 59,
           right_hand: {-100, 66, 237}
         }}
      ]
    }
  end

  # Up from the ground, with the body rising behind it.
  defsides StaffRise, StaffRiseLeft do
    %{
      length: 0.7,
      blend: 0.05,
      own_view: %{parts: [:right_arm, :left_arm], raise: -4},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {20, 0, 38},
           head: {-15, 0, -36},
           right_arm: {36, -4, -53},
           right_lower_arm: 59,
           right_hand: {-100, 66, 237}
         }},
        {0.047,
         %{
           torso: {19, 0, 6},
           head: {-14, 0, -6},
           right_arm: {45, -13, -51},
           right_lower_arm: 46,
           right_hand: {-60, 82, 199}
         }},
        {0.093,
         %{
           torso: {17, 0, -19},
           head: {-13, 0, 18},
           right_arm: {56, -22, -48},
           right_lower_arm: 30,
           right_hand: {19, 77, 123}
         }},
        {0.14,
         %{
           torso: {14, 0, -34},
           head: {-10, 0, 32},
           right_arm: {65, -29, -44},
           right_lower_arm: 17,
           right_hand: {35, 71, 112}
         }},
        {0.21,
         %{
           torso: {4, 0, -45},
           head: {-3, 0, 43},
           right_arm: {74, -33, -41},
           right_lower_arm: 20,
           right_hand: {60, 55, 84}
         }},
        {0.28,
         %{
           torso: {-4, 0, -50},
           head: {3, 0, 48},
           right_arm: {85, -38, -35},
           right_lower_arm: 16,
           right_hand: {66, 34, 80}
         }},
        {0.42,
         %{
           torso: {-6, 0, -51},
           head: {4, 0, 48},
           right_arm: {90, -40, -32},
           right_lower_arm: 12,
           right_hand: {65, 28, 81}
         }},
        {0.536,
         %{
           torso: {-6, 0, -49},
           head: {4, 0, 46},
           right_arm: {90, -40, -33},
           right_lower_arm: 12,
           right_hand: {61, 29, 77}
         }},
        {0.652,
         %{
           torso: {-6, 0, -42},
           head: {4, 0, 40},
           right_arm: {86, -38, -35},
           right_lower_arm: 13,
           right_hand: {48, 33, 68}
         }},
        {0.768,
         %{
           torso: {-5, 0, -32},
           head: {3, 0, 30},
           right_arm: {77, -33, -40},
           right_lower_arm: 23,
           right_hand: {26, 42, 55}
         }},
        {0.884,
         %{
           torso: {-3, 0, -18},
           head: {2, 0, 17},
           right_arm: {63, -22, -46},
           right_lower_arm: 40,
           right_hand: {-7, 58, 46}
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

  # Short and straight ahead over the ground.
  defsides LowStaffPoke, LowStaffPokeLeft do
    %{
      length: 0.46,
      blend: 0.05,
      own_view: %{parts: [:right_arm, :left_arm], raise: 6},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-22, 4, 12},
           head: {-58, 8, -10},
           right_arm: {87, -23, -42},
           right_lower_arm: 40,
           right_hand: {-6, 10, 48}
         }},
        {0.17,
         %{
           torso: {-34, -4, -6},
           head: {-46, -2, 7},
           right_arm: {111, -21, -44},
           right_lower_arm: 5,
           right_hand: {-11, 2, 70}
         }},
        {0.38,
         %{
           torso: {-34, -4, -6},
           head: {-46, -2, 7},
           right_arm: {111, -21, -44},
           right_lower_arm: 5,
           right_hand: {-11, 2, 70}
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

  # Both hands draw the staff back beside the chest.
  defsides LongStaffPokeCharge, LongStaffPokeChargeLeft do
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
           right_arm: {89, -17, -44},
           right_lower_arm: 45,
           right_hand: {-9, 15, 64}
         }},
        {1.0,
         %{
           torso: {-14, 8, 26},
           head: {-65, 20, -18},
           right_arm: {77, -26, -42},
           right_lower_arm: 47,
           right_hand: {6, 2, 39}
         }}
      ]
    }
  end

  # Both arms drive the end ahead.
  defsides LongStaffPoke, LongStaffPokeLeft do
    %{
      length: 0.62,
      blend: 0.05,
      own_view: %{parts: [:right_arm, :left_arm], raise: 8},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-14, 8, 26},
           head: {-65, 20, -18},
           right_arm: {77, -26, -42},
           right_lower_arm: 47,
           right_hand: {6, 2, 39}
         }},
        {0.15,
         %{
           torso: {-42, -10, -10},
           head: {-39, 2, 14},
           right_arm: {107, -17, -46},
           right_lower_arm: 5,
           right_hand: {-14, 0, 78}
         }},
        {0.44,
         %{
           torso: {-42, -10, -10},
           head: {-39, 2, 14},
           right_arm: {107, -17, -46},
           right_lower_arm: 5,
           right_hand: {-14, 0, 78}
         }},
        {0.74,
         %{
           torso: {-26, 0},
           head: {-54, 0},
           right_arm: {109, -28, -39},
           right_lower_arm: 5,
           right_hand: {1, 17, 68}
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
  defsides RopeStaffSweep, RopeStaffSweepLeft do
    %{
      length: 0.52,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 12},
      others: :move,
      touching: :nothing,
      frames: [
        {0.0,
         %{
           torso: {0, 0, 34},
           head: {0, 0, -32},
           right_arm: {31, 50, -14},
           right_lower_arm: 100,
           right_hand: {-56, 26, 109},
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
           right_arm: {55, 29, -39},
           right_lower_arm: 68,
           right_hand: {-50, 31, 124},
           left_arm: {186, 4},
           left_lower_arm: 12
         }},
        {0.113,
         %{
           torso: {10, 0, -17},
           head: {-7, 0, 16},
           right_arm: {74, 1, -47},
           right_lower_arm: 14,
           right_hand: {-24, 33, 129},
           left_arm: {186, 4},
           left_lower_arm: 12
         }},
        {0.17,
         %{
           torso: {12, 0, -34},
           head: {-9, 0, 32},
           right_arm: {75, -7, -46},
           right_lower_arm: 5,
           right_hand: {-20, 34, 130},
           left_arm: {186, 4},
           left_lower_arm: 12
         }},
        {0.32,
         %{
           torso: {14, 0, -60},
           head: {-10, 0, 57},
           right_arm: {69, -15, -46},
           right_lower_arm: 5,
           right_hand: {-20, 37, 131},
           left_arm: {186, 4},
           left_lower_arm: 12
         }},
        {0.44,
         %{
           torso: {14, 0, -61},
           head: {-10, 0, 58},
           right_arm: {69, -15, -46},
           right_lower_arm: 5,
           right_hand: {-20, 35, 131},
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

  # The body turns away on the rope with the staff far out behind.
  defsides RopeStaffSpinCharge, RopeStaffSpinChargeLeft do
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
           right_arm: {42, 42, -28},
           right_lower_arm: 81,
           right_hand: {-53, 29, 107},
           left_arm: {186, 4},
           left_lower_arm: 12,
           left_leg: {34, 5},
           left_lower_leg: -52,
           right_leg: {8, 5},
           right_lower_leg: -34
         }},
        {1.0,
         %{
           torso: {-4, 0, 36},
           head: {3, 0, -34},
           right_arm: {40, 47, -21},
           right_lower_arm: 92,
           right_hand: {-67, 28, 137},
           left_arm: {186, 4},
           left_lower_arm: 12
         }}
      ]
    }
  end

  # The whole body goes once around its rope behind the staff.
  defsides RopeStaffSpin, RopeStaffSpinLeft do
    %{
      length: 0.7,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 10},
      touching: :nothing,
      look: :none,
      frames: [
        {0.0,
         %{
           torso: {-4, 0, 36},
           head: {3, 0, -34},
           right_arm: {40, 47, -21},
           right_lower_arm: 92,
           right_hand: {-67, 28, 137},
           left_arm: {186, 4},
           left_lower_arm: 12,
           left_leg: {34, 5},
           left_lower_leg: -52,
           right_leg: {8, 5},
           right_lower_leg: -34,
           root: 0
         }},
        {0.14,
         %{
           torso: {8, 0, 8},
           head: {-6, 0, -8},
           right_arm: {56, 28, -40},
           right_lower_arm: 57,
           right_hand: {-57, 40, 158},
           left_arm: {186, 4},
           left_lower_arm: 12,
           root: {0, 0, -60}
         }},
        {0.7,
         %{
           torso: {8, 0, -16},
           head: {-6, 0, 15},
           right_arm: {66, 14, -45},
           right_lower_arm: 35,
           right_hand: {-46, 42, 154},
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
