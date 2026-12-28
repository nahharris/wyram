defmodule Wyram.Poses.Crawling do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :pose
  import Wyram.Poses.Sides

  # Attacks of a body that lies on the ground, whose hips lean 80 degrees ahead. The chest comes up on the other
  # arm. No arm and no weapon goes below the ground, because the client would lift the body for it.

  # A straight punch low over the ground.
  defsides CrawlingPunch, CrawlingPunchLeft do
    %{
      length: 0.4,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 12},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-22, 14, 14},
           head: {-59, 5, -19},
           right_arm: {74, 10, 6},
           right_lower_arm: {105, 0, 0},
           right_hand: {0, 0, 0},
           left_arm: {85, 25, 16},
           left_lower_arm: 24
         }},
        {0.18,
         %{
           torso: {-32, -20, -14},
           head: {-51, 2, 24},
           right_arm: {130, 20, 11},
           right_lower_arm: {0, 0, 0},
           right_hand: {0, 0, 0},
           left_arm: {83, 1, -22},
           left_lower_arm: 0
         }},
        {0.45,
         %{
           torso: {-32, -20, -14},
           head: {-51, 2, 24},
           right_arm: {129, 19, 10},
           right_lower_arm: {2, 0, 0},
           right_hand: {0, 0, 0},
           left_arm: {83, 1, -22},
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

  # The chest goes down on both arms.
  defsides CrawlingPushCharge, CrawlingPushChargeLeft do
    %{
      length: 0.3,
      blend: 0.08,
      own_view: %{parts: [:right_arm], raise: 6},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-24, 0, 0},
           head: {-56, 0, 0},
           right_arm: {82, 6, -3},
           right_lower_arm: {60, 0, 0},
           right_hand: {0, 0, 0},
           left_arm: {86, 12, 0},
           left_lower_arm: 0
         }},
        {1.0,
         %{
           torso: {-8, 16, 16},
           head: {-72, 10, -20},
           right_arm: {87, 5, 6},
           right_lower_arm: {105, 0, 0},
           right_hand: {0, 0, 0},
           left_arm: {99, 31, 14},
           left_lower_arm: 58
         }}
      ]
    }
  end

  # The other arm pushes the chest up from the ground, and the fist goes ahead and up with it.
  defsides CrawlingPush, CrawlingPushLeft do
    %{
      length: 0.55,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 0},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-8, 16, 16},
           head: {-72, 10, -20},
           right_arm: {87, 5, 6},
           right_lower_arm: {105, 0, 0},
           right_hand: {0, 0, 0},
           left_arm: {99, 31, 14},
           left_lower_arm: 58
         }},
        {0.16,
         %{
           torso: {-55, -24, -14},
           head: {-31, 15, 24},
           right_arm: {129, 22, 14},
           right_lower_arm: {0, 0, 0},
           right_hand: {0, 0, 0},
           left_arm: {64, 12, -28},
           left_lower_arm: 0
         }},
        {0.42,
         %{
           torso: {-55, -24, -14},
           head: {-31, 15, 24},
           right_arm: {125, 21, 14},
           right_lower_arm: {2, 0, 0},
           right_hand: {0, 0, 0},
           left_arm: {64, 12, -28},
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

  # The blade sweeps from its own side across, flat over the ground.
  defsides CrawlingSlash, CrawlingSlashLeft do
    %{
      length: 0.4,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 14},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-22, 14, 14},
           head: {-59, 5, -19},
           right_arm: {88, 57, 41},
           right_lower_arm: {30, 0, 66},
           right_hand: {0, 0, 0},
           left_arm: {85, 25, 16},
           left_lower_arm: 24
         }},
        {0.18,
         %{
           torso: {-24, 0, 0},
           head: {-56, 0, 0},
           right_arm: {123, 14, 0},
           right_lower_arm: {4, 0, 66},
           right_hand: {0, 0, 0},
           left_arm: {86, 12, 0},
           left_lower_arm: 0
         }},
        {0.45,
         %{
           torso: {-32, -20, -14},
           head: {-51, 2, 24},
           right_arm: {103, -36, -21},
           right_lower_arm: {2, 0, 66},
           right_hand: {0, 0, 0},
           left_arm: {83, 1, -22},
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

  # The hand goes back beside the hip.
  defsides CrawlingStabCharge, CrawlingStabChargeLeft do
    %{
      length: 0.3,
      blend: 0.08,
      own_view: %{parts: [:right_arm], raise: 20},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-24, 0, 0},
           head: {-56, 0, 0},
           right_arm: {16, -7, 26},
           right_lower_arm: {86, 0, 0},
           right_hand: {0, 0, 0},
           left_arm: {86, 12, 0},
           left_lower_arm: 0
         }},
        {1.0,
         %{
           torso: {-14, 18, 18},
           head: {-67, 9, -24},
           right_arm: {27, 1, 2},
           right_lower_arm: {86, 0, 0},
           right_hand: {0, 0, 0},
           left_arm: {92, 31, 18},
           left_lower_arm: 48
         }}
      ]
    }
  end

  # The whole body stretches behind the point.
  defsides CrawlingStab, CrawlingStabLeft do
    %{
      length: 0.55,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 20},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-14, 18, 18},
           head: {-67, 9, -24},
           right_arm: {27, 1, 2},
           right_lower_arm: {86, 0, 0},
           right_hand: {0, 0, 0},
           left_arm: {92, 31, 18},
           left_lower_arm: 48
         }},
        {0.16,
         %{
           torso: {-42, -24, -16},
           head: {-43, 8, 28},
           right_arm: {103, 14, 2},
           right_lower_arm: {0, 0, 0},
           right_hand: {0, 0, 0},
           left_arm: {75, 4, -28},
           left_lower_arm: 0
         }},
        {0.45,
         %{
           torso: {-42, -24, -16},
           head: {-43, 8, 28},
           right_arm: {102, 14, 2},
           right_lower_arm: {2, 0, 0},
           right_hand: {0, 0, 0},
           left_arm: {75, 4, -28},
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

  # The spear goes ahead level over the ground.
  defsides CrawlingThrust, CrawlingThrustLeft do
    %{
      length: 0.4,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 14},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-22, 14, 14},
           head: {-59, 5, -19},
           right_arm: {46, 23, 16},
           right_lower_arm: {93, 0, -53},
           right_hand: {0, 0, 0},
           left_arm: {85, 25, 16},
           left_lower_arm: 24
         }},
        {0.2,
         %{
           torso: {-32, -20, -14},
           head: {-51, 2, 24},
           right_arm: {116, 7, 6},
           right_lower_arm: {0, 0, 24},
           right_hand: {0, 0, 0},
           left_arm: {83, 1, -22},
           left_lower_arm: 0
         }},
        {0.4,
         %{
           torso: {-32, -20, -14},
           head: {-51, 2, 24},
           right_arm: {114, 7, 6},
           right_lower_arm: {2, 0, 24},
           right_hand: {0, 0, 0},
           left_arm: {83, 1, -22},
           left_lower_arm: 0
         }},
        {0.72,
         %{
           torso: {-24, 0, 0},
           head: {-56, 0, 0},
           right_arm: {17, 11, 15},
           right_lower_arm: {110, 0, -13},
           right_hand: {-10, 0, 0},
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

  # The hand goes far back, and the chest turns with it.
  defsides CrawlingLungeCharge, CrawlingLungeChargeLeft do
    %{
      length: 0.3,
      blend: 0.08,
      own_view: %{parts: [:right_arm], raise: 8},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-24, 0, 0},
           head: {-56, 0, 0},
           right_arm: {17, 11, 15},
           right_lower_arm: {110, 0, -13},
           right_hand: {-10, 0, 0},
           left_arm: {86, 12, 0},
           left_lower_arm: 0
         }},
        {1.0,
         %{
           torso: {-14, 18, 18},
           head: {-67, 9, -24},
           right_arm: {57, 20, 10},
           right_lower_arm: {93, 0, -53},
           right_hand: {0, 0, 0},
           left_arm: {92, 31, 18},
           left_lower_arm: 48
         }}
      ]
    }
  end

  # The same thrust with the whole body behind it, and further.
  defsides CrawlingLunge, CrawlingLungeLeft do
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
           right_arm: {57, 20, 10},
           right_lower_arm: {93, 0, -53},
           right_hand: {0, 0, 0},
           left_arm: {92, 31, 18},
           left_lower_arm: 48
         }},
        {0.16,
         %{
           torso: {-42, -24, -16},
           head: {-43, 8, 28},
           right_arm: {107, 8, 13},
           right_lower_arm: {0, 0, 24},
           right_hand: {0, 0, 0},
           left_arm: {75, 4, -28},
           left_lower_arm: 0
         }},
        {0.45,
         %{
           torso: {-42, -24, -16},
           head: {-43, 8, 28},
           right_arm: {105, 8, 12},
           right_lower_arm: {2, 0, 24},
           right_hand: {0, 0, 0},
           left_arm: {75, 4, -28},
           left_lower_arm: 0
         }},
        {0.75,
         %{
           torso: {-24, 0, 0},
           head: {-56, 0, 0},
           right_arm: {17, 11, 15},
           right_lower_arm: {110, 0, -13},
           right_hand: {-10, 0, 0},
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

  # The head of the hammer goes ahead like a fist.
  defsides CrawlingHammerJab, CrawlingHammerJabLeft do
    %{
      length: 0.6,
      blend: 0.05,
      own_view: %{parts: [:right_arm, :left_arm], raise: 14},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-22, 14, 14},
           head: {-59, 5, -19},
           right_arm: {111, -30, -46},
           right_lower_arm: {26, 0, 0},
           right_hand: {-24, 25, 39}
         }},
        {0.14,
         %{
           torso: {-32, -20, -14},
           head: {-51, 2, 24},
           right_arm: {103, -31, -20},
           right_lower_arm: {5, 0, 0},
           right_hand: {-27, 45, 45}
         }},
        {0.34,
         %{
           torso: {-32, -20, -14},
           head: {-51, 2, 24},
           right_arm: {103, -31, -20},
           right_lower_arm: {5, 0, 0},
           right_hand: {-27, 45, 45}
         }},
        {0.66,
         %{
           torso: {-24, 0, 0},
           head: {-56, 0, 0},
           right_arm: {98, -17, -45},
           right_lower_arm: {34, 0, 0},
           right_hand: {-24, 43, 42}
         }},
        {1.0,
         %{
           torso: {-24, 0, 0},
           head: {-56, 0, 0},
           right_arm: {104, -10, -50},
           right_lower_arm: {58, 0, 0},
           right_hand: {-82, 75, 76}
         }}
      ]
    }
  end

  # Both hands draw the hammer in under the chin.
  defsides CrawlingRamCharge, CrawlingRamChargeLeft do
    %{
      length: 0.3,
      blend: 0.1,
      own_view: %{parts: [:right_arm, :left_arm], raise: 2},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-24, 0, 0},
           head: {-56, 0, 0},
           right_arm: {98, 1, -37},
           right_lower_arm: {79, 0, 0},
           right_hand: {55, 25, -8}
         }},
        {1.0,
         %{
           torso: {-14, 18, 18},
           head: {-67, 9, -24},
           right_arm: {104, -22, -49},
           right_lower_arm: {78, 0, 0},
           right_hand: {56, 24, -9}
         }}
      ]
    }
  end

  # Both arms drive it ahead, and the chest comes up behind it.
  defsides CrawlingRam, CrawlingRamLeft do
    %{
      length: 0.7,
      blend: 0.05,
      own_view: %{parts: [:right_arm, :left_arm], raise: 8},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-14, 18, 18},
           head: {-67, 9, -24},
           right_arm: {104, -22, -49},
           right_lower_arm: {78, 0, 0},
           right_hand: {56, 24, -9}
         }},
        {0.035,
         %{
           torso: {-24, 4, 4},
           head: {-56, 1, -6},
           right_arm: {90, -12, -44},
           right_lower_arm: {66, 0, 0},
           right_hand: {38, 31, -10}
         }},
        {0.07,
         %{
           torso: {-32, -6, -4},
           head: {-48, 1, 7},
           right_arm: {83, -15, -36},
           right_lower_arm: {52, 0, 0},
           right_hand: {20, 40, -3}
         }},
        {0.105,
         %{
           torso: {-38, -16, -10},
           head: {-44, 5, 18},
           right_arm: {86, -25, -25},
           right_lower_arm: {23, 0, 0},
           right_hand: {-6, 47, 22}
         }},
        {0.14,
         %{
           torso: {-42, -24, -16},
           head: {-43, 8, 28},
           right_arm: {95, -29, -10},
           right_lower_arm: {5, 0, 0},
           right_hand: {-21, 44, 41}
         }},
        {0.44,
         %{
           torso: {-42, -24, -16},
           head: {-43, 8, 28},
           right_arm: {95, -29, -10},
           right_lower_arm: {5, 0, 0},
           right_hand: {-21, 44, 41}
         }},
        {0.74,
         %{
           torso: {-24, 0, 0},
           head: {-56, 0, 0},
           right_arm: {99, -25, -47},
           right_lower_arm: {29, 0, 0},
           right_hand: {-11, 58, 31}
         }},
        {1.0,
         %{
           torso: {-24, 0, 0},
           head: {-56, 0, 0},
           right_arm: {104, -10, -50},
           right_lower_arm: {58, 0, 0},
           right_hand: {-82, 75, 76}
         }}
      ]
    }
  end

  # A short stab ahead.
  defsides CrawlingKnifeStab, CrawlingKnifeStabLeft do
    %{
      length: 0.34,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 16},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-22, 14, 14},
           head: {-59, 5, -19},
           right_arm: {86, -5, 9},
           right_lower_arm: {48, 0, -60},
           right_hand: {0, 0, 0},
           left_arm: {85, 25, 16},
           left_lower_arm: 24
         }},
        {0.2,
         %{
           torso: {-32, -20, -14},
           head: {-51, 2, 24},
           right_arm: {138, -6, 11},
           right_lower_arm: {0, 0, 72},
           right_hand: {0, 0, 0},
           left_arm: {83, 1, -22},
           left_lower_arm: 0
         }},
        {0.45,
         %{
           torso: {-32, -20, -14},
           head: {-51, 2, 24},
           right_arm: {138, -6, 11},
           right_lower_arm: {0, 0, 72},
           right_hand: {0, 0, 0},
           left_arm: {83, 1, -22},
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

  # The chest comes up on the other arm, and the knife goes back beside the head.
  defsides CrawlingThrowDraw, CrawlingThrowDrawLeft do
    %{
      length: 0.3,
      blend: 0.08,
      own_view: %{parts: [:right_arm], raise: 0},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-24, 0, 0},
           head: {-56, 0, 0},
           right_arm: {139, 38, 2},
           right_lower_arm: {100, 0, 0},
           right_hand: {0, 0, 0},
           left_arm: {86, 12, 0},
           left_lower_arm: 0
         }},
        {1.0,
         %{
           torso: {-45, 18, 14},
           head: {-38, -6, -22},
           right_arm: {168, 49, -13},
           right_lower_arm: {112, 0, 14},
           right_hand: {0, 0, 0},
           left_arm: {62, 16, 23},
           left_lower_arm: 0
         }}
      ]
    }
  end

  # The arm comes forward beside the head and ends low ahead.
  defsides CrawlingThrow, CrawlingThrowLeft do
    %{
      length: 0.5,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 22},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-45, 18, 14},
           head: {-38, -6, -22},
           right_arm: {168, 49, -13},
           right_lower_arm: {112, 0, 14},
           right_hand: {0, 0, 0},
           left_arm: {62, 16, 23},
           left_lower_arm: 0
         }},
        {0.12,
         %{
           torso: {-38, -12, -8},
           head: {-43, 3, 14},
           right_arm: {126, -2, 8},
           right_lower_arm: {4, 0, 0},
           right_hand: {0, 0, 0},
           left_arm: {75, 8, -14},
           left_lower_arm: 0
         }},
        {0.3,
         %{
           torso: {-24, -22, -14},
           head: {-59, 0, 26},
           right_arm: {113, 5, 19},
           right_lower_arm: {4, 0, 0},
           right_hand: {0, 0, 0},
           left_arm: {91, -1, -22},
           left_lower_arm: 6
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

  # The bow lies flat over the ground, and the chest turns away from the string.
  defsides CrawlingBowDraw, CrawlingBowDrawLeft do
    %{
      length: 0.3,
      blend: 0.1,
      own_view: %{parts: [:right_arm], raise: 9},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-28, -8, -6},
           head: {-52, 0, 10},
           right_arm: {102, 17, -115},
           right_lower_arm: {5, 0, 0},
           right_hand: {62, 60, -15}
         }},
        {0.35,
         %{
           torso: {-32, -20, -12},
           head: {-51, 4, 23},
           right_arm: {97, 23, -113},
           right_lower_arm: {5, 0, 0},
           right_hand: {50, 72, 0}
         }},
        {1.0,
         %{
           torso: {-34, -30, -20},
           head: {-53, 5, 35},
           right_arm: {101, 39, -109},
           right_lower_arm: {5, 0, 0},
           right_hand: {41, 73, 19}
         }}
      ]
    }
  end

  # The string hand opens, and the bow stays where it was.
  defsides CrawlingBowShot, CrawlingBowShotLeft do
    %{
      length: 0.5,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 9},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-34, -30, -20},
           head: {-53, 5, 35},
           right_arm: {101, 39, -109},
           right_lower_arm: {5, 0, 0},
           right_hand: {41, 73, 19}
         }},
        {0.2,
         %{
           torso: {-34, -30, -20},
           head: {-53, 5, 35},
           right_arm: {101, 40, -110},
           right_lower_arm: {5, 0, 0},
           right_hand: {-6, 61, 60}
         }},
        {0.45,
         %{
           torso: {-34, -30, -20},
           head: {-53, 5, 35},
           right_arm: {101, 41, -110},
           right_lower_arm: {5, 0, 0},
           right_hand: {-14, 55, 66}
         }},
        {1.0,
         %{
           torso: {-24, 0, 0},
           head: {-56, 0, 0},
           right_arm: {164, 45, -99},
           right_lower_arm: {55, 0, 0},
           right_hand: {0, 0, 0}
         }}
      ]
    }
  end

  # The crossbow points ahead and a bit up, and the other hand draws the string.
  defsides CrawlingCrossbowLoad, CrawlingCrossbowLoadLeft do
    %{
      length: 0.3,
      blend: 0.12,
      own_view: %{parts: [:right_arm, :left_arm], raise: -4},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-24, 0, 0},
           head: {-56, 0, 0},
           right_arm: {110, -38, -34},
           right_lower_arm: {20, 0, 0},
           right_hand: {50, 29, -21}
         }},
        {0.45,
         %{
           torso: {-30, 4, 4},
           head: {-50, 0, -6},
           right_arm: {107, -40, -47},
           right_lower_arm: {20, 0, 0},
           right_hand: {53, 37, -16}
         }},
        {1.0,
         %{
           torso: {-38, 8, 4},
           head: {-43, -3, -8},
           right_arm: {103, -36, -60},
           right_lower_arm: {20, 0, 0},
           right_hand: {56, 45, -10}
         }}
      ]
    }
  end

  # Level ahead of the face.
  defsides CrawlingCrossbowAim, CrawlingCrossbowAimLeft do
    %{
      length: 0.3,
      blend: 0.15,
      own_view: %{parts: [:right_arm, :left_arm], raise: 0},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-34, 12, 8},
           head: {-47, -2, -14},
           right_arm: {126, -32, -32},
           right_lower_arm: {20, 0, 0},
           right_hand: {39, 32, -2}
         }}
      ]
    }
  end

  # The kick pushes the chest back.
  defsides CrawlingCrossbowShot, CrawlingCrossbowShotLeft do
    %{
      length: 0.5,
      blend: 0.05,
      own_view: %{parts: [:right_arm, :left_arm], raise: 0},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-34, 12, 8},
           head: {-47, -2, -14},
           right_arm: {126, -32, -32},
           right_lower_arm: {20, 0, 0},
           right_hand: {39, 32, -2}
         }},
        {0.16,
         %{
           torso: {-44, 12, 8},
           head: {-37, -5, -14},
           right_arm: {112, -28, -36},
           right_lower_arm: {29, 0, 0},
           right_hand: {45, 30, -8}
         }},
        {0.5,
         %{
           torso: {-34, 12, 8},
           head: {-47, -2, -14},
           right_arm: {126, -32, -32},
           right_lower_arm: {20, 0, 0},
           right_hand: {39, 32, -2}
         }},
        {1.0,
         %{
           torso: {-34, 12, 8},
           head: {-47, -2, -14},
           right_arm: {126, -32, -32},
           right_lower_arm: {20, 0, 0},
           right_hand: {39, 32, -2}
         }}
      ]
    }
  end

  # The end of the crossbow goes ahead.
  defsides CrawlingCrossbowJab, CrawlingCrossbowJabLeft do
    %{
      length: 0.45,
      blend: 0.05,
      own_view: %{parts: [:right_arm, :left_arm], raise: 2},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-22, 14, 14},
           head: {-59, 5, -19},
           right_arm: {48, -4, -124},
           right_lower_arm: {93, 0, 0},
           right_hand: {87, 26, -100}
         }},
        {0.2,
         %{
           torso: {-32, -20, -14},
           head: {-51, 2, 24},
           right_arm: {115, 2, -15},
           right_lower_arm: {20, 0, 0},
           right_hand: {66, 28, -17}
         }},
        {0.45,
         %{
           torso: {-32, -20, -14},
           head: {-51, 2, 24},
           right_arm: {114, 1, -14},
           right_lower_arm: {20, 0, 0},
           right_hand: {66, 29, -18}
         }},
        {1.0,
         %{
           torso: {-24, 0, 0},
           head: {-56, 0, 0},
           right_arm: {138, -18, -27},
           right_lower_arm: {20, 0, 0},
           right_hand: {39, 32, -2}
         }}
      ]
    }
  end
end
