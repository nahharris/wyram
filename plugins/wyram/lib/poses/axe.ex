defmodule Wyram.Poses.Axe do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :pose
  import Wyram.Poses.Sides

  # Attacks with a one-handed axe in the right hand, and mirrored for the left one. It has one edge, so the forearm turns
  # until that leads, also for the chop back and for the ones that go up.

  # From the shoulder steeply down through the target.
  defsides AxeChop, AxeChopLeft do
    %{
      length: 0.46,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 12},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-4, 0, 30},
           head: {3, 0, -28},
           right_arm: {94, 5},
           right_lower_arm: {44, 0, 30},
           right_hand: {22, 0, 10},
           left_arm: {44, 16},
           left_lower_arm: 50
         }},
        {0.15,
         %{
           torso: {12, 0, -8},
           head: {-9, 0, 8},
           right_arm: {106, 4},
           right_lower_arm: {7, 0, -19},
           right_hand: {-7, 0, 40}
         }},
        {0.28,
         %{
           torso: {22, 0, -32},
           head: {-16, 0, 30},
           right_arm: {88, 10},
           right_lower_arm: {0, 0, -1},
           right_hand: {-29, 0, 25},
           left_arm: {-34, 26},
           left_lower_arm: 34
         }},
        {0.42,
         %{
           torso: {22, 0, -32},
           head: {-16, 0, 30},
           right_arm: {86, 10},
           right_lower_arm: {0, 0, 1},
           right_hand: {-29, 0, 24}
         }},
        {0.72,
         %{
           torso: {6, 0, -6},
           head: {-4, 0, 6},
           right_arm: {15, 13},
           right_lower_arm: {92, 0, 8},
           right_hand: {-3, 0, 9},
           left_arm: {4, 16},
           left_lower_arm: 36
         }},
        {1.0,
         %{
           torso: 0,
           head: 0,
           right_arm: {44, 16},
           right_lower_arm: {55, 0, 0},
           right_hand: 0,
           left_arm: {10, 10},
           left_lower_arm: 30
         }}
      ]
    }
  end

  # The next one from over the other shoulder, with the edge turned around.
  defsides AxeChopBack, AxeChopBackLeft do
    %{
      length: 0.46,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 12},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-2, 0, -34},
           head: {2, 0, 32},
           right_arm: {98, -15},
           right_lower_arm: {44, 0, -70},
           right_hand: {8, 0, 15},
           left_arm: {-20, 24},
           left_lower_arm: 40
         }},
        {0.16,
         %{
           torso: {14, 0, -10},
           head: {-10, 0, 10},
           right_arm: {110, -4},
           right_lower_arm: {1, 0, -65},
           right_hand: {-15, 0, 27}
         }},
        {0.3,
         %{
           torso: {20, 0, 14},
           head: {-15, 0, -13},
           right_arm: {82, -5},
           right_lower_arm: {0, 0, -45},
           right_hand: {-35, 0, 15},
           left_arm: {24, 16},
           left_lower_arm: 50
         }},
        {0.43,
         %{
           torso: {20, 0, 14},
           head: {-15, 0, -13},
           right_arm: {81, -5},
           right_lower_arm: {0, 0, -45},
           right_hand: {-36, 0, 15}
         }},
        {0.72,
         %{
           torso: {6, 0, -6},
           head: {-4, 0, 6},
           right_arm: {15, 13},
           right_lower_arm: {92, 0, -19},
           right_hand: {-4, 0, 33},
           left_arm: {16, 14},
           left_lower_arm: 40
         }},
        {1.0,
         %{
           torso: 0,
           head: 0,
           right_arm: {44, 16},
           right_lower_arm: {55, 0, 0},
           right_hand: 0,
           left_arm: {10, 10},
           left_lower_arm: 30
         }}
      ]
    }
  end

  # The axe goes up over the head and hangs down behind it.
  defsides BigChopCharge, BigChopChargeLeft do
    %{
      length: 0.3,
      blend: 0.08,
      own_view: %{parts: [:right_arm], raise: -34},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-2, 0, 8},
           head: {2, 0, -8},
           right_arm: {73, 9},
           right_lower_arm: {57, 0, 2},
           right_hand: {18, 0, 18},
           left_arm: {24, 8},
           left_lower_arm: 40
         }},
        {1.0,
         %{
           torso: {-8, 0, 14},
           head: {6, 0, -13},
           right_arm: {113, -2},
           right_lower_arm: {4, 0, 7},
           right_hand: {60, 0, 9},
           left_arm: {70, 10},
           left_lower_arm: 24
         }}
      ]
    }
  end

  # Straight down with the whole body.
  defsides BigChop, BigChopLeft do
    %{
      length: 0.62,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 18},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-8, 0, 14},
           head: {6, 0, -13},
           right_arm: {113, -2},
           right_lower_arm: {4, 0, 7},
           right_hand: {60, 0, 9},
           left_arm: {70, 10},
           left_lower_arm: 24
         }},
        {0.12,
         %{
           torso: {22, 0, -10},
           head: {-16, 0, 10},
           right_arm: {121, 0},
           right_lower_arm: {2, 0, -38},
           right_hand: {-15, 0, 39}
         }},
        {0.19,
         %{
           torso: {44, 0, -20},
           head: {-33, 0, 19},
           right_arm: {103, 4},
           right_lower_arm: {0, 0, -18},
           right_hand: {-35, 0, 22},
           left_arm: {-34, 26},
           left_lower_arm: 34
         }},
        {0.42,
         %{
           torso: {44, 0, -20},
           head: {-33, 0, 19},
           right_arm: {101, 4},
           right_lower_arm: {0, 0, -17},
           right_hand: {-35, 0, 22}
         }},
        {0.74,
         %{
           torso: {6, 0, -6},
           head: {-4, 0, 6},
           right_arm: {15, 13},
           right_lower_arm: {92, 0, -3},
           right_hand: {-4, 0, 18},
           left_arm: {6, 16},
           left_lower_arm: 40
         }},
        {1.0,
         %{
           torso: 0,
           head: 0,
           right_arm: {44, 16},
           right_lower_arm: {55, 0, 0},
           right_hand: 0,
           left_arm: {10, 10},
           left_lower_arm: 30
         }}
      ]
    }
  end

  # Across the body from the side while the legs run past.
  defsides AxePassingChop, AxePassingChopLeft do
    %{
      length: 0.46,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 12},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {6, 0, 44},
           head: {-4, 0, -42},
           right_arm: {80, 14},
           right_lower_arm: {22, 0, 42},
           right_hand: {18, 0, 40},
           left_arm: {40, 10},
           left_lower_arm: 60
         }},
        {0.18,
         %{
           torso: {14, 0, -16},
           head: {-10, 0, 15},
           right_arm: {95, 10},
           right_lower_arm: {3, 0, 75},
           right_hand: {-11, 0, -15}
         }},
        {0.32,
         %{
           torso: {14, 0, -46},
           head: {-10, 0, 44},
           right_arm: {66, 11},
           right_lower_arm: {28, 0, 52},
           right_hand: {-42, 0, 15},
           left_arm: {-34, 26},
           left_lower_arm: 34
         }},
        {0.43,
         %{
           torso: {14, 0, -46},
           head: {-10, 0, 44},
           right_arm: {59, 10},
           right_lower_arm: {39, 0, 49},
           right_hand: {-46, 0, 21}
         }},
        {0.72,
         %{
           torso: {6, 0, -6},
           head: {-4, 0, 6},
           right_arm: {14, 13},
           right_lower_arm: {93, 0, 35},
           right_hand: {-4, 0, -17},
           left_arm: {4, 16},
           left_lower_arm: 40
         }},
        {1.0,
         %{
           torso: 0,
           head: 0,
           right_arm: {44, 16},
           right_lower_arm: {55, 0, 0},
           right_hand: 0,
           left_arm: {10, 10},
           left_lower_arm: 30
         }}
      ]
    }
  end

  # The body folds over the axe out of a leap.
  defsides LeapingChop, LeapingChopLeft do
    %{
      length: 0.64,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 18},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-8, 0, 14},
           head: {6, 0, -13},
           right_arm: {113, -2},
           right_lower_arm: {4, 0, 7},
           right_hand: {60, 0, 9},
           left_arm: {70, 10},
           left_lower_arm: 24
         }},
        {0.13,
         %{
           torso: {28, 0, -8},
           head: {-21, 0, 8},
           right_arm: {134, -2},
           right_lower_arm: {4, 0, -39},
           right_hand: {-14, 0, 40}
         }},
        {0.21,
         %{
           torso: {54, 0, -20},
           head: {-40, 0, 19},
           right_arm: {112, 3},
           right_lower_arm: {0, 0, -24},
           right_hand: {-31, 0, 24},
           left_arm: {-60, 24},
           left_lower_arm: 14
         }},
        {0.44,
         %{
           torso: {54, 0, -20},
           head: {-40, 0, 19},
           right_arm: {110, 4},
           right_lower_arm: {0, 0, -23},
           right_hand: {-31, 0, 24}
         }},
        {0.75,
         %{
           torso: {6, 0, -6},
           head: {-4, 0, 6},
           right_arm: {15, 13},
           right_lower_arm: {92, 0, -6},
           right_hand: {-4, 0, 21},
           left_arm: {6, 16},
           left_lower_arm: 40
         }},
        {1.0,
         %{
           torso: 0,
           head: 0,
           right_arm: {44, 16},
           right_lower_arm: {55, 0, 0},
           right_hand: 0,
           left_arm: {10, 10},
           left_lower_arm: 30
         }}
      ]
    }
  end

  # From over the head down in front of the feet.
  defsides SteepChop, SteepChopLeft do
    %{
      length: 0.44,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 14},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-8, 0, 16},
           head: {6, 0, -15},
           right_arm: {127, 3},
           right_lower_arm: {3, 0, 5},
           right_hand: {30, 0, 14},
           left_arm: {50, 40},
           left_lower_arm: 30
         }},
        {0.16,
         %{
           torso: {20, 0, -12},
           head: {-15, 0, 11},
           right_arm: {111, 3},
           right_lower_arm: {0, 0, -13},
           right_hand: {-24, 0, 20}
         }},
        {0.3,
         %{
           torso: {36, 0, -24},
           head: {-27, 0, 23},
           right_arm: {85, 8},
           right_lower_arm: {0, 0, 0},
           right_hand: {-45, 0, 13},
           left_arm: {-40, 50},
           left_lower_arm: 20
         }},
        {0.43,
         %{
           torso: {36, 0, -24},
           head: {-27, 0, 23},
           right_arm: {83, 8},
           right_lower_arm: {0, 0, 1},
           right_hand: {-45, 0, 13}
         }},
        {0.73,
         %{
           torso: {6, 0, -6},
           head: {-4, 0, 6},
           right_arm: {15, 13},
           right_lower_arm: {92, 0, 8},
           right_hand: {-3, 0, 8},
           left_arm: {10, 34},
           left_lower_arm: 34
         }},
        {1.0,
         %{
           torso: 0,
           head: 0,
           right_arm: {44, 16},
           right_lower_arm: {55, 0, 0},
           right_hand: 0,
           left_arm: {15, 40},
           left_lower_arm: 30
         }}
      ]
    }
  end

  # High over the head, with the edge ahead.
  defsides DropChopCharge, DropChopChargeLeft do
    %{
      length: 0.26,
      blend: 0.08,
      own_view: %{parts: [:right_arm], raise: -30},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {0, 0, 4},
           head: {0, 0, -4},
           right_arm: {92, 8},
           right_lower_arm: {47, 0, -22},
           right_hand: {8, 0, 33},
           left_arm: {40, 40},
           left_lower_arm: 30
         }},
        {1.0,
         %{
           torso: {-8, 0, 8},
           head: {6, 0, -8},
           right_arm: {120, 0},
           right_lower_arm: {2, 0, 3},
           right_hand: {49, 0, 6},
           left_arm: {60, 60},
           left_lower_arm: 20
         }}
      ]
    }
  end

  # Down on whoever is below. The end holds until the ground.
  defsides DropChop, DropChopLeft do
    %{
      length: 0.35,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 20},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-8, 0, 8},
           head: {6, 0, -8},
           right_arm: {121, 0},
           right_lower_arm: {1, 0, 4},
           right_hand: {49, 0, 6},
           left_arm: {60, 60},
           left_lower_arm: 20
         }},
        {0.2,
         %{
           torso: {26, 0, -10},
           head: {-20, 0, 10},
           right_arm: {113, 0},
           right_lower_arm: {0, 0, -21},
           right_hand: {-24, 0, 22}
         }},
        {0.38,
         %{
           torso: {50, 0, -18},
           head: {-38, 0, 17},
           right_arm: {77, 3},
           right_lower_arm: {0, 0, -8},
           right_hand: {-38, 0, 18},
           left_arm: {-60, 44},
           left_lower_arm: 14,
           right_leg: {-10, 4},
           right_lower_leg: -40,
           left_leg: {20, 6},
           left_lower_leg: -66
         }},
        {1.0,
         %{
           torso: {50, 0, -18},
           head: {-38, 0, 17},
           right_arm: {75, 3},
           right_lower_arm: {0, 0, -7},
           right_hand: {-38, 0, 17},
           left_arm: {-60, 44},
           left_lower_arm: 14,
           right_leg: {-10, 4},
           right_lower_leg: -40,
           left_leg: {20, 6},
           left_lower_leg: -66
         }}
      ]
    }
  end

  # Low from the side at the shins.
  defsides LowChop, LowChopLeft do
    %{
      length: 0.48,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 8},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {34, 0, 36},
           head: {6, 0, -32},
           right_arm: {38, 15},
           right_lower_arm: {41, 0, 38},
           right_hand: {31, 0, 40}
         }},
        {0.18,
         %{
           torso: {46, 0, -10},
           head: {-6, 0, 10},
           right_arm: {51, 0},
           right_lower_arm: {0, 0, -9},
           right_hand: {23, 0, 40}
         }},
        {0.32,
         %{
           torso: {46, 0, -36},
           head: {-6, 0, 34},
           right_arm: {43, -4},
           right_lower_arm: {0, 0, -9},
           right_hand: {14, 0, 40}
         }},
        {0.44,
         %{
           torso: {46, 0, -36},
           head: {-6, 0, 34},
           right_arm: {41, -5},
           right_lower_arm: {0, 0, -11},
           right_hand: {14, 0, 40}
         }},
        {0.74,
         %{
           torso: {26, 0, -4},
           head: {8, 0, 4},
           right_arm: {22, 11},
           right_lower_arm: {23, 0, 0},
           right_hand: {41, 0, 6}
         }},
        {1.0,
         %{torso: 0, head: 35, right_arm: {44, 16}, right_lower_arm: {55, 0, 0}, right_hand: 0}}
      ]
    }
  end

  # The axe hangs low behind the hip with the edge ahead.
  defsides AxeHookCharge, AxeHookChargeLeft do
    %{
      length: 0.26,
      blend: 0.06,
      own_view: %{parts: [:right_arm], raise: 46},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {28, 0, 8},
           head: {12, 0, -8},
           right_arm: {2, 8},
           right_lower_arm: {55, 0, -123},
           right_hand: {10, 0, -40}
         }},
        {1.0,
         %{
           torso: {36, 0, 24},
           head: {8, 0, -28},
           right_arm: {-1, 12},
           right_lower_arm: {44, 0, -134},
           right_hand: {23, 0, -40}
         }}
      ]
    }
  end

  # The blade hooks up from the ground.
  defsides AxeHook, AxeHookLeft do
    %{
      length: 0.58,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 2},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {36, 0, 24},
           head: {8, 0, -28},
           right_arm: {14, 11},
           right_lower_arm: {0, 0, 116},
           right_hand: {-33, 0, 40}
         }},
        {0.15,
         %{
           torso: {46, 0, -14},
           head: {2, 0, 14},
           right_arm: {60, 10},
           right_lower_arm: {1, 0, 191},
           right_hand: {-59, 0, 3}
         }},
        {0.28,
         %{
           torso: {22, 0, -34},
           head: {8, 0, 32},
           right_arm: {69, 26},
           right_lower_arm: {35, 0, 203},
           right_hand: {-60, 0, -19}
         }},
        {0.44,
         %{
           torso: {22, 0, -34},
           head: {8, 0, 32},
           right_arm: {68, 27},
           right_lower_arm: {39, 0, 203},
           right_hand: {-60, 0, -20}
         }},
        {0.76,
         %{
           torso: {26, 0, -4},
           head: {8, 0, 4},
           right_arm: {-1, 12},
           right_lower_arm: {87, 0, 157},
           right_hand: {-60, 0, -40}
         }},
        {1.0,
         %{torso: 0, head: 35, right_arm: {44, 16}, right_lower_arm: {55, 0, 0}, right_hand: 0}}
      ]
    }
  end

  # Up from the ground, still on one knee.
  defsides AxeUpChop, AxeUpChopLeft do
    %{
      length: 0.46,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 6},
      touching: :ground,
      frames: [
        {0.0,
         %{
           torso: {22, 0, 26},
           head: {-16, 0, -25},
           right_arm: {9, 6},
           right_lower_arm: {63, 0, -116},
           right_hand: {34, 0, -40},
           left_arm: {44, 16},
           left_lower_arm: 50,
           right_leg: {84, 6},
           right_lower_leg: -88,
           right_foot: 4,
           left_leg: {-8, 5},
           left_lower_leg: -84,
           left_foot: -30
         }},
        {0.17,
         %{
           torso: {18, 0, -14},
           head: {-14, 0, 13},
           right_arm: {83, 13},
           right_lower_arm: {3, 0, -163},
           right_hand: {-49, 0, 10},
           right_leg: {84, 6},
           right_lower_leg: -88,
           right_foot: 4,
           left_leg: {-8, 5},
           left_lower_leg: -84,
           left_foot: -30
         }},
        {0.3,
         %{
           torso: {6, 0, -34},
           head: {-4, 0, 32},
           right_arm: {95, 17},
           right_lower_arm: {40, 0, -156},
           right_hand: {-58, 0, -31},
           left_arm: {-34, 26},
           left_lower_arm: 34,
           right_leg: {84, 6},
           right_lower_leg: -88,
           right_foot: 4,
           left_leg: {-8, 5},
           left_lower_leg: -84,
           left_foot: -30
         }},
        {0.44,
         %{
           torso: {6, 0, -34},
           head: {-4, 0, 32},
           right_arm: {94, 16},
           right_lower_arm: {47, 0, -156},
           right_hand: {-56, 0, -33},
           right_leg: {84, 6},
           right_lower_leg: -88,
           right_foot: 4,
           left_leg: {-8, 5},
           left_lower_leg: -84,
           left_foot: -30
         }},
        {0.73,
         %{
           torso: {6, 0, -6},
           head: {-4, 0, 6},
           right_arm: {7, 18},
           right_lower_arm: {112, 0, -165},
           right_hand: {-54, 0, -15},
           left_arm: {6, 16},
           left_lower_arm: 40,
           right_leg: {40, 5},
           right_lower_leg: -50,
           right_foot: 8,
           left_leg: {-6, 4},
           left_lower_leg: -44,
           left_foot: 0
         }},
        {1.0,
         %{
           torso: 0,
           head: 0,
           right_arm: {44, 16},
           right_lower_arm: {55, 0, 0},
           right_hand: 0,
           left_arm: {10, 10},
           left_lower_arm: 30,
           right_leg: 0,
           right_lower_leg: 0,
           right_foot: 0,
           left_leg: 0,
           left_lower_leg: 0,
           left_foot: 0
         }}
      ]
    }
  end

  # The axe comes up beside the shoulder while the body still bends.
  defsides AxeRiseCharge, AxeRiseChargeLeft do
    %{
      length: 0.3,
      blend: 0.08,
      own_view: %{parts: [:right_arm], raise: -14},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {22, 0, 10},
           head: {-16, 0, -10},
           right_arm: {34, 32},
           right_lower_arm: {111, 0, 80},
           right_hand: {25, 0, -29},
           left_arm: {40, 10},
           left_lower_arm: 50
         }},
        {1.0,
         %{
           torso: {4, 0, 6},
           head: {-3, 0, -6},
           right_arm: {98, 6},
           right_lower_arm: {43, 0, 19},
           right_hand: {27, 0, -3},
           left_arm: {56, 10},
           left_lower_arm: 40
         }}
      ]
    }
  end

  # The legs push up, and the axe falls from above.
  defsides AxeRise, AxeRiseLeft do
    %{
      length: 0.62,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 14},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {4, 0, 6},
           head: {-3, 0, -6},
           right_arm: {100, 6},
           right_lower_arm: {39, 0, 17},
           right_hand: {29, 0, 0},
           left_arm: {56, 10},
           left_lower_arm: 40
         }},
        {0.14,
         %{
           torso: {-6, 0, -6},
           head: {4, 0, 6},
           right_arm: {110, 4},
           right_lower_arm: {0, 0, 57},
           right_hand: {8, 0, -40}
         }},
        {0.24,
         %{
           torso: {26, 0, -28},
           head: {-20, 0, 27},
           right_arm: {93, 9},
           right_lower_arm: {0, 0, -2},
           right_hand: {-34, 0, 21},
           left_arm: {-34, 26},
           left_lower_arm: 34
         }},
        {0.44,
         %{
           torso: {26, 0, -28},
           head: {-20, 0, 27},
           right_arm: {91, 8},
           right_lower_arm: {0, 0, -2},
           right_hand: {-34, 0, 21}
         }},
        {0.75,
         %{
           torso: {6, 0, -6},
           head: {-4, 0, 6},
           right_arm: {15, 13},
           right_lower_arm: {92, 0, 6},
           right_hand: {-3, 0, 10},
           left_arm: {6, 16},
           left_lower_arm: 40
         }},
        {1.0,
         %{
           torso: 0,
           head: 0,
           right_arm: {44, 16},
           right_lower_arm: {55, 0, 0},
           right_hand: 0,
           left_arm: {10, 10},
           left_lower_arm: 30
         }}
      ]
    }
  end

  # Down ahead. The other hand holds the rope.
  defsides RopeChop, RopeChopLeft do
    %{
      length: 0.46,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 14},
      touching: :nothing,
      frames: [
        {0.0,
         %{
           torso: {-4, 0, 22},
           head: {3, 0, -21},
           right_arm: {83, 18},
           right_lower_arm: {66, 0, 87},
           right_hand: {15, 0, -40},
           left_arm: {186, 4},
           left_lower_arm: 14,
           left_leg: {34, 5},
           left_lower_leg: -52,
           right_leg: {8, 5},
           right_lower_leg: -34
         }},
        {0.17,
         %{
           torso: {10, 0, -12},
           head: {-8, 0, 11},
           right_arm: {97, 9},
           right_lower_arm: {0, 0, 31},
           right_hand: {-7, 0, -2}
         }},
        {0.3,
         %{
           torso: {16, 0, -28},
           head: {-12, 0, 27},
           right_arm: {77, 12},
           right_lower_arm: {0, 0, 33},
           right_hand: {-34, 0, -1}
         }},
        {0.43,
         %{
           torso: {16, 0, -28},
           head: {-12, 0, 27},
           right_arm: {75, 12},
           right_lower_arm: {0, 0, 34},
           right_hand: {-35, 0, -2}
         }},
        {0.73,
         %{
           torso: {4, 0, 0},
           head: {-3, 0, 0},
           right_arm: {22, 8},
           right_lower_arm: {80, 0, 19},
           right_hand: {-1, 0, -17},
           left_arm: {186, 4},
           left_lower_arm: 14,
           left_leg: {34, 5},
           left_lower_leg: -52,
           right_leg: {8, 5},
           right_lower_leg: -34
         }},
        {1.0,
         %{
           torso: 0,
           head: 0,
           right_arm: {44, 16},
           right_lower_arm: {55, 0, 0},
           right_hand: 0,
           left_arm: {186, 4}
         }}
      ]
    }
  end

  # The body turns far away from the target beside the rope.
  defsides RoundChopCharge, RoundChopChargeLeft do
    %{
      length: 0.26,
      blend: 0.1,
      own_view: %{parts: [:right_arm], raise: -10},
      touching: :nothing,
      frames: [
        {0.0,
         %{
           torso: {0, 0, 14},
           head: {0, 0, -13},
           right_arm: {34, 36},
           right_lower_arm: {82, 0, 118},
           right_hand: {34, 0, -28},
           left_arm: {186, 4},
           left_lower_arm: 14,
           left_leg: {34, 5},
           left_lower_leg: -52,
           right_leg: {8, 5},
           right_lower_leg: -34
         }},
        {1.0,
         %{
           torso: {-4, 0, 34},
           head: {3, 0, -32},
           right_arm: {88, 21},
           right_lower_arm: {4, 0, 41},
           right_hand: {36, 0, 36},
           left_arm: {186, 4},
           left_lower_arm: 14,
           left_leg: {34, 5},
           left_lower_leg: -52,
           right_leg: {8, 5},
           right_lower_leg: -34
         }}
      ]
    }
  end

  # The whole swing turns into one round chop.
  defsides RoundChop, RoundChopLeft do
    %{
      length: 0.66,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 12},
      touching: :nothing,
      frames: [
        {0.0,
         %{
           torso: {-4, 0, 34},
           head: {3, 0, -32},
           right_arm: {90, 21},
           right_lower_arm: {1, 0, 38},
           right_hand: {37, 0, 38},
           left_arm: {186, 4},
           left_lower_arm: 14,
           left_leg: {34, 5},
           left_lower_leg: -52,
           right_leg: {8, 5},
           right_lower_leg: -34
         }},
        {0.12,
         %{
           torso: {4, 0, 14},
           head: {-3, 0, -13},
           right_arm: {90, 5},
           right_lower_arm: {2, 0, 31},
           right_hand: {13, 0, 40}
         }},
        {0.2,
         %{
           torso: {12, 0, -22},
           head: {-9, 0, 21},
           right_arm: {91, 17},
           right_lower_arm: {2, 0, 89},
           right_hand: {-19, 0, -21},
           left_leg: {-10, 8},
           right_leg: {-24, 6}
         }},
        {0.34,
         %{
           torso: {14, 0, -52},
           head: {-10, 0, 49},
           right_arm: {53, 10},
           right_lower_arm: {50, 0, 56},
           right_hand: {-50, 0, 23}
         }},
        {0.46,
         %{
           torso: {14, 0, -52},
           head: {-10, 0, 49},
           right_arm: {49, 9},
           right_lower_arm: {58, 0, 55},
           right_hand: {-55, 0, 26}
         }},
        {0.77,
         %{
           torso: {4, 0, 0},
           head: {-3, 0, 0},
           right_arm: {22, 8},
           right_lower_arm: {81, 0, 31},
           right_hand: {-1, 0, -28},
           left_arm: {186, 4},
           left_lower_arm: 14,
           left_leg: {34, 5},
           left_lower_leg: -52,
           right_leg: {8, 5},
           right_lower_leg: -34
         }},
        {1.0,
         %{
           torso: 0,
           head: 0,
           right_arm: {44, 16},
           right_lower_arm: {55, 0, 0},
           right_hand: 0,
           left_arm: {186, 4}
         }}
      ]
    }
  end

  # Short and flat over the ground.
  defsides FlatChop, FlatChopLeft do
    %{
      length: 0.44,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 14},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-20, 12, 16},
           head: {-60, 8, -18},
           right_arm: {83, 19},
           right_lower_arm: {72, 0, 128},
           right_hand: {12, 0, -17},
           left_arm: {87, 28, 13},
           left_lower_arm: 34
         }},
        {0.18,
         %{
           torso: {-30, -14, -10},
           head: {-51, 1, 17},
           right_arm: {108, 26},
           right_lower_arm: {16, 0, 118},
           right_hand: {-39, 0, -23},
           left_arm: {83, 4, -15},
           left_lower_arm: 0
         }},
        {0.32,
         %{
           torso: {-32, -20, -18},
           head: {-51, -1, 27},
           right_arm: {88, 14},
           right_lower_arm: {54, 0, 92},
           right_hand: {-55, 0, 5},
           left_arm: {83, -3, -23},
           left_lower_arm: 0
         }},
        {0.44,
         %{
           torso: {-32, -20, -18},
           head: {-51, -1, 27},
           right_arm: {84, 14},
           right_lower_arm: {61, 0, 91},
           right_hand: {-56, 0, 8},
           left_arm: {83, -3, -23},
           left_lower_arm: 0
         }},
        {0.74,
         %{
           torso: {-24, 0, 0},
           head: {-56, 0, 0},
           right_arm: {45, 21},
           right_lower_arm: {106, 0, 76},
           right_hand: {-22, 0, -22},
           left_arm: {86, 12, 0},
           left_lower_arm: 0
         }},
        {1.0,
         %{
           torso: 0,
           head: {-80, 0},
           right_arm: {80, 10},
           right_lower_arm: 40,
           right_hand: 0,
           left_arm: {80, 10},
           left_lower_arm: 40
         }}
      ]
    }
  end

  # The hand rises beside the head as far as the elbow lets it.
  defsides ElbowChopCharge, ElbowChopChargeLeft do
    %{
      length: 0.3,
      blend: 0.08,
      own_view: %{parts: [:right_arm], raise: -34},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-22, 4, 4},
           head: {-58, 1, -6},
           right_arm: {84, 22},
           right_lower_arm: {112, 0, -4},
           right_hand: {-21, 0, 40},
           left_arm: {87, 16, 4},
           left_lower_arm: 8
         }},
        {1.0,
         %{
           torso: {-16, 12, 10},
           head: {-65, 4, -15},
           right_arm: {126, -6},
           right_lower_arm: {104, 0, -22},
           right_hand: {-8, 0, 40},
           left_arm: {91, 23, 12},
           left_lower_arm: 34
         }}
      ]
    }
  end

  # From up there down on the ground ahead.
  defsides ElbowChop, ElbowChopLeft do
    %{
      length: 0.58,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 16},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-16, 12, 10},
           head: {-65, 4, -15},
           right_arm: {127, 1},
           right_lower_arm: {92, 0, 65},
           right_hand: {10, 0, -40},
           left_arm: {91, 23, 12},
           left_lower_arm: 34
         }},
        {0.14,
         %{
           torso: {-28, -10, -6},
           head: {-53, 1, 12},
           right_arm: {128, 17},
           right_lower_arm: {32, 0, 18},
           right_hand: {-17, 0, -1},
           left_arm: {84, 7, -11},
           left_lower_arm: 0
         }},
        {0.23,
         %{
           torso: {-42, -20, -14},
           head: {-42, 6, 23},
           right_arm: {94, 18},
           right_lower_arm: {4, 0, 59},
           right_hand: {-11, 0, -32},
           left_arm: {74, 5, -24},
           left_lower_arm: 0
         }},
        {0.45,
         %{
           torso: {-42, -20, -14},
           head: {-42, 6, 23},
           right_arm: {93, 18},
           right_lower_arm: {3, 0, 65},
           right_hand: {-11, 0, -37},
           left_arm: {74, 5, -24},
           left_lower_arm: 0
         }},
        {0.76,
         %{
           torso: {-24, 0, 0},
           head: {-56, 0, 0},
           right_arm: {46, 23},
           right_lower_arm: {103, 0, 51},
           right_hand: {-17, 0, -14},
           left_arm: {86, 12, 0},
           left_lower_arm: 0
         }},
        {1.0,
         %{
           torso: 0,
           head: {-80, 0},
           right_arm: {80, 10},
           right_lower_arm: 40,
           right_hand: 0,
           left_arm: {80, 10},
           left_lower_arm: 40
         }}
      ]
    }
  end
end
