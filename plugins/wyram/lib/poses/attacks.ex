defmodule Wyram.Poses.Attacks do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :pose
  import Wyram.Poses.Sides

  # A light attack lands at the click, so its pose is at full reach after about 0.05 seconds. A heavy
  # one has two poses: `...Charge` winds up and holds as long as the button is down, and the other one
  # begins where the charge ends. An attack with one side is written for the right one and mirrored.

  # The body turns behind the right fist, whatever the legs do.
  defsides Punch, PunchLeft do
    %{
      length: 0.36,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 12},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {4, 0, 24},
           head: {-2, 0, -24},
           right_arm: {20, 12},
           right_lower_arm: 105,
           left_arm: {60, 4},
           left_lower_arm: 80
         }},
        {0.16,
         %{
           torso: {14, 0, -42},
           head: {-10, 0, 40},
           right_arm: {96, 38},
           right_lower_arm: 0,
           left_arm: {5, 14},
           left_lower_arm: 105
         }},
        {0.42,
         %{
           torso: {14, 0, -42},
           head: {-10, 0, 40},
           right_arm: {94, 38},
           right_lower_arm: 2
         }},
        {1.0,
         %{
           torso: {4, 0, -4},
           head: {-2, 0, 4},
           right_arm: {30, 8},
           right_lower_arm: 60,
           left_arm: {30, 8},
           left_lower_arm: 60
         }}
      ]
    }
  end

  # The body winds up behind raised fists, whatever the legs do.
  defsides KickCharge, KickChargeLeft do
    %{
      length: 0.3,
      blend: 0.06,
      own_view: %{parts: [:left_arm, :right_arm], raise: 15},
      others: :move,
      frames: [
        {0.0, %{torso: 0, head: 0, left_arm: {30, 6}, right_arm: {10, 6}}},
        {1.0,
         %{
           torso: {12, 0, 38},
           head: {-8, 0, -36},
           left_arm: {78, 0},
           left_lower_arm: 65,
           right_arm: {-8, 18},
           right_lower_arm: 110
         }}
      ]
    }
  end

  # The right sole goes straight ahead, and the body leans back over the other leg.
  defsides Kick, KickLeft do
    %{
      length: 0.55,
      blend: 0.05,
      own_view: %{parts: [:right_leg], raise: 28},
      touching: :ground,
      frames: [
        {0.0,
         %{
           root: {-4, 0, 10},
           torso: 14,
           head: {-8, 0, -10},
           left_leg: {4, 4},
           left_lower_leg: -14,
           left_foot: 6,
           right_leg: {100, 2},
           right_lower_leg: -115,
           right_foot: 10,
           left_arm: {50, 20},
           left_lower_arm: 70,
           right_arm: {-10, 26},
           right_lower_arm: 60
         }},
        {0.2,
         %{
           root: {-28, 0, -8},
           torso: 14,
           head: {14, 0, 8},
           left_leg: {-20, 4},
           left_lower_leg: -12,
           left_foot: 4,
           right_leg: {66, -4},
           right_lower_leg: 0,
           right_foot: 6,
           left_arm: {30, 48},
           left_lower_arm: 35,
           right_arm: {-45, 34},
           right_lower_arm: 25
         }},
        {0.45,
         %{
           root: {-28, 0, -8},
           right_leg: {65, -4},
           right_lower_leg: -2,
           left_leg: {-20, 4},
           left_lower_leg: -12,
           left_foot: 4
         }},
        {0.7,
         %{
           root: -8,
           torso: 12,
           head: {-4, 0, 0},
           left_leg: {-2, 4},
           left_lower_leg: -12,
           left_foot: 6,
           right_leg: {76, 2},
           right_lower_leg: -90
         }},
        {1.0,
         %{
           root: 0,
           torso: 4,
           head: -4,
           left_leg: {-4, 4},
           left_lower_leg: -8,
           left_foot: 12,
           right_leg: {18, 4},
           right_lower_leg: -18,
           right_foot: 0,
           left_arm: {25, 10},
           left_lower_arm: 45,
           right_arm: {15, 10},
           right_lower_arm: 45
         }}
      ]
    }
  end

  # The right shoulder goes first, and the legs run on.
  defsides Shoulder, ShoulderLeft do
    %{
      length: 0.42,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 28},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {14, 0, 0},
           head: -8,
           right_arm: {30, 4},
           right_lower_arm: 100,
           left_arm: {-10, 12},
           left_lower_arm: 60
         }},
        {0.14,
         %{
           torso: {20, 0, -72},
           head: {-12, 0, 62},
           right_arm: {28, 6},
           right_lower_arm: 125,
           left_arm: {-40, 16},
           left_lower_arm: 45
         }},
        {0.55, %{torso: {19, 0, -70}, head: {-12, 0, 60}, right_arm: {28, 6}}},
        {1.0,
         %{
           torso: {10, 0, 0},
           head: -6,
           right_arm: {10, 8},
           right_lower_arm: 70,
           left_arm: {10, 8},
           left_lower_arm: 70
         }}
      ]
    }
  end

  # Both arms swing back for the leap while the legs run on.
  defpose FlyingKickCharge do
    %{
      length: 0.25,
      blend: 0.08,
      own_view: %{parts: [:left_arm, :right_arm], raise: 40},
      others: :move,
      frames: [
        {0.0, %{torso: 10, head: -8, left_arm: {-10, 8}, right_arm: {-10, 8}}},
        {1.0,
         %{
           torso: 34,
           head: -28,
           left_arm: {-80, 14},
           left_lower_arm: 20,
           right_arm: {-80, 14},
           right_lower_arm: 20
         }}
      ]
    }
  end

  # The whole body lies in the air behind the right sole, with the left leg folded.
  defsides FlyingKick, FlyingKickLeft do
    %{
      length: 0.6,
      blend: 0.05,
      own_view: %{parts: [:right_leg], raise: 28},
      touching: :nothing,
      look: :none,
      frames: [
        {0.0,
         %{
           root: 6,
           torso: 16,
           head: -12,
           left_leg: {80, 4},
           left_lower_leg: -110,
           right_leg: {95, 4},
           right_lower_leg: -110,
           left_arm: {60, 15},
           left_lower_arm: 40,
           right_arm: {60, 15},
           right_lower_arm: 40
         }},
        {0.2,
         %{
           root: {-62, 0, -14},
           torso: 24,
           head: {32, 0, 12},
           left_leg: {58, 10},
           left_lower_leg: -118,
           left_foot: -20,
           right_leg: {28, -4},
           right_lower_leg: 0,
           right_foot: 8,
           left_arm: {70, 40},
           left_lower_arm: 40,
           right_arm: {-30, 40},
           right_lower_arm: 25
         }},
        {0.65,
         %{
           root: {-60, 0, -14},
           torso: 24,
           head: {32, 0, 12},
           left_leg: {58, 10},
           left_lower_leg: -116,
           right_leg: {28, -4},
           right_lower_leg: -2
         }},
        {1.0,
         %{
           root: 0,
           torso: 12,
           head: -8,
           left_leg: {38, 5},
           left_lower_leg: -50,
           left_foot: 8,
           right_leg: {52, 5},
           right_lower_leg: -50,
           right_foot: 4,
           left_arm: {30, 45},
           left_lower_arm: 25,
           right_arm: {30, 45},
           right_lower_arm: 25
         }}
      ]
    }
  end

  # A quick kick in front of an upright body.
  defsides AirKick, AirKickLeft do
    %{
      length: 0.4,
      blend: 0.05,
      own_view: %{parts: [:right_leg], raise: 38},
      touching: :nothing,
      frames: [
        {0.0,
         %{
           root: 4,
           torso: 10,
           head: -8,
           left_leg: {50, 4},
           left_lower_leg: -90,
           right_leg: {88, 2},
           right_lower_leg: -90,
           left_arm: {30, 40},
           left_lower_arm: 40,
           right_arm: {0, 40},
           right_lower_arm: 40
         }},
        {0.16,
         %{
           root: -16,
           torso: 24,
           head: -4,
           left_leg: {22, 6},
           left_lower_leg: -100,
           left_foot: -15,
           right_leg: {78, 0},
           right_lower_leg: 0,
           right_foot: 6,
           left_arm: {60, 50},
           left_lower_arm: 25,
           right_arm: {-35, 50},
           right_lower_arm: 25
         }},
        {0.45, %{root: -16, torso: 24, right_leg: {77, 0}, right_lower_leg: -2}},
        {1.0,
         %{
           root: 0,
           torso: 6,
           head: -4,
           left_leg: {20, 5},
           left_lower_leg: -40,
           left_foot: 0,
           right_leg: {36, 5},
           right_lower_leg: -50,
           right_foot: 0,
           left_arm: {15, 40},
           right_arm: {15, 40}
         }}
      ]
    }
  end

  # Knees to the chest and both fists above the head.
  defpose StompCharge do
    %{
      length: 0.25,
      blend: 0.08,
      own_view: %{parts: [:left_leg, :right_leg], raise: 55},
      touching: :nothing,
      frames: [
        {0.0, %{torso: 6, left_leg: {40, 5}, left_lower_leg: -50, right_leg: {40, 5}}},
        {1.0,
         %{
           root: 4,
           torso: 14,
           head: -6,
           left_leg: {112, 6},
           left_lower_leg: -112,
           left_foot: 14,
           right_leg: {112, 6},
           right_lower_leg: -112,
           right_foot: 14,
           left_arm: {160, 24},
           left_lower_arm: 35,
           right_arm: {160, 24},
           right_lower_arm: 35
         }}
      ]
    }
  end

  # Both boots go straight down. The end holds until the ground.
  defpose Stomp do
    %{
      length: 0.35,
      blend: 0.05,
      own_view: %{parts: [:left_leg, :right_leg], raise: 60},
      touching: :nothing,
      frames: [
        {0.0,
         %{
           root: 4,
           torso: 14,
           head: -10,
           left_leg: {105, 6},
           left_lower_leg: -112,
           right_leg: {105, 6},
           right_lower_leg: -112,
           left_arm: {150, 24},
           left_lower_arm: 35,
           right_arm: {150, 24},
           right_lower_arm: 35
         }},
        {0.3,
         %{
           root: -4,
           torso: 10,
           head: -22,
           left_leg: {4, 3},
           left_lower_leg: 0,
           left_foot: -4,
           right_leg: {4, 3},
           right_lower_leg: 0,
           right_foot: -4,
           left_arm: {-20, 62},
           left_lower_arm: 30,
           right_arm: {-20, 62},
           right_lower_arm: 30
         }},
        {1.0, %{root: -4, torso: 10, left_leg: {4, 3}, right_leg: {4, 3}}}
      ]
    }
  end

  # The right leg goes from the right side to the left, close to the ground, while the body sits on
  # the folded left one.
  defsides LegSweep, LegSweepLeft do
    %{
      length: 0.45,
      blend: 0.05,
      own_view: %{parts: [:right_leg], raise: 32},
      touching: :ground,
      frames: [
        {0.0,
         %{
           root: {-30, 0, 34},
           torso: 14,
           head: {12, 0, -30},
           left_leg: {104, 14},
           left_lower_leg: -138,
           left_foot: 10,
           right_leg: {60, 58},
           right_lower_leg: -14,
           right_foot: 0,
           left_arm: {40, 30},
           left_lower_arm: 40,
           right_arm: {-42, 22},
           right_lower_arm: 0
         }},
        {0.2,
         %{
           root: {-30, 0, 0},
           head: {12, 0, 0},
           right_leg: {60, 8},
           right_lower_leg: 0,
           left_arm: {20, 55}
         }},
        {0.45,
         %{
           root: {-30, 0, -40},
           torso: 14,
           head: {12, 0, 36},
           right_leg: {60, -18},
           right_lower_leg: 0,
           left_arm: {-20, 60},
           right_arm: {-42, 30}
         }},
        {1.0,
         %{
           root: {-24, 0, -8},
           head: {8, 0, 8},
           left_leg: {96, 8},
           left_lower_leg: -125,
           right_leg: {76, 2},
           right_lower_leg: -50,
           left_arm: {-20, 30},
           left_lower_arm: 20
         }}
      ]
    }
  end

  # On the back, with both knees at the chest and the hands on the ground.
  defpose TwoFootKickCharge do
    %{
      length: 0.25,
      blend: 0.08,
      own_view: %{parts: [:left_leg, :right_leg], raise: 32},
      touching: :ground,
      frames: [
        {0.0, %{root: -40, head: 20, left_leg: 80, right_leg: 80}},
        {1.0,
         %{
           root: -58,
           torso: 20,
           head: 30,
           left_leg: {122, 5},
           left_lower_leg: -122,
           left_foot: 10,
           right_leg: {122, 5},
           right_lower_leg: -122,
           right_foot: 10,
           left_arm: {-30, 34},
           left_lower_arm: 10,
           right_arm: {-30, 34},
           right_lower_arm: 10
         }}
      ]
    }
  end

  # Both soles go ahead and a little up, off the hands.
  defpose TwoFootKick do
    %{
      length: 0.55,
      blend: 0.05,
      own_view: %{parts: [:left_leg, :right_leg], raise: 22},
      touching: :ground,
      frames: [
        {0.0,
         %{
           root: -58,
           torso: 20,
           head: 30,
           left_leg: {115, 5},
           left_lower_leg: -118,
           right_leg: {115, 5},
           right_lower_leg: -118,
           left_arm: {-30, 34},
           right_arm: {-30, 34}
         }},
        {0.18,
         %{
           root: -64,
           torso: 6,
           head: 40,
           left_leg: {44, 2},
           left_lower_leg: 0,
           left_foot: 8,
           right_leg: {44, 2},
           right_lower_leg: 0,
           right_foot: 8,
           left_arm: {-62, 26},
           left_lower_arm: 0,
           right_arm: {-62, 26},
           right_lower_arm: 0
         }},
        {0.5,
         %{
           root: -64,
           torso: 6,
           left_leg: {42, 2},
           left_lower_leg: -2,
           right_leg: {42, 2},
           right_lower_leg: -2
         }},
        {1.0,
         %{
           root: -40,
           torso: 14,
           head: 22,
           left_leg: {80, 5},
           left_lower_leg: -70,
           right_leg: {80, 5},
           right_lower_leg: -70,
           left_arm: {-40, 24},
           right_arm: {-40, 24}
         }}
      ]
    }
  end

  # The legs push the body up behind the right fist.
  defsides Uppercut, UppercutLeft do
    %{
      length: 0.45,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: -10},
      touching: :ground,
      frames: [
        {0.0,
         %{
           hips: {24, 0, 26},
           torso: {14, 0, 10},
           head: {-26, 0, -34},
           left_leg: {88, 6},
           left_lower_leg: -92,
           left_foot: 28,
           right_leg: {62, 6},
           right_lower_leg: -96,
           right_foot: 58,
           left_arm: {60, 6},
           left_lower_arm: 90,
           right_arm: {-20, 6},
           right_lower_arm: 80
         }},
        {0.18,
         %{
           hips: {-6, 0, -24},
           torso: {-8, 0, -20},
           head: {-4, 0, 38},
           left_leg: {4, 5},
           left_lower_leg: -10,
           left_foot: 0,
           right_leg: {-22, 5},
           right_lower_leg: -4,
           right_foot: -20,
           left_arm: {-10, 20},
           left_lower_arm: 70,
           right_arm: {128, 14},
           right_lower_arm: 42
         }},
        {0.45,
         %{
           hips: {-6, 0, -24},
           torso: {-8, 0, -20},
           head: {-4, 0, 38},
           left_leg: {4, 5},
           right_leg: {-22, 5},
           right_foot: -20,
           right_arm: {130, 14},
           right_lower_arm: 40
         }},
        {1.0,
         %{
           hips: 2,
           torso: 2,
           head: -4,
           left_leg: {10, 5},
           left_lower_leg: -14,
           left_foot: 6,
           right_leg: {-2, 5},
           right_lower_leg: -14,
           right_foot: 18,
           left_arm: {20, 8},
           left_lower_arm: 45,
           right_arm: {30, 8},
           right_lower_arm: 50
         }}
      ]
    }
  end

  # Low out of the roll, with a hand on the ground on each side.
  defsides RisingKickCharge, RisingKickChargeLeft do
    %{
      length: 0.25,
      blend: 0.06,
      own_view: %{parts: [:left_arm, :right_arm], raise: 45},
      touching: :ground,
      frames: [
        {0.0,
         %{hips: 20, left_leg: 80, left_lower_leg: -90, right_leg: 70, right_lower_leg: -90}},
        {1.0,
         %{
           hips: 38,
           torso: 18,
           head: -44,
           left_leg: {136, 10},
           left_lower_leg: -128,
           left_foot: 30,
           right_leg: {96, 8},
           right_lower_leg: -134,
           right_foot: 76,
           left_arm: {58, 30},
           left_lower_arm: 0,
           right_arm: {58, 30},
           right_lower_arm: 0
         }}
      ]
    }
  end

  # The body tips back on both hands and the right boot goes up at whoever stands over it.
  defsides RisingKick, RisingKickLeft do
    %{
      length: 0.6,
      blend: 0.05,
      own_view: %{parts: [:right_leg], raise: 10},
      touching: :ground,
      look: :none,
      frames: [
        {0.0,
         %{
           root: -10,
           torso: 14,
           head: 0,
           left_leg: {90, 6},
           left_lower_leg: -110,
           right_leg: {100, 4},
           right_lower_leg: -120,
           left_arm: {-40, 20},
           right_arm: {-40, 20}
         }},
        {0.2,
         %{
           root: -66,
           torso: -4,
           head: 34,
           left_leg: {26, 6},
           left_lower_leg: -96,
           left_foot: 4,
           right_leg: {98, 0},
           right_lower_leg: 0,
           right_foot: -6,
           left_arm: {-74, 14},
           left_lower_arm: 0,
           right_arm: {-74, 14},
           right_lower_arm: 0
         }},
        {0.45,
         %{
           root: -66,
           torso: -4,
           head: 34,
           left_leg: {26, 6},
           left_lower_leg: -96,
           right_leg: {96, 0},
           right_lower_leg: -2,
           left_arm: {-74, 14},
           right_arm: {-74, 14}
         }},
        {1.0,
         %{
           root: 4,
           torso: 8,
           head: -8,
           left_leg: {34, 5},
           left_lower_leg: -50,
           left_foot: 20,
           right_leg: {24, 5},
           right_lower_leg: -50,
           right_foot: 30,
           left_arm: {10, 12},
           left_lower_arm: 40,
           right_arm: {10, 12},
           right_lower_arm: 40
         }}
      ]
    }
  end

  # One quick boot, with both hands on the rope.
  defsides RopeKick, RopeKickLeft do
    %{
      length: 0.4,
      blend: 0.05,
      own_view: %{parts: [:right_leg], raise: 34},
      touching: :nothing,
      frames: [
        {0.0,
         %{
           root: -6,
           torso: 8,
           head: 0,
           left_leg: {46, 5},
           left_lower_leg: -70,
           right_leg: {88, 3},
           right_lower_leg: -95,
           left_arm: {176, 4},
           left_lower_arm: 14,
           right_arm: {182, 4},
           right_lower_arm: 4
         }},
        {0.16,
         %{
           root: -34,
           torso: 6,
           head: 18,
           left_leg: {30, 6},
           left_lower_leg: -95,
           left_foot: -15,
           right_leg: {66, 0},
           right_lower_leg: 0,
           right_foot: 6,
           left_arm: {150, 4},
           left_lower_arm: 14,
           right_arm: {156, 4},
           right_lower_arm: 2
         }},
        {0.45, %{root: -34, torso: 6, right_leg: {65, 0}, right_lower_leg: -2}},
        {1.0,
         %{
           root: -8,
           torso: 0,
           head: 4,
           left_leg: {26, 5},
           left_lower_leg: -34,
           left_foot: 0,
           right_leg: {24, 5},
           right_lower_leg: -36,
           right_foot: 0,
           left_arm: {180, 4},
           right_arm: {186, 4}
         }}
      ]
    }
  end

  # Knees up on the rope, with both hands on it.
  defpose SwingKickCharge do
    %{
      length: 0.25,
      blend: 0.1,
      own_view: %{parts: [:left_leg, :right_leg], raise: 50},
      touching: :nothing,
      frames: [
        {0.0, %{root: 0, left_arm: {184, 4}, right_arm: {188, 4}, left_leg: 40, right_leg: 40}},
        {1.0,
         %{
           root: -14,
           torso: 14,
           head: 2,
           left_leg: {112, 5},
           left_lower_leg: -116,
           left_foot: 10,
           right_leg: {112, 5},
           right_lower_leg: -116,
           right_foot: 10,
           left_arm: {166, 4},
           left_lower_arm: 20,
           right_arm: {172, 4},
           right_lower_arm: 6
         }}
      ]
    }
  end

  # Both soles go ahead, and the body hangs behind them from the rope.
  defpose SwingKick do
    %{
      length: 0.6,
      blend: 0.05,
      own_view: %{parts: [:left_leg, :right_leg], raise: 26},
      touching: :nothing,
      frames: [
        {0.0,
         %{
           root: -14,
           torso: 14,
           head: 2,
           left_leg: {106, 5},
           left_lower_leg: -110,
           right_leg: {106, 5},
           right_lower_leg: -110,
           left_arm: {166, 4},
           left_lower_arm: 20,
           right_arm: {172, 4},
           right_lower_arm: 6
         }},
        {0.18,
         %{
           root: -56,
           torso: 4,
           head: 34,
           left_leg: {38, 2},
           left_lower_leg: 0,
           left_foot: 8,
           right_leg: {38, 2},
           right_lower_leg: 0,
           right_foot: 8,
           left_arm: {128, 4},
           left_lower_arm: 14,
           right_arm: {134, 4},
           right_lower_arm: 2
         }},
        {0.55,
         %{
           root: -56,
           torso: 4,
           head: 34,
           left_leg: {38, 2},
           right_leg: {38, 2},
           left_lower_leg: -2,
           right_lower_leg: -2,
           left_arm: {128, 4},
           right_arm: {134, 4}
         }},
        {1.0,
         %{
           root: -10,
           torso: 0,
           head: 6,
           left_leg: {30, 5},
           left_lower_leg: -30,
           right_leg: {22, 5},
           right_lower_leg: -36,
           left_arm: {180, 4},
           right_arm: {186, 4}
         }}
      ]
    }
  end
end
