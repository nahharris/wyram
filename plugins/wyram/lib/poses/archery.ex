defmodule Wyram.Poses.Archery do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :pose
  import Wyram.Poses.Sides

  # Shots with a bow in the right hand, and mirrored for the left one. While it draws, the client keeps the
  # other hand at the string, so its angles here count only before and after. Through the eyes that hand would
  # cover the aim, so only the arm with the bow is there. Every pose with `Draw` at its
  # end draws and holds, and the shot begins where it ends. A quick shot leaves at the click.
  # In a slide the hips already lean 35 degrees back.

  # The side turns to the target, and the string goes to the cheek.
  defsides BowDraw, BowDrawLeft do
    %{
      length: 0.3,
      blend: 0.1,
      own_view: %{parts: [:right_arm], raise: 0},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {4, 0, -12},
           head: {-3, 0, 11},
           right_arm: {80, -25, -42},
           right_lower_arm: 5,
           right_hand: {62, 60, -15},
           left_arm: {50, 20},
           left_lower_arm: 80
         }},
        {0.35,
         %{
           torso: {2, 0, -33},
           head: {-2, 0, 31},
           right_arm: {81, 5, -47},
           right_lower_arm: 19,
           right_hand: {29, 66, 15},
           left_arm: {60, 30},
           left_lower_arm: 95
         }},
        {1.0,
         %{
           torso: {0, 0, -62},
           head: {0, 0, 59},
           right_arm: {69, 69, -19},
           right_lower_arm: 44,
           right_hand: {7, 38, 38},
           left_arm: {70, 40},
           left_lower_arm: 110
         }}
      ]
    }
  end

  # The bow tips ahead, and the other hand stays back.
  defsides BowShot, BowShotLeft do
    %{
      length: 0.5,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 0},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {0, 0, -62},
           head: {0, 0, 59},
           right_arm: {69, 69, -19},
           right_lower_arm: 44,
           right_hand: {7, 38, 38},
           left_arm: {74, 46},
           left_lower_arm: 100
         }},
        {0.2,
         %{
           torso: {0, 0, -62},
           head: {0, 0, 59},
           right_arm: {75, 67, -25},
           right_lower_arm: 35,
           right_hand: {-8, 28, 46},
           left_arm: {20, 74},
           left_lower_arm: 70
         }},
        {0.45,
         %{
           torso: {0, 0, -62},
           head: {0, 0, 59},
           right_arm: {75, 67, -25},
           right_lower_arm: 33,
           right_hand: {-13, 24, 47},
           left_arm: {-4, 56},
           left_lower_arm: 60
         }},
        {1.0,
         %{
           torso: 0,
           head: 0,
           right_arm: {44, 16},
           right_lower_arm: 55,
           right_hand: {0, 0},
           left_arm: {10, 10},
           left_lower_arm: 30
         }}
      ]
    }
  end

  # Hardly any draw, from in front of the chest.
  defsides BowQuickShot, BowQuickShotLeft do
    %{
      length: 0.4,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 0},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {6, 0, -28},
           head: {-4, 0, 27},
           right_arm: {89, 17, -49},
           right_lower_arm: 5,
           right_hand: {33, 57, 36},
           left_arm: {56, 30},
           left_lower_arm: 100
         }},
        {0.2,
         %{
           torso: {6, 0, -28},
           head: {-4, 0, 27},
           right_arm: {88, 17, -49},
           right_lower_arm: 5,
           right_hand: {12, 47, 51},
           left_arm: {14, 50},
           left_lower_arm: 86
         }},
        {0.45,
         %{
           torso: {6, 0, -28},
           head: {-4, 0, 27},
           right_arm: {87, 17, -49},
           right_lower_arm: 5,
           right_hand: {8, 45, 53},
           left_arm: {0, 40},
           left_lower_arm: 70
         }},
        {1.0,
         %{
           torso: 0,
           head: 0,
           right_arm: {44, 16},
           right_lower_arm: 55,
           right_hand: {0, 0},
           left_arm: {10, 10},
           left_lower_arm: 30
         }}
      ]
    }
  end

  # Low over the running legs, with the bow aslant.
  defsides RunningBowDraw, RunningBowDrawLeft do
    %{
      length: 0.3,
      blend: 0.1,
      own_view: %{parts: [:right_arm], raise: 0},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {14, 0, -3},
           head: {-10, 0, 3},
           right_arm: {81, -29, -41},
           right_lower_arm: 5,
           right_hand: {85, 69, -18},
           left_arm: {50, 20},
           left_lower_arm: 80
         }},
        {0.35,
         %{
           torso: {15, 0, -26},
           head: {-11, 0, 24},
           right_arm: {93, -6, -47},
           right_lower_arm: 5,
           right_hand: {16, 83, 50},
           left_arm: {60, 30},
           left_lower_arm: 95
         }},
        {1.0,
         %{
           torso: {16, 0, -56},
           head: {-12, 0, 53},
           right_arm: {114, 60, -56},
           right_lower_arm: 26,
           right_hand: {-12, 52, 82},
           left_arm: {70, 40},
           left_lower_arm: 110
         }}
      ]
    }
  end

  # The bow follows the arrow while the legs run on.
  defsides RunningBowShot, RunningBowShotLeft do
    %{
      length: 0.5,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 0},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {16, 0, -56},
           head: {-12, 0, 53},
           right_arm: {114, 60, -56},
           right_lower_arm: 26,
           right_hand: {-12, 52, 82},
           left_arm: {74, 46},
           left_lower_arm: 100
         }},
        {0.2,
         %{
           torso: {16, 0, -56},
           head: {-12, 0, 53},
           right_arm: {116, 56, -59},
           right_lower_arm: 14,
           right_hand: {-22, 40, 81},
           left_arm: {20, 74},
           left_lower_arm: 70
         }},
        {0.45,
         %{
           torso: {16, 0, -56},
           head: {-12, 0, 53},
           right_arm: {117, 55, -59},
           right_lower_arm: 11,
           right_hand: {-25, 36, 80},
           left_arm: {-4, 56},
           left_lower_arm: 60
         }},
        {1.0,
         %{
           torso: 0,
           head: 0,
           right_arm: {44, 16},
           right_lower_arm: 55,
           right_hand: {0, 0},
           left_arm: {10, 10},
           left_lower_arm: 30
         }}
      ]
    }
  end

  # A flick from beside the hip.
  defsides RunningBowQuickShot, RunningBowQuickShotLeft do
    %{
      length: 0.4,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 0},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {18, 0, -24},
           head: {-14, 0, 23},
           right_arm: {91, 22, -50},
           right_lower_arm: 5,
           right_hand: {-8, 68, 105},
           left_arm: {56, 30},
           left_lower_arm: 100
         }},
        {0.2,
         %{
           torso: {18, 0, -24},
           head: {-14, 0, 23},
           right_arm: {90, 22, -49},
           right_lower_arm: 5,
           right_hand: {-17, 56, 103},
           left_arm: {14, 50},
           left_lower_arm: 86
         }},
        {0.45,
         %{
           torso: {18, 0, -24},
           head: {-14, 0, 23},
           right_arm: {90, 22, -49},
           right_lower_arm: 5,
           right_hand: {-19, 53, 102},
           left_arm: {0, 40},
           left_lower_arm: 70
         }},
        {1.0,
         %{
           torso: 0,
           head: 0,
           right_arm: {44, 16},
           right_lower_arm: 55,
           right_hand: {0, 0},
           left_arm: {10, 10},
           left_lower_arm: 30
         }}
      ]
    }
  end

  # The back bends, with the bow high.
  defsides FallingBowDraw, FallingBowDrawLeft do
    %{
      length: 0.3,
      blend: 0.1,
      own_view: %{parts: [:right_arm], raise: 0},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-4, 0, -8},
           head: {3, 0, 8},
           right_arm: {87, -27, -40},
           right_lower_arm: 5,
           right_hand: {33, 60, 9},
           left_arm: {50, 20},
           left_lower_arm: 80
         }},
        {0.35,
         %{
           torso: {-8, 0, -29},
           head: {6, 0, 28},
           right_arm: {85, -4, -47},
           right_lower_arm: 5,
           right_hand: {14, 65, 34},
           left_arm: {60, 30},
           left_lower_arm: 95
         }},
        {1.0,
         %{
           torso: {-14, 0, -58},
           head: {10, 0, 55},
           right_arm: {28, 64, 13},
           right_lower_arm: 58,
           right_hand: {-5, 38, 48},
           left_arm: {70, 40},
           left_lower_arm: 110
         }}
      ]
    }
  end

  # The body straightens behind the arrow.
  defsides FallingBowShot, FallingBowShotLeft do
    %{
      length: 0.5,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 0},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-14, 0, -58},
           head: {10, 0, 55},
           right_arm: {28, 64, 13},
           right_lower_arm: 58,
           right_hand: {-5, 38, 48},
           left_arm: {74, 46},
           left_lower_arm: 100
         }},
        {0.2,
         %{
           torso: {-14, 0, -58},
           head: {10, 0, 55},
           right_arm: {31, 63, 8},
           right_lower_arm: 52,
           right_hand: {-20, 26, 54},
           left_arm: {20, 74},
           left_lower_arm: 70
         }},
        {0.45,
         %{
           torso: {-14, 0, -58},
           head: {10, 0, 55},
           right_arm: {31, 63, 8},
           right_lower_arm: 51,
           right_hand: {-25, 21, 55},
           left_arm: {-4, 56},
           left_lower_arm: 60
         }},
        {1.0,
         %{
           torso: 0,
           head: 0,
           right_arm: {44, 16},
           right_lower_arm: 55,
           right_hand: {0, 0},
           left_arm: {10, 10},
           left_lower_arm: 30
         }}
      ]
    }
  end

  # Down over the bow.
  defsides FallingBowQuickShot, FallingBowQuickShotLeft do
    %{
      length: 0.4,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 0},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {14, 0, -26},
           head: {-10, 0, 25},
           right_arm: {107, 15, -55},
           right_lower_arm: 5,
           right_hand: {21, 52, 46},
           left_arm: {56, 30},
           left_lower_arm: 100
         }},
        {0.2,
         %{
           torso: {14, 0, -26},
           head: {-10, 0, 25},
           right_arm: {105, 16, -54},
           right_lower_arm: 5,
           right_hand: {4, 41, 55},
           left_arm: {14, 50},
           left_lower_arm: 86
         }},
        {0.45,
         %{
           torso: {14, 0, -26},
           head: {-10, 0, 25},
           right_arm: {105, 16, -54},
           right_lower_arm: 5,
           right_hand: {0, 38, 56},
           left_arm: {0, 40},
           left_lower_arm: 70
         }},
        {1.0,
         %{
           torso: 0,
           head: 0,
           right_arm: {44, 16},
           right_lower_arm: 55,
           right_hand: {0, 0},
           left_arm: {10, 10},
           left_lower_arm: 30
         }}
      ]
    }
  end

  # Lying back, with the bow level over the legs.
  defsides SlidingBowDraw, SlidingBowDrawLeft do
    %{
      length: 0.3,
      blend: 0.1,
      own_view: %{parts: [:right_arm], raise: 0},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {20, 0, -8},
           head: {15, 0, 7},
           right_arm: {62, -29, -46},
           right_lower_arm: 5,
           right_hand: {74, 100},
           left_arm: {50, 20},
           left_lower_arm: 80
         }},
        {0.35,
         %{
           torso: {18, 0, -27},
           head: {17, 0, 26},
           right_arm: {60, -8, -47},
           right_lower_arm: 5,
           right_hand: {85, 125, 4},
           left_arm: {60, 30},
           left_lower_arm: 95
         }},
        {1.0,
         %{
           torso: {16, 0, -52},
           head: {19, 0, 49},
           right_arm: {43, 37, -32},
           right_lower_arm: 5,
           right_hand: {120, 148, -1},
           left_arm: {70, 40},
           left_lower_arm: 110
         }}
      ]
    }
  end

  # The bow lifts off from the legs.
  defsides SlidingBowShot, SlidingBowShotLeft do
    %{
      length: 0.5,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 0},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {16, 0, -52},
           head: {19, 0, 49},
           right_arm: {43, 37, -32},
           right_lower_arm: 5,
           right_hand: {120, 148, -1},
           left_arm: {74, 46},
           left_lower_arm: 100
         }},
        {0.2,
         %{
           torso: {16, 0, -52},
           head: {19, 0, 49},
           right_arm: {41, 37, -32},
           right_lower_arm: 5,
           right_hand: {119, 161, -17},
           left_arm: {20, 74},
           left_lower_arm: 70
         }},
        {0.45,
         %{
           torso: {16, 0, -52},
           head: {19, 0, 49},
           right_arm: {41, 36, -33},
           right_lower_arm: 5,
           right_hand: {118, 166, -23},
           left_arm: {-4, 56},
           left_lower_arm: 60
         }},
        {1.0,
         %{
           torso: 0,
           head: 35,
           right_arm: {44, 16},
           right_lower_arm: 55,
           right_hand: {0, 0},
           left_arm: {10, 10},
           left_lower_arm: 30
         }}
      ]
    }
  end

  # From the hip, with the bow level.
  defsides SlidingBowQuickShot, SlidingBowQuickShotLeft do
    %{
      length: 0.4,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 0},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {24, 0, -24},
           head: {11, 0, 23},
           right_arm: {55, 12, -45},
           right_lower_arm: 5,
           right_hand: {117, 136, 1},
           left_arm: {56, 30},
           left_lower_arm: 100
         }},
        {0.2,
         %{
           torso: {24, 0, -24},
           head: {11, 0, 23},
           right_arm: {54, 12, -46},
           right_lower_arm: 5,
           right_hand: {117, 146, -12},
           left_arm: {14, 50},
           left_lower_arm: 86
         }},
        {0.45,
         %{
           torso: {24, 0, -24},
           head: {11, 0, 23},
           right_arm: {53, 12, -46},
           right_lower_arm: 5,
           right_hand: {117, 148, -15},
           left_arm: {0, 40},
           left_lower_arm: 70
         }},
        {1.0,
         %{
           torso: 0,
           head: 35,
           right_arm: {44, 16},
           right_lower_arm: 55,
           right_hand: {0, 0},
           left_arm: {10, 10},
           left_lower_arm: 30
         }}
      ]
    }
  end

  # Bent low, with the bow close over the ground.
  defsides RisingBowDraw, RisingBowDrawLeft do
    %{
      length: 0.3,
      blend: 0.1,
      own_view: %{parts: [:right_arm], raise: 0},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {26, 0, -3},
           head: {-20, 0, 3},
           right_arm: {92, -30, -38},
           right_lower_arm: 5,
           right_hand: {97, 74, -24},
           left_arm: {50, 20},
           left_lower_arm: 80
         }},
        {0.35,
         %{
           torso: {27, 0, -24},
           head: {-20, 0, 23},
           right_arm: {104, -9, -49},
           right_lower_arm: 5,
           right_hand: {116, 97, -43},
           left_arm: {60, 30},
           left_lower_arm: 95
         }},
        {1.0,
         %{
           torso: {28, 0, -52},
           head: {-21, 0, 49},
           right_arm: {121, 57, -62},
           right_lower_arm: 38,
           right_hand: {137, 127, -66},
           left_arm: {70, 40},
           left_lower_arm: 110
         }}
      ]
    }
  end

  # The body rises behind the arrow.
  defsides RisingBowShot, RisingBowShotLeft do
    %{
      length: 0.5,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 0},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {28, 0, -52},
           head: {-21, 0, 49},
           right_arm: {121, 57, -62},
           right_lower_arm: 38,
           right_hand: {137, 127, -66},
           left_arm: {74, 46},
           left_lower_arm: 100
         }},
        {0.2,
         %{
           torso: {28, 0, -52},
           head: {-21, 0, 49},
           right_arm: {119, 57, -61},
           right_lower_arm: 35,
           right_hand: {128, 139, -73},
           left_arm: {20, 74},
           left_lower_arm: 70
         }},
        {0.45,
         %{
           torso: {28, 0, -52},
           head: {-21, 0, 49},
           right_arm: {118, 57, -60},
           right_lower_arm: 34,
           right_hand: {125, 143, -76},
           left_arm: {-4, 56},
           left_lower_arm: 60
         }},
        {1.0,
         %{
           torso: 0,
           head: 0,
           right_arm: {44, 16},
           right_lower_arm: 55,
           right_hand: {0, 0},
           left_arm: {10, 10},
           left_lower_arm: 30
         }}
      ]
    }
  end

  # Up from the knees.
  defsides RisingBowQuickShot, RisingBowQuickShotLeft do
    %{
      length: 0.4,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 0},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {22, 0, -22},
           head: {-16, 0, 21},
           right_arm: {94, 17, -51},
           right_lower_arm: 5,
           right_hand: {-40, 62, 144},
           left_arm: {56, 30},
           left_lower_arm: 100
         }},
        {0.2,
         %{
           torso: {22, 0, -22},
           head: {-16, 0, 21},
           right_arm: {93, 17, -50},
           right_lower_arm: 5,
           right_hand: {-41, 51, 132},
           left_arm: {14, 50},
           left_lower_arm: 86
         }},
        {0.45,
         %{
           torso: {22, 0, -22},
           head: {-16, 0, 21},
           right_arm: {93, 17, -50},
           right_lower_arm: 5,
           right_hand: {-42, 48, 130},
           left_arm: {0, 40},
           left_lower_arm: 70
         }},
        {1.0,
         %{
           torso: 0,
           head: 0,
           right_arm: {44, 16},
           right_lower_arm: 55,
           right_hand: {0, 0},
           left_arm: {10, 10},
           left_lower_arm: 30
         }}
      ]
    }
  end

  # The rope holds the belt, and both hands hold the bow.
  defsides RopeBowDraw, RopeBowDrawLeft do
    %{
      length: 0.3,
      blend: 0.1,
      own_view: %{parts: [:right_arm], raise: 0},
      touching: :nothing,
      frames: [
        {0.0,
         %{
           torso: {-6, 0, -7},
           head: {4, 0, 7},
           right_arm: {73, -27, -43},
           right_lower_arm: 5,
           right_hand: {54, 66, -2},
           left_arm: {50, 20},
           left_lower_arm: 80,
           left_leg: {34, 5},
           left_lower_leg: -52,
           right_leg: {8, 5},
           right_lower_leg: -34
         }},
        {0.35,
         %{
           torso: {-8, 0, -29},
           head: {6, 0, 27},
           right_arm: {75, -4, -46},
           right_lower_arm: 5,
           right_hand: {22, 75, 35},
           left_arm: {60, 30},
           left_lower_arm: 95
         }},
        {1.0,
         %{
           torso: {-12, 0, -58},
           head: {9, 0, 55},
           right_arm: {32, 60, 1},
           right_lower_arm: 51,
           right_hand: {-7, 52, 59},
           left_arm: {70, 40},
           left_lower_arm: 110
         }}
      ]
    }
  end

  # One hand goes back to the rope.
  defsides RopeBowShot, RopeBowShotLeft do
    %{
      length: 0.5,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 0},
      touching: :nothing,
      frames: [
        {0.0,
         %{
           torso: {-12, 0, -58},
           head: {9, 0, 55},
           right_arm: {32, 60, 1},
           right_lower_arm: 51,
           right_hand: {-7, 52, 59},
           left_arm: {74, 46},
           left_lower_arm: 100
         }},
        {0.2,
         %{
           torso: {-12, 0, -58},
           head: {9, 0, 55},
           right_arm: {37, 59, -4},
           right_lower_arm: 43,
           right_hand: {-21, 38, 67},
           left_arm: {20, 74},
           left_lower_arm: 70
         }},
        {0.45,
         %{
           torso: {-12, 0, -58},
           head: {9, 0, 55},
           right_arm: {38, 58, -6},
           right_lower_arm: 41,
           right_hand: {-26, 32, 68},
           left_arm: {-4, 56},
           left_lower_arm: 60
         }},
        {1.0,
         %{
           torso: 0,
           head: 0,
           right_arm: {44, 16},
           right_lower_arm: 55,
           right_hand: {0, 0},
           left_arm: {186, 4},
           left_lower_arm: 14
         }}
      ]
    }
  end

  # One quick arrow, and the hand is at the rope again.
  defsides RopeBowQuickShot, RopeBowQuickShotLeft do
    %{
      length: 0.4,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 0},
      touching: :nothing,
      frames: [
        {0.0,
         %{
           torso: {-4, 0, -26},
           head: {3, 0, 25},
           right_arm: {80, 16, -47},
           right_lower_arm: 5,
           right_hand: {18, 62, 57},
           left_arm: {56, 30},
           left_lower_arm: 100,
           left_leg: {34, 5},
           left_lower_leg: -52,
           right_leg: {8, 5},
           right_lower_leg: -34
         }},
        {0.2,
         %{
           torso: {-4, 0, -26},
           head: {3, 0, 25},
           right_arm: {78, 17, -46},
           right_lower_arm: 5,
           right_hand: {-1, 50, 68},
           left_arm: {14, 50},
           left_lower_arm: 86
         }},
        {0.45,
         %{
           torso: {-4, 0, -26},
           head: {3, 0, 25},
           right_arm: {78, 17, -46},
           right_lower_arm: 5,
           right_hand: {-4, 47, 69},
           left_arm: {0, 40},
           left_lower_arm: 70
         }},
        {1.0,
         %{
           torso: 0,
           head: 0,
           right_arm: {44, 16},
           right_lower_arm: 55,
           right_hand: {0, 0},
           left_arm: {186, 4},
           left_lower_arm: 14
         }}
      ]
    }
  end
end
