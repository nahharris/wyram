defmodule Wyram.Poses.Blade do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :pose
  import Wyram.Poses.Sides

  # Attacks with a blade in the right hand, and mirrored for the left one. As with bare hands, a slash is
  # in the middle of its way about 0.05 seconds after the click.

  # The forearm turns so that the edge goes ahead of the blade. The elbow opens on the way, and the tip
  # follows the hand first and overtakes it at the end.

  # From above the shoulder of the hand down across the body.
  defsides Slash, SlashLeft do
    %{
      length: 0.36,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 14},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {2, 0, 34},
           head: {0, 0, -32},
           right_arm: {120, 26},
           right_lower_arm: {60, 0, 40},
           left_arm: {20, 14},
           left_lower_arm: 60
         }},
        {0.18,
         %{
           torso: {10, 0, -4},
           head: {-6, 0, 4},
           right_arm: {90, 4},
           right_lower_arm: {10, 0, 45}
         }},
        {0.42,
         %{
           torso: {12, 0, -44},
           head: {-8, 0, 42},
           right_arm: {58, -26},
           right_lower_arm: {6, 0, 50},
           left_arm: {-20, 26},
           left_lower_arm: 40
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

  # The other way with the back of the hand, up to its own side.
  defsides SlashBack, SlashBackLeft do
    %{
      length: 0.36,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 14},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {12, 0, -44},
           head: {-8, 0, 42},
           right_arm: {66, -34},
           right_lower_arm: {60, 0, -80},
           left_arm: {-10, 22},
           left_lower_arm: 40
         }},
        {0.18,
         %{
           torso: {10, 0, -6},
           head: {-6, 0, 6},
           right_arm: {84, 2},
           right_lower_arm: {12, 0, -105}
         }},
        {0.42,
         %{
           torso: {2, 0, 28},
           head: {0, 0, -26},
           right_arm: {98, 24},
           right_lower_arm: {6, 0, -110},
           left_arm: {24, 12},
           left_lower_arm: 60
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

  # The blade goes up over the shoulder and down behind the back.
  defsides BigSlashCharge, BigSlashChargeLeft do
    %{
      length: 0.3,
      blend: 0.08,
      own_view: %{parts: [:right_arm], raise: -14},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-2, 0, 8},
           head: {2, 0, -8},
           right_arm: {65, 12},
           right_lower_arm: {67, 0, -6},
           right_hand: {13, 0, 28},
           left_arm: {20, 8},
           left_lower_arm: 36
         }},
        {1.0,
         %{
           torso: {-6, 0, 6},
           head: {4, 0, -6},
           right_arm: {109, -2},
           right_lower_arm: {10, 0, 5},
           right_hand: {49, 0, 1},
           left_arm: {60, 10},
           left_lower_arm: 30
         }}
      ]
    }
  end

  # Straight down from there with the whole body.
  defsides BigSlash, BigSlashLeft do
    %{
      length: 0.55,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 16},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-6, 0, 6},
           head: {4, 0, -6},
           right_arm: {113, -2},
           right_lower_arm: {3, 0, 5},
           right_hand: {53, 0, 1},
           left_arm: {60, 10},
           left_lower_arm: 30
         }},
        {0.12,
         %{
           torso: {20, 0, -8},
           head: {-15, 0, 8},
           right_arm: {117, 0},
           right_lower_arm: {0, 0, -20},
           right_hand: {-22, 0, 22}
         }},
        {0.2,
         %{
           torso: {36, 0, -16},
           head: {-27, 0, 15},
           right_arm: {103, 4},
           right_lower_arm: {0, 0, -18},
           right_hand: {-31, 0, 21},
           left_arm: {-34, 28},
           left_lower_arm: 32
         }},
        {0.45,
         %{
           torso: {36, 0, -16},
           head: {-27, 0, 15},
           right_arm: {101, 4},
           right_lower_arm: {0, 0, -18},
           right_hand: {-32, 0, 21}
         }},
        {0.74,
         %{
           torso: {6, 0, -6},
           head: {-4, 0, 6},
           right_arm: {15, 13},
           right_lower_arm: {92, 0, -3},
           right_hand: {-4, 0, 18},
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

  # The other movements. The legs go on with what they do, and on the rope the other hand holds on to it.

  # Level across the body while the legs run past, from the side of the hand.
  defsides PassingSlash, PassingSlashLeft do
    %{
      length: 0.42,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 30},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {8, 0, 44},
           head: {-4, 0, -42},
           right_arm: {78, 52},
           right_lower_arm: {40, 0, 58},
           left_arm: {30, 10},
           left_lower_arm: 70
         }},
        {0.16,
         %{torso: {12, 0, -4}, head: {-8, 0, 4}, right_arm: {76, 10}, right_lower_arm: {8, 0, 58}}},
        {0.45,
         %{
           torso: {12, 0, -58},
           head: {-8, 0, 54},
           right_arm: {70, -30},
           right_lower_arm: {4, 0, 58},
           left_arm: {-40, 24},
           left_lower_arm: 40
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

  # Both arms go up, and the blade comes down with the whole body behind it.
  defsides LeapingCut, LeapingCutLeft do
    %{
      length: 0.6,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 34},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-14, 0, 12},
           head: {8, 0, -12},
           right_arm: {165, 2},
           right_lower_arm: 50,
           left_arm: {150, 10},
           left_lower_arm: 40
         }},
        {0.18, %{torso: {24, 0, -8}, head: {-16, 0, 8}, right_arm: {104, 2}, right_lower_arm: 4}},
        {0.4,
         %{
           torso: {40, 0, -18},
           head: {-32, 0, 16},
           right_arm: {46, -6},
           right_lower_arm: 2,
           left_arm: {-50, 24},
           left_lower_arm: 20
         }},
        {0.65,
         %{torso: {38, 0, -18}, head: {-30, 0, 16}, right_arm: {46, -6}, right_lower_arm: 4}},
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

  # Steep across the body with the other arm thrown back.
  defsides AirSlash, AirSlashLeft do
    %{
      length: 0.4,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 30},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-8, 0, 30},
           head: {4, 0, -28},
           right_arm: {150, 34},
           right_lower_arm: {50, 0, 25},
           left_arm: {60, 40},
           left_lower_arm: 30
         }},
        {0.18,
         %{torso: {14, 0, -4}, head: {-10, 0, 4}, right_arm: {96, 8}, right_lower_arm: {6, 0, 30}}},
        {0.45,
         %{
           torso: {28, 0, -40},
           head: {-22, 0, 36},
           right_arm: {40, -22},
           right_lower_arm: {4, 0, 35},
           left_arm: {-50, 60},
           left_lower_arm: 20
         }},
        {1.0,
         %{
           torso: 0,
           head: 0,
           right_arm: {44, 16},
           right_lower_arm: {55, 0, 0},
           left_arm: {15, 40},
           left_lower_arm: 20
         }}
      ]
    }
  end

  # The hand goes up with the point down.
  defsides DownwardStabCharge, DownwardStabChargeLeft do
    %{
      length: 0.25,
      blend: 0.08,
      own_view: %{parts: [:right_arm], raise: -40},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: 0,
           head: 0,
           right_arm: {88, 8},
           right_lower_arm: {40, 0, 60},
           left_arm: {20, 20}
         }},
        {1.0,
         %{
           torso: {4, 0, 16},
           head: {-14, 0, -14},
           right_arm: {138, 4},
           right_lower_arm: {62, 0, 180},
           left_arm: {70, 40},
           left_lower_arm: 40
         }}
      ]
    }
  end

  # Straight down with all the weight. The end holds until the ground.
  defsides DownwardStab, DownwardStabLeft do
    %{
      length: 0.35,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 40},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {4, 0, 12},
           head: {-14, 0, -10},
           right_arm: {130, 4},
           right_lower_arm: {60, 0, 180},
           left_arm: {70, 40},
           left_lower_arm: 40
         }},
        {0.35,
         %{
           torso: {30, 0, -14},
           head: {-10, 0, 12},
           right_arm: {44, -4},
           right_lower_arm: {14, 0, 180},
           left_arm: {-30, 60},
           left_lower_arm: 20
         }},
        {1.0,
         %{
           torso: {30, 0, -14},
           head: {-10, 0, 12},
           right_arm: {42, -4},
           right_lower_arm: {14, 0, 180}
         }}
      ]
    }
  end

  # Level and close to the ground, from the side of the hand.
  defsides LowCut, LowCutLeft do
    %{
      length: 0.45,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: -2},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {20, 0, 34},
           head: {-14, 0, -32},
           right_arm: {44, 60},
           right_lower_arm: {30, 0, 66}
         }},
        {0.18,
         %{torso: {24, 0, 0}, head: {-18, 0, 0}, right_arm: {48, 14}, right_lower_arm: {4, 0, 66}}},
        {0.45,
         %{
           torso: {24, 0, -42},
           head: {-18, 0, 40},
           right_arm: {46, -28},
           right_lower_arm: {2, 0, 66}
         }},
        {1.0, %{torso: 0, head: 0, right_arm: {44, 16}, right_lower_arm: {55, 0, 0}}}
      ]
    }
  end

  # The blade waits low behind the body, with the edge up.
  defsides LowGuard, LowGuardLeft do
    %{
      length: 0.25,
      blend: 0.06,
      own_view: %{parts: [:right_arm], raise: 62},
      others: :move,
      frames: [
        {0.0, %{torso: 0, head: 0, right_arm: {44, 16}, right_lower_arm: {40, 0, 60}}},
        {1.0,
         %{
           torso: {18, 0, 36},
           head: {-12, 0, -34},
           right_arm: {-18, 26},
           right_lower_arm: {14, 0, 150},
           left_arm: {60, 4},
           left_lower_arm: 60
         }}
      ]
    }
  end

  # From low behind the hand up across the body to the other shoulder.
  defsides RisingSlash, RisingSlashLeft do
    %{
      length: 0.55,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: -62},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {18, 0, 34},
           head: {-12, 0, -32},
           right_arm: {-10, 30},
           right_lower_arm: {14, 0, 135},
           left_arm: {50, 6},
           left_lower_arm: 60
         }},
        {0.18,
         %{torso: {10, 0, -6}, head: {-8, 0, 6}, right_arm: {70, 6}, right_lower_arm: {4, 0, 135}}},
        {0.42,
         %{
           torso: {-6, 0, -46},
           head: {4, 0, 44},
           right_arm: {128, -26},
           right_lower_arm: {4, 0, 135},
           left_arm: {-30, 26},
           left_lower_arm: 40
         }},
        {0.62,
         %{
           torso: {-6, 0, -46},
           head: {4, 0, 44},
           right_arm: {130, -26},
           right_lower_arm: {6, 0, 135}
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

  # The hand goes from the hip straight ahead, and the forearm drops so that the point does too.
  defsides QuickStab, QuickStabLeft do
    %{
      length: 0.45,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 20},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {10, 0, 30},
           head: {-6, 0, -28},
           right_arm: {-30, 8},
           right_lower_arm: 86,
           left_arm: {60, 4},
           left_lower_arm: 70
         }},
        {0.16,
         %{
           torso: {16, 0, -44},
           head: {-12, 0, 42},
           right_arm: {64, 34},
           right_lower_arm: 0,
           left_arm: {-10, 14},
           left_lower_arm: 80
         }},
        {0.45,
         %{torso: {16, 0, -44}, head: {-12, 0, 42}, right_arm: {63, 34}, right_lower_arm: 2}},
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

  # Straight up in front of the body, which stands up behind it.
  defsides RisingCut, RisingCutLeft do
    %{
      length: 0.6,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: -58},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {34, 0, 24},
           head: {-26, 0, -22},
           right_arm: {-10, 10},
           right_lower_arm: {20, 0, 180},
           left_arm: {50, 6},
           left_lower_arm: 60
         }},
        {0.18,
         %{torso: {8, 0, 0}, head: {-6, 0, 0}, right_arm: {80, 6}, right_lower_arm: {4, 0, 180}}},
        {0.4,
         %{
           torso: {-16, 0, -18},
           head: {8, 0, 16},
           right_arm: {158, 2},
           right_lower_arm: {4, 0, 180},
           left_arm: {-40, 20},
           left_lower_arm: 30
         }},
        {0.62,
         %{
           torso: {-16, 0, -18},
           head: {8, 0, 16},
           right_arm: {160, 2},
           right_lower_arm: {6, 0, 180}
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

  # Wide across whoever the swing passes.
  defsides RopeSlash, RopeSlashLeft do
    %{
      length: 0.4,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 24},
      touching: :nothing,
      frames: [
        {0.0,
         %{
           left_arm: {186, 4},
           left_lower_arm: 14,
           left_leg: {34, 5},
           left_lower_leg: -52,
           right_leg: {8, 5},
           right_lower_leg: -34,
           torso: {0, 0, 26},
           head: {0, 0, -24},
           right_arm: {104, 50},
           right_lower_arm: {50, 0, 65}
         }},
        {0.18,
         %{torso: {4, 0, 0}, head: {-2, 0, 0}, right_arm: {84, 10}, right_lower_arm: {6, 0, 70}}},
        {0.45,
         %{
           torso: {8, 0, -34},
           head: {-6, 0, 32},
           right_arm: {58, -28},
           right_lower_arm: {4, 0, 75}
         }},
        {1.0, %{torso: 0, head: 0, right_arm: {44, 16}, right_lower_arm: {55, 0, 0}}}
      ]
    }
  end

  # The body turns away on the rope with the blade far out.
  defsides SpinningCutCharge, SpinningCutChargeLeft do
    %{
      length: 0.25,
      blend: 0.1,
      own_view: %{parts: [:right_arm], raise: 6},
      touching: :nothing,
      frames: [
        {0.0,
         %{
           left_arm: {186, 4},
           left_lower_arm: 14,
           left_leg: {34, 5},
           left_lower_leg: -52,
           right_leg: {8, 5},
           right_lower_leg: -34,
           torso: 0,
           head: 0,
           right_arm: {60, 20},
           right_lower_arm: 40
         }},
        {1.0,
         %{
           torso: {4, 0, 40},
           head: {0, 0, -38},
           right_arm: {92, -16},
           right_lower_arm: {48, 0, 36}
         }}
      ]
    }
  end

  # The whole body goes once around its rope behind the blade.
  defsides SpinningCut, SpinningCutLeft do
    %{
      length: 0.6,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 10},
      touching: :nothing,
      look: :none,
      frames: [
        {0.0,
         %{root: {0, 0, 0}, torso: {4, 0, 40}, right_arm: {92, -12}, right_lower_arm: {40, 0, 42}}},
        {0.15,
         %{
           left_arm: {186, 4},
           left_lower_arm: 14,
           left_leg: {34, 5},
           left_lower_leg: -52,
           right_leg: {8, 5},
           right_lower_leg: -34,
           root: {0, 0, -50},
           torso: {6, 0, -10},
           right_arm: {84, 24},
           right_lower_arm: {4, 0, 66}
         }},
        {0.7,
         %{
           root: {0, 0, -360},
           torso: {6, 0, -40},
           right_arm: {80, -10},
           right_lower_arm: {4, 0, 66}
         }},
        {1.0, %{root: {0, 0, -360}, torso: 0, right_arm: {44, 16}, right_lower_arm: {55, 0, 0}}}
      ]
    }
  end
end
