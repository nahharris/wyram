defmodule Wyram.Poses.Club do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :pose
  import Wyram.Poses.Sides

  # Attacks with a club in the right hand, and mirrored for the left one. It is the same all around, so the forearm turns as
  # it likes.

  # Level from the side at the ribs.
  defsides ClubKnock, ClubKnockLeft do
    %{
      length: 0.42,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 12},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {2, 0, 40},
           head: {-2, 0, -38},
           right_arm: {83, 12},
           right_lower_arm: {0, 0, 46},
           right_hand: {7, 0, 13},
           left_arm: {44, 16},
           left_lower_arm: 50
         }},
        {0.17,
         %{
           torso: {8, 0, -10},
           head: {-6, 0, 10},
           right_arm: {84, 6},
           right_lower_arm: {0, 0, 53},
           right_hand: {-14, 0, -7}
         }},
        {0.32,
         %{
           torso: {10, 0, -42},
           head: {-8, 0, 40},
           right_arm: {60, 5},
           right_lower_arm: {39, 0, 48},
           right_hand: {-47, 0, 7},
           left_arm: {-34, 26},
           left_lower_arm: 34
         }},
        {0.43,
         %{
           torso: {10, 0, -42},
           head: {-8, 0, 40},
           right_arm: {55, 4},
           right_lower_arm: {47, 0, 45},
           right_hand: {-51, 0, 9}
         }},
        {0.72,
         %{
           torso: {6, 0, -6},
           head: {-4, 0, 6},
           right_arm: {14, 13},
           right_lower_arm: {93, 0, 33},
           right_hand: {-4, 0, -15},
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

  # The next one comes back with the back of the hand.
  defsides ClubKnockBack, ClubKnockBackLeft do
    %{
      length: 0.42,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 12},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {6, 0, -42},
           head: {-4, 0, 40},
           right_arm: {45, -11},
           right_lower_arm: {85, 0, -96},
           right_hand: {17, 0, -16},
           left_arm: {-20, 24},
           left_lower_arm: 40
         }},
        {0.17,
         %{
           torso: {10, 0, -4},
           head: {-8, 0, 4},
           right_arm: {90, -3},
           right_lower_arm: {2, 0, -186},
           right_hand: {-47, 0, 7}
         }},
        {0.32,
         %{
           torso: {8, 0, 26},
           head: {-6, 0, -25},
           right_arm: {83, 2},
           right_lower_arm: {0, 0, -118},
           right_hand: {-47, 0, -3},
           left_arm: {24, 16},
           left_lower_arm: 50
         }},
        {0.43,
         %{
           torso: {8, 0, 26},
           head: {-6, 0, -25},
           right_arm: {82, 3},
           right_lower_arm: {0, 0, -108},
           right_hand: {-48, 0, -1}
         }},
        {0.72,
         %{
           torso: {6, 0, -6},
           head: {-4, 0, 6},
           right_arm: {10, 26},
           right_lower_arm: {100, 0, -95},
           right_hand: {-49, 0, 40},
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

  # The club goes up over the shoulder, and the other hand points at the target.
  defsides BigBlowCharge, BigBlowChargeLeft do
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
           right_arm: {74, 10},
           right_lower_arm: {55, 0, 16},
           right_hand: {14, 0, 3},
           left_arm: {24, 8},
           left_lower_arm: 40
         }},
        {1.0,
         %{
           torso: {-8, 0, 16},
           head: {6, 0, -15},
           right_arm: {106, 0},
           right_lower_arm: {0, 0, 35},
           right_hand: {50, 0, -40},
           left_arm: {80, 8},
           left_lower_arm: 20
         }}
      ]
    }
  end

  # Down on the target with the whole body.
  defsides BigBlow, BigBlowLeft do
    %{
      length: 0.58,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 18},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-8, 0, 16},
           head: {6, 0, -15},
           right_arm: {107, -4},
           right_lower_arm: {0, 0, -8},
           right_hand: {50, 0, 40},
           left_arm: {80, 8},
           left_lower_arm: 20
         }},
        {0.12,
         %{
           torso: {18, 0, -10},
           head: {-14, 0, 10},
           right_arm: {117, 0},
           right_lower_arm: {0, 0, 3},
           right_hand: {-5, 0, 20}
         }},
        {0.19,
         %{
           torso: {34, 0, -26},
           head: {-26, 0, 25},
           right_arm: {105, 5},
           right_lower_arm: {0, 0, 9},
           right_hand: {-25, 0, 27},
           left_arm: {-34, 26},
           left_lower_arm: 34
         }},
        {0.42,
         %{
           torso: {34, 0, -26},
           head: {-26, 0, 25},
           right_arm: {103, 4},
           right_lower_arm: {0, 0, 21},
           right_hand: {-22, 0, 25}
         }},
        {0.74,
         %{
           torso: {6, 0, -6},
           head: {-4, 0, 6},
           right_arm: {15, 13},
           right_lower_arm: {92, 0, 19},
           right_hand: {-3, 0, -2},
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

  # From below the hip up to the ribs while the legs run past.
  defsides PassingKnock, PassingKnockLeft do
    %{
      length: 0.44,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 10},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {10, 0, 42},
           head: {-8, 0, -40},
           right_arm: {54, 11},
           right_lower_arm: {0, 0, 16},
           right_hand: {-7, 0, 22},
           left_arm: {40, 10},
           left_lower_arm: 60
         }},
        {0.18,
         %{
           torso: {14, 0, -14},
           head: {-10, 0, 13},
           right_arm: {82, 11},
           right_lower_arm: {0, 0, 13},
           right_hand: {-13, 0, 11}
         }},
        {0.33,
         %{
           torso: {10, 0, -46},
           head: {-8, 0, 44},
           right_arm: {67, 11},
           right_lower_arm: {55, 0, 7},
           right_hand: {-50, 0, -13},
           left_arm: {-34, 26},
           left_lower_arm: 34
         }},
        {0.44,
         %{
           torso: {10, 0, -46},
           head: {-8, 0, 44},
           right_arm: {64, 11},
           right_lower_arm: {60, 0, 5},
           right_hand: {-51, 0, -16}
         }},
        {0.72,
         %{
           torso: {6, 0, -6},
           head: {-4, 0, 6},
           right_arm: {14, 13},
           right_lower_arm: {93, 0, 10},
           right_hand: {-4, 0, 7},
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

  # Down out of a leap, with the knees up.
  defsides LeapingBlow, LeapingBlowLeft do
    %{
      length: 0.62,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 18},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-8, 0, 16},
           head: {6, 0, -15},
           right_arm: {107, -4},
           right_lower_arm: {0, 0, -8},
           right_hand: {50, 0, 40},
           left_arm: {80, 8},
           left_lower_arm: 20
         }},
        {0.13,
         %{
           torso: {24, 0, -8},
           head: {-18, 0, 8},
           right_arm: {131, -2},
           right_lower_arm: {0, 0, 5},
           right_hand: {-3, 0, 18}
         }},
        {0.21,
         %{
           torso: {46, 0, -24},
           head: {-34, 0, 23},
           right_arm: {110, 2},
           right_lower_arm: {0, 0, 6},
           right_hand: {-21, 0, 25},
           left_arm: {-60, 24},
           left_lower_arm: 14
         }},
        {0.44,
         %{
           torso: {46, 0, -24},
           head: {-34, 0, 23},
           right_arm: {108, 2},
           right_lower_arm: {0, 0, 10},
           right_hand: {-21, 0, 23}
         }},
        {0.75,
         %{
           torso: {6, 0, -6},
           head: {-4, 0, 6},
           right_arm: {15, 13},
           right_lower_arm: {92, 0, 13},
           right_hand: {-3, 0, 4},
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

  # Down ahead from beside the head.
  defsides FallingKnock, FallingKnockLeft do
    %{
      length: 0.42,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 14},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-6, 0, 22},
           head: {4, 0, -21},
           right_arm: {107, 9},
           right_lower_arm: {13, 0, 33},
           right_hand: {22, 0, 6},
           left_arm: {50, 40},
           left_lower_arm: 30
         }},
        {0.17,
         %{
           torso: {18, 0, -12},
           head: {-14, 0, 11},
           right_arm: {103, 4},
           right_lower_arm: {0, 0, 32},
           right_hand: {-15, 0, 5}
         }},
        {0.31,
         %{
           torso: {30, 0, -30},
           head: {-22, 0, 28},
           right_arm: {87, 4},
           right_lower_arm: {0, 0, 48},
           right_hand: {-32, 0, 7},
           left_arm: {-40, 50},
           left_lower_arm: 20
         }},
        {0.43,
         %{
           torso: {30, 0, -30},
           head: {-22, 0, 28},
           right_arm: {85, 3},
           right_lower_arm: {0, 0, 62},
           right_hand: {-31, 0, 6}
         }},
        {0.73,
         %{
           torso: {6, 0, -6},
           head: {-4, 0, 6},
           right_arm: {15, 12},
           right_lower_arm: {92, 0, 43},
           right_hand: {-4, 0, -23},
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

  # High over the head.
  defsides DropBlowCharge, DropBlowChargeLeft do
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
           right_arm: {92, 9},
           right_lower_arm: {47, 0, 4},
           right_hand: {5, 0, 1},
           left_arm: {40, 40},
           left_lower_arm: 30
         }},
        {1.0,
         %{
           torso: {-8, 0, 8},
           head: {6, 0, -8},
           right_arm: {121, -2},
           right_lower_arm: {1, 0, -15},
           right_hand: {50, 0, 40},
           left_arm: {60, 60},
           left_lower_arm: 20
         }}
      ]
    }
  end

  # Down on whoever is below. The end holds until the ground.
  defsides DropBlow, DropBlowLeft do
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
           right_arm: {121, -2},
           right_lower_arm: {0, 0, -15},
           right_hand: {50, 0, 40},
           left_arm: {60, 60},
           left_lower_arm: 20
         }},
        {0.2,
         %{
           torso: {26, 0, -10},
           head: {-20, 0, 10},
           right_arm: {115, 3},
           right_lower_arm: {2, 0, -98},
           right_hand: {-42, 0, 14}
         }},
        {0.38,
         %{
           torso: {46, 0, -18},
           head: {-34, 0, 17},
           right_arm: {82, 7},
           right_lower_arm: {0, 0, -89},
           right_hand: {-42, 0, -4},
           left_arm: {-60, 44},
           left_lower_arm: 14,
           right_leg: {-10, 4},
           right_lower_leg: -40,
           left_leg: {20, 6},
           left_lower_leg: -66
         }},
        {1.0,
         %{
           torso: {46, 0, -18},
           head: {-34, 0, 17},
           right_arm: {80, 7},
           right_lower_arm: {0, 0, -83},
           right_hand: {-42, 0, -2},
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
  defsides ShinKnock, ShinKnockLeft do
    %{
      length: 0.46,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 8},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {34, 0, 36},
           head: {6, 0, -32},
           right_arm: {53, 15},
           right_lower_arm: {2, 0, 23},
           right_hand: {28, 0, 40}
         }},
        {0.18,
         %{
           torso: {44, 0, -10},
           head: {-6, 0, 10},
           right_arm: {50, 11},
           right_lower_arm: {0, 0, 33},
           right_hand: {17, 0, -40}
         }},
        {0.32,
         %{
           torso: {44, 0, -36},
           head: {-6, 0, 34},
           right_arm: {43, 8},
           right_lower_arm: {0, 0, 17},
           right_hand: {12, 0, -29}
         }},
        {0.44,
         %{
           torso: {44, 0, -36},
           head: {-6, 0, 34},
           right_arm: {42, 7},
           right_lower_arm: {0, 0, 6},
           right_hand: {12, 0, -17}
         }},
        {0.74,
         %{
           torso: {26, 0, -4},
           head: {8, 0, 4},
           right_arm: {21, 12},
           right_lower_arm: {23, 0, 4},
           right_hand: {41, 0, -1}
         }},
        {1.0,
         %{torso: 0, head: 35, right_arm: {44, 16}, right_lower_arm: {55, 0, 0}, right_hand: 0}}
      ]
    }
  end

  # The club hangs low behind the hip.
  defsides UpwardKnockCharge, UpwardKnockChargeLeft do
    %{
      length: 0.26,
      blend: 0.06,
      own_view: %{parts: [:right_arm], raise: 40},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {26, 0, 8},
           head: {12, 0, -8},
           right_arm: {23, 5},
           right_lower_arm: {2, 0, 75},
           right_hand: {-51, 0, -6}
         }},
        {1.0,
         %{
           torso: {32, 0, 26},
           head: {8, 0, -24},
           right_arm: {15, 14},
           right_lower_arm: {0, 0, 22},
           right_hand: {-60, 0, -27}
         }}
      ]
    }
  end

  # Up under the chin out of the slide.
  defsides UpwardKnock, UpwardKnockLeft do
    %{
      length: 0.56,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 2},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {32, 0, 26},
           head: {8, 0, -24},
           right_arm: {21, 16},
           right_lower_arm: {0, 0, -107},
           right_hand: {3, 0, -29}
         }},
        {0.15,
         %{
           torso: {42, 0, -14},
           head: {-4, 0, 14},
           right_arm: {56, 11},
           right_lower_arm: {7, 0, -161},
           right_hand: {-60, 0, 7}
         }},
        {0.28,
         %{
           torso: {20, 0, -34},
           head: {8, 0, 32},
           right_arm: {71, 29},
           right_lower_arm: {24, 0, -112},
           right_hand: {-60, 0, 40}
         }},
        {0.44,
         %{
           torso: {20, 0, -34},
           head: {8, 0, 32},
           right_arm: {69, 30},
           right_lower_arm: {29, 0, -110},
           right_hand: {-60, 0, 40}
         }},
        {0.76,
         %{
           torso: {26, 0, -4},
           head: {8, 0, 4},
           right_arm: {0, 19},
           right_lower_arm: {77, 0, -129},
           right_hand: {-60, 0, 40}
         }},
        {1.0,
         %{torso: 0, head: 35, right_arm: {44, 16}, right_lower_arm: {55, 0, 0}, right_hand: 0}}
      ]
    }
  end

  # At the knee of the target, still on one knee.
  defsides KneeKnock, KneeKnockLeft do
    %{
      length: 0.44,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 8},
      touching: :ground,
      frames: [
        {0.0,
         %{
           torso: {20, 0, 38},
           head: {-15, 0, -36},
           right_arm: {57, 17},
           right_lower_arm: {1, 0, 21},
           right_hand: {16, 0, 25},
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
           torso: {30, 0, -10},
           head: {-22, 0, 10},
           right_arm: {80, 9},
           right_lower_arm: {1, 0, 12},
           right_hand: {4, 0, -10},
           right_leg: {84, 6},
           right_lower_leg: -88,
           right_foot: 4,
           left_leg: {-8, 5},
           left_lower_leg: -84,
           left_foot: -30
         }},
        {0.31,
         %{
           torso: {30, 0, -38},
           head: {-22, 0, 36},
           right_arm: {47, 4},
           right_lower_arm: {51, 0, 5},
           right_hand: {-27, 0, -14},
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
           torso: {30, 0, -38},
           head: {-22, 0, 36},
           right_arm: {43, 4},
           right_lower_arm: {56, 0, 1},
           right_hand: {-29, 0, -15},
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
           right_arm: {14, 13},
           right_lower_arm: {93, 0, 8},
           right_hand: {-4, 0, 9},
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

  # Low beside the leg.
  defsides RisingBlowCharge, RisingBlowChargeLeft do
    %{
      length: 0.3,
      blend: 0.08,
      own_view: %{parts: [:right_arm], raise: 34},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {22, 0, 10},
           head: {-16, 0, -10},
           right_arm: {8, 18},
           right_lower_arm: {77, 0, -63},
           right_hand: {-11, 0, -29},
           left_arm: {40, 10},
           left_lower_arm: 50
         }},
        {1.0,
         %{
           torso: {14, 0, 28},
           head: {-10, 0, -27},
           right_arm: {35, 10},
           right_lower_arm: {4, 0, -84},
           right_hand: {8, 0, -29},
           left_arm: {50, 10},
           left_lower_arm: 40
         }}
      ]
    }
  end

  # The legs push up, and the club comes up with them.
  defsides RisingBlow, RisingBlowLeft do
    %{
      length: 0.6,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 4},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {14, 0, 28},
           head: {-10, 0, -27},
           right_arm: {37, 10},
           right_lower_arm: {0, 0, -85},
           right_hand: {7, 0, -25},
           left_arm: {50, 10},
           left_lower_arm: 40
         }},
        {0.14,
         %{
           torso: {14, 0, -12},
           head: {-10, 0, 11},
           right_arm: {81, 11},
           right_lower_arm: {3, 0, -157},
           right_hand: {-51, 0, 10}
         }},
        {0.26,
         %{
           torso: {-6, 0, -34},
           head: {4, 0, 32},
           right_arm: {104, 24},
           right_lower_arm: {13, 0, -118},
           right_hand: {-60, 0, 36},
           left_arm: {-34, 26},
           left_lower_arm: 34
         }},
        {0.44,
         %{
           torso: {-6, 0, -34},
           head: {4, 0, 32},
           right_arm: {104, 23},
           right_lower_arm: {18, 0, -118},
           right_hand: {-60, 0, 36}
         }},
        {0.75,
         %{
           torso: {6, 0, -6},
           head: {-4, 0, 6},
           right_arm: {10, 26},
           right_lower_arm: {100, 0, -95},
           right_hand: {-49, 0, 40},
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

  # Across ahead. The other hand holds the rope.
  defsides RopeKnock, RopeKnockLeft do
    %{
      length: 0.44,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 14},
      touching: :nothing,
      frames: [
        {0.0,
         %{
           torso: {2, 0, 40},
           head: {-2, 0, -38},
           right_arm: {83, 12},
           right_lower_arm: {0, 0, 46},
           right_hand: {7, 0, 13},
           left_arm: {186, 4},
           left_lower_arm: 14,
           left_leg: {34, 5},
           left_lower_leg: -52,
           right_leg: {8, 5},
           right_lower_leg: -34
         }},
        {0.17,
         %{
           torso: {8, 0, -10},
           head: {-6, 0, 10},
           right_arm: {84, 6},
           right_lower_arm: {0, 0, 53},
           right_hand: {-14, 0, -7}
         }},
        {0.31,
         %{
           torso: {10, 0, -34},
           head: {-8, 0, 32},
           right_arm: {74, 7},
           right_lower_arm: {2, 0, 70},
           right_hand: {-42, 0, -20}
         }},
        {0.43,
         %{
           torso: {10, 0, -34},
           head: {-8, 0, 32},
           right_arm: {72, 6},
           right_lower_arm: {6, 0, 66},
           right_hand: {-43, 0, -20}
         }},
        {0.73,
         %{
           torso: {4, 0, 0},
           head: {-3, 0, 0},
           right_arm: {18, 0},
           right_lower_arm: {92, 0, 117},
           right_hand: {-43, 0, -40},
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

  # The body turns away on the rope with the club far out behind.
  defsides RoundBlowCharge, RoundBlowChargeLeft do
    %{
      length: 0.25,
      blend: 0.1,
      own_view: %{parts: [:right_arm], raise: -4},
      touching: :nothing,
      frames: [
        {0.0,
         %{
           torso: {0, 0, 14},
           head: {0, 0, -13},
           right_arm: {38, 29},
           right_lower_arm: {75, 0, 96},
           right_hand: {26, 0, 13},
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
           right_arm: {80, 23},
           right_lower_arm: {1, 0, 96},
           right_hand: {20, 0, -40},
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

  # The whole body goes once around its rope behind the club.
  defsides RoundBlow, RoundBlowLeft do
    %{
      length: 0.72,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 12},
      touching: :nothing,
      look: :none,
      frames: [
        {0.0,
         %{
           torso: {-4, 0, 34},
           head: {3, 0, -32},
           right_arm: {82, 22},
           right_lower_arm: {2, 0, 41},
           right_hand: {20, 0, 40},
           left_arm: {186, 4},
           left_lower_arm: 14,
           left_leg: {34, 5},
           left_lower_leg: -52,
           right_leg: {8, 5},
           right_lower_leg: -34,
           root: 0
         }},
        {0.14,
         %{
           torso: {8, 0, -14},
           head: {-6, 0, 13},
           right_arm: {83, 15},
           right_lower_arm: {0, 0, 43},
           right_hand: {-14, 0, -3},
           right_leg: {-24, 6},
           left_leg: {-10, 8},
           root: {0, 0, -60}
         }},
        {0.7,
         %{
           torso: {8, 0, -14},
           head: {-6, 0, 13},
           right_arm: {83, 15},
           right_lower_arm: {0, 0, 46},
           right_hand: {-14, 0, -4},
           right_leg: {-24, 6},
           left_leg: {-10, 8},
           root: {0, 0, -360}
         }},
        {1.0,
         %{
           torso: 0,
           head: 0,
           right_arm: {44, 16},
           right_lower_arm: {55, 0, 0},
           right_hand: 0,
           left_arm: {186, 4},
           root: {0, 0, -360}
         }}
      ]
    }
  end

  # Short, from the elbow.
  defsides ShortKnock, ShortKnockLeft do
    %{
      length: 0.4,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 14},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-22, 8, 10},
           head: {-58, 4, -12},
           right_arm: {81, 26},
           right_lower_arm: {103, 0, 86},
           right_hand: {8, 0, 18},
           left_arm: {86, 22, 9},
           left_lower_arm: 20
         }},
        {0.18,
         %{
           torso: {-30, -12, -8},
           head: {-51, 1, 14},
           right_arm: {106, 20},
           right_lower_arm: {27, 0, 115},
           right_hand: {-32, 0, -23},
           left_arm: {83, 6, -13},
           left_lower_arm: 0
         }},
        {0.32,
         %{
           torso: {-32, -16, -14},
           head: {-50, 0, 21},
           right_arm: {101, 15},
           right_lower_arm: {32, 0, 117},
           right_hand: {-36, 0, 10},
           left_arm: {82, 1, -18},
           left_lower_arm: 0
         }},
        {0.44,
         %{
           torso: {-32, -16, -14},
           head: {-50, 0, 21},
           right_arm: {96, 15},
           right_lower_arm: {40, 0, 120},
           right_hand: {-33, 0, 17},
           left_arm: {82, 1, -18},
           left_lower_arm: 0
         }},
        {0.74,
         %{
           torso: {-24, 0, 0},
           head: {-56, 0, 0},
           right_arm: {44, 19},
           right_lower_arm: {110, 0, 103},
           right_hand: {-29, 0, -22},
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

  # The club goes back beside the ribs, low over the ground.
  defsides GroundKnockCharge, GroundKnockChargeLeft do
    %{
      length: 0.3,
      blend: 0.08,
      own_view: %{parts: [:right_arm], raise: 22},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-24, 4, 4},
           head: {-56, 1, -6},
           right_arm: {55, 20},
           right_lower_arm: {83, 0, 5},
           right_hand: {-24, 0, 3},
           left_arm: {85, 16, 4},
           left_lower_arm: 0
         }},
        {1.0,
         %{
           torso: {-22, 12, 16},
           head: {-58, 7, -19},
           right_arm: {69, 24},
           right_lower_arm: {70, 0, 68},
           right_hand: {0, 0, 40},
           left_arm: {85, 27, 14},
           left_lower_arm: 30
         }}
      ]
    }
  end

  # Out from the side and up under the chin.
  defsides GroundKnock, GroundKnockLeft do
    %{
      length: 0.56,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 10},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-22, 12, 16},
           head: {-58, 7, -19},
           right_arm: {68, 24},
           right_lower_arm: {71, 0, 85},
           right_hand: {1, 0, 24},
           left_arm: {85, 27, 14},
           left_lower_arm: 30
         }},
        {0.15,
         %{
           torso: {-30, -8, -4},
           head: {-50, 2, 9},
           right_arm: {111, 15},
           right_lower_arm: {8, 0, 156},
           right_hand: {-53, 0, -13},
           left_arm: {82, 9, -9},
           left_lower_arm: 0
         }},
        {0.28,
         %{
           torso: {-20, -18, -16},
           head: {-61, -5, 23},
           right_arm: {140, 18},
           right_lower_arm: {85, 0, 71},
           right_hand: {-49, 0, 40},
           left_arm: {94, -5, -17},
           left_lower_arm: 0
         }},
        {0.45,
         %{
           torso: {-20, -18, -16},
           head: {-61, -5, 23},
           right_arm: {141, 17},
           right_lower_arm: {87, 0, 60},
           right_hand: {-55, 0, 30},
           left_arm: {94, -5, -17},
           left_lower_arm: 0
         }},
        {0.76,
         %{
           torso: {-24, 0, 0},
           head: {-56, 0, 0},
           right_arm: {46, 23},
           right_lower_arm: {104, 0, 51},
           right_hand: {-18, 0, -13},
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
