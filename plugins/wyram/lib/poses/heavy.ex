defmodule Wyram.Poses.Heavy do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :pose
  import Wyram.Poses.Sides

  # Attacks with a two-handed hammer that the right hand leads, and mirrored for the left one. The other
  # arm is on none of them, because it follows the haft by itself. On the rope that hand holds the rope.
  # The head is there about 0.12 seconds after the click, and then it takes long to come back.
  # Many frames lie on one curve, which keeps the hands at the haft between them.
  # In a slide the hips already lean 35 degrees back.

  # From behind the right shoulder all the way across.
  defsides HammerSwing, HammerSwingLeft do
    %{
      length: 0.8,
      blend: 0.06,
      own_view: %{parts: [:right_arm, :left_arm], raise: 8},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {2, 0, 48},
           head: {-2, 0, -46},
           right_arm: {42, -4, -51},
           right_lower_arm: 64,
           right_hand: {103, 104, -28}
         }},
        {0.04,
         %{
           torso: {6, 0, 22},
           head: {-5, 0, -21},
           right_arm: {47, -11, -51},
           right_lower_arm: 49,
           right_hand: {131, 109, -38}
         }},
        {0.08,
         %{
           torso: {10, 0},
           head: {-8, 0},
           right_arm: {53, -20, -49},
           right_lower_arm: 30,
           right_hand: {160, 114, -53}
         }},
        {0.12,
         %{
           torso: {13, 0, -17},
           head: {-10, 0, 16},
           right_arm: {63, -32, -45},
           right_lower_arm: 5,
           right_hand: {186, 124, -65}
         }},
        {0.16,
         %{
           torso: {14, 0, -28},
           head: {-10, 0, 27},
           right_arm: {62, -34, -44},
           right_lower_arm: 5,
           right_hand: {192, 138, -74}
         }},
        {0.23,
         %{
           torso: {14, 0, -39},
           head: {-10, 0, 37},
           right_arm: {60, -40, -44},
           right_lower_arm: 5,
           right_hand: {197, 169, -83}
         }},
        {0.3,
         %{
           torso: {14, 0, -44},
           head: {-10, 0, 42},
           right_arm: {57, -44, -44},
           right_lower_arm: 5,
           right_hand: {197, 189, -86}
         }},
        {0.42,
         %{
           torso: {14, 0, -45},
           head: {-10, 0, 43},
           right_arm: {56, -45, -44},
           right_lower_arm: 5,
           right_hand: {197, 195, -86}
         }},
        {0.56,
         %{
           torso: {11, 0, -32},
           head: {-8, 0, 30},
           right_arm: {60, -43, -43},
           right_lower_arm: 5,
           right_hand: {203, 184, -104}
         }},
        {0.7,
         %{
           torso: {6, 0, -14},
           head: {-4, 0, 13},
           right_arm: {66, -39, -42},
           right_lower_arm: 5,
           right_hand: {202, 157, -129}
         }},
        {0.85,
         %{
           torso: {3, 0, -5},
           head: {-2, 0, 5},
           right_arm: {58, -25, -47},
           right_lower_arm: 29,
           right_hand: {175, 129, -139}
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

  # The next one comes back from the left.
  defsides HammerSwingBack, HammerSwingBackLeft do
    %{
      length: 0.8,
      blend: 0.06,
      own_view: %{parts: [:right_arm, :left_arm], raise: 8},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {4, 0, -44},
           head: {-3, 0, 42},
           right_arm: {64, -43, -41},
           right_lower_arm: 5,
           right_hand: {19, 30, -68}
         }},
        {0.053,
         %{
           torso: {9, 0, -20},
           head: {-7, 0, 19},
           right_arm: {64, -38, -43},
           right_lower_arm: 5,
           right_hand: {15, 41, -70}
         }},
        {0.107,
         %{
           torso: {13, 0, -1},
           head: {-9, 0},
           right_arm: {63, -34, -44},
           right_lower_arm: 5,
           right_hand: {7, 55, -62}
         }},
        {0.16,
         %{
           torso: {14, 0, 14},
           head: {-10, 0, -13},
           right_arm: {62, -30, -45},
           right_lower_arm: 5,
           right_hand: {-22, 67, -31}
         }},
        {0.213,
         %{
           torso: {13, 0, 25},
           head: {-10, 0, -24},
           right_arm: {46, -12, -51},
           right_lower_arm: 45,
           right_hand: {-103, 64, 30}
         }},
        {0.267,
         %{
           torso: {13, 0, 34},
           head: {-9, 0, -32},
           right_arm: {35, -1, -53},
           right_lower_arm: 66,
           right_hand: {-142, 44, 57}
         }},
        {0.32,
         %{
           torso: {12, 0, 38},
           head: {-9, 0, -36},
           right_arm: {31, 2, -54},
           right_lower_arm: 74,
           right_hand: {-154, 31, 63}
         }},
        {0.44,
         %{
           torso: {12, 0, 39},
           head: {-9, 0, -37},
           right_arm: {30, 3, -54},
           right_lower_arm: 75,
           right_hand: {-157, 27, 64}
         }},
        {0.58,
         %{
           torso: {10, 0, 29},
           head: {-7, 0, -27},
           right_arm: {35, 0, -53},
           right_lower_arm: 73,
           right_hand: {-161, 42, 87}
         }},
        {0.72,
         %{
           torso: {6, 0, 14},
           head: {-4, 0, -13},
           right_arm: {42, -5, -51},
           right_lower_arm: 67,
           right_hand: {-157, 65, 112}
         }},
        {0.86,
         %{
           torso: {3, 0, 6},
           head: {-2, 0, -6},
           right_arm: {45, -7, -51},
           right_lower_arm: 63,
           right_hand: {-128, 74, 103}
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

  # The hammer goes up over the right shoulder.
  defsides HammerCharge, HammerChargeLeft do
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
           right_arm: {80, -20, -44},
           right_lower_arm: 57,
           right_hand: {8, 34, 21}
         }},
        {0.5,
         %{
           torso: {-5, 0, 19},
           head: {4, 0, -18},
           right_arm: {93, -16, -44},
           right_lower_arm: 58,
           right_hand: {9, 39, 38}
         }},
        {1.0,
         %{
           torso: {-10, 0, 22},
           head: {8, 0, -21},
           right_arm: {109, -11, -49},
           right_lower_arm: 54,
           right_hand: {1, 52, 68}
         }}
      ]
    }
  end

  # Down in front with the whole body.
  defsides OverheadSmash, OverheadSmashLeft do
    %{
      length: 0.95,
      blend: 0.05,
      own_view: %{parts: [:right_arm, :left_arm], raise: 18},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-10, 0, 22},
           head: {8, 0, -21},
           right_arm: {109, -11, -49},
           right_lower_arm: 54,
           right_hand: {1, 52, 68}
         }},
        {0.03,
         %{
           torso: {7, 0, 9},
           head: {-5, 0, -9},
           right_arm: {86, -23, -42},
           right_lower_arm: 48,
           right_hand: {4, 29, 26}
         }},
        {0.06,
         %{
           torso: {20, 0, -1},
           head: {-15, 0, 1},
           right_arm: {75, -27, -42},
           right_lower_arm: 31,
           right_hand: {-10, 36, 23}
         }},
        {0.09,
         %{
           torso: {29, 0, -8},
           head: {-22, 0, 7},
           right_arm: {75, -34, -40},
           right_lower_arm: 5,
           right_hand: {-20, 40, 40}
         }},
        {0.12,
         %{
           torso: {34, 0, -10},
           head: {-26, 0, 10},
           right_arm: {69, -33, -42},
           right_lower_arm: 5,
           right_hand: {-33, 35, 52}
         }},
        {0.17,
         %{
           torso: {36, 0, -10},
           head: {-27, 0, 10},
           right_arm: {65, -33, -43},
           right_lower_arm: 5,
           right_hand: {-39, 27, 57}
         }},
        {0.42,
         %{
           torso: {36, 0, -10},
           head: {-27, 0, 10},
           right_arm: {65, -33, -44},
           right_lower_arm: 5,
           right_hand: {-40, 25, 58}
         }},
        {0.57,
         %{
           torso: {27, 0, -5},
           head: {-20, 0, 5},
           right_arm: {65, -33, -43},
           right_lower_arm: 5,
           right_hand: {-27, 38, 51}
         }},
        {0.72,
         %{
           torso: {14, 0},
           head: {-10, 0},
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

  # Across, carried by the run.
  defsides RunningSwing, RunningSwingLeft do
    %{
      length: 0.8,
      blend: 0.06,
      own_view: %{parts: [:right_arm, :left_arm], raise: 8},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {10, 0, 50},
           head: {-8, 0, -48},
           right_arm: {41, -3, -51},
           right_lower_arm: 65,
           right_hand: {84, 112, 5}
         }},
        {0.04,
         %{
           torso: {15, 0, 25},
           head: {-11, 0, -23},
           right_arm: {47, -10, -51},
           right_lower_arm: 53,
           right_hand: {117, 109, -15}
         }},
        {0.08,
         %{
           torso: {20, 0, 2},
           head: {-15, 0, -2},
           right_arm: {53, -18, -49},
           right_lower_arm: 39,
           right_hand: {161, 110, -53}
         }},
        {0.12,
         %{
           torso: {23, 0, -16},
           head: {-17, 0, 15},
           right_arm: {62, -29, -45},
           right_lower_arm: 15,
           right_hand: {192, 122, -77}
         }},
        {0.16,
         %{
           torso: {24, 0, -28},
           head: {-18, 0, 27},
           right_arm: {66, -35, -43},
           right_lower_arm: 5,
           right_hand: {199, 138, -86}
         }},
        {0.213,
         %{
           torso: {23, 0, -39},
           head: {-18, 0, 37},
           right_arm: {64, -40, -42},
           right_lower_arm: 5,
           right_hand: {197, 164, -92}
         }},
        {0.267,
         %{
           torso: {23, 0, -46},
           head: {-17, 0, 44},
           right_arm: {60, -45, -42},
           right_lower_arm: 5,
           right_hand: {195, 189, -95}
         }},
        {0.32,
         %{
           torso: {22, 0, -50},
           head: {-16, 0, 48},
           right_arm: {58, -47, -42},
           right_lower_arm: 5,
           right_hand: {194, 203, -96}
         }},
        {0.44,
         %{
           torso: {22, 0, -51},
           head: {-16, 0, 48},
           right_arm: {57, -47, -43},
           right_lower_arm: 5,
           right_hand: {195, 211, -96}
         }},
        {0.58,
         %{
           torso: {16, 0, -36},
           head: {-12, 0, 34},
           right_arm: {61, -45, -41},
           right_lower_arm: 5,
           right_hand: {207, 194, -112}
         }},
        {0.72,
         %{
           torso: {8, 0, -16},
           head: {-6, 0, 15},
           right_arm: {67, -39, -41},
           right_lower_arm: 5,
           right_hand: {207, 159, -134}
         }},
        {0.86,
         %{
           torso: {3, 0, -6},
           head: {-3, 0, 6},
           right_arm: {58, -25, -47},
           right_lower_arm: 29,
           right_hand: {178, 129, -142}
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

  # Upright at the shoulder, and the body leans into the run.
  defsides RamCharge, RamChargeLeft do
    %{
      length: 0.25,
      blend: 0.15,
      own_view: %{parts: [:right_arm, :left_arm], raise: 2},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {12, 0, 22},
           head: {-9, 0, -21},
           right_arm: {52, -17, -50},
           right_lower_arm: 79,
           right_hand: {55, 25, -8}
         }},
        {1.0,
         %{
           torso: {14, 0, 22},
           head: {-10, 0, -21},
           right_arm: {50, -17, -50},
           right_lower_arm: 78,
           right_hand: {56, 24, -9}
         }}
      ]
    }
  end

  # The run drives the head of the hammer into the target.
  defsides Ram, RamLeft do
    %{
      length: 0.7,
      blend: 0.05,
      own_view: %{parts: [:right_arm, :left_arm], raise: 8},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {14, 0, 22},
           head: {-10, 0, -21},
           right_arm: {50, -17, -50},
           right_lower_arm: 78,
           right_hand: {56, 24, -9}
         }},
        {0.035,
         %{
           torso: {23, 0, 14},
           head: {-17, 0, -13},
           right_arm: {56, -20, -48},
           right_lower_arm: 66,
           right_hand: {38, 31, -10}
         }},
        {0.07,
         %{
           torso: {30, 0, 6},
           head: {-22, 0, -6},
           right_arm: {62, -23, -46},
           right_lower_arm: 52,
           right_hand: {20, 40, -3}
         }},
        {0.105,
         %{
           torso: {38, 0, -4},
           head: {-28, 0, 4},
           right_arm: {72, -29, -43},
           right_lower_arm: 23,
           right_hand: {-6, 47, 22}
         }},
        {0.14,
         %{
           torso: {42, 0, -10},
           head: {-32, 0, 10},
           right_arm: {78, -33, -39},
           right_lower_arm: 5,
           right_hand: {-21, 44, 41}
         }},
        {0.44,
         %{
           torso: {42, 0, -10},
           head: {-32, 0, 10},
           right_arm: {78, -33, -39},
           right_lower_arm: 5,
           right_hand: {-21, 44, 41}
         }},
        {0.74,
         %{
           torso: {16, 0},
           head: {-12, 0},
           right_arm: {59, -25, -47},
           right_lower_arm: 29,
           right_hand: {-11, 58, 31}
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
  defsides HammerChop, HammerChopLeft do
    %{
      length: 0.75,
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
           torso: {6, 0, 5},
           head: {-4, 0, -5},
           right_arm: {82, -24, -42},
           right_lower_arm: 46,
           right_hand: {-7, 30, 26}
         }},
        {0.08,
         %{
           torso: {17, 0, -2},
           head: {-12, 0, 2},
           right_arm: {71, -27, -43},
           right_lower_arm: 29,
           right_hand: {-24, 33, 33}
         }},
        {0.12,
         %{
           torso: {25, 0, -8},
           head: {-18, 0, 7},
           right_arm: {68, -33, -42},
           right_lower_arm: 5,
           right_hand: {-33, 29, 51}
         }},
        {0.16,
         %{
           torso: {28, 0, -10},
           head: {-21, 0, 10},
           right_arm: {63, -33, -44},
           right_lower_arm: 5,
           right_hand: {-40, 24, 58}
         }},
        {0.36,
         %{
           torso: {30, 0, -10},
           head: {-22, 0, 10},
           right_arm: {61, -32, -45},
           right_lower_arm: 5,
           right_hand: {-42, 20, 60}
         }},
        {0.54,
         %{
           torso: {23, 0, -5},
           head: {-17, 0, 5},
           right_arm: {64, -33, -44},
           right_lower_arm: 5,
           right_hand: {-27, 36, 52}
         }},
        {0.72,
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
  defsides GroundSmashCharge, GroundSmashChargeLeft do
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

  # Straight into the ground. The end holds until then.
  defsides GroundSmash, GroundSmashLeft do
    %{
      length: 0.35,
      blend: 0.05,
      own_view: %{parts: [:right_arm, :left_arm], raise: 36},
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
           right_arm: {95, -24, -41},
           right_lower_arm: 49,
           right_hand: {-4, 33, 32}
         }},
        {0.117,
         %{
           torso: {10, 0, 4},
           head: {-7, 0, -4},
           right_arm: {74, -27, -43},
           right_lower_arm: 45,
           right_hand: {-16, 28, 25}
         }},
        {0.175,
         %{
           torso: {21, 0, 3},
           head: {-16, 0, -3},
           right_arm: {64, -31, -44},
           right_lower_arm: 24,
           right_hand: {-24, 27, 33}
         }},
        {0.233,
         %{
           torso: {31, 0, 1},
           head: {-23, 0, -1},
           right_arm: {59, -35, -45},
           right_lower_arm: 5,
           right_hand: {-29, 21, 46}
         }},
        {0.292,
         %{
           torso: {38, 0},
           head: {-28, 0},
           right_arm: {52, -33, -49},
           right_lower_arm: 5,
           right_hand: {-37, 13, 54}
         }},
        {0.35,
         %{
           torso: {40, 0},
           head: {-30, 0},
           right_arm: {49, -32, -50},
           right_lower_arm: 5,
           right_hand: {-39, 8, 57}
         }},
        {1.0,
         %{
           torso: {40, 0},
           head: {-30, 0},
           right_arm: {49, -32, -50},
           right_lower_arm: 5,
           right_hand: {-41, 5, 57}
         }}
      ]
    }
  end

  # Across, close to the ground at the legs.
  defsides HammerSweep, HammerSweepLeft do
    %{
      length: 0.8,
      blend: 0.06,
      own_view: %{parts: [:right_arm, :left_arm], raise: 8},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {28, 0, 42},
           head: {7, 0, -40},
           right_arm: {40, -5, -52},
           right_lower_arm: 56,
           right_hand: {99, 117, -14}
         }},
        {0.057,
         %{
           torso: {33, 0, 16},
           head: {2, 0, -15},
           right_arm: {50, -20, -50},
           right_lower_arm: 25,
           right_hand: {137, 128, -24}
         }},
        {0.113,
         %{
           torso: {37, 0, -6},
           head: {-2, 0, 5},
           right_arm: {57, -30, -47},
           right_lower_arm: 5,
           right_hand: {165, 139, -36}
         }},
        {0.17,
         %{
           torso: {38, 0, -20},
           head: {-3, 0, 19},
           right_arm: {57, -34, -46},
           right_lower_arm: 5,
           right_hand: {178, 153, -49}
         }},
        {0.245,
         %{
           torso: {38, 0, -32},
           head: {-3, 0, 30},
           right_arm: {55, -40, -46},
           right_lower_arm: 5,
           right_hand: {191, 180, -65}
         }},
        {0.32,
         %{
           torso: {38, 0, -38},
           head: {-3, 0, 36},
           right_arm: {53, -44, -46},
           right_lower_arm: 5,
           right_hand: {196, 199, -72}
         }},
        {0.44,
         %{
           torso: {38, 0, -39},
           head: {-3, 0, 37},
           right_arm: {52, -44, -46},
           right_lower_arm: 5,
           right_hand: {197, 203, -73}
         }},
        {0.58,
         %{
           torso: {29, 0, -28},
           head: {6, 0, 26},
           right_arm: {60, -43, -43},
           right_lower_arm: 5,
           right_hand: {210, 183, -91}
         }},
        {0.72,
         %{
           torso: {16, 0, -12},
           head: {19, 0, 11},
           right_arm: {66, -38, -42},
           right_lower_arm: 5,
           right_hand: {201, 152, -122}
         }},
        {0.86,
         %{
           torso: {7, 0, -4},
           head: {28, 0, 4},
           right_arm: {58, -27, -47},
           right_lower_arm: 22,
           right_hand: {157, 137, -126}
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
  defsides SlidingWindup, SlidingWindupLeft do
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
  defsides UpwardSwing, UpwardSwingLeft do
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
           right_arm: {44, -11, -52},
           right_lower_arm: 48,
           right_hand: {-56, 68, 179}
         }},
        {0.07,
         %{
           torso: {33, 0, 7},
           head: {2, 0, -6},
           right_arm: {54, -23, -49},
           right_lower_arm: 29,
           right_hand: {-8, 55, 150}
         }},
        {0.105,
         %{
           torso: {33, 0, -3},
           head: {2, 0, 3},
           right_arm: {67, -34, -43},
           right_lower_arm: 5,
           right_hand: {18, 43, 147}
         }},
        {0.14,
         %{
           torso: {32, 0, -10},
           head: {3, 0, 10},
           right_arm: {70, -36, -41},
           right_lower_arm: 5,
           right_hand: {26, 39, 149}
         }},
        {0.21,
         %{
           torso: {26, 0, -19},
           head: {9, 0, 18},
           right_arm: {66, -29, -44},
           right_lower_arm: 32,
           right_hand: {50, 42, 141}
         }},
        {0.28,
         %{
           torso: {20, 0, -24},
           head: {15, 0, 23},
           right_arm: {63, -25, -46},
           right_lower_arm: 49,
           right_hand: {74, 35, 132}
         }},
        {0.42,
         %{
           torso: {20, 0, -25},
           head: {15, 0, 24},
           right_arm: {63, -25, -46},
           right_lower_arm: 52,
           right_hand: {76, 31, 131}
         }},
        {0.536,
         %{
           torso: {19, 0, -24},
           head: {16, 0, 23},
           right_arm: {63, -25, -46},
           right_lower_arm: 50,
           right_hand: {71, 28, 125}
         }},
        {0.652,
         %{
           torso: {16, 0, -21},
           head: {19, 0, 20},
           right_arm: {65, -28, -45},
           right_lower_arm: 44,
           right_hand: {56, 25, 109}
         }},
        {0.768,
         %{
           torso: {12, 0, -16},
           head: {23, 0, 15},
           right_arm: {67, -31, -44},
           right_lower_arm: 30,
           right_hand: {32, 27, 88}
         }},
        {0.884,
         %{
           torso: {7, 0, -9},
           head: {28, 0, 8},
           right_arm: {62, -27, -46},
           right_lower_arm: 27,
           right_hand: {-11, 37, 71}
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
  defsides LowWindup, LowWindupLeft do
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
  defsides RisingSwing, RisingSwingLeft do
    %{
      length: 0.85,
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
           head: {-15, 0, -22},
           right_arm: {44, -14, -52},
           right_lower_arm: 39,
           right_hand: {-45, 70, 200}
         }},
        {0.07,
         %{
           torso: {19, 0, 11},
           head: {-14, 0, -10},
           right_arm: {54, -25, -49},
           right_lower_arm: 22,
           right_hand: {14, 59, 148}
         }},
        {0.105,
         %{
           torso: {18, 0},
           head: {-13, 0},
           right_arm: {64, -34, -44},
           right_lower_arm: 5,
           right_hand: {36, 44, 137}
         }},
        {0.14,
         %{
           torso: {16, 0, -8},
           head: {-12, 0, 8},
           right_arm: {68, -36, -42},
           right_lower_arm: 5,
           right_hand: {42, 37, 136}
         }},
        {0.21,
         %{
           torso: {5, 0, -20},
           head: {-3, 0, 19},
           right_arm: {66, -29, -44},
           right_lower_arm: 38,
           right_hand: {55, 32, 132}
         }},
        {0.28,
         %{
           torso: {-6, 0, -26},
           head: {4, 0, 25},
           right_arm: {68, -26, -44},
           right_lower_arm: 53,
           right_hand: {72, 25, 131}
         }},
        {0.42,
         %{
           torso: {-8, 0, -27},
           head: {6, 0, 26},
           right_arm: {68, -26, -44},
           right_lower_arm: 55,
           right_hand: {75, 22, 130}
         }},
        {0.536,
         %{
           torso: {-8, 0, -26},
           head: {6, 0, 25},
           right_arm: {68, -27, -44},
           right_lower_arm: 54,
           right_hand: {71, 18, 123}
         }},
        {0.652,
         %{
           torso: {-7, 0, -22},
           head: {5, 0, 21},
           right_arm: {67, -29, -44},
           right_lower_arm: 49,
           right_hand: {58, 12, 102}
         }},
        {0.768,
         %{
           torso: {-6, 0, -17},
           head: {4, 0, 16},
           right_arm: {67, -30, -44},
           right_lower_arm: 40,
           right_hand: {38, 17, 71}
         }},
        {0.884,
         %{
           torso: {-4, 0, -9},
           head: {3, 0, 9},
           right_arm: {62, -25, -46},
           right_lower_arm: 39,
           right_hand: {11, 42, 43}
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

  # The head of the hammer goes straight into the target and straight back.
  defsides HammerJab, HammerJabLeft do
    %{
      length: 0.6,
      blend: 0.05,
      own_view: %{parts: [:right_arm, :left_arm], raise: 14},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-4, 0, 20},
           head: {3, 0, -19},
           right_arm: {46, -27, -52},
           right_lower_arm: 26,
           right_hand: {-24, 25, 39}
         }},
        {0.14,
         %{
           torso: {38, 0, -14},
           head: {-28, 0, 13},
           right_arm: {78, -33, -40},
           right_lower_arm: 5,
           right_hand: {-27, 45, 45}
         }},
        {0.34,
         %{
           torso: {38, 0, -14},
           head: {-28, 0, 13},
           right_arm: {78, -33, -40},
           right_lower_arm: 5,
           right_hand: {-27, 45, 45}
         }},
        {0.66,
         %{
           torso: {8, 0, 8},
           head: {-6, 0, -8},
           right_arm: {48, -23, -51},
           right_lower_arm: 34,
           right_hand: {-24, 43, 42}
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

  # Across with one arm. The other hand holds the rope.
  defsides RopeSwing, RopeSwingLeft do
    %{
      length: 0.8,
      blend: 0.06,
      own_view: %{parts: [:right_arm], raise: 12},
      others: :move,
      touching: :nothing,
      frames: [
        {0.0,
         %{
           torso: {0, 0, 36},
           head: {0, 0, -34},
           right_arm: {12, 46, -11},
           right_lower_arm: 94,
           right_hand: {-45, 40, 139},
           left_arm: {186, 4},
           left_lower_arm: 12,
           left_leg: {34, 5},
           left_lower_leg: -52,
           right_leg: {8, 5},
           right_lower_leg: -34
         }},
        {0.057,
         %{
           torso: {7, 0, 5},
           head: {-5, 0, -5},
           right_arm: {48, 29, -39},
           right_lower_arm: 64,
           right_hand: {-37, 39, 143},
           left_arm: {186, 4},
           left_lower_arm: 12
         }},
        {0.113,
         %{
           torso: {12, 0, -19},
           head: {-9, 0, 18},
           right_arm: {75, -2, -46},
           right_lower_arm: 5,
           right_hand: {-2, 35, 134},
           left_arm: {186, 4},
           left_lower_arm: 12
         }},
        {0.17,
         %{
           torso: {14, 0, -34},
           head: {-10, 0, 32},
           right_arm: {76, -10, -46},
           right_lower_arm: 5,
           right_hand: {8, 23, 123},
           left_arm: {186, 4},
           left_lower_arm: 12
         }},
        {0.245,
         %{
           torso: {14, 0, -44},
           head: {-10, 0, 41},
           right_arm: {73, -21, -44},
           right_lower_arm: 5,
           right_hand: {20, -4, 113},
           left_arm: {186, 4},
           left_lower_arm: 12
         }},
        {0.32,
         %{
           torso: {14, 0, -48},
           head: {-10, 0, 46},
           right_arm: {69, -27, -44},
           right_lower_arm: 5,
           right_hand: {25, -23, 109},
           left_arm: {186, 4},
           left_lower_arm: 12
         }},
        {0.44,
         %{
           torso: {14, 0, -49},
           head: {-10, 0, 47},
           right_arm: {68, -28, -44},
           right_lower_arm: 5,
           right_hand: {26, -27, 109},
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

  # Over the shoulder beside the rope.
  defsides RopeSmashCharge, RopeSmashChargeLeft do
    %{
      length: 0.25,
      blend: 0.1,
      own_view: %{parts: [:right_arm], raise: -14},
      others: :move,
      touching: :nothing,
      frames: [
        {0.0,
         %{
           torso: {0, 0, 16},
           head: {0, 0, -15},
           right_arm: {77, 42, -41},
           right_lower_arm: 94,
           right_hand: {-4, 26, 67},
           left_arm: {186, 4},
           left_lower_arm: 12,
           left_leg: {34, 5},
           left_lower_leg: -52,
           right_leg: {8, 5},
           right_lower_leg: -34
         }},
        {0.5,
         %{
           torso: {-4, 0, 23},
           head: {3, 0, -22},
           right_arm: {97, 45, -49},
           right_lower_arm: 104,
           right_hand: {-23, 35, 92},
           left_arm: {186, 4},
           left_lower_arm: 12
         }},
        {1.0,
         %{
           torso: {-8, 0, 30},
           head: {6, 0, -28},
           right_arm: {129, 46, -68},
           right_lower_arm: 104,
           right_hand: {-55, 37, 132},
           left_arm: {186, 4},
           left_lower_arm: 12
         }}
      ]
    }
  end

  # The body swings down behind the hammer.
  defsides RopeSmash, RopeSmashLeft do
    %{
      length: 0.8,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 24},
      others: :move,
      touching: :nothing,
      look: :none,
      frames: [
        {0.0,
         %{
           torso: {-8, 0, 30},
           head: {6, 0, -28},
           right_arm: {129, 46, -68},
           right_lower_arm: 104,
           right_hand: {-55, 37, 132},
           left_arm: {186, 4},
           left_lower_arm: 12,
           root: {0, 0},
           left_leg: {34, 5},
           left_lower_leg: -52,
           right_leg: {8, 5},
           right_lower_leg: -34
         }},
        {0.032,
         %{
           torso: {-2, 0, 16},
           head: {-8, 0, -15},
           right_arm: {95, 29, -50},
           right_lower_arm: 96,
           right_hand: {-19, 26, 71},
           left_arm: {196, 4},
           left_lower_arm: 12,
           root: {10, 0}
         }},
        {0.064,
         %{
           torso: {4, 0, 1},
           head: {-21, 0, -1},
           right_arm: {80, 18, -47},
           right_lower_arm: 75,
           right_hand: {-18, 17, 45},
           left_arm: {206, 4},
           left_lower_arm: 12,
           root: {20, 0}
         }},
        {0.096,
         %{
           torso: {9, 0, -11},
           head: {-32, 0, 10},
           right_arm: {78, 8, -47},
           right_lower_arm: 45,
           right_hand: {-23, 18, 42},
           left_arm: {214, 4},
           left_lower_arm: 12,
           root: {28, 0}
         }},
        {0.128,
         %{
           torso: {13, 0, -19},
           head: {-40, 0, 18},
           right_arm: {85, -5, -47},
           right_lower_arm: 5,
           right_hand: {-20, 19, 49},
           left_arm: {220, 4},
           left_lower_arm: 12,
           root: {34, 0}
         }},
        {0.16,
         %{
           torso: {14, 0, -22},
           head: {-43, 0, 21},
           right_arm: {82, -5, -46},
           right_lower_arm: 5,
           right_hand: {-26, 17, 53},
           left_arm: {222, 4},
           left_lower_arm: 12,
           root: {36, 0},
           left_leg: {-10, 6},
           left_lower_leg: -14,
           right_leg: {-20, 4},
           right_lower_leg: -8
         }},
        {0.44,
         %{
           torso: {14, 0, -22},
           head: {-43, 0, 21},
           right_arm: {78, -5, -46},
           right_lower_arm: 5,
           right_hand: {-29, 13, 55},
           left_arm: {222, 4},
           left_lower_arm: 12,
           root: {36, 0}
         }},
        {1.0,
         %{
           torso: 0,
           head: 0,
           right_arm: {44, 16},
           right_lower_arm: 55,
           right_hand: {0, 0},
           left_arm: {186, 4},
           root: 0
         }}
      ]
    }
  end
end
