defmodule Wyram.Poses.Archery do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :pose
  import Wyram.Poses.Sides

  # Shots with a bow in the right hand, and mirrored for the left one. While it draws, the client keeps the
  # other hand at the string, so its angles here count only before and after. Through the eyes that hand would
  # cover the aim, so only the arm with the bow is there. Every pose with `Draw` at its
  # end draws and holds, and the shot begins where it ends.
  # In a slide the hips already lean 35 degrees back.

  # The side turns to the target, and the string goes along the front of the chest.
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
           torso: {2, 0, -39},
           head: {-2, 0, 37},
           right_arm: {80, 2, -47},
           right_lower_arm: 5,
           right_hand: {50, 72},
           left_arm: {60, 30},
           left_lower_arm: 95
         }},
        {1.0,
         %{
           torso: {0, 0, -76},
           head: {0, 0, 72},
           right_arm: {69, 46, -35},
           right_lower_arm: 5,
           right_hand: {41, 73, 19},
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
           torso: {0, 0, -76},
           head: {0, 0, 72},
           right_arm: {69, 46, -35},
           right_lower_arm: 5,
           right_hand: {41, 73, 19},
           left_arm: {74, 46},
           left_lower_arm: 100
         }},
        {0.2,
         %{
           torso: {0, 0, -76},
           head: {0, 0, 72},
           right_arm: {67, 47, -34},
           right_lower_arm: 5,
           right_hand: {-6, 61, 60},
           left_arm: {20, 74},
           left_lower_arm: 70
         }},
        {0.45,
         %{
           torso: {0, 0, -76},
           head: {0, 0, 72},
           right_arm: {66, 47, -33},
           right_lower_arm: 5,
           right_hand: {-14, 55, 66},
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
           torso: {14, 0, -33},
           head: {-10, 0, 31},
           right_arm: {88, -3, -47},
           right_lower_arm: 5,
           right_hand: {84, 88, -17},
           left_arm: {60, 30},
           left_lower_arm: 95
         }},
        {1.0,
         %{
           torso: {14, 0, -72},
           head: {-10, 0, 68},
           right_arm: {84, 51, -40},
           right_lower_arm: 19,
           right_hand: {147, 98, -78},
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
           torso: {14, 0, -72},
           head: {-10, 0, 68},
           right_arm: {84, 51, -40},
           right_lower_arm: 19,
           right_hand: {147, 98, -78},
           left_arm: {74, 46},
           left_lower_arm: 100
         }},
        {0.2,
         %{
           torso: {14, 0, -72},
           head: {-10, 0, 68},
           right_arm: {89, 47, -45},
           right_lower_arm: 5,
           right_hand: {136, 114, -71},
           left_arm: {20, 74},
           left_lower_arm: 70
         }},
        {0.45,
         %{
           torso: {14, 0, -72},
           head: {-10, 0, 68},
           right_arm: {88, 47, -44},
           right_lower_arm: 5,
           right_hand: {132, 120, -72},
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
           torso: {-6, 0, -37},
           head: {4, 0, 35},
           right_arm: {80, 1, -47},
           right_lower_arm: 5,
           right_hand: {23, 71, 25},
           left_arm: {60, 30},
           left_lower_arm: 95
         }},
        {1.0,
         %{
           torso: {-8, 0, -74},
           head: {6, 0, 70},
           right_arm: {48, 44, -28},
           right_lower_arm: 22,
           right_hand: {-5, 81, 60},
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
           torso: {-8, 0, -74},
           head: {6, 0, 70},
           right_arm: {48, 44, -28},
           right_lower_arm: 22,
           right_hand: {-5, 81, 60},
           left_arm: {74, 46},
           left_lower_arm: 100
         }},
        {0.2,
         %{
           torso: {-8, 0, -74},
           head: {6, 0, 70},
           right_arm: {56, 40, -34},
           right_lower_arm: 5,
           right_hand: {-27, 62, 86},
           left_arm: {20, 74},
           left_lower_arm: 70
         }},
        {0.45,
         %{
           torso: {-8, 0, -74},
           head: {6, 0, 70},
           right_arm: {55, 39, -33},
           right_lower_arm: 5,
           right_hand: {-31, 55, 88},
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
           torso: {18, 0, -35},
           head: {17, 0, 34},
           right_arm: {55, -5, -48},
           right_lower_arm: 5,
           right_hand: {77, 130, 14},
           left_arm: {60, 30},
           left_lower_arm: 95
         }},
        {1.0,
         %{
           torso: {16, 0, -70},
           head: {19, 0, 66},
           right_arm: {36, 24, -42},
           right_lower_arm: 5,
           right_hand: {92, 165, 28},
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
           torso: {16, 0, -70},
           head: {19, 0, 66},
           right_arm: {36, 24, -42},
           right_lower_arm: 5,
           right_hand: {92, 165, 28},
           left_arm: {74, 46},
           left_lower_arm: 100
         }},
        {0.2,
         %{
           torso: {16, 0, -70},
           head: {19, 0, 66},
           right_arm: {35, 23, -42},
           right_lower_arm: 5,
           right_hand: {97, 177, 10},
           left_arm: {20, 74},
           left_lower_arm: 70
         }},
        {0.45,
         %{
           torso: {16, 0, -70},
           head: {19, 0, 66},
           right_arm: {35, 23, -43},
           right_lower_arm: 5,
           right_hand: {98, 182, 4},
           left_arm: {-4, 56},
           left_lower_arm: 60
         }},
        {1.0,
         %{
           torso: 0,
           head: 35,
           right_arm: {44, 16},
           right_lower_arm: 55,
           right_hand: {0, 360},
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
           torso: {25, 0, -31},
           head: {-19, 0, 30},
           right_arm: {99, -6, -49},
           right_lower_arm: 5,
           right_hand: {62, 95, 11},
           left_arm: {60, 30},
           left_lower_arm: 95
         }},
        {1.0,
         %{
           torso: {24, 0, -70},
           head: {-18, 0, 66},
           right_arm: {97, 48, -49},
           right_lower_arm: 20,
           right_hand: {103, 103, -25},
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
           torso: {24, 0, -70},
           head: {-18, 0, 66},
           right_arm: {97, 48, -49},
           right_lower_arm: 20,
           right_hand: {103, 103, -25},
           left_arm: {74, 46},
           left_lower_arm: 100
         }},
        {0.2,
         %{
           torso: {24, 0, -70},
           head: {-18, 0, 66},
           right_arm: {101, 43, -52},
           right_lower_arm: 7,
           right_hand: {112, 118, -43},
           left_arm: {20, 74},
           left_lower_arm: 70
         }},
        {0.45,
         %{
           torso: {24, 0, -70},
           head: {-18, 0, 66},
           right_arm: {101, 43, -52},
           right_lower_arm: 5,
           right_hand: {112, 123, -47},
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
           torso: {-7, 0, -36},
           head: {5, 0, 34},
           right_arm: {71, -1, -47},
           right_lower_arm: 5,
           right_hand: {36, 81, 21},
           left_arm: {60, 30},
           left_lower_arm: 95
         }},
        {1.0,
         %{
           torso: {-8, 0, -74},
           head: {6, 0, 70},
           right_arm: {47, 43, -28},
           right_lower_arm: 21,
           right_hand: {120, 98, -59},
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
           torso: {-8, 0, -74},
           head: {6, 0, 70},
           right_arm: {47, 43, -28},
           right_lower_arm: 21,
           right_hand: {120, 98, -59},
           left_arm: {74, 46},
           left_lower_arm: 100
         }},
        {0.2,
         %{
           torso: {-8, 0, -74},
           head: {6, 0, 70},
           right_arm: {54, 39, -33},
           right_lower_arm: 5,
           right_hand: {138, 118, -74},
           left_arm: {20, 74},
           left_lower_arm: 70
         }},
        {0.45,
         %{
           torso: {-8, 0, -74},
           head: {6, 0, 70},
           right_arm: {53, 39, -33},
           right_lower_arm: 5,
           right_hand: {137, 125, -76},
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
end
