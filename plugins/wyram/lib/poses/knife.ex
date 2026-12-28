defmodule Wyram.Poses.Knife do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :pose
  import Wyram.Poses.Sides

  # Stabs and throws with a knife in the right hand, and mirrored for the left one. Every pose with `Draw`
  # at its end winds up and holds, and the throw begins where it ends. The knife leaves the hand at once,
  # so the arm is ahead 0.06 seconds later. Then the hand gets the next knife from the belt.
  # In a slide the hips already lean 35 degrees back.

  # From the hip straight into the belly.
  defsides KnifeStab, KnifeStabLeft do
    %{
      length: 0.32,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 16},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {6, 0, 28},
           head: {-4, 0, -27},
           right_arm: {32, -7},
           right_lower_arm: {48, 0, -60},
           right_hand: 0,
           left_arm: {62, 2},
           left_lower_arm: 60
         }},
        {0.2,
         %{
           torso: {16, 0, -36},
           head: {-12, 0, 34},
           right_arm: {101, 5},
           right_lower_arm: {0, 0, 72},
           right_hand: 0,
           left_arm: {-28, 20},
           left_lower_arm: 50
         }},
        {0.45,
         %{
           torso: {16, 0, -36},
           head: {-12, 0, 34},
           right_arm: {101, 5},
           right_lower_arm: {0, 0, 72},
           right_hand: 0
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

  # The next one comes down from above the shoulder, with the thumb at the end of the grip.
  defsides KnifeStabBack, KnifeStabBackLeft do
    %{
      length: 0.34,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 10},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-4, 0, 24},
           head: {3, 0, -23},
           right_arm: {115, -16},
           right_lower_arm: {0, 0, 203},
           right_hand: 0,
           left_arm: {62, 2},
           left_lower_arm: 60
         }},
        {0.22,
         %{
           torso: {22, 0, -32},
           head: {-16, 0, 30},
           right_arm: {111, 9},
           right_lower_arm: {0, 0, 141},
           right_hand: 0,
           left_arm: {-28, 20},
           left_lower_arm: 50
         }},
        {0.45,
         %{
           torso: {22, 0, -32},
           head: {-16, 0, 30},
           right_arm: {108, 8},
           right_lower_arm: {0, 0, 140},
           right_hand: 0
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

  # Low past the hip while the legs run on.
  defsides PassingStab, PassingStabLeft do
    %{
      length: 0.42,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 16},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {12, 0, 34},
           head: {-9, 0, -32},
           right_arm: {7, 22},
           right_lower_arm: {94, 0, -60},
           right_hand: 0,
           left_arm: {50, 6},
           left_lower_arm: 70
         }},
        {0.18,
         %{
           torso: {24, 0, -32},
           head: {-18, 0, 30},
           right_arm: {100, 1},
           right_lower_arm: {0, 0, 61},
           right_hand: 0,
           left_arm: {-34, 18},
           left_lower_arm: 60
         }},
        {0.45,
         %{
           torso: {24, 0, -32},
           head: {-18, 0, 30},
           right_arm: {100, 1},
           right_lower_arm: {0, 0, 61},
           right_hand: 0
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

  # Down ahead with the whole body over the blade.
  defsides FallingStab, FallingStabLeft do
    %{
      length: 0.4,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 14},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-10, 0, 24},
           head: {8, 0, -23},
           right_arm: {108, -20},
           right_lower_arm: {0, 0, 195},
           right_hand: 0,
           left_arm: {80, 40},
           left_lower_arm: 20
         }},
        {0.2,
         %{
           torso: {32, 0, -28},
           head: {-24, 0, 27},
           right_arm: {100, 4},
           right_lower_arm: {0, 0, 141},
           right_hand: 0,
           left_arm: {-40, 54},
           left_lower_arm: 20
         }},
        {0.45,
         %{
           torso: {32, 0, -28},
           head: {-24, 0, 27},
           right_arm: {96, 3},
           right_lower_arm: {0, 0, 140},
           right_hand: 0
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

  # At the legs, close to the ground.
  defsides LowStab, LowStabLeft do
    %{
      length: 0.45,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 6},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {22, 0, 30},
           head: {13, 0, -28},
           right_arm: {0, 26},
           right_lower_arm: {74, 0, -46},
           right_hand: 0
         }},
        {0.18,
         %{
           torso: {30, 0, -34},
           head: {5, 0, 32},
           right_arm: {38, 18},
           right_lower_arm: {14, 0, 24},
           right_hand: 0
         }},
        {0.42,
         %{
           torso: {30, 0, -34},
           head: {5, 0, 32},
           right_arm: {37, 18},
           right_lower_arm: {16, 0, 24},
           right_hand: 0
         }},
        {1.0,
         %{torso: 0, head: 35, right_arm: {44, 16}, right_lower_arm: {55, 0, 0}, right_hand: 0}}
      ]
    }
  end

  # Up from below the belly, with the body rising behind it.
  defsides RisingStab, RisingStabLeft do
    %{
      length: 0.45,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 8},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {26, 0, 26},
           head: {-20, 0, -25},
           right_arm: {31, -12},
           right_lower_arm: {65, 0, -43},
           right_hand: 0,
           left_arm: {44, 6},
           left_lower_arm: 60
         }},
        {0.17,
         %{
           torso: {8, 0, -34},
           head: {-6, 0, 32},
           right_arm: {106, 14},
           right_lower_arm: {0, 0, 21},
           right_hand: 0,
           left_arm: {-28, 20},
           left_lower_arm: 50
         }},
        {0.42,
         %{
           torso: {6, 0, -36},
           head: {-4, 0, 34},
           right_arm: {109, 15},
           right_lower_arm: {0, 0, 19},
           right_hand: 0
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

  # At whoever the swing goes to. The other hand holds the rope.
  defsides RopeStab, RopeStabLeft do
    %{
      length: 0.4,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 16},
      touching: :nothing,
      frames: [
        {0.0,
         %{
           torso: {0, 0, 28},
           head: {0, 0, -27},
           right_arm: {38, -4},
           right_lower_arm: {35, 0, -60},
           right_hand: 0,
           left_arm: {186, 4},
           left_lower_arm: 14,
           left_leg: {34, 5},
           left_lower_leg: -52,
           right_leg: {8, 5},
           right_lower_leg: -34
         }},
        {0.2,
         %{
           torso: {14, 0, -34},
           head: {-10, 0, 32},
           right_arm: {106, 3},
           right_lower_arm: {0, 0, 89},
           right_hand: 0,
           left_arm: {198, 4},
           left_lower_arm: 10
         }},
        {0.45,
         %{
           torso: {14, 0, -34},
           head: {-10, 0, 32},
           right_arm: {106, 3},
           right_lower_arm: {0, 0, 89},
           right_hand: 0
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

  # The knife goes back beside the head, and the other hand points at the target.
  defsides KnifeThrowDraw, KnifeThrowDrawLeft do
    %{
      length: 0.3,
      blend: 0.08,
      own_view: %{parts: [:right_arm, :left_arm], raise: 0},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {0, 0, 18},
           head: {0, 0, -17},
           right_arm: {84, 20},
           right_lower_arm: {100, 0, 0},
           right_hand: 0,
           left_arm: {60, 4},
           left_lower_arm: 20
         }},
        {1.0,
         %{
           torso: {-9, 0, 38},
           head: {7, 0, -36},
           right_arm: {112, 36},
           right_lower_arm: {112, 0, 14},
           right_hand: 0,
           left_arm: {86, 4},
           left_lower_arm: 6
         }}
      ]
    }
  end

  # The arm whips over the shoulder and follows down across the body.
  defsides KnifeThrow, KnifeThrowLeft do
    %{
      length: 0.5,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 22},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-9, 0, 38},
           head: {7, 0, -36},
           right_arm: {112, 36},
           right_lower_arm: {112, 0, 14},
           right_hand: 0,
           left_arm: {86, 4},
           left_lower_arm: 6
         }},
        {0.12,
         %{
           torso: {16, 0, -22},
           head: {-12, 0, 21},
           right_arm: {98, 6},
           right_lower_arm: {4, 0, 0},
           right_hand: 0,
           left_arm: {10, 14},
           left_lower_arm: 50
         }},
        {0.3,
         %{
           torso: {26, 0, -46},
           head: {-20, 0, 44},
           right_arm: {38, -22},
           right_lower_arm: {10, 0, 0},
           right_hand: 0,
           left_arm: {-24, 22},
           left_lower_arm: 30
         }},
        {0.7,
         %{
           torso: {4, 0, 12},
           head: {-3, 0, -11},
           right_arm: {-14, 20},
           right_lower_arm: {70, 0, -10},
           right_hand: 0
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

  # Far back at the side, level with the shoulder.
  defsides RunningThrowDraw, RunningThrowDrawLeft do
    %{
      length: 0.3,
      blend: 0.08,
      own_view: %{parts: [:right_arm, :left_arm], raise: 4},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {4, 0, 26},
           head: {-3, 0, -25},
           right_arm: {60, 50},
           right_lower_arm: {70, 0, 40},
           right_hand: 0,
           left_arm: {50, 10},
           left_lower_arm: 40
         }},
        {1.0,
         %{
           torso: {8, 0, 52},
           head: {-6, 0, -49},
           right_arm: {52, 86},
           right_lower_arm: {76, 0, 58},
           right_hand: 0,
           left_arm: {74, -6},
           left_lower_arm: 30
         }}
      ]
    }
  end

  # Around the side with a flat arm, while the legs run on.
  defsides RunningThrow, RunningThrowLeft do
    %{
      length: 0.5,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 16},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {8, 0, 52},
           head: {-6, 0, -49},
           right_arm: {52, 86},
           right_lower_arm: {76, 0, 58},
           right_hand: 0,
           left_arm: {74, -6},
           left_lower_arm: 30
         }},
        {0.12,
         %{
           torso: {20, 0, -18},
           head: {-15, 0, 17},
           right_arm: {84, 16},
           right_lower_arm: {4, 0, 40},
           right_hand: 0,
           left_arm: {0, 30},
           left_lower_arm: 50
         }},
        {0.3,
         %{
           torso: {24, 0, -54},
           head: {-18, 0, 51},
           right_arm: {66, -34},
           right_lower_arm: {16, 0, 40},
           right_hand: 0,
           left_arm: {-46, 36},
           left_lower_arm: 40
         }},
        {0.7,
         %{
           torso: {4, 0, 12},
           head: {-3, 0, -11},
           right_arm: {-14, 20},
           right_lower_arm: {70, 0, -10},
           right_hand: 0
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

  # The back bends, with both arms up.
  defsides FallingThrowDraw, FallingThrowDrawLeft do
    %{
      length: 0.3,
      blend: 0.08,
      own_view: %{parts: [:right_arm, :left_arm], raise: -24},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-8, 0, 14},
           head: {6, 0, -13},
           right_arm: {120, 16},
           right_lower_arm: {80, 0, 0},
           right_hand: 0,
           left_arm: {70, 58},
           left_lower_arm: 16
         }},
        {1.0,
         %{
           torso: {-22, 0, 24},
           head: {16, 0, -23},
           right_arm: {150, 20},
           right_lower_arm: {96, 0, 0},
           right_hand: 0,
           left_arm: {110, 36},
           left_lower_arm: 10
         }}
      ]
    }
  end

  # The whole body folds behind the arm.
  defsides FallingThrow, FallingThrowLeft do
    %{
      length: 0.5,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 22},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-22, 0, 24},
           head: {16, 0, -23},
           right_arm: {150, 20},
           right_lower_arm: {96, 0, 0},
           right_hand: 0,
           left_arm: {110, 36},
           left_lower_arm: 10
         }},
        {0.12,
         %{
           torso: {18, 0, -14},
           head: {-14, 0, 13},
           right_arm: {104, 6},
           right_lower_arm: {4, 0, 0},
           right_hand: 0,
           left_arm: {40, 50},
           left_lower_arm: 10
         }},
        {0.3,
         %{
           torso: {42, 0, -32},
           head: {-32, 0, 30},
           right_arm: {24, -14},
           right_lower_arm: {8, 0, 0},
           right_hand: 0,
           left_arm: {-60, 50},
           left_lower_arm: 14
         }},
        {0.7,
         %{
           torso: {4, 0, 12},
           head: {-3, 0, -11},
           right_arm: {-14, 20},
           right_lower_arm: {70, 0, -10},
           right_hand: 0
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

  # Lying back, with the knife over the head and the other hand ahead.
  defsides SlidingThrowDraw, SlidingThrowDrawLeft do
    %{
      length: 0.3,
      blend: 0.08,
      own_view: %{parts: [:right_arm, :left_arm], raise: -22},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {8, 0, 12},
           head: {27, 0, -11},
           right_arm: {110, 14},
           right_lower_arm: {84, 0, 0},
           right_hand: 0,
           left_arm: {40, 14},
           left_lower_arm: 30
         }},
        {1.0,
         %{
           torso: {-4, 0, 26},
           head: {39, 0, -25},
           right_arm: {146, 24},
           right_lower_arm: {92, 0, 0},
           right_hand: 0,
           left_arm: {84, 6},
           left_lower_arm: 8
         }}
      ]
    }
  end

  # Up over the body that slides under it.
  defsides SlidingThrow, SlidingThrowLeft do
    %{
      length: 0.5,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: -16},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-4, 0, 26},
           head: {39, 0, -25},
           right_arm: {146, 24},
           right_lower_arm: {92, 0, 0},
           right_hand: 0,
           left_arm: {84, 6},
           left_lower_arm: 8
         }},
        {0.12,
         %{
           torso: {26, 0, -16},
           head: {9, 0, 15},
           right_arm: {82, 6},
           right_lower_arm: {4, 0, 0},
           right_hand: 0,
           left_arm: {-30, 40},
           left_lower_arm: 20
         }},
        {0.3,
         %{
           torso: {38, 0, -34},
           head: {-3, 0, 32},
           right_arm: {28, -18},
           right_lower_arm: {10, 0, 0},
           right_hand: 0,
           left_arm: {-20, 36},
           left_lower_arm: 30
         }},
        {0.7,
         %{
           torso: {4, 0, 12},
           head: {-3, 0, -11},
           right_arm: {-14, 20},
           right_lower_arm: {70, 0, -10},
           right_hand: 0
         }},
        {1.0,
         %{
           torso: 0,
           head: 35,
           right_arm: {44, 16},
           right_lower_arm: {55, 0, 0},
           right_hand: 0,
           left_arm: {-10, 24},
           left_lower_arm: 30
         }}
      ]
    }
  end

  # Low behind the hip, over a bent back.
  defsides RisingThrowDraw, RisingThrowDrawLeft do
    %{
      length: 0.3,
      blend: 0.08,
      own_view: %{parts: [:right_arm, :left_arm], raise: 18},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {26, 0, 20},
           head: {-20, 0, -19},
           right_arm: {-20, 18},
           right_lower_arm: {40, 0, 0},
           right_hand: 0,
           left_arm: {50, 8},
           left_lower_arm: 50
         }},
        {1.0,
         %{
           torso: {36, 0, 36},
           head: {-27, 0, -34},
           right_arm: {-58, 24},
           right_lower_arm: {34, 0, 0},
           right_hand: 0,
           left_arm: {74, 6},
           left_lower_arm: 30
         }}
      ]
    }
  end

  # From below, up past the knee, with the body rising behind it.
  defsides RisingThrow, RisingThrowLeft do
    %{
      length: 0.5,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: -26},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {36, 0, 36},
           head: {-27, 0, -34},
           right_arm: {-58, 24},
           right_lower_arm: {34, 0, 0},
           right_hand: 0,
           left_arm: {74, 6},
           left_lower_arm: 30
         }},
        {0.12,
         %{
           torso: {10, 0, -16},
           head: {-8, 0, 15},
           right_arm: {62, 4},
           right_lower_arm: {4, 0, 0},
           right_hand: 0,
           left_arm: {0, 24},
           left_lower_arm: 50
         }},
        {0.3,
         %{
           torso: {-8, 0, -30},
           head: {6, 0, 28},
           right_arm: {112, -8},
           right_lower_arm: {12, 0, 0},
           right_hand: 0,
           left_arm: {-34, 30},
           left_lower_arm: 30
         }},
        {0.7,
         %{
           torso: {4, 0, 12},
           head: {-3, 0, -11},
           right_arm: {-14, 20},
           right_lower_arm: {70, 0, -10},
           right_hand: 0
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

  # The body turns away under the hand on the rope.
  defsides RopeThrowDraw, RopeThrowDrawLeft do
    %{
      length: 0.3,
      blend: 0.08,
      own_view: %{parts: [:right_arm], raise: -4},
      touching: :nothing,
      frames: [
        {0.0,
         %{
           torso: {0, 0, 12},
           head: {0, 0, -11},
           right_arm: {74, 16},
           right_lower_arm: {86, 0, -6},
           right_hand: 0,
           left_arm: {186, 4},
           left_lower_arm: 14,
           left_leg: {34, 5},
           left_lower_leg: -52,
           right_leg: {8, 5},
           right_lower_leg: -34
         }},
        {1.0,
         %{
           torso: {-6, 0, 14},
           head: {4, 0, -13},
           right_arm: {108, 8},
           right_lower_arm: {62, 0, -8},
           right_hand: 0,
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

  # Over the shoulder. The other hand holds the rope.
  defsides RopeThrow, RopeThrowLeft do
    %{
      length: 0.5,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 10},
      touching: :nothing,
      frames: [
        {0.0,
         %{
           torso: {-6, 0, 14},
           head: {4, 0, -13},
           right_arm: {108, 8},
           right_lower_arm: {62, 0, -8},
           right_hand: 0,
           left_arm: {186, 4},
           left_lower_arm: 14,
           left_leg: {34, 5},
           left_lower_leg: -52,
           right_leg: {8, 5},
           right_lower_leg: -34
         }},
        {0.12,
         %{
           torso: {14, 0, -18},
           head: {-10, 0, 17},
           right_arm: {98, 8},
           right_lower_arm: {4, 0, 0},
           right_hand: 0,
           left_arm: {198, 4},
           left_lower_arm: 10
         }},
        {0.3,
         %{
           torso: {20, 0, -46},
           head: {-15, 0, 44},
           right_arm: {44, -22},
           right_lower_arm: {10, 0, 0},
           right_hand: 0,
           left_arm: {200, 4},
           left_lower_arm: 12
         }},
        {0.7,
         %{
           torso: {4, 0, 12},
           head: {-3, 0, -11},
           right_arm: {-14, 20},
           right_lower_arm: {70, 0, -10},
           right_hand: 0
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
end
