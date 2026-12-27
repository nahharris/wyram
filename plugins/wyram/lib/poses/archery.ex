defmodule Wyram.Poses.Archery do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :pose
  import Wyram.Poses.Sides

  # Shots with a bow in the right hand, and mirrored for the left one. While it draws, the client keeps the
  # other hand at the string, so its angles here count only before and after. Every pose with `Draw` at its
  # end draws and holds, and the shot begins where it ends. A quick shot leaves at the click.
  # In a slide the hips already lean 35 degrees back.

  # The side turns to the target, and the string goes to the cheek.
  defsides BowDraw, BowDrawLeft do
    %{
      length: 0.3,
      blend: 0.1,
      own_view: %{parts: [:right_arm, :left_arm], raise: 0},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {4, 0, -26},
           head: {-3, 0, 25},
           right_arm: {63, 24, -42},
           right_lower_arm: 36,
           right_hand: {40, 60, 17},
           left_arm: {50, 20},
           left_lower_arm: 80
         }},
        {0.35,
         %{
           torso: {2, 0, -44},
           head: {-2, 0, 42},
           right_arm: {74, 44, -38},
           right_lower_arm: 31,
           right_hand: {20, 53, 37},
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
      own_view: %{parts: [:right_arm, :left_arm], raise: 0},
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
      own_view: %{parts: [:right_arm, :left_arm], raise: 0},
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
      own_view: %{parts: [:right_arm, :left_arm], raise: 0},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {14, 0, -20},
           head: {-10, 0, 19},
           right_arm: {73, 17, -46},
           right_lower_arm: 5,
           right_hand: {60, 73, 36},
           left_arm: {50, 20},
           left_lower_arm: 80
         }},
        {0.35,
         %{
           torso: {15, 0, -38},
           head: {-11, 0, 36},
           right_arm: {93, 36, -49},
           right_lower_arm: 5,
           right_hand: {3, 66, 89},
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
      own_view: %{parts: [:right_arm, :left_arm], raise: 0},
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
      own_view: %{parts: [:right_arm, :left_arm], raise: 0},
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
      own_view: %{parts: [:right_arm, :left_arm], raise: 0},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-4, 0, -24},
           head: {3, 0, 23},
           right_arm: {90, 14, -49},
           right_lower_arm: 11,
           right_hand: {23, 42, 31},
           left_arm: {50, 20},
           left_lower_arm: 80
         }},
        {0.35,
         %{
           torso: {-9, 0, -41},
           head: {7, 0, 39},
           right_arm: {89, 32, -48},
           right_lower_arm: 10,
           right_hand: {21, 38, 34},
           left_arm: {60, 30},
           left_lower_arm: 95
         }},
        {1.0,
         %{
           torso: {-14, 0, -58},
           head: {10, 0, 55},
           right_arm: {50, 63, -9},
           right_lower_arm: 52,
           right_hand: {1, 31, 33},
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
      own_view: %{parts: [:right_arm, :left_arm], raise: 0},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-14, 0, -58},
           head: {10, 0, 55},
           right_arm: {50, 63, -9},
           right_lower_arm: 52,
           right_hand: {1, 31, 33},
           left_arm: {74, 46},
           left_lower_arm: 100
         }},
        {0.2,
         %{
           torso: {-14, 0, -58},
           head: {10, 0, 55},
           right_arm: {52, 62, -12},
           right_lower_arm: 46,
           right_hand: {-14, 19, 41},
           left_arm: {20, 74},
           left_lower_arm: 70
         }},
        {0.45,
         %{
           torso: {-14, 0, -58},
           head: {10, 0, 55},
           right_arm: {51, 61, -13},
           right_lower_arm: 45,
           right_hand: {-19, 14, 44},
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
      own_view: %{parts: [:right_arm, :left_arm], raise: 0},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {14, 0, -26},
           head: {-10, 0, 25},
           right_arm: {106, 11, -54},
           right_lower_arm: 5,
           right_hand: {31, 43, 25},
           left_arm: {56, 30},
           left_lower_arm: 100
         }},
        {0.2,
         %{
           torso: {14, 0, -26},
           head: {-10, 0, 25},
           right_arm: {105, 12, -54},
           right_lower_arm: 5,
           right_hand: {13, 34, 37},
           left_arm: {14, 50},
           left_lower_arm: 86
         }},
        {0.45,
         %{
           torso: {14, 0, -26},
           head: {-10, 0, 25},
           right_arm: {104, 12, -54},
           right_lower_arm: 5,
           right_hand: {10, 32, 39},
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
      own_view: %{parts: [:right_arm, :left_arm], raise: 0},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {20, 0, -22},
           head: {15, 0, 21},
           right_arm: {54, 7, -47},
           right_lower_arm: 5,
           right_hand: {128, 110, -31},
           left_arm: {50, 20},
           left_lower_arm: 80
         }},
        {0.35,
         %{
           torso: {18, 0, -37},
           head: {17, 0, 35},
           right_arm: {51, 23, -42},
           right_lower_arm: 5,
           right_hand: {117, 136, -6},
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
      own_view: %{parts: [:right_arm, :left_arm], raise: 0},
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
      own_view: %{parts: [:right_arm, :left_arm], raise: 0},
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
      own_view: %{parts: [:right_arm, :left_arm], raise: 0},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {26, 0, -18},
           head: {-20, 0, 17},
           right_arm: {87, 10, -48},
           right_lower_arm: 5,
           right_hand: {41, 80, 55},
           left_arm: {50, 20},
           left_lower_arm: 80
         }},
        {0.35,
         %{
           torso: {27, 0, -35},
           head: {-20, 0, 33},
           right_arm: {105, 29, -55},
           right_lower_arm: 5,
           right_hand: {-28, 65, 125},
           left_arm: {60, 30},
           left_lower_arm: 95
         }},
        {1.0,
         %{
           torso: {28, 0, -52},
           head: {-21, 0, 49},
           right_arm: {121, 57, -62},
           right_lower_arm: 38,
           right_hand: {-43, 53, 114},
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
      own_view: %{parts: [:right_arm, :left_arm], raise: 0},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {28, 0, -52},
           head: {-21, 0, 49},
           right_arm: {121, 57, -62},
           right_lower_arm: 38,
           right_hand: {-43, 53, 114},
           left_arm: {74, 46},
           left_lower_arm: 100
         }},
        {0.2,
         %{
           torso: {28, 0, -52},
           head: {-21, 0, 49},
           right_arm: {119, 57, -61},
           right_lower_arm: 35,
           right_hand: {-52, 41, 107},
           left_arm: {20, 74},
           left_lower_arm: 70
         }},
        {0.45,
         %{
           torso: {28, 0, -52},
           head: {-21, 0, 49},
           right_arm: {118, 57, -60},
           right_lower_arm: 34,
           right_hand: {-55, 37, 104},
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
      own_view: %{parts: [:right_arm, :left_arm], raise: 0},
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
      own_view: %{parts: [:right_arm, :left_arm], raise: 0},
      touching: :nothing,
      frames: [
        {0.0,
         %{
           torso: {-6, 0, -22},
           head: {4, 0, 21},
           right_arm: {70, 9, -46},
           right_lower_arm: 5,
           right_hand: {41, 63, 33},
           left_arm: {50, 20},
           left_lower_arm: 80,
           left_leg: {34, 5},
           left_lower_leg: -52,
           right_leg: {8, 5},
           right_lower_leg: -34
         }},
        {0.35,
         %{
           torso: {-9, 0, -40},
           head: {7, 0, 38},
           right_arm: {73, 30, -43},
           right_lower_arm: 5,
           right_hand: {17, 62, 58},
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
      own_view: %{parts: [:right_arm, :left_arm], raise: 0},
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
      own_view: %{parts: [:right_arm, :left_arm], raise: 0},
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
