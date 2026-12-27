defmodule Wyram.Poses.Polearm do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :pose
  import Wyram.Poses.Sides

  # Attacks with a spear in the right hand, and mirrored for the left one. A thrust is all the way out
  # about 0.08 seconds after the click.

  # A weapon leans 35 degrees from the forearm. So the shaft is level under a forearm that hangs 55 degrees
  # up from the ground, or over one at 125 degrees that is turned around. The forearm turns against the
  # torso, which keeps the point ahead all the way. In a slide the hips already lean 35 degrees back.

  # From the hip straight ahead, with the shoulder behind it.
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
           left_arm: {62, 2},
           left_lower_arm: 50
         }},
        {0.2,
         %{
           torso: {16, 0, -38},
           head: {-12, 0, 36},
           right_arm: {80, 24},
           right_lower_arm: {0, 0, 24},
           left_arm: {-28, 26},
           left_lower_arm: 35
         }},
        {0.42,
         %{
           torso: {16, 0, -38},
           head: {-12, 0, 36},
           right_arm: {78, 24},
           right_lower_arm: {2, 0, 24}
         }},
        {1.0,
         %{
           torso: 0,
           head: 0,
           right_arm: {44, 16},
           right_lower_arm: {55, 0, 0},
           left_arm: {10, 10},
           left_lower_arm: 30
         }}
      ]
    }
  end

  # The next one comes down from beside the head, with the thumb towards the butt.
  defsides HighThrust, HighThrustLeft do
    %{
      length: 0.4,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 0},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-2, 0, 30},
           head: {2, 0, -28},
           right_arm: {117, -5},
           right_lower_arm: {14, 0, 210},
           left_arm: {62, 2},
           left_lower_arm: 50
         }},
        {0.2,
         %{
           torso: {16, 0, -36},
           head: {-12, 0, 34},
           right_arm: {107, 19},
           right_lower_arm: {45, 0, 161},
           left_arm: {-28, 26},
           left_lower_arm: 35
         }},
        {0.42,
         %{
           torso: {16, 0, -36},
           head: {-12, 0, 34},
           right_arm: {105, 19},
           right_lower_arm: {47, 0, 161}
         }},
        {1.0,
         %{
           torso: 0,
           head: 0,
           right_arm: {44, 16},
           right_lower_arm: {55, 0, 0},
           left_arm: {10, 10},
           left_lower_arm: 30
         }}
      ]
    }
  end

  # The spear goes far back beside the body, level all the way.
  defsides LungeCharge, LungeChargeLeft do
    %{
      length: 0.3,
      blend: 0.08,
      own_view: %{parts: [:right_arm], raise: 14},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {4, 0, 30},
           head: {-3, 0, -28},
           right_arm: {-17, 38},
           right_lower_arm: {95, 0, -23},
           left_arm: {50, 4},
           left_lower_arm: 40
         }},
        {1.0,
         %{
           torso: {4, 0, 46},
           head: {-3, 0, -44},
           right_arm: {0, 44},
           right_lower_arm: {107, 0, -51},
           left_arm: {74, 2},
           left_lower_arm: 30
         }}
      ]
    }
  end

  # A long step behind the point.
  defsides LongLunge, LongLungeLeft do
    %{
      length: 0.55,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 14},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {8, 0, 42},
           head: {-6, 0, -40},
           right_arm: {6, 40},
           right_lower_arm: {98, 0, -46},
           left_arm: {70, 2},
           left_lower_arm: 30
         }},
        {0.16,
         %{
           torso: {24, 0, -46},
           head: {-18, 0, 44},
           right_arm: {97, 23},
           right_lower_arm: {0, 0, 35},
           left_arm: {-46, 24},
           left_lower_arm: 20,
           right_leg: {48, 2},
           right_lower_leg: -30,
           left_leg: {-36, 2},
           left_lower_leg: -8
         }},
        {0.55,
         %{
           torso: {24, 0, -46},
           head: {-18, 0, 44},
           right_arm: {95, 23},
           right_lower_arm: {2, 0, 35},
           right_leg: {48, 2},
           right_lower_leg: -30,
           left_leg: {-36, 2},
           left_lower_leg: -8
         }},
        {1.0,
         %{
           torso: 0,
           head: 0,
           right_arm: {44, 16},
           right_lower_arm: {55, 0, 0},
           left_arm: {10, 10},
           left_lower_arm: 30,
           right_leg: 0,
           right_lower_leg: 0,
           left_leg: 0,
           left_lower_leg: 0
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
           left_arm: {40, 6},
           left_lower_arm: 60
         }},
        {0.2,
         %{
           torso: {20, 0, -22},
           head: {-15, 0, 21},
           right_arm: {80, 14},
           right_lower_arm: {0, 0, 10},
           left_arm: {-20, 20},
           left_lower_arm: 50
         }},
        {0.55,
         %{
           torso: {20, 0, -22},
           head: {-15, 0, 21},
           right_arm: {78, 14},
           right_lower_arm: {2, 0, 10}
         }},
        {1.0,
         %{
           torso: 0,
           head: 0,
           right_arm: {44, 16},
           right_lower_arm: {55, 0, 0},
           left_arm: {10, 10},
           left_lower_arm: 30
         }}
      ]
    }
  end

  # Out of a leap, with the whole body in one line behind the point.
  defsides DrivingThrust, DrivingThrustLeft do
    %{
      length: 0.6,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 14},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {10, 0, 40},
           head: {-8, 0, -38},
           right_arm: {6, 40},
           right_lower_arm: {98, 0, -46},
           left_arm: {70, 2},
           left_lower_arm: 30
         }},
        {0.16,
         %{
           torso: {34, 0, -46},
           head: {-26, 0, 44},
           right_arm: {116, 24},
           right_lower_arm: {0, 0, 20},
           left_arm: {-60, 24},
           left_lower_arm: 14
         }},
        {0.6,
         %{
           torso: {34, 0, -46},
           head: {-26, 0, 44},
           right_arm: {114, 24},
           right_lower_arm: {2, 0, 20}
         }},
        {1.0,
         %{
           torso: 0,
           head: 0,
           right_arm: {44, 16},
           right_lower_arm: {55, 0, 0},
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
      own_view: %{parts: [:right_arm], raise: 10},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-6, 0, 28},
           head: {4, 0, -27},
           right_arm: {112, -8},
           right_lower_arm: {16, 0, 200},
           left_arm: {70, 30},
           left_lower_arm: 30
         }},
        {0.2,
         %{
           torso: {30, 0, -34},
           head: {-22, 0, 32},
           right_arm: {109, 15},
           right_lower_arm: {41, 0, 157},
           left_arm: {-50, 50},
           left_lower_arm: 20
         }},
        {0.45,
         %{
           torso: {30, 0, -34},
           head: {-22, 0, 32},
           right_arm: {107, 15},
           right_lower_arm: {43, 0, 157}
         }},
        {1.0,
         %{
           torso: 0,
           head: 0,
           right_arm: {44, 16},
           right_lower_arm: {55, 0, 0},
           left_arm: {15, 40},
           left_lower_arm: 30
         }}
      ]
    }
  end

  # The hand goes up with the point down.
  defsides PlungeCharge, PlungeChargeLeft do
    %{
      length: 0.25,
      blend: 0.08,
      own_view: %{parts: [:right_arm], raise: 6},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {0, 0, 8},
           head: {0, 0, -8},
           right_arm: {85, -5},
           right_lower_arm: {5, 0, 192},
           left_arm: {20, 20},
           left_lower_arm: 20
         }},
        {1.0,
         %{
           torso: {2, 0, 14},
           head: {-2, 0, -13},
           right_arm: {92, -22},
           right_lower_arm: {0, 0, 178},
           left_arm: {70, 40},
           left_lower_arm: 40
         }}
      ]
    }
  end

  # Straight down with all the weight. The end holds until the ground.
  defsides DownwardPlunge, DownwardPlungeLeft do
    %{
      length: 0.35,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 40},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {4, 0, 12},
           head: {-3, 0, -11},
           right_arm: {90, -22},
           right_lower_arm: {2, 0, 178},
           left_arm: {70, 40},
           left_lower_arm: 40
         }},
        {0.35,
         %{
           torso: {30, 0, -14},
           head: {-22, 0, 13},
           right_arm: {68, -14},
           right_lower_arm: {0, 0, 150},
           left_arm: {-30, 60},
           left_lower_arm: 20
         }},
        {1.0,
         %{
           torso: {30, 0, -14},
           head: {-22, 0, 13},
           right_arm: {66, -14},
           right_lower_arm: {0, 0, 150}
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
           right_lower_arm: {76, 0, -60}
         }},
        {0.2,
         %{
           torso: {32, 0, -38},
           head: {3, 0, 36},
           right_arm: {33, 21},
           right_lower_arm: {19, 0, 40}
         }},
        {0.45,
         %{
           torso: {32, 0, -38},
           head: {3, 0, 36},
           right_arm: {32, 21},
           right_lower_arm: {21, 0, 40}
         }},
        {1.0, %{torso: 0, head: 35, right_arm: {44, 16}, right_lower_arm: {55, 0, 0}}}
      ]
    }
  end

  # The shaft goes out to the side, low above the ground.
  defsides HookingTripCharge, HookingTripChargeLeft do
    %{
      length: 0.25,
      blend: 0.06,
      own_view: %{parts: [:right_arm], raise: 8},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {14, 0, 16},
           head: {21, 0, -15},
           right_arm: {29, 9},
           right_lower_arm: {6, 0, -3}
         }},
        {1.0,
         %{
           torso: {22, 0, 36},
           head: {13, 0, -34},
           right_arm: {44, 3},
           right_lower_arm: {0, 0, -3}
         }}
      ]
    }
  end

  # The shaft sweeps the legs away to the other side.
  defsides HookingTrip, HookingTripLeft do
    %{
      length: 0.55,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 8},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {22, 0, 36},
           head: {13, 0, -34},
           right_arm: {44, 3},
           right_lower_arm: {0, 0, -3}
         }},
        {0.18,
         %{torso: {28, 0, -2}, head: {7, 0, 2}, right_arm: {42, 0}, right_lower_arm: {4, 0, 10}}},
        {0.42,
         %{
           torso: {24, 0, -44},
           head: {11, 0, 42},
           right_arm: {35, 3},
           right_lower_arm: {17, 0, -23}
         }},
        {0.62,
         %{
           torso: {24, 0, -44},
           head: {11, 0, 42},
           right_arm: {35, 3},
           right_lower_arm: {19, 0, -23}
         }},
        {1.0, %{torso: 0, head: 35, right_arm: {44, 16}, right_lower_arm: {55, 0, 0}}}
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
           left_arm: {40, 4},
           left_lower_arm: 70
         }},
        {0.12,
         %{
           torso: {14, 0, -26},
           head: {-10, 0, 25},
           right_arm: {80, 12},
           right_lower_arm: {0, 0, 22},
           left_arm: {-10, 14},
           left_lower_arm: 60
         }},
        {0.35,
         %{
           torso: {14, 0, -26},
           head: {-10, 0, 25},
           right_arm: {78, 12},
           right_lower_arm: {2, 0, 22}
         }},
        {1.0,
         %{
           torso: 0,
           head: 0,
           right_arm: {44, 16},
           right_lower_arm: {55, 0, 0},
           left_arm: {10, 10},
           left_lower_arm: 30
         }}
      ]
    }
  end

  # The point stays low ahead of the bent body.
  defsides VaultCharge, VaultChargeLeft do
    %{
      length: 0.25,
      blend: 0.06,
      own_view: %{parts: [:right_arm], raise: 24},
      others: :move,
      frames: [
        {0.0,
         %{torso: {6, 0, 6}, head: {-4, 0, -6}, right_arm: {40, 14}, right_lower_arm: {44, 0, 0}}},
        {1.0,
         %{
           torso: {26, 0, 22},
           head: {-20, 0, -21},
           right_arm: {39, 0},
           right_lower_arm: {17, 0, -42},
           left_arm: {44, 0},
           left_lower_arm: 50
         }}
      ]
    }
  end

  # The body springs up from its legs and over behind the point.
  defsides VaultingThrust, VaultingThrustLeft do
    %{
      length: 0.6,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 12},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {26, 0, 22},
           head: {-20, 0, -21},
           right_arm: {39, 0},
           right_lower_arm: {17, 0, -42},
           left_arm: {44, 0},
           left_lower_arm: 50
         }},
        {0.2,
         %{
           torso: {10, 0, -40},
           head: {-8, 0, 38},
           right_arm: {78, 25},
           right_lower_arm: {0, 0, 27},
           left_arm: {-50, 30},
           left_lower_arm: 20
         }},
        {0.55,
         %{
           torso: {10, 0, -40},
           head: {-8, 0, 38},
           right_arm: {76, 25},
           right_lower_arm: {2, 0, 27}
         }},
        {1.0,
         %{
           torso: 0,
           head: 0,
           right_arm: {44, 16},
           right_lower_arm: {55, 0, 0},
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
           left_arm: {198, 4},
           left_lower_arm: 10
         }},
        {0.45,
         %{
           torso: {14, 0, -34},
           head: {-10, 0, 32},
           right_arm: {87, 7},
           right_lower_arm: {2, 0, 61}
         }},
        {1.0,
         %{
           torso: 0,
           head: 0,
           right_arm: {44, 16},
           right_lower_arm: {55, 0, 0},
           left_arm: {186, 4}
         }}
      ]
    }
  end

  # The spear waits above the shoulder.
  defsides LongPlungeCharge, LongPlungeChargeLeft do
    %{
      length: 0.25,
      blend: 0.1,
      own_view: %{parts: [:right_arm], raise: 2},
      touching: :nothing,
      frames: [
        {0.0,
         %{
           torso: {0, 0, 16},
           head: {0, 0, -15},
           right_arm: {107, 7},
           right_lower_arm: {0, 0, 226},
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
           right_arm: {108, -7},
           right_lower_arm: {6, 0, 214}
         }}
      ]
    }
  end

  # The body stretches out on the rope behind the point.
  defsides LongPlunge, LongPlungeLeft do
    %{
      length: 0.6,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 6},
      touching: :nothing,
      look: :none,
      frames: [
        {0.0,
         %{
           torso: {-4, 0, 34},
           head: {3, 0, -32},
           right_arm: {108, -7},
           right_lower_arm: {6, 0, 214},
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
           right_arm: {136, -8},
           right_lower_arm: {50, 0, 153},
           left_arm: {236, 4},
           left_lower_arm: 6,
           left_leg: {-10, 6},
           left_lower_leg: -14,
           right_leg: {-20, 4},
           right_lower_leg: -8
         }},
        {0.65,
         %{
           root: {44, 0, 0},
           torso: {11, 0, -24},
           head: {-40, 0, 22},
           right_arm: {134, -8},
           right_lower_arm: {52, 0, 153},
           left_arm: {236, 4}
         }},
        {1.0,
         %{
           torso: 0,
           head: 0,
           right_arm: {44, 16},
           right_lower_arm: {55, 0, 0},
           root: 0,
           left_arm: {186, 4}
         }}
      ]
    }
  end
end
