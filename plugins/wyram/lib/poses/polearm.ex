defmodule Wyram.Poses.Polearm do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :pose
  import Wyram.Poses.Sides

  # Attacks with a spear in the right hand, and mirrored for the left one. A thrust is all the way out
  # about 0.08 seconds after the click.

  # A thrust goes out and comes back along the shaft, because a point that swings looks like a blow. The
  # forearm and the hand turn against the torso, which keeps the point ahead all the way. Heavy ones stab
  # down from above the head, with the forearm turned around so that the thumb is towards the butt.
  # In a slide the hips already lean 35 degrees back.

  # From the hip straight ahead and straight back, with the shoulder behind it.
  defsides Thrust, ThrustLeft do
    %{
      length: 0.4,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 14},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {6, 0, 34},
           head: {-4, 0, -32},
           right_arm: {0, 27},
           right_lower_arm: {93, 0, -53},
           right_hand: 0,
           left_arm: {62, 2},
           left_lower_arm: 50
         }},
        {0.2,
         %{
           torso: {16, 0, -38},
           head: {-12, 0, 36},
           right_arm: {80, 24},
           right_lower_arm: {0, 0, 24},
           right_hand: 0,
           left_arm: {-28, 26},
           left_lower_arm: 35
         }},
        {0.4,
         %{
           torso: {16, 0, -38},
           head: {-12, 0, 36},
           right_arm: {78, 24},
           right_lower_arm: {2, 0, 24},
           right_hand: 0
         }},
        {0.72,
         %{
           torso: {12, 0, 16},
           head: {-9, 0, -15},
           right_arm: {-23, 18},
           right_lower_arm: {110, 0, -13},
           right_hand: -10,
           left_arm: {30, 8},
           left_lower_arm: 50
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

  # The next one goes ahead from beside the head, with the thumb towards the butt.
  defsides HighThrust, HighThrustLeft do
    %{
      length: 0.4,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 12},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-2, 0, 28},
           head: {2, 0, -27},
           right_arm: {91, -5},
           right_lower_arm: {85, 0, 206},
           right_hand: 57,
           left_arm: {62, 2},
           left_lower_arm: 50
         }},
        {0.2,
         %{
           torso: {16, 0, -36},
           head: {-12, 0, 34},
           right_arm: {99, 27},
           right_lower_arm: {50, 0, 177},
           right_hand: 5,
           left_arm: {-28, 26},
           left_lower_arm: 35
         }},
        {0.36,
         %{
           torso: {16, 0, -36},
           head: {-12, 0, 34},
           right_arm: {98, 27},
           right_lower_arm: {52, 0, 177},
           right_hand: 5
         }},
        {0.58,
         %{
           torso: {10, 0, 16},
           head: {-8, 0, -15},
           right_arm: {92, 3},
           right_lower_arm: {104, 0, 203},
           right_hand: 65,
           left_arm: {30, 8},
           left_lower_arm: 50
         }},
        {0.72,
         %{
           torso: {7, 0, 11},
           head: {-5, 0, -10},
           right_arm: {59, -6},
           right_lower_arm: {117, 0, 135},
           right_hand: {-4, 72}
         }},
        {0.85,
         %{
           torso: {4, 0, 6},
           head: {-3, 0, -6},
           right_arm: {35, 9},
           right_lower_arm: {111, 0, 65},
           right_hand: {-59, 27},
           left_arm: {16, 10},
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

  # The spear waits level above the head, with the point ahead.
  defsides OverheadCharge, OverheadChargeLeft do
    %{
      length: 0.3,
      blend: 0.08,
      own_view: %{parts: [:right_arm], raise: -6},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-2, -4, 20},
           head: {2, 0, -19},
           right_arm: {107, -6},
           right_lower_arm: {68, 0, 199},
           right_hand: 59,
           left_arm: {84, 2},
           left_lower_arm: 20
         }},
        {1.0,
         %{
           torso: {-8, -8, 32},
           head: {6, 0, -30},
           right_arm: {131, -6},
           right_lower_arm: {0, 0, 217},
           right_hand: 32,
           left_arm: {84, 2},
           left_lower_arm: 20
         }}
      ]
    }
  end

  # From above the head down into the body, and out the same way.
  defsides OverheadStab, OverheadStabLeft do
    %{
      length: 0.55,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 12},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-8, -8, 32},
           head: {6, 0, -30},
           right_arm: {131, -6},
           right_lower_arm: {0, 0, 217},
           right_hand: 32,
           left_arm: {84, 2},
           left_lower_arm: 20
         }},
        {0.16,
         %{
           torso: {30, 0, -34},
           head: {-22, 0, 32},
           right_arm: {110, 21},
           right_lower_arm: {53, 0, 173},
           right_hand: 29,
           left_arm: {-28, 26},
           left_lower_arm: 35
         }},
        {0.38,
         %{
           torso: {32, 0, -36},
           head: {-24, 0, 34},
           right_arm: {108, 21},
           right_lower_arm: {54, 0, 173},
           right_hand: 29
         }},
        {0.58,
         %{
           torso: {10, 0, 16},
           head: {-8, 0, -15},
           right_arm: {92, 3},
           right_lower_arm: {104, 0, 203},
           right_hand: 65,
           left_arm: {30, 8},
           left_lower_arm: 50
         }},
        {0.72,
         %{
           torso: {7, 0, 11},
           head: {-5, 0, -10},
           right_arm: {59, -6},
           right_lower_arm: {117, 0, 135},
           right_hand: {-4, 72}
         }},
        {0.85,
         %{
           torso: {4, 0, 6},
           head: {-3, 0, -6},
           right_arm: {35, 9},
           right_lower_arm: {111, 0, 65},
           right_hand: {-59, 27},
           left_arm: {16, 10},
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

  # Couched beside the body, which carries it into the target.
  defsides SpearCharge, SpearChargeLeft do
    %{
      length: 0.42,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 16},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {12, 0, 16},
           head: {-9, 0, -15},
           right_arm: {5, 11},
           right_lower_arm: {73, 0, -30},
           right_hand: 0,
           left_arm: {40, 6},
           left_lower_arm: 60
         }},
        {0.2,
         %{
           torso: {20, 0, -22},
           head: {-15, 0, 21},
           right_arm: {80, 14},
           right_lower_arm: {0, 0, 10},
           right_hand: 0,
           left_arm: {-20, 20},
           left_lower_arm: 50
         }},
        {0.5,
         %{
           torso: {20, 0, -22},
           head: {-15, 0, 21},
           right_arm: {78, 14},
           right_lower_arm: {2, 0, 10},
           right_hand: 0
         }},
        {0.76,
         %{
           torso: {12, 0, 16},
           head: {-9, 0, -15},
           right_arm: {-23, 18},
           right_lower_arm: {110, 0, -13},
           right_hand: -10,
           left_arm: {30, 8},
           left_lower_arm: 50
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

  # The same stab out of a leap, with all of the body behind it.
  defsides DrivingThrust, DrivingThrustLeft do
    %{
      length: 0.6,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 12},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-8, -8, 32},
           head: {6, 0, -30},
           right_arm: {131, -6},
           right_lower_arm: {0, 0, 217},
           right_hand: 32,
           left_arm: {84, 2},
           left_lower_arm: 20
         }},
        {0.18,
         %{
           torso: {42, 0, -34},
           head: {-32, 0, 32},
           right_arm: {115, 19},
           right_lower_arm: {43, 0, 171},
           right_hand: 14,
           left_arm: {-60, 24},
           left_lower_arm: 14
         }},
        {0.42,
         %{
           torso: {44, 0, -36},
           head: {-33, 0, 34},
           right_arm: {113, 19},
           right_lower_arm: {44, 0, 171},
           right_hand: 14
         }},
        {0.61,
         %{
           torso: {10, 0, 16},
           head: {-8, 0, -15},
           right_arm: {92, 3},
           right_lower_arm: {104, 0, 203},
           right_hand: 65,
           left_arm: {30, 8},
           left_lower_arm: 50
         }},
        {0.74,
         %{
           torso: {7, 0, 11},
           head: {-5, 0, -10},
           right_arm: {59, -6},
           right_lower_arm: {117, 0, 135},
           right_hand: {-4, 72}
         }},
        {0.86,
         %{
           torso: {4, 0, 6},
           head: {-3, 0, -6},
           right_arm: {35, 9},
           right_lower_arm: {111, 0, 65},
           right_hand: {-59, 27},
           left_arm: {16, 10},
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

  # Down ahead from above the shoulder.
  defsides DivingThrust, DivingThrustLeft do
    %{
      length: 0.4,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 12},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-6, 0, 28},
           head: {4, 0, -27},
           right_arm: {131, -12},
           right_lower_arm: {0, 0, 206},
           right_hand: 29,
           left_arm: {70, 30},
           left_lower_arm: 30
         }},
        {0.2,
         %{
           torso: {30, 0, -34},
           head: {-22, 0, 32},
           right_arm: {103, 24},
           right_lower_arm: {48, 0, 175},
           right_hand: 15,
           left_arm: {-50, 50},
           left_lower_arm: 20
         }},
        {0.36,
         %{
           torso: {30, 0, -34},
           head: {-22, 0, 32},
           right_arm: {102, 24},
           right_lower_arm: {49, 0, 175},
           right_hand: 15
         }},
        {0.58,
         %{
           torso: {10, 0, 16},
           head: {-8, 0, -15},
           right_arm: {92, 3},
           right_lower_arm: {104, 0, 203},
           right_hand: 65,
           left_arm: {20, 40},
           left_lower_arm: 30
         }},
        {0.72,
         %{
           torso: {7, 0, 11},
           head: {-5, 0, -10},
           right_arm: {59, -6},
           right_lower_arm: {117, 0, 135},
           right_hand: {-4, 72}
         }},
        {0.85,
         %{
           torso: {4, 0, 6},
           head: {-3, 0, -6},
           right_arm: {35, 9},
           right_lower_arm: {111, 0, 65},
           right_hand: {-59, 27},
           left_arm: {16, 40},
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

  # The spear is above the head with the point down.
  defsides PlungeCharge, PlungeChargeLeft do
    %{
      length: 0.25,
      blend: 0.08,
      own_view: %{parts: [:right_arm], raise: -6},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {0, 0, 10},
           head: {0, 0, -10},
           right_arm: {134, -12},
           right_lower_arm: {0, 0, 191},
           right_hand: 53,
           left_arm: {70, 30},
           left_lower_arm: 30
         }},
        {1.0,
         %{
           torso: {-4, -4, 16},
           head: {3, 0, -15},
           right_arm: {126, -13},
           right_lower_arm: {0, 0, 196},
           right_hand: 63,
           left_arm: {90, 30},
           left_lower_arm: 30
         }}
      ]
    }
  end

  # Straight down with all the weight. The end holds until the ground.
  defsides DownwardPlunge, DownwardPlungeLeft do
    %{
      length: 0.35,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 24},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-4, -4, 16},
           head: {3, 0, -15},
           right_arm: {126, -13},
           right_lower_arm: {0, 0, 196},
           right_hand: 63,
           left_arm: {90, 30},
           left_lower_arm: 30
         }},
        {0.35,
         %{
           torso: {32, 0, -14},
           head: {-24, 0, 13},
           right_arm: {41, -8},
           right_lower_arm: {57, 0, 162},
           right_hand: 25,
           left_arm: {-30, 60},
           left_lower_arm: 20
         }},
        {1.0,
         %{
           torso: {32, 0, -14},
           head: {-24, 0, 13},
           right_arm: {40, -8},
           right_lower_arm: {57, 0, 162},
           right_hand: 25
         }}
      ]
    }
  end

  # Close to the ground at the legs.
  defsides LowThrust, LowThrustLeft do
    %{
      length: 0.45,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 8},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {24, 0, 32},
           head: {11, 0, -30},
           right_arm: {1, 25},
           right_lower_arm: {76, 0, -60},
           right_hand: 0
         }},
        {0.2,
         %{
           torso: {32, 0, -38},
           head: {3, 0, 36},
           right_arm: {33, 21},
           right_lower_arm: {19, 0, 40},
           right_hand: 0
         }},
        {0.42,
         %{
           torso: {32, 0, -38},
           head: {3, 0, 36},
           right_arm: {32, 21},
           right_lower_arm: {21, 0, 40},
           right_hand: 0
         }},
        {0.72,
         %{
           torso: {24, 0, 20},
           head: {11, 0, -19},
           right_arm: {1, 25},
           right_lower_arm: {76, 0, -60},
           right_hand: 0
         }},
        {1.0,
         %{torso: 0, head: 35, right_arm: {44, 16}, right_lower_arm: {55, 0, 0}, right_hand: 0}}
      ]
    }
  end

  # The spear is level above the head of the body that slides under it.
  defsides SlidingStabCharge, SlidingStabChargeLeft do
    %{
      length: 0.25,
      blend: 0.06,
      own_view: %{parts: [:right_arm], raise: -6},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {26, -4, 20},
           head: {9, 0, -19},
           right_arm: {63, -11},
           right_lower_arm: {116, 0, 194},
           right_hand: 70
         }},
        {1.0,
         %{
           torso: {22, -8, 30},
           head: {13, 0, -28},
           right_arm: {77, -4},
           right_lower_arm: {91, 0, 211},
           right_hand: 68
         }}
      ]
    }
  end

  # Down ahead into the legs, out of the slide.
  defsides SlidingStab, SlidingStabLeft do
    %{
      length: 0.55,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 12},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {22, -8, 30},
           head: {13, 0, -28},
           right_arm: {77, -4},
           right_lower_arm: {91, 0, 211},
           right_hand: 68
         }},
        {0.16,
         %{
           torso: {40, 0, -36},
           head: {-5, 0, 34},
           right_arm: {24, 33},
           right_lower_arm: {77, 0, 174},
           right_hand: -1
         }},
        {0.38,
         %{
           torso: {42, 0, -38},
           head: {-7, 0, 36},
           right_arm: {22, 33},
           right_lower_arm: {78, 0, 174},
           right_hand: -1
         }},
        {0.58,
         %{
           torso: {28, 0, 16},
           head: {7, 0, -15},
           right_arm: {41, 1},
           right_lower_arm: {120, 0, 201},
           right_hand: 48
         }},
        {0.72,
         %{
           torso: {23, 0, 11},
           head: {12, 0, -10},
           right_arm: {40, -6},
           right_lower_arm: {117, 0, 135},
           right_hand: {-4, 72}
         }},
        {0.85,
         %{
           torso: {15, 0, 6},
           head: {20, 0, -6},
           right_arm: {11, 9},
           right_lower_arm: {111, 0, 65},
           right_hand: {-59, 27}
         }},
        {1.0,
         %{torso: 0, head: 35, right_arm: {44, 16}, right_lower_arm: {55, 0, 0}, right_hand: 0}}
      ]
    }
  end

  # Hardly any swing, so it is there at once.
  defsides ShortJab, ShortJabLeft do
    %{
      length: 0.45,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 16},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {12, 0, 18},
           head: {-9, 0, -17},
           right_arm: {14, 10},
           right_lower_arm: {66, 0, -38},
           right_hand: 0,
           left_arm: {40, 4},
           left_lower_arm: 70
         }},
        {0.12,
         %{
           torso: {14, 0, -26},
           head: {-10, 0, 25},
           right_arm: {80, 12},
           right_lower_arm: {0, 0, 22},
           right_hand: 0,
           left_arm: {-10, 14},
           left_lower_arm: 60
         }},
        {0.32,
         %{
           torso: {14, 0, -26},
           head: {-10, 0, 25},
           right_arm: {78, 12},
           right_lower_arm: {2, 0, 22},
           right_hand: 0
         }},
        {0.62,
         %{
           torso: {12, 0, 16},
           head: {-9, 0, -15},
           right_arm: {-23, 18},
           right_lower_arm: {110, 0, -13},
           right_hand: -10,
           left_arm: {30, 8},
           left_lower_arm: 50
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

  # The body springs up over the target and stabs down at it.
  defsides VaultingThrust, VaultingThrustLeft do
    %{
      length: 0.6,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 12},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-8, -8, 32},
           head: {6, 0, -30},
           right_arm: {131, -6},
           right_lower_arm: {0, 0, 217},
           right_hand: 32,
           left_arm: {84, 2},
           left_lower_arm: 20
         }},
        {0.2,
         %{
           torso: {36, 0, -32},
           head: {-27, 0, 30},
           right_arm: {108, 19},
           right_lower_arm: {48, 0, 173},
           right_hand: 28,
           left_arm: {-50, 30},
           left_lower_arm: 20
         }},
        {0.42,
         %{
           torso: {38, 0, -34},
           head: {-28, 0, 32},
           right_arm: {106, 19},
           right_lower_arm: {49, 0, 173},
           right_hand: 28
         }},
        {0.61,
         %{
           torso: {10, 0, 16},
           head: {-8, 0, -15},
           right_arm: {92, 3},
           right_lower_arm: {104, 0, 203},
           right_hand: 65,
           left_arm: {30, 8},
           left_lower_arm: 50
         }},
        {0.74,
         %{
           torso: {7, 0, 11},
           head: {-5, 0, -10},
           right_arm: {59, -6},
           right_lower_arm: {117, 0, 135},
           right_hand: {-4, 72}
         }},
        {0.86,
         %{
           torso: {4, 0, 6},
           head: {-3, 0, -6},
           right_arm: {35, 9},
           right_lower_arm: {111, 0, 65},
           right_hand: {-59, 27},
           left_arm: {16, 10},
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

  # Ahead at whoever the swing goes to. The other hand holds the rope.
  defsides RopeThrust, RopeThrustLeft do
    %{
      length: 0.4,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 14},
      touching: :nothing,
      frames: [
        {0.0,
         %{
           torso: {0, 0, 28},
           head: {0, 0, -27},
           right_arm: {8, 29},
           right_lower_arm: {82, 0, -60},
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
           right_arm: {89, 7},
           right_lower_arm: {0, 0, 61},
           right_hand: 0,
           left_arm: {198, 4},
           left_lower_arm: 10
         }},
        {0.42,
         %{
           torso: {14, 0, -34},
           head: {-10, 0, 32},
           right_arm: {87, 7},
           right_lower_arm: {2, 0, 61},
           right_hand: 0
         }},
        {0.74,
         %{
           torso: {6, 0, 16},
           head: {-4, 0, -15},
           right_arm: {-20, 18},
           right_lower_arm: {104, 0, -13},
           right_hand: -10,
           left_arm: {190, 4},
           left_lower_arm: 12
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

  # The spear waits above the head beside the rope.
  defsides LongPlungeCharge, LongPlungeChargeLeft do
    %{
      length: 0.25,
      blend: 0.1,
      own_view: %{parts: [:right_arm], raise: -6},
      touching: :nothing,
      frames: [
        {0.0,
         %{
           torso: {-2, -4, 20},
           head: {2, 0, -19},
           right_arm: {101, -4},
           right_lower_arm: {75, 0, 199},
           right_hand: 60,
           left_arm: {186, 4},
           left_lower_arm: 14,
           left_leg: {34, 5},
           left_lower_leg: -52,
           right_leg: {8, 5},
           right_lower_leg: -34
         }},
        {1.0,
         %{
           torso: {-8, -6, 34},
           head: {6, 0, -32},
           right_arm: {133, -6},
           right_lower_arm: {0, 0, 218},
           right_hand: 31
         }}
      ]
    }
  end

  # The body stretches out on the rope behind the point.
  defsides LongPlunge, LongPlungeLeft do
    %{
      length: 0.6,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 12},
      touching: :nothing,
      look: :none,
      frames: [
        {0.0,
         %{
           torso: {-8, -6, 34},
           head: {6, 0, -32},
           right_arm: {133, -6},
           right_lower_arm: {0, 0, 218},
           right_hand: 31,
           left_arm: {186, 4},
           left_lower_arm: 14,
           root: 0,
           left_leg: {34, 5},
           left_lower_leg: -52,
           right_leg: {8, 5},
           right_lower_leg: -34
         }},
        {0.2,
         %{
           root: {44, 0, 0},
           torso: {11, 0, -24},
           head: {-40, 0, 22},
           right_arm: {145, -1},
           right_lower_arm: {13, 0, 150},
           right_hand: -12,
           left_arm: {236, 4},
           left_lower_arm: 6,
           left_leg: {-10, 6},
           left_lower_leg: -14,
           right_leg: {-20, 4},
           right_lower_leg: -8
         }},
        {0.48,
         %{
           root: {44, 0, 0},
           torso: {11, 0, -24},
           head: {-40, 0, 22},
           right_arm: {145, -1},
           right_lower_arm: {13, 0, 150},
           right_hand: -12,
           left_arm: {236, 4}
         }},
        {0.66,
         %{
           torso: {10, 0, 16},
           head: {-8, 0, -15},
           right_arm: {92, 3},
           right_lower_arm: {104, 0, 203},
           right_hand: 65,
           left_arm: {192, 4},
           left_lower_arm: 12,
           root: 0
         }},
        {0.77,
         %{
           torso: {7, 0, 11},
           head: {-5, 0, -10},
           right_arm: {59, -6},
           right_lower_arm: {117, 0, 135},
           right_hand: {-4, 72}
         }},
        {0.88,
         %{
           torso: {4, 0, 6},
           head: {-3, 0, -6},
           right_arm: {35, 9},
           right_lower_arm: {111, 0, 65},
           right_hand: {-59, 27},
           left_arm: {188, 4},
           left_lower_arm: 14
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
end
