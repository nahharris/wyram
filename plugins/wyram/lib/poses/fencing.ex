defmodule Wyram.Poses.Fencing do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :pose
  import Wyram.Poses.Sides

  # Attacks with a rapier in the right hand, and mirrored for the left one. Every one is a thrust: the point goes out and
  # comes back along one line, about 0.07 seconds after the click, and the body turns side on behind it.

  # The body stays side on, and only the arm goes out along the blade.
  defsides RapierThrust, RapierThrustLeft do
    %{
      length: 0.34,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 3},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {3, 0, -14},
           head: {-2, 0, 13},
           right_arm: {-15, 18},
           right_lower_arm: {112, 0, 30},
           right_hand: {-26, 0, 30},
           left_arm: {0, 105, 90},
           left_lower_arm: 80
         }},
        {0.2,
         %{
           torso: {12, 0, -54},
           head: {-9, 0, 51},
           right_arm: {85, 46},
           right_lower_arm: {7, 0, 26},
           right_hand: {-23, 0, 6},
           left_arm: {0, 105, 90},
           left_lower_arm: 80
         }},
        {0.4,
         %{
           torso: {12, 0, -54},
           head: {-9, 0, 51},
           right_arm: {90, 46},
           right_lower_arm: {0, 0, 23},
           right_hand: {-20, 0, 4}
         }},
        {0.72,
         %{
           torso: {4, 0, -18},
           head: {-3, 0, 17},
           right_arm: {-10, 25},
           right_lower_arm: {108, 0, 30},
           right_hand: {-23, 0, 40},
           left_arm: {0, 105, 90},
           left_lower_arm: 80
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

  # The next one comes from the other side of the body, over the first line.
  defsides RapierCross, RapierCrossLeft do
    %{
      length: 0.34,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 2},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {3, 0, -34},
           head: {-2, 0, 32},
           right_arm: {10, 6},
           right_lower_arm: {115, 0, 110},
           right_hand: {15, 0, 19},
           left_arm: {0, 105, 90},
           left_lower_arm: 80
         }},
        {0.2,
         %{
           torso: {14, 0, -58},
           head: {-10, 0, 55},
           right_arm: {101, 43},
           right_lower_arm: {16, 0, 117},
           right_hand: {-15, 0, 4},
           left_arm: {0, 105, 90},
           left_lower_arm: 80
         }},
        {0.4,
         %{
           torso: {14, 0, -58},
           head: {-10, 0, 55},
           right_arm: {108, 42},
           right_lower_arm: {6, 0, 117},
           right_hand: {-17, 0, -6}
         }},
        {0.72,
         %{
           torso: {4, 0, -24},
           head: {-3, 0, 23},
           right_arm: {-8, 24},
           right_lower_arm: {119, 0, 122},
           right_hand: {2, 0, 5},
           left_arm: {0, 105, 90},
           left_lower_arm: 80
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

  # The hand goes back to the hip, and the other one points at the target.
  defsides LongLungeCharge, LongLungeChargeLeft do
    %{
      length: 0.3,
      blend: 0.08,
      own_view: %{parts: [:right_arm], raise: 4},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {0, 0, 4},
           head: {0, 0, -4},
           right_arm: {6, 20},
           right_lower_arm: {88, 0, -12},
           right_hand: {-27, 0, -9},
           left_arm: {40, 8},
           left_lower_arm: 40
         }},
        {1.0,
         %{
           torso: {-3, 0, 20},
           head: {2, 0, -19},
           right_arm: {-28, 45},
           right_lower_arm: {109, 0, -7},
           right_hand: {-17, 0, 3},
           left_arm: {74, 6},
           left_lower_arm: 16
         }}
      ]
    }
  end

  # One deep step, with the body and the arm in one line behind the point.
  defsides LongLunge, LongLungeLeft do
    %{
      length: 0.62,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 3},
      touching: :ground,
      frames: [
        {0.0,
         %{
           torso: {-3, 0, 20},
           head: {2, 0, -19},
           right_arm: {-29, 45},
           right_lower_arm: {110, 0, 1},
           right_hand: {-17, 0, -1},
           left_arm: {74, 6},
           left_lower_arm: 16,
           right_leg: {6, 4},
           right_lower_leg: -10,
           right_foot: 4,
           left_leg: {-4, 4},
           left_lower_leg: -10,
           left_foot: 6
         }},
        {0.16,
         %{
           torso: {24, 0, -58},
           head: {-18, 0, 55},
           right_arm: {89, 51},
           right_lower_arm: {21, 0, -13},
           right_hand: {-32, 0, 13},
           left_arm: {-50, 38, 40},
           left_lower_arm: 24,
           right_leg: {74, 5},
           right_lower_leg: -66,
           right_foot: 0,
           left_leg: {-46, 6},
           left_lower_leg: -8,
           left_foot: 14
         }},
        {0.5,
         %{
           torso: {24, 0, -58},
           head: {-18, 0, 55},
           right_arm: {100, 49},
           right_lower_arm: {8, 0, -10},
           right_hand: {-24, 0, 13},
           right_leg: {74, 5},
           right_lower_leg: -66,
           right_foot: 0,
           left_leg: {-46, 6},
           left_lower_leg: -8,
           left_foot: 14
         }},
        {0.78,
         %{
           torso: {8, 0, -20},
           head: {-6, 0, 19},
           right_arm: {-10, 28},
           right_lower_arm: {108, 0, 40},
           right_hand: {-14, 0, 40},
           left_arm: {10, 40},
           left_lower_arm: 50,
           right_leg: {34, 5},
           right_lower_leg: -44,
           right_foot: 8,
           left_leg: {-20, 5},
           left_lower_leg: -22,
           left_foot: 10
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

  # Low from the hip up to the chest while the legs run past.
  defsides RapierPass, RapierPassLeft do
    %{
      length: 0.4,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 8},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {8, 0, 18},
           head: {-6, 0, -17},
           right_arm: {-5, 17},
           right_lower_arm: {84, 0, -21},
           right_hand: {3, 0, -6},
           left_arm: {46, 8},
           left_lower_arm: 60
         }},
        {0.18,
         %{
           torso: {16, 0, -50},
           head: {-12, 0, 48},
           right_arm: {82, 47},
           right_lower_arm: {18, 0, -33},
           right_hand: {-31, 0, 13},
           left_arm: {-50, 38, 40},
           left_lower_arm: 24
         }},
        {0.45,
         %{
           torso: {16, 0, -50},
           head: {-12, 0, 48},
           right_arm: {89, 46},
           right_lower_arm: {9, 0, -29},
           right_hand: {-25, 0, 16}
         }},
        {0.74,
         %{
           torso: {8, 0, -8},
           head: {-6, 0, 8},
           right_arm: {-3, 25},
           right_lower_arm: {99, 0, -18},
           right_hand: {-31, 0, 24},
           left_arm: {16, 20},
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

  # The body flies flat behind the point.
  defsides RunningLunge, RunningLungeLeft do
    %{
      length: 0.6,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 6},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-3, 0, 20},
           head: {2, 0, -19},
           right_arm: {-29, 45},
           right_lower_arm: {110, 0, 1},
           right_hand: {-17, 0, -1},
           left_arm: {74, 6},
           left_lower_arm: 16
         }},
        {0.18,
         %{
           torso: {44, 0, -54},
           head: {-33, 0, 51},
           right_arm: {117, 36},
           right_lower_arm: {31, 0, -4},
           right_hand: {-39, 0, 5},
           left_arm: {-62, 26},
           left_lower_arm: 8,
           right_leg: {58, 4},
           right_lower_leg: -52,
           left_leg: {-54, 5},
           left_lower_leg: -12
         }},
        {0.5,
         %{
           torso: {44, 0, -54},
           head: {-33, 0, 51},
           right_arm: {119, 35},
           right_lower_arm: {28, 0, -3},
           right_hand: {-37, 0, 5},
           right_leg: {58, 4},
           right_lower_leg: -52,
           left_leg: {-54, 5},
           left_lower_leg: -12
         }},
        {0.78,
         %{
           torso: {14, 0, -16},
           head: {-10, 0, 15},
           right_arm: {5, 26},
           right_lower_arm: {97, 0, 8},
           right_hand: {-26, 0, 33},
           left_arm: {6, 24},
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

  # Down ahead, with the hand from beside the ear.
  defsides FallingThrust, FallingThrustLeft do
    %{
      length: 0.38,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 6},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-6, 0, 16},
           head: {4, 0, -15},
           right_arm: {53, 1},
           right_lower_arm: {78, 0, -148},
           right_hand: {34, 0, -17},
           left_arm: {60, 40},
           left_lower_arm: 30
         }},
        {0.2,
         %{
           torso: {24, 0, -46},
           head: {-18, 0, 44},
           right_arm: {92, 41},
           right_lower_arm: {4, 0, -113},
           right_hand: {-32, 0, -26},
           left_arm: {-40, 60},
           left_lower_arm: 20
         }},
        {0.42,
         %{
           torso: {24, 0, -46},
           head: {-18, 0, 44},
           right_arm: {93, 41},
           right_lower_arm: {0, 0, -98},
           right_hand: {-37, 0, -19}
         }},
        {0.72,
         %{
           torso: {6, 0, -6},
           head: {-4, 0, 6},
           right_arm: {10, 36},
           right_lower_arm: {100, 0, -67},
           right_hand: {-34, 0, -40},
           left_arm: {10, 40},
           left_lower_arm: 30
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

  # The hand rises over the shoulder with the point down.
  defsides PointDiveCharge, PointDiveChargeLeft do
    %{
      length: 0.25,
      blend: 0.08,
      own_view: %{parts: [:right_arm], raise: -10},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {0, 0, 6},
           head: {0, 0, -6},
           right_arm: {69, 3},
           right_lower_arm: {62, 0, 191},
           right_hand: {37, 0, 2},
           left_arm: {40, 50},
           left_lower_arm: 20
         }},
        {1.0,
         %{
           torso: {6, 0, 8},
           head: {-4, 0, -8},
           right_arm: {100, -9},
           right_lower_arm: {33, 0, 183},
           right_hand: {60, 0, 0},
           left_arm: {30, 80},
           left_lower_arm: 30
         }}
      ]
    }
  end

  # The body tips over behind the point and holds until the ground.
  defsides PointDive, PointDiveLeft do
    %{
      length: 0.35,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 18},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {6, 0, 8},
           head: {-4, 0, -8},
           right_arm: {101, -9},
           right_lower_arm: {33, 0, 183},
           right_hand: {60, 0, 0},
           left_arm: {30, 80},
           left_lower_arm: 30
         }},
        {0.35,
         %{
           torso: {46, 0, -26},
           head: {-34, 0, 25},
           right_arm: {85, 11},
           right_lower_arm: {2, 0, 172},
           right_hand: {-1, 0, -13},
           left_arm: {-70, 40},
           left_lower_arm: 10,
           right_leg: {-12, 4},
           right_lower_leg: -34,
           left_leg: {24, 6},
           left_lower_leg: -70
         }},
        {1.0,
         %{
           torso: {46, 0, -26},
           head: {-34, 0, 25},
           right_arm: {85, 11},
           right_lower_arm: {0, 0, 166},
           right_hand: {-2, 0, -7},
           left_arm: {-70, 40},
           left_lower_arm: 10,
           right_leg: {-12, 4},
           right_lower_leg: -34,
           left_leg: {24, 6},
           left_lower_leg: -70
         }}
      ]
    }
  end

  # Close to the ground at the shins.
  defsides RapierLowThrust, RapierLowThrustLeft do
    %{
      length: 0.42,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 2},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {24, 0, 16},
           head: {10, 0, -14},
           right_arm: {27, 8},
           right_lower_arm: {1, 0, -22},
           right_hand: {24, 0, -10}
         }},
        {0.2,
         %{
           torso: {34, 0, -44},
           head: {2, 0, 38},
           right_arm: {27, 18},
           right_lower_arm: {1, 0, 14},
           right_hand: {19, 0, 40}
         }},
        {0.44,
         %{
           torso: {34, 0, -44},
           head: {2, 0, 38},
           right_arm: {26, 17},
           right_lower_arm: {1, 0, 15},
           right_hand: {20, 0, 40}
         }},
        {0.74,
         %{
           torso: {26, 0, -4},
           head: {8, 0, 4},
           right_arm: {24, 12},
           right_lower_arm: {2, 0, 2},
           right_hand: {25, 0, -11}
         }},
        {1.0,
         %{torso: 0, head: 35, right_arm: {44, 16}, right_lower_arm: {55, 0, 0}, right_hand: 0}}
      ]
    }
  end

  # The hand waits low beside the hip with the point up.
  defsides RisingThrustCharge, RisingThrustChargeLeft do
    %{
      length: 0.25,
      blend: 0.06,
      own_view: %{parts: [:right_arm], raise: 10},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {22, 0, 6},
           head: {12, 0, -6},
           right_arm: {6, 16},
           right_lower_arm: {52, 0, -9},
           right_hand: {11, 0, -2}
         }},
        {1.0,
         %{
           torso: {24, 0, 26},
           head: {11, 0, -24},
           right_arm: {3, 16},
           right_lower_arm: {30, 0, -19},
           right_hand: {52, 0, -8}
         }}
      ]
    }
  end

  # From down there up under the ribs.
  defsides RisingThrust, RisingThrustLeft do
    %{
      length: 0.55,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: -4},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {24, 0, 26},
           head: {11, 0, -24},
           right_arm: {4, 16},
           right_lower_arm: {28, 0, -21},
           right_hand: {53, 0, -4}
         }},
        {0.18,
         %{
           torso: {40, 0, -50},
           head: {0, 0, 42},
           right_arm: {78, 44},
           right_lower_arm: {39, 0, -15},
           right_hand: {-29, 0, 21}
         }},
        {0.46,
         %{
           torso: {40, 0, -50},
           head: {0, 0, 42},
           right_arm: {75, 44},
           right_lower_arm: {45, 0, -8},
           right_hand: {-31, 0, 22}
         }},
        {0.76,
         %{
           torso: {26, 0, -4},
           head: {8, 0, 4},
           right_arm: {3, 16},
           right_lower_arm: {57, 0, 2},
           right_hand: {16, 0, 7}
         }},
        {1.0,
         %{torso: 0, head: 35, right_arm: {44, 16}, right_lower_arm: {55, 0, 0}, right_hand: 0}}
      ]
    }
  end

  # The body is still on one knee, and the arm is out at once.
  defsides KneelingThrust, KneelingThrustLeft do
    %{
      length: 0.42,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 3},
      touching: :ground,
      frames: [
        {0.0,
         %{
           torso: {16, 0, -10},
           head: {-12, 0, 10},
           right_arm: {-11, 21},
           right_lower_arm: {107, 0, 32},
           right_hand: {-13, 0, 13},
           left_arm: {30, 20},
           left_lower_arm: 60,
           right_leg: {84, 6},
           right_lower_leg: -88,
           right_foot: 4,
           left_leg: {-8, 5},
           left_lower_leg: -84,
           left_foot: -30
         }},
        {0.16,
         %{
           torso: {14, 0, -52},
           head: {-10, 0, 49},
           right_arm: {90, 43},
           right_lower_arm: {8, 0, 45},
           right_hand: {-20, 0, -6},
           left_arm: {0, 105, 90},
           left_lower_arm: 80,
           right_leg: {84, 6},
           right_lower_leg: -88,
           right_foot: 4,
           left_leg: {-8, 5},
           left_lower_leg: -84,
           left_foot: -30
         }},
        {0.44,
         %{
           torso: {14, 0, -52},
           head: {-10, 0, 49},
           right_arm: {94, 43},
           right_lower_arm: {2, 0, 53},
           right_hand: {-18, 0, -15},
           right_leg: {84, 6},
           right_lower_leg: -88,
           right_foot: 4,
           left_leg: {-8, 5},
           left_lower_leg: -84,
           left_foot: -30
         }},
        {0.72,
         %{
           torso: {6, 0, -14},
           head: {-4, 0, 13},
           right_arm: {-5, 21},
           right_lower_arm: {105, 0, 50},
           right_hand: {-22, 0, 22},
           left_arm: {20, 30},
           left_lower_arm: 50,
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

  # The legs push up from the ground, and the point goes on up.
  defsides RisingLunge, RisingLungeLeft do
    %{
      length: 0.6,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 2},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {30, 0, 20},
           head: {-22, 0, -19},
           right_arm: {-2, 14},
           right_lower_arm: {68, 0, -8},
           right_hand: {38, 0, -2},
           left_arm: {60, 8},
           left_lower_arm: 40
         }},
        {0.18,
         %{
           torso: {4, 0, -54},
           head: {-3, 0, 51},
           right_arm: {112, 43},
           right_lower_arm: {13, 0, -15},
           right_hand: {-33, 0, 7},
           left_arm: {-46, 30},
           left_lower_arm: 14
         }},
        {0.46,
         %{
           torso: {4, 0, -54},
           head: {-3, 0, 51},
           right_arm: {120, 42},
           right_lower_arm: {2, 0, -17},
           right_hand: {-28, 0, 9}
         }},
        {0.76,
         %{
           torso: {2, 0, -10},
           head: {-2, 0, 10},
           right_arm: {-2, 39},
           right_lower_arm: {103, 0, -2},
           right_hand: {-36, 0, 29},
           left_arm: {6, 24},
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

  # Ahead at whoever the swing goes to. The other hand holds the rope.
  defsides RapierRopeThrust, RapierRopeThrustLeft do
    %{
      length: 0.36,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 4},
      touching: :nothing,
      frames: [
        {0.0,
         %{
           torso: {0, 0, 12},
           head: {0, 0, -11},
           right_arm: {10, 16},
           right_lower_arm: {92, 0, -21},
           right_hand: {-29, 0, -33},
           left_arm: {186, 4},
           left_lower_arm: 14,
           left_leg: {34, 5},
           left_lower_leg: -52,
           right_leg: {8, 5},
           right_lower_leg: -34
         }},
        {0.2,
         %{
           torso: {12, 0, -36},
           head: {-9, 0, 34},
           right_arm: {80, 34},
           right_lower_arm: {10, 0, -62},
           right_hand: {-35, 0, 11}
         }},
        {0.42,
         %{
           torso: {12, 0, -36},
           head: {-9, 0, 34},
           right_arm: {82, 33},
           right_lower_arm: {11, 0, -59},
           right_hand: {-36, 0, 8}
         }},
        {0.74,
         %{
           torso: {4, 0, 0},
           head: {-3, 0, 0},
           right_arm: {15, 22},
           right_lower_arm: {89, 0, -52},
           right_hand: {-33, 0, -12}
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

  # The body turns away from the point beside the rope.
  defsides SwingingLungeCharge, SwingingLungeChargeLeft do
    %{
      length: 0.25,
      blend: 0.1,
      own_view: %{parts: [:right_arm], raise: 2},
      touching: :nothing,
      frames: [
        {0.0,
         %{
           torso: {0, 0, 8},
           head: {0, 0, -8},
           right_arm: {9, 22},
           right_lower_arm: {91, 0, -19},
           right_hand: {-30, 0, -22},
           left_arm: {186, 4},
           left_lower_arm: 14,
           left_leg: {34, 5},
           left_lower_leg: -52,
           right_leg: {8, 5},
           right_lower_leg: -34
         }},
        {1.0,
         %{
           torso: {-6, 0, 30},
           head: {4, 0, -28},
           right_arm: {-5, 56},
           right_lower_arm: {115, 0, -27},
           right_hand: {-18, 0, -25},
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

  # The body stretches out from the rope hand to the point.
  defsides SwingingLunge, SwingingLungeLeft do
    %{
      length: 0.6,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 4},
      touching: :nothing,
      look: :none,
      frames: [
        {0.0,
         %{
           torso: {-6, 0, 30},
           head: {4, 0, -28},
           right_arm: {-6, 57},
           right_lower_arm: {115, 0, -33},
           right_hand: {-18, 0, -20},
           left_arm: {186, 4},
           left_lower_arm: 14,
           left_leg: {34, 5},
           left_lower_leg: -52,
           right_leg: {8, 5},
           right_lower_leg: -34,
           root: 0
         }},
        {0.2,
         %{
           torso: {14, 0, -34},
           head: {-34, 0, 30},
           right_arm: {137, 18},
           right_lower_arm: {8, 0, -53},
           right_hand: {-41, 0, 1},
           left_arm: {222, 6},
           left_lower_arm: 6,
           left_leg: {-14, 6},
           left_lower_leg: -10,
           right_leg: {-26, 4},
           right_lower_leg: -6,
           root: {34, 0, 0}
         }},
        {0.5,
         %{
           torso: {14, 0, -34},
           head: {-34, 0, 30},
           right_arm: {142, 18},
           right_lower_arm: {1, 0, -67},
           right_hand: {-39, 0, 3},
           left_arm: {222, 6},
           left_lower_arm: 6,
           left_leg: {-14, 6},
           left_lower_leg: -10,
           right_leg: {-26, 4},
           right_lower_leg: -6,
           root: {34, 0, 0}
         }},
        {0.78,
         %{
           torso: {4, 0, 0},
           head: {-3, 0, 0},
           right_arm: {17, 26},
           right_lower_arm: {90, 0, -58},
           right_hand: {-32, 0, -12},
           left_arm: {186, 4},
           left_lower_arm: 14,
           left_leg: {34, 5},
           left_lower_leg: -52,
           right_leg: {8, 5},
           right_lower_leg: -34,
           root: {6, 0, 0}
         }},
        {1.0,
         %{
           torso: 0,
           head: 0,
           right_arm: {44, 16},
           right_lower_arm: {55, 0, 0},
           right_hand: 0,
           root: 0,
           left_arm: {186, 4}
         }}
      ]
    }
  end

  # A short thrust, level over the ground.
  defsides CrawlingPoint, CrawlingPointLeft do
    %{
      length: 0.36,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 14},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-22, 14, 14},
           head: {-59, 5, -19},
           right_arm: {61, -10},
           right_lower_arm: {96, 0, -63},
           right_hand: {-11, 0, -32},
           left_arm: {85, 25, 16},
           left_lower_arm: 24
         }},
        {0.2,
         %{
           torso: {-32, -20, -14},
           head: {-51, 2, 24},
           right_arm: {114, 27},
           right_lower_arm: {15, 0, -92},
           right_hand: {-34, 0, 9},
           left_arm: {83, 1, -22},
           left_lower_arm: 0
         }},
        {0.42,
         %{
           torso: {-32, -20, -14},
           head: {-51, 2, 24},
           right_arm: {117, 27},
           right_lower_arm: {8, 0, -105},
           right_hand: {-34, 0, 15},
           left_arm: {83, 1, -22},
           left_lower_arm: 0
         }},
        {0.72,
         %{
           torso: {-24, 0, 0},
           head: {-56, 0, 0},
           right_arm: {43, 40},
           right_lower_arm: {109, 0, -94},
           right_hand: {-41, 0, -9},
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

  # The hand goes back beside the ribs.
  defsides CrawlingLongPointCharge, CrawlingLongPointChargeLeft do
    %{
      length: 0.3,
      blend: 0.08,
      own_view: %{parts: [:right_arm], raise: 10},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-24, 0, 0},
           head: {-56, 0, 0},
           right_arm: {43, 27},
           right_lower_arm: {100, 0, 7},
           right_hand: {-29, 0, 5},
           left_arm: {86, 12, 0},
           left_lower_arm: 0
         }},
        {1.0,
         %{
           torso: {-14, 18, 18},
           head: {-67, 9, -24},
           right_arm: {44, 1},
           right_lower_arm: {121, 0, -38},
           right_hand: {-9, 0, -40},
           left_arm: {92, 31, 18},
           left_lower_arm: 48
         }}
      ]
    }
  end

  # The whole body stretches out behind the point.
  defsides CrawlingLongPoint, CrawlingLongPointLeft do
    %{
      length: 0.55,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 14},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-14, 18, 18},
           head: {-67, 9, -24},
           right_arm: {44, -1},
           right_lower_arm: {122, 0, -66},
           right_hand: {-5, 0, -23},
           left_arm: {92, 31, 18},
           left_lower_arm: 48
         }},
        {0.16,
         %{
           torso: {-42, -24, -16},
           head: {-43, 8, 28},
           right_arm: {105, 27},
           right_lower_arm: {11, 0, -119},
           right_hand: {-38, 0, 8},
           left_arm: {75, 4, -28},
           left_lower_arm: 0
         }},
        {0.46,
         %{
           torso: {-42, -24, -16},
           head: {-43, 8, 28},
           right_arm: {111, 26},
           right_lower_arm: {3, 0, -144},
           right_hand: {-42, 0, 7},
           left_arm: {75, 4, -28},
           left_lower_arm: 0
         }},
        {0.76,
         %{
           torso: {-24, 0, 0},
           head: {-56, 0, 0},
           right_arm: {45, 32},
           right_lower_arm: {114, 0, -151},
           right_hand: {-28, 0, -14},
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
