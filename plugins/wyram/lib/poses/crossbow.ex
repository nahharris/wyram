defmodule Wyram.Poses.Crossbow do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :pose
  import Wyram.Poses.Sides

  # Loading and shooting with a crossbow in the right hand, and mirrored for the left one. The client keeps the
  # other hand at the string or at the stock, so its angles here count only on the rope. In a slide the hips
  # already lean 35 degrees back.

  # Braced against the belly, and the back leans into the pull.
  defsides CrossbowLoad, CrossbowLoadLeft do
    %{
      length: 0.3,
      blend: 0.12,
      own_view: %{parts: [:left_arm, :right_arm], raise: 10},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {26, 0, 14},
           head: {-19, 0, -13},
           right_arm: {52, -50, -45},
           right_lower_arm: 20,
           right_hand: {50, 29, -21},
           left_arm: {56, 20},
           left_lower_arm: 80
         }},
        {0.45,
         %{
           torso: {10, 0, 8},
           head: {-8, 0, -8},
           right_arm: {45, -41, -51},
           right_lower_arm: 20,
           right_hand: {53, 37, -16},
           left_arm: {56, 20},
           left_lower_arm: 80
         }},
        {1.0,
         %{
           torso: {-6, 0, 3},
           head: {4, 0, -3},
           right_arm: {38, -32, -55},
           right_lower_arm: 20,
           right_hand: {56, 45, -10},
           left_arm: {56, 20},
           left_lower_arm: 80
         }}
      ]
    }
  end

  # At the shoulder, and ready to shoot.
  defsides CrossbowAim, CrossbowAimLeft do
    %{
      length: 0.3,
      blend: 0.15,
      own_view: %{parts: [:left_arm, :right_arm], raise: 0},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {7, 0, 29},
           head: {-5, 0, -27},
           right_arm: {88, -47, -28},
           right_lower_arm: 20,
           right_hand: {39, 32, -2},
           left_arm: {56, 20},
           left_lower_arm: 80
         }}
      ]
    }
  end

  # From the shoulder, which takes the kick.
  defsides CrossbowShot, CrossbowShotLeft do
    %{
      length: 0.5,
      blend: 0.05,
      own_view: %{parts: [:left_arm, :right_arm], raise: 0},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {7, 0, 29},
           head: {-5, 0, -27},
           right_arm: {88, -47, -28},
           right_lower_arm: 20,
           right_hand: {39, 32, -2},
           left_arm: {56, 20},
           left_lower_arm: 80
         }},
        {0.16,
         %{
           torso: {-3, 0, 30},
           head: {2, 0, -28},
           right_arm: {70, -45, -38},
           right_lower_arm: 29,
           right_hand: {45, 30, -8},
           left_arm: {56, 20},
           left_lower_arm: 80
         }},
        {0.5,
         %{
           torso: {2, 0, 19},
           head: {-2, 0, -18},
           right_arm: {57, -43, -44},
           right_lower_arm: 20,
           right_hand: {49, 29, -4},
           left_arm: {56, 20},
           left_lower_arm: 80
         }},
        {1.0,
         %{
           torso: {2, 0, 19},
           head: {-2, 0, -18},
           right_arm: {57, -43, -44},
           right_lower_arm: 20,
           right_hand: {49, 29, -4},
           left_arm: {56, 20},
           left_lower_arm: 80
         }}
      ]
    }
  end

  # Across the chest, away from the running legs.
  defsides RunningCrossbowLoad, RunningCrossbowLoadLeft do
    %{
      length: 0.3,
      blend: 0.12,
      own_view: %{parts: [:left_arm, :right_arm], raise: 12},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {8, 0, 12},
           head: {-6, 0, -11},
           right_arm: {48, -23, -51},
           right_lower_arm: 26,
           right_hand: {85, 16, 12},
           left_arm: {56, 20},
           left_lower_arm: 80
         }},
        {0.45,
         %{
           torso: {7, 0, 2},
           head: {-5, 0, -2},
           right_arm: {32, -7, -55},
           right_lower_arm: 67,
           right_hand: {67, 20, -3},
           left_arm: {56, 20},
           left_lower_arm: 80
         }},
        {1.0,
         %{
           torso: {6, 0, -10},
           head: {-4, 0, 10},
           right_arm: {25, -3, -58},
           right_lower_arm: 87,
           right_hand: {60, 23, -22},
           left_arm: {56, 20},
           left_lower_arm: 80
         }}
      ]
    }
  end

  # From the chest, at a run.
  defsides RunningCrossbowShot, RunningCrossbowShotLeft do
    %{
      length: 0.5,
      blend: 0.05,
      own_view: %{parts: [:left_arm, :right_arm], raise: 3},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {18, 0, 29},
           head: {-13, 0, -28},
           right_arm: {93, -47, -26},
           right_lower_arm: 20,
           right_hand: {51, 31, -9},
           left_arm: {56, 20},
           left_lower_arm: 80
         }},
        {0.16,
         %{
           torso: {7, 0, 24},
           head: {-5, 0, -23},
           right_arm: {46, -28, -52},
           right_lower_arm: 63,
           right_hand: {52, 29, -23},
           left_arm: {56, 20},
           left_lower_arm: 80
         }},
        {0.5,
         %{
           torso: {8, 0, 17},
           head: {-6, 0, -16},
           right_arm: {55, -42, -45},
           right_lower_arm: 20,
           right_hand: {57, 29, -10},
           left_arm: {56, 20},
           left_lower_arm: 80
         }},
        {1.0,
         %{
           torso: {8, 0, 17},
           head: {-6, 0, -16},
           right_arm: {55, -42, -45},
           right_lower_arm: 20,
           right_hand: {57, 29, -10},
           left_arm: {56, 20},
           left_lower_arm: 80
         }}
      ]
    }
  end

  # Points up, and the arm pulls down.
  defsides FallingCrossbowLoad, FallingCrossbowLoadLeft do
    %{
      length: 0.3,
      blend: 0.12,
      own_view: %{parts: [:left_arm, :right_arm], raise: 10},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-6, 0, 2},
           head: {5, 0, -2},
           right_arm: {29, -19, -59},
           right_lower_arm: 38,
           right_hand: {127, 0, -50},
           left_arm: {56, 20},
           left_lower_arm: 80
         }},
        {0.45,
         %{
           torso: {-1, 0, 2},
           head: {1, 0, -2},
           right_arm: {32, -16, -57},
           right_lower_arm: 41,
           right_hand: {123, 2, -48},
           left_arm: {56, 20},
           left_lower_arm: 80
         }},
        {1.0,
         %{
           torso: {4, 0, 1},
           head: {-3, 0, -1},
           right_arm: {36, -18, -55},
           right_lower_arm: 41,
           right_hand: {120, 3, -47},
           left_arm: {56, 20},
           left_lower_arm: 80
         }}
      ]
    }
  end

  # Held out ahead with both arms.
  defsides FallingCrossbowAim, FallingCrossbowAimLeft do
    %{
      length: 0.3,
      blend: 0.15,
      own_view: %{parts: [:left_arm, :right_arm], raise: 0},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {10, 0, 16},
           head: {-7, 0, -15},
           right_arm: {93, -51, -22},
           right_lower_arm: 20,
           right_hand: {37, 38, -18},
           left_arm: {56, 20},
           left_lower_arm: 80
         }}
      ]
    }
  end

  # Held out with both arms.
  defsides FallingCrossbowShot, FallingCrossbowShotLeft do
    %{
      length: 0.5,
      blend: 0.05,
      own_view: %{parts: [:left_arm, :right_arm], raise: 0},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {10, 0, 16},
           head: {-7, 0, -15},
           right_arm: {93, -51, -22},
           right_lower_arm: 20,
           right_hand: {37, 38, -18},
           left_arm: {56, 20},
           left_lower_arm: 80
         }},
        {0.16,
         %{
           torso: {3, 0, 15},
           head: {-2, 0, -15},
           right_arm: {96, -52, -20},
           right_lower_arm: 20,
           right_hand: {37, 37, -20},
           left_arm: {56, 20},
           left_lower_arm: 80
         }},
        {0.5,
         %{
           torso: {5, 0, 12},
           head: {-4, 0, -12},
           right_arm: {66, -46, -39},
           right_lower_arm: 20,
           right_hand: {44, 33, -9},
           left_arm: {56, 20},
           left_lower_arm: 80
         }},
        {1.0,
         %{
           torso: {5, 0, 12},
           head: {-4, 0, -12},
           right_arm: {66, -46, -39},
           right_lower_arm: 20,
           right_hand: {44, 33, -9},
           left_arm: {56, 20},
           left_lower_arm: 80
         }}
      ]
    }
  end

  # Lies on the thighs, and the string comes to the chest.
  defsides SlidingCrossbowLoad, SlidingCrossbowLoadLeft do
    %{
      length: 0.3,
      blend: 0.12,
      own_view: %{parts: [:left_arm, :right_arm], raise: 6},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {26, 0, 12},
           head: {9, 0, -11},
           right_arm: {33, -45, -56},
           right_lower_arm: 20,
           right_hand: {80, 34, -39},
           left_arm: {56, 20},
           left_lower_arm: 80
         }},
        {0.45,
         %{
           torso: {17, 0, 7},
           head: {18, 0, -6},
           right_arm: {32, -38, -58},
           right_lower_arm: 20,
           right_hand: {82, 41, -38},
           left_arm: {56, 20},
           left_lower_arm: 80
         }},
        {1.0,
         %{
           torso: {8, 0, 2},
           head: {27, 0, -2},
           right_arm: {27, -29, -60},
           right_lower_arm: 20,
           right_hand: {87, 48, -36},
           left_arm: {56, 20},
           left_lower_arm: 80
         }}
      ]
    }
  end

  # Low over the legs, and ready to shoot.
  defsides SlidingCrossbowAim, SlidingCrossbowAimLeft do
    %{
      length: 0.3,
      blend: 0.15,
      own_view: %{parts: [:left_arm, :right_arm], raise: -3},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {20, 0, 23},
           head: {15, 0, -22},
           right_arm: {63, -46, -40},
           right_lower_arm: 20,
           right_hand: {40, 48},
           left_arm: {56, 20},
           left_lower_arm: 80
         }}
      ]
    }
  end

  # Low over the legs.
  defsides SlidingCrossbowShot, SlidingCrossbowShotLeft do
    %{
      length: 0.5,
      blend: 0.05,
      own_view: %{parts: [:left_arm, :right_arm], raise: -3},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {20, 0, 23},
           head: {15, 0, -22},
           right_arm: {63, -46, -40},
           right_lower_arm: 20,
           right_hand: {40, 48},
           left_arm: {56, 20},
           left_lower_arm: 80
         }},
        {0.16,
         %{
           torso: {11, 0, 22},
           head: {24, 0, -21},
           right_arm: {39, -30, -54},
           right_lower_arm: 60,
           right_hand: {29, 49, -7},
           left_arm: {56, 20},
           left_lower_arm: 80
         }},
        {0.5,
         %{
           torso: {11, 0, 16},
           head: {24, 0, -15},
           right_arm: {33, -43, -57},
           right_lower_arm: 20,
           right_hand: {39, 40, -1},
           left_arm: {56, 20},
           left_lower_arm: 80
         }},
        {1.0,
         %{
           torso: {11, 0, 16},
           head: {24, 0, -15},
           right_arm: {33, -43, -57},
           right_lower_arm: 20,
           right_hand: {39, 40, -1},
           left_arm: {56, 20},
           left_lower_arm: 80
         }}
      ]
    }
  end

  # Tilted to the side, close over the knee.
  defsides RisingCrossbowLoad, RisingCrossbowLoadLeft do
    %{
      length: 0.3,
      blend: 0.12,
      own_view: %{parts: [:left_arm, :right_arm], raise: 10},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {43, 0, 19},
           head: {-32, 0, -18},
           right_arm: {57, -55, -40},
           right_lower_arm: 20,
           right_hand: {74, 51, -5},
           left_arm: {56, 20},
           left_lower_arm: 80
         }},
        {0.45,
         %{
           torso: {35, 0, 10},
           head: {-26, 0, -9},
           right_arm: {57, -50, -42},
           right_lower_arm: 20,
           right_hand: {83, 57, -13},
           left_arm: {56, 20},
           left_lower_arm: 80
         }},
        {1.0,
         %{
           torso: {26, 0, -2},
           head: {-19, 0, 2},
           right_arm: {50, -39, -49},
           right_lower_arm: 35,
           right_hand: {90, 63, -26},
           left_arm: {56, 20},
           left_lower_arm: 80
         }}
      ]
    }
  end

  # Close over the knee, and ready to shoot.
  defsides RisingCrossbowAim, RisingCrossbowAimLeft do
    %{
      length: 0.3,
      blend: 0.15,
      own_view: %{parts: [:left_arm, :right_arm], raise: 0},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {33, 0, 26},
           head: {-25, 0, -25},
           right_arm: {89, -48, -27},
           right_lower_arm: 20,
           right_hand: {76, 33, -19},
           left_arm: {56, 20},
           left_lower_arm: 80
         }}
      ]
    }
  end

  # Up from below, close to the ground.
  defsides RisingCrossbowShot, RisingCrossbowShotLeft do
    %{
      length: 0.5,
      blend: 0.05,
      own_view: %{parts: [:left_arm, :right_arm], raise: 0},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {33, 0, 26},
           head: {-25, 0, -25},
           right_arm: {89, -48, -27},
           right_lower_arm: 20,
           right_hand: {76, 33, -19},
           left_arm: {56, 20},
           left_lower_arm: 80
         }},
        {0.16,
         %{
           torso: {25, 0, 21},
           head: {-19, 0, -20},
           right_arm: {55, -33, -47},
           right_lower_arm: 53,
           right_hand: {78, 27, -28},
           left_arm: {56, 20},
           left_lower_arm: 80
         }},
        {0.5,
         %{
           torso: {16, 0, 16},
           head: {-12, 0, -15},
           right_arm: {60, -43, -43},
           right_lower_arm: 20,
           right_hand: {61, 27, -14},
           left_arm: {56, 20},
           left_lower_arm: 80
         }},
        {1.0,
         %{
           torso: {16, 0, 16},
           head: {-12, 0, -15},
           right_arm: {60, -43, -43},
           right_lower_arm: 20,
           right_hand: {61, 27, -14},
           left_arm: {56, 20},
           left_lower_arm: 80
         }}
      ]
    }
  end

  # Hangs from one hand, and the other one pulls the string up.
  defsides RopeCrossbowLoad, RopeCrossbowLoadLeft do
    %{
      length: 0.3,
      blend: 0.12,
      own_view: %{parts: [:left_arm, :right_arm], raise: 13},
      touching: :nothing,
      frames: [
        {0.0,
         %{
           torso: {11, 0, 12},
           head: {-8, 0, -11},
           right_arm: {39, -41, -54},
           right_lower_arm: 20,
           right_hand: {45, 11, -23},
           left_arm: {56, 20},
           left_lower_arm: 80,
           left_leg: {34, 5},
           left_lower_leg: -52,
           right_leg: {8, 5},
           right_lower_leg: -34
         }},
        {0.45,
         %{
           torso: {-1, 0, 6},
           head: {1, 0, -5},
           right_arm: {36, -33, -56},
           right_lower_arm: 20,
           right_hand: {52, 18, -20},
           left_arm: {56, 20},
           left_lower_arm: 80,
           left_leg: {34, 5},
           left_lower_leg: -52,
           right_leg: {8, 5},
           right_lower_leg: -34
         }},
        {1.0,
         %{
           torso: {-12, 0, 1},
           head: {9, 0, -1},
           right_arm: {34, -25, -57},
           right_lower_arm: 20,
           right_hand: {59, 23, -16},
           left_arm: {56, 20},
           left_lower_arm: 80,
           left_leg: {34, 5},
           left_lower_leg: -52,
           right_leg: {8, 5},
           right_lower_leg: -34
         }}
      ]
    }
  end

  # One arm holds it out ahead.
  defsides RopeCrossbowAim, RopeCrossbowAimLeft do
    %{
      length: 0.3,
      blend: 0.15,
      own_view: %{parts: [:left_arm, :right_arm], raise: 0},
      touching: :nothing,
      frames: [
        {0.0,
         %{
           torso: {-6, 0, -28},
           head: {4, 0, 26},
           right_arm: {77, 27, -45},
           right_lower_arm: 20,
           right_hand: {28, 43, 31},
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

  # With one arm, and the other hand at the rope.
  defsides RopeCrossbowShot, RopeCrossbowShotLeft do
    %{
      length: 0.5,
      blend: 0.05,
      own_view: %{parts: [:left_arm, :right_arm], raise: 0},
      touching: :nothing,
      frames: [
        {0.0,
         %{
           torso: {-6, 0, -28},
           head: {4, 0, 26},
           right_arm: {77, 27, -45},
           right_lower_arm: 20,
           right_hand: {28, 43, 31},
           left_arm: {186, 4},
           left_lower_arm: 14,
           left_leg: {34, 5},
           left_lower_leg: -52,
           right_leg: {8, 5},
           right_lower_leg: -34
         }},
        {0.16,
         %{
           torso: {-12, 0, -19},
           head: {9, 0, 18},
           right_arm: {85, 17, -48},
           right_lower_arm: 20,
           right_hand: {33, 44, 25},
           left_arm: {186, 4},
           left_lower_arm: 14,
           left_leg: {34, 5},
           left_lower_leg: -52,
           right_leg: {8, 5},
           right_lower_leg: -34
         }},
        {0.5,
         %{
           torso: {-4, 0, -12},
           head: {3, 0, 12},
           right_arm: {65, 8, -46},
           right_lower_arm: 20,
           right_hand: {37, 47, 22},
           left_arm: {186, 4},
           left_lower_arm: 14,
           left_leg: {34, 5},
           left_lower_leg: -52,
           right_leg: {8, 5},
           right_lower_leg: -34
         }},
        {1.0,
         %{
           torso: {-4, 0, -12},
           head: {3, 0, 12},
           right_arm: {65, 8, -46},
           right_lower_arm: 20,
           right_hand: {37, 47, 22},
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

  # The steel front goes straight into the belly.
  defsides CrossbowJab, CrossbowJabLeft do
    %{
      length: 0.4,
      blend: 0.05,
      own_view: %{parts: [:left_arm, :right_arm], raise: 2},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-5, 0, -19},
           head: {4, 0, 18},
           right_arm: {-14, -8, -86},
           right_lower_arm: 93,
           right_hand: {87, 26, -100},
           left_arm: {56, 20},
           left_lower_arm: 80
         }},
        {0.2,
         %{
           torso: {22, 0, 28},
           head: {-16, 0, -27},
           right_arm: {83, -46, -31},
           right_lower_arm: 20,
           right_hand: {66, 28, -17},
           left_arm: {56, 20},
           left_lower_arm: 80
         }},
        {0.45,
         %{
           torso: {20, 0, 27},
           head: {-15, 0, -25},
           right_arm: {78, -46, -33},
           right_lower_arm: 20,
           right_hand: {66, 29, -18},
           left_arm: {56, 20},
           left_lower_arm: 80
         }},
        {1.0,
         %{
           torso: {3, 0, 9},
           head: {-2, 0, -9},
           right_arm: {38, -32, -55},
           right_lower_arm: 49,
           right_hand: {43, 35, -18},
           left_arm: {56, 20},
           left_lower_arm: 80
         }}
      ]
    }
  end

  # The next one comes down with the bow from above.
  defsides CrossbowChop, CrossbowChopLeft do
    %{
      length: 0.42,
      blend: 0.05,
      own_view: %{parts: [:left_arm, :right_arm], raise: 8},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-12, 0, -3},
           head: {9, 0, 3},
           right_arm: {38, -33, -55},
           right_lower_arm: 99,
           right_hand: {44, -2, -61},
           left_arm: {56, 20},
           left_lower_arm: 80
         }},
        {0.2,
         %{
           torso: {26, 0, 19},
           head: {-19, 0, -18},
           right_arm: {82, -49, -29},
           right_lower_arm: 20,
           right_hand: {54, 33, -23},
           left_arm: {56, 20},
           left_lower_arm: 80
         }},
        {0.45,
         %{
           torso: {26, 0, 19},
           head: {-19, 0, -18},
           right_arm: {79, -49, -31},
           right_lower_arm: 20,
           right_hand: {53, 34, -22},
           left_arm: {56, 20},
           left_lower_arm: 80
         }},
        {1.0,
         %{
           torso: {3, 0, 9},
           head: {-2, 0, -9},
           right_arm: {38, -32, -55},
           right_lower_arm: 49,
           right_hand: {43, 35, -18},
           left_arm: {56, 20},
           left_lower_arm: 80
         }}
      ]
    }
  end

  # Held at the hip, with the whole run behind it.
  defsides CrossbowRam, CrossbowRamLeft do
    %{
      length: 0.42,
      blend: 0.05,
      own_view: %{parts: [:left_arm, :right_arm], raise: 8},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {11, 0, -11},
           head: {-8, 0, 10},
           right_arm: {-5, -7, -79},
           right_lower_arm: 95,
           right_hand: {77, 21, -86},
           left_arm: {56, 20},
           left_lower_arm: 80
         }},
        {0.2,
         %{
           torso: {31, 0, 27},
           head: {-24, 0, -26},
           right_arm: {83, -46, -31},
           right_lower_arm: 20,
           right_hand: {82, 23, -24},
           left_arm: {56, 20},
           left_lower_arm: 80
         }},
        {0.45,
         %{
           torso: {29, 0, 26},
           head: {-22, 0, -25},
           right_arm: {78, -46, -33},
           right_lower_arm: 20,
           right_hand: {82, 24, -25},
           left_arm: {56, 20},
           left_lower_arm: 80
         }},
        {1.0,
         %{
           torso: {3, 0, 9},
           head: {-2, 0, -9},
           right_arm: {38, -32, -55},
           right_lower_arm: 49,
           right_hand: {43, 35, -18},
           left_arm: {56, 20},
           left_lower_arm: 80
         }}
      ]
    }
  end

  # Down ahead with both arms.
  defsides FallingCrossbowChop, FallingCrossbowChopLeft do
    %{
      length: 0.42,
      blend: 0.05,
      own_view: %{parts: [:left_arm, :right_arm], raise: 10},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-20, 0},
           head: {15, 0},
           right_arm: {57, -42, -45},
           right_lower_arm: 80,
           right_hand: {54, -4, -55},
           left_arm: {56, 20},
           left_lower_arm: 80
         }},
        {0.2,
         %{
           torso: {38, 0, 17},
           head: {-28, 0, -16},
           right_arm: {90, -51, -24},
           right_lower_arm: 20,
           right_hand: {53, 33, -25},
           left_arm: {56, 20},
           left_lower_arm: 80
         }},
        {0.45,
         %{
           torso: {38, 0, 17},
           head: {-28, 0, -16},
           right_arm: {86, -50, -26},
           right_lower_arm: 20,
           right_hand: {51, 34, -24},
           left_arm: {56, 20},
           left_lower_arm: 80
         }},
        {1.0,
         %{
           torso: {3, 0, 9},
           head: {-2, 0, -9},
           right_arm: {38, -32, -55},
           right_lower_arm: 49,
           right_hand: {43, 35, -18},
           left_arm: {56, 20},
           left_lower_arm: 80
         }}
      ]
    }
  end

  # The bow sweeps at the legs.
  defsides SlidingCrossbowSweep, SlidingCrossbowSweepLeft do
    %{
      length: 0.46,
      blend: 0.05,
      own_view: %{parts: [:left_arm, :right_arm], raise: 8},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {13, 0, -39},
           head: {22, 0, 38},
           right_arm: {-20, -34, -91},
           right_lower_arm: 70,
           right_hand: {-49, 184, -2},
           left_arm: {56, 20},
           left_lower_arm: 80
         }},
        {0.2,
         %{
           torso: {24, 0, 28},
           head: {11, 0, -27},
           right_arm: {39, -40, -54},
           right_lower_arm: 20,
           right_hand: {-130, 169, -165},
           left_arm: {56, 20},
           left_lower_arm: 80
         }},
        {0.45,
         %{
           torso: {23, 0, 33},
           head: {12, 0, -32},
           right_arm: {33, -45, -56},
           right_lower_arm: 20,
           right_hand: {-128, 182, -159},
           left_arm: {56, 20},
           left_lower_arm: 80
         }},
        {1.0,
         %{
           torso: {8, 0, 9},
           head: {27, 0, -8},
           right_arm: {14, -25, -68},
           right_lower_arm: 58,
           right_hand: {-151, 131, -190},
           left_arm: {56, 20},
           left_lower_arm: 80
         }}
      ]
    }
  end

  # Up under the chin, with the body rising behind it.
  defsides RisingCrossbowSwing, RisingCrossbowSwingLeft do
    %{
      length: 0.46,
      blend: 0.05,
      own_view: %{parts: [:left_arm, :right_arm], raise: 4},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {42, 0, 5},
           head: {-32, 0, -5},
           right_arm: {59, -48, -41},
           right_lower_arm: 29,
           right_hand: {35, 51, -25},
           left_arm: {56, 20},
           left_lower_arm: 80
         }},
        {0.2,
         %{
           torso: {-2, 0, 22},
           head: {2, 0, -21},
           right_arm: {79, -47, -32},
           right_lower_arm: 20,
           right_hand: {82, 22, -30},
           left_arm: {56, 20},
           left_lower_arm: 80
         }},
        {0.45,
         %{
           torso: {-6, 0, 22},
           head: {5, 0, -21},
           right_arm: {81, -47, -31},
           right_lower_arm: 20,
           right_hand: {87, 19, -32},
           left_arm: {56, 20},
           left_lower_arm: 80
         }},
        {1.0,
         %{
           torso: {3, 0, 9},
           head: {-2, 0, -9},
           right_arm: {38, -32, -55},
           right_lower_arm: 49,
           right_hand: {43, 35, -18},
           left_arm: {56, 20},
           left_lower_arm: 80
         }}
      ]
    }
  end

  # Wide with one arm. The other hand holds the rope.
  defsides RopeCrossbowSwing, RopeCrossbowSwingLeft do
    %{
      length: 0.44,
      blend: 0.05,
      own_view: %{parts: [:left_arm, :right_arm], raise: 2},
      touching: :nothing,
      frames: [
        {0.0,
         %{
           torso: {0, 0, 24},
           head: {0, 0, -23},
           right_arm: {61, 34, -38},
           right_lower_arm: 65,
           right_hand: {16, 64, -8},
           left_arm: {186, 4},
           left_lower_arm: 14,
           left_leg: {34, 5},
           left_lower_leg: -52,
           right_leg: {8, 5},
           right_lower_leg: -34
         }},
        {0.2,
         %{
           torso: {14, 0, -32},
           head: {-10, 0, 30},
           right_arm: {97, 25, -52},
           right_lower_arm: 20,
           right_hand: {32, 41, 26},
           left_arm: {186, 4},
           left_lower_arm: 14,
           left_leg: {34, 5},
           left_lower_leg: -52,
           right_leg: {8, 5},
           right_lower_leg: -34
         }},
        {0.45,
         %{
           torso: {14, 0, -42},
           head: {-10, 0, 40},
           right_arm: {89, 10, -49},
           right_lower_arm: 20,
           right_hand: {39, 27, 31},
           left_arm: {186, 4},
           left_lower_arm: 14,
           left_leg: {34, 5},
           left_lower_leg: -52,
           right_leg: {8, 5},
           right_lower_leg: -34
         }},
        {1.0,
         %{
           torso: {0, 0, -1},
           head: {0, 0, 1},
           right_arm: {63, 1, -47},
           right_lower_arm: 20,
           right_hand: {53, 39, 20},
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
end
