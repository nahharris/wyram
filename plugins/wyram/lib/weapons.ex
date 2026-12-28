defmodule Wyram.Weapons do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :weapon
  alias Wyram.{Projectiles, Styles, Units}

  # The hand is at the origin and closes around the grip. The blade points up and its edge ahead.
  defweapon ShortSword do
    %{
      style: Styles.Blade,
      boxes: [
        # Pommel, grip and guard.
        %{
          center: [0.0, Units.pixels(-1.2), 0.0],
          size: [Units.pixels(0.6), Units.pixels(0.5), Units.pixels(0.7)],
          color: [168, 128, 62]
        },
        %{
          center: [0.0, Units.pixels(-0.1), 0.0],
          size: [Units.pixels(0.4), Units.pixels(1.8), Units.pixels(0.5)],
          color: [84, 54, 36]
        },
        %{
          center: [0.0, Units.pixels(1.0), 0.0],
          size: [Units.pixels(0.6), Units.pixels(0.45), Units.pixels(2.2)],
          color: [168, 128, 62]
        },
        # The blade, with a fuller along the middle and a narrower point.
        %{
          center: [0.0, Units.pixels(3.6), 0.0],
          size: [Units.pixels(0.3), Units.pixels(4.8), Units.pixels(1.1)],
          color: [186, 194, 202]
        },
        %{
          center: [0.0, Units.pixels(3.4), 0.0],
          size: [Units.pixels(0.36), Units.pixels(4.2), Units.pixels(0.3)],
          color: [138, 148, 160]
        },
        %{
          center: [0.0, Units.pixels(6.3), 0.0],
          size: [Units.pixels(0.24), Units.pixels(0.7), Units.pixels(0.6)],
          color: [204, 210, 216]
        }
      ]
    }
  end

  # Two thirds of the shaft are ahead of the hand.
  defweapon Spear do
    %{
      style: Styles.Polearm,
      boxes: [
        # The butt, the shaft and the wrapped grip.
        %{
          center: [0.0, Units.pixels(-3.9), 0.0],
          size: [Units.pixels(0.5), Units.pixels(0.6), Units.pixels(0.5)],
          color: [138, 148, 160]
        },
        %{
          center: [0.0, Units.pixels(1.8), 0.0],
          size: [Units.pixels(0.36), Units.pixels(11.2), Units.pixels(0.36)],
          color: [122, 86, 54]
        },
        %{
          center: [0.0, Units.pixels(0.0), 0.0],
          size: [Units.pixels(0.44), Units.pixels(1.8), Units.pixels(0.44)],
          color: [84, 54, 36]
        },
        # The socket with its lugs, and the leaf of the blade.
        %{
          center: [0.0, Units.pixels(7.3), 0.0],
          size: [Units.pixels(0.5), Units.pixels(0.9), Units.pixels(0.5)],
          color: [138, 148, 160]
        },
        %{
          center: [0.0, Units.pixels(7.6), 0.0],
          size: [Units.pixels(0.3), Units.pixels(0.35), Units.pixels(1.6)],
          color: [138, 148, 160]
        },
        %{
          center: [0.0, Units.pixels(8.6), 0.0],
          size: [Units.pixels(0.26), Units.pixels(1.7), Units.pixels(1.0)],
          color: [186, 194, 202]
        },
        %{
          center: [0.0, Units.pixels(9.7), 0.0],
          size: [Units.pixels(0.22), Units.pixels(0.7), Units.pixels(0.6)],
          color: [204, 210, 216]
        },
        %{
          center: [0.0, Units.pixels(10.2), 0.0],
          size: [Units.pixels(0.18), Units.pixels(0.4), Units.pixels(0.28)],
          color: [204, 210, 216]
        }
      ]
    }
  end

  # The heaviest one, for both hands. The other hand is on the haft below the main one.
  defweapon BattleHammer do
    %{
      style: Styles.HeavyWeapon,
      second_grip: [0.0, Units.pixels(-1.3), 0.0],
      boxes: [
        # The butt, the haft and the wrapped part for both hands.
        %{
          center: [0.0, Units.pixels(-2.5), 0.0],
          size: [Units.pixels(0.6), Units.pixels(0.5), Units.pixels(0.6)],
          color: [96, 102, 112]
        },
        %{
          center: [0.0, Units.pixels(1.5), 0.0],
          size: [Units.pixels(0.44), Units.pixels(7.8), Units.pixels(0.44)],
          color: [106, 74, 48]
        },
        %{
          center: [0.0, Units.pixels(-0.6), 0.0],
          size: [Units.pixels(0.54), Units.pixels(2.8), Units.pixels(0.54)],
          color: [70, 46, 32]
        },
        # The head with a collar, a band and a face on each end.
        %{
          center: [0.0, Units.pixels(4.7), 0.0],
          size: [Units.pixels(0.7), Units.pixels(0.5), Units.pixels(0.8)],
          color: [96, 102, 112]
        },
        %{
          center: [0.0, Units.pixels(5.9), 0.0],
          size: [Units.pixels(1.9), Units.pixels(1.9), Units.pixels(2.6)],
          color: [122, 130, 142]
        },
        %{
          center: [0.0, Units.pixels(5.9), 0.0],
          size: [Units.pixels(2.0), Units.pixels(2.0), Units.pixels(0.5)],
          color: [84, 90, 100]
        },
        %{
          center: [0.0, Units.pixels(5.9), Units.pixels(-1.6)],
          size: [Units.pixels(2.3), Units.pixels(2.3), Units.pixels(0.7)],
          color: [158, 166, 176]
        },
        %{
          center: [0.0, Units.pixels(5.9), Units.pixels(1.6)],
          size: [Units.pixels(2.3), Units.pixels(2.3), Units.pixels(0.7)],
          color: [158, 166, 176]
        },
        %{
          center: [0.0, Units.pixels(7.0), 0.0],
          size: [Units.pixels(0.5), Units.pixels(0.4), Units.pixels(0.9)],
          color: [96, 102, 112]
        }
      ]
    }
  end

  # The smallest one. It flies itself, as `Wyram.Projectiles.ThrowingKnife`.
  defweapon ThrowingKnife do
    %{
      style: Styles.Knife,
      projectile: Projectiles.ThrowingKnife,
      boxes: [
        %{
          center: [0.0, Units.pixels(0.0), 0.0],
          size: [Units.pixels(0.36), Units.pixels(1.7), Units.pixels(0.5)],
          color: [84, 54, 36]
        },
        %{
          center: [0.0, Units.pixels(-1.0), 0.0],
          size: [Units.pixels(0.4), Units.pixels(0.3), Units.pixels(0.6)],
          color: [138, 148, 160]
        },
        %{
          center: [0.0, Units.pixels(1.8), 0.0],
          size: [Units.pixels(0.28), Units.pixels(1.9), Units.pixels(1.0)],
          color: [186, 194, 202]
        },
        %{
          center: [0.0, Units.pixels(3.15), 0.0],
          size: [Units.pixels(0.24), Units.pixels(0.8), Units.pixels(0.7)],
          color: [196, 204, 211]
        },
        %{
          center: [0.0, Units.pixels(3.75), 0.0],
          size: [Units.pixels(0.2), Units.pixels(0.4), Units.pixels(0.36)],
          color: [204, 210, 216]
        }
      ]
    }
  end

  # The hand is at the grip. The other one draws the string back to the cheek.
  defweapon Bow do
    %{
      style: Styles.Archery,
      projectile: Projectiles.Arrow,
      string: %{
        ends: [
          [0.0, Units.pixels(4.6), Units.pixels(1.15)],
          [0.0, Units.pixels(-4.4), Units.pixels(1.15)]
        ],
        rest: [0.0, Units.pixels(0.7), Units.pixels(1.15)],
        drawn: [0.0, Units.pixels(0.7), Units.pixels(5.6)],
        color: [226, 218, 200]
      },
      boxes: [
        %{
          center: [0.0, Units.pixels(0.1), 0.0],
          size: [Units.pixels(0.5), Units.pixels(1.7), Units.pixels(0.6)],
          color: [84, 54, 36]
        },
        %{
          center: [0.0, Units.pixels(1.6), Units.pixels(0.05)],
          size: [Units.pixels(0.55), Units.pixels(1.5), Units.pixels(0.5)],
          color: [112, 74, 44]
        },
        %{
          center: [0.0, Units.pixels(2.8), Units.pixels(0.3)],
          size: [Units.pixels(0.5), Units.pixels(1.2), Units.pixels(0.45)],
          color: [112, 74, 44]
        },
        %{
          center: [0.0, Units.pixels(3.75), Units.pixels(0.7)],
          size: [Units.pixels(0.44), Units.pixels(1.0), Units.pixels(0.42)],
          color: [112, 74, 44]
        },
        %{
          center: [0.0, Units.pixels(4.45), Units.pixels(1.0)],
          size: [Units.pixels(0.36), Units.pixels(0.7), Units.pixels(0.36)],
          color: [196, 180, 146]
        },
        %{
          center: [0.0, Units.pixels(-1.4), Units.pixels(0.05)],
          size: [Units.pixels(0.55), Units.pixels(1.5), Units.pixels(0.5)],
          color: [112, 74, 44]
        },
        %{
          center: [0.0, Units.pixels(-2.6), Units.pixels(0.3)],
          size: [Units.pixels(0.5), Units.pixels(1.2), Units.pixels(0.45)],
          color: [112, 74, 44]
        },
        %{
          center: [0.0, Units.pixels(-3.55), Units.pixels(0.7)],
          size: [Units.pixels(0.44), Units.pixels(1.0), Units.pixels(0.42)],
          color: [112, 74, 44]
        },
        %{
          center: [0.0, Units.pixels(-4.25), Units.pixels(1.0)],
          size: [Units.pixels(0.36), Units.pixels(0.7), Units.pixels(0.36)],
          color: [196, 180, 146]
        }
      ]
    }
  end

  # Lies level in the hand, with its front ahead. The other hand holds the front of the stock and pulls the
  # string back to the nut.
  defweapon Crossbow do
    %{
      style: Styles.Crossbow,
      projectile: Projectiles.Bolt,
      second_grip: [0.0, Units.pixels(0.4), Units.pixels(-1.7)],
      carried: %{arm: [[39, -41, -53], [20, 0, 0], [54, 31, -9]], raise: 12},
      string: %{
        ends: [
          [Units.pixels(3.5), Units.pixels(1.5), Units.pixels(-2.65)],
          [Units.pixels(-3.5), Units.pixels(1.5), Units.pixels(-2.65)]
        ],
        rest: [0.0, Units.pixels(1.5), Units.pixels(-2.5)],
        drawn: [0.0, Units.pixels(1.5), Units.pixels(-0.5)],
        color: [226, 218, 200]
      },
      boxes: [
        %{
          center: [0.0, Units.pixels(-0.1), Units.pixels(0.1)],
          size: [Units.pixels(0.5), Units.pixels(1.6), Units.pixels(0.6)],
          color: [70, 46, 32]
        },
        %{
          center: [0.0, Units.pixels(0.95), Units.pixels(-0.9)],
          size: [Units.pixels(0.8), Units.pixels(0.7), Units.pixels(5.4)],
          color: [116, 80, 50]
        },
        %{
          center: [0.0, Units.pixels(0.8), Units.pixels(2.2)],
          size: [Units.pixels(0.7), Units.pixels(1.0), Units.pixels(1.0)],
          color: [70, 46, 32]
        },
        %{
          center: [0.0, Units.pixels(1.32), Units.pixels(-1.6)],
          size: [Units.pixels(0.34), Units.pixels(0.08), Units.pixels(4.0)],
          color: [168, 128, 62]
        },
        %{
          center: [0.0, Units.pixels(1.0), Units.pixels(-3.5)],
          size: [Units.pixels(1.3), Units.pixels(0.7), Units.pixels(0.6)],
          color: [122, 130, 142]
        },
        %{
          center: [Units.pixels(1.4), Units.pixels(1.1), Units.pixels(-3.45)],
          size: [Units.pixels(1.8), Units.pixels(0.5), Units.pixels(0.36)],
          color: [122, 130, 142]
        },
        %{
          center: [Units.pixels(-1.4), Units.pixels(1.1), Units.pixels(-3.45)],
          size: [Units.pixels(1.8), Units.pixels(0.5), Units.pixels(0.36)],
          color: [122, 130, 142]
        },
        %{
          center: [Units.pixels(2.8), Units.pixels(1.1), Units.pixels(-3.1)],
          size: [Units.pixels(1.3), Units.pixels(0.42), Units.pixels(0.36)],
          color: [122, 130, 142]
        },
        %{
          center: [Units.pixels(-2.8), Units.pixels(1.1), Units.pixels(-3.1)],
          size: [Units.pixels(1.3), Units.pixels(0.42), Units.pixels(0.36)],
          color: [122, 130, 142]
        },
        %{
          center: [Units.pixels(3.5), Units.pixels(1.2), Units.pixels(-2.75)],
          size: [Units.pixels(0.34), Units.pixels(0.6), Units.pixels(0.5)],
          color: [186, 194, 202]
        },
        %{
          center: [Units.pixels(-3.5), Units.pixels(1.2), Units.pixels(-2.75)],
          size: [Units.pixels(0.34), Units.pixels(0.6), Units.pixels(0.5)],
          color: [186, 194, 202]
        },
        %{
          center: [0.0, Units.pixels(0.95), Units.pixels(-4.5)],
          size: [Units.pixels(1.2), Units.pixels(0.2), Units.pixels(0.24)],
          color: [186, 194, 202]
        },
        %{
          center: [Units.pixels(0.5), Units.pixels(0.95), Units.pixels(-4.1)],
          size: [Units.pixels(0.2), Units.pixels(0.2), Units.pixels(0.7)],
          color: [186, 194, 202]
        },
        %{
          center: [Units.pixels(-0.5), Units.pixels(0.95), Units.pixels(-4.1)],
          size: [Units.pixels(0.2), Units.pixels(0.2), Units.pixels(0.7)],
          color: [186, 194, 202]
        },
        %{
          center: [0.0, Units.pixels(1.45), Units.pixels(-0.25)],
          size: [Units.pixels(0.5), Units.pixels(0.3), Units.pixels(0.4)],
          color: [168, 128, 62]
        },
        %{
          center: [0.0, Units.pixels(0.4), Units.pixels(-0.7)],
          size: [Units.pixels(0.18), Units.pixels(0.6), Units.pixels(0.2)],
          color: [186, 194, 202]
        }
      ]
    }
  end

  # A long thin blade with a point, and a cup around the hand.
  defweapon Rapier do
    %{
      style: Styles.Fencing,
      boxes: [
        %{
          center: [0.0, Units.pixels(-1.35), 0.0],
          size: [Units.pixels(0.55), Units.pixels(0.6), Units.pixels(0.55)],
          color: [176, 140, 74]
        },
        %{
          center: [0.0, Units.pixels(-0.15), 0.0],
          size: [Units.pixels(0.36), Units.pixels(1.9), Units.pixels(0.42)],
          color: [62, 44, 38]
        },
        %{
          center: [0.0, Units.pixels(1.0), 0.0],
          size: [Units.pixels(1.7), Units.pixels(0.22), Units.pixels(1.7)],
          color: [132, 140, 150]
        },
        %{
          center: [0.0, Units.pixels(0.78), 0.0],
          size: [Units.pixels(1.2), Units.pixels(0.24), Units.pixels(1.2)],
          color: [176, 140, 74]
        },
        %{
          center: [0.0, Units.pixels(0.95), 0.0],
          size: [Units.pixels(0.26), Units.pixels(0.26), Units.pixels(2.7)],
          color: [176, 140, 74]
        },
        %{
          center: [0.0, Units.pixels(0.1), Units.pixels(0.85)],
          size: [Units.pixels(0.2), Units.pixels(1.7), Units.pixels(0.2)],
          color: [176, 140, 74]
        },
        %{
          center: [0.0, Units.pixels(-0.85), Units.pixels(0.5)],
          size: [Units.pixels(0.2), Units.pixels(0.2), Units.pixels(0.8)],
          color: [176, 140, 74]
        },
        %{
          center: [0.0, Units.pixels(1.6), 0.0],
          size: [Units.pixels(0.3), Units.pixels(1.2), Units.pixels(0.42)],
          color: [132, 140, 150]
        },
        %{
          center: [0.0, Units.pixels(4.9), 0.0],
          size: [Units.pixels(0.2), Units.pixels(6.0), Units.pixels(0.3)],
          color: [196, 204, 212]
        },
        %{
          center: [0.0, Units.pixels(8.3), 0.0],
          size: [Units.pixels(0.14), Units.pixels(1.0), Units.pixels(0.18)],
          color: [222, 228, 234]
        }
      ]
    }
  end

  # As long as its bearer is tall, with a grip for both hands.
  defweapon Greatsword do
    %{
      style: Styles.Greatsword,
      second_grip: [0.0, Units.pixels(-1.3), 0.0],
      carried: %{arm: [[61, -22, -47], [27, 0, 0], [17, 40, 59]], raise: 6},
      boxes: [
        %{
          center: [0.0, Units.pixels(-2.45), 0.0],
          size: [Units.pixels(0.7), Units.pixels(0.6), Units.pixels(0.7)],
          color: [150, 118, 66]
        },
        %{
          center: [0.0, Units.pixels(-0.6), 0.0],
          size: [Units.pixels(0.44), Units.pixels(3.1), Units.pixels(0.52)],
          color: [58, 40, 34]
        },
        %{
          center: [0.0, Units.pixels(1.2), 0.0],
          size: [Units.pixels(0.5), Units.pixels(0.4), Units.pixels(2.8)],
          color: [120, 128, 140]
        },
        %{
          center: [0.0, Units.pixels(1.2), Units.pixels(1.35)],
          size: [Units.pixels(0.54), Units.pixels(0.46), Units.pixels(0.24)],
          color: [150, 118, 66]
        },
        %{
          center: [0.0, Units.pixels(1.2), Units.pixels(-1.35)],
          size: [Units.pixels(0.54), Units.pixels(0.46), Units.pixels(0.24)],
          color: [150, 118, 66]
        },
        %{
          center: [0.0, Units.pixels(2.2), 0.0],
          size: [Units.pixels(0.5), Units.pixels(1.6), Units.pixels(1.0)],
          color: [120, 128, 140]
        },
        %{
          center: [0.0, Units.pixels(6.6), 0.0],
          size: [Units.pixels(0.34), Units.pixels(7.6), Units.pixels(1.6)],
          color: [182, 190, 200]
        },
        %{
          center: [0.0, Units.pixels(6.0), 0.0],
          size: [Units.pixels(0.42), Units.pixels(6.4), Units.pixels(0.44)],
          color: [120, 128, 140]
        },
        %{
          center: [0.0, Units.pixels(10.7), 0.0],
          size: [Units.pixels(0.28), Units.pixels(0.7), Units.pixels(1.1)],
          color: [204, 210, 216]
        },
        %{
          center: [0.0, Units.pixels(11.3), 0.0],
          size: [Units.pixels(0.24), Units.pixels(0.6), Units.pixels(0.55)],
          color: [214, 220, 226]
        }
      ]
    }
  end

  # A short haft with one blade, whose lower corner reaches down like a beard.
  defweapon Axe do
    %{
      style: Styles.Axe,
      boxes: [
        %{
          center: [0.0, Units.pixels(-1.7), 0.0],
          size: [Units.pixels(0.56), Units.pixels(0.5), Units.pixels(0.7)],
          color: [70, 46, 32]
        },
        %{
          center: [0.0, Units.pixels(2.2), 0.0],
          size: [Units.pixels(0.4), Units.pixels(7.6), Units.pixels(0.5)],
          color: [112, 78, 48]
        },
        %{
          center: [0.0, Units.pixels(-0.1), 0.0],
          size: [Units.pixels(0.5), Units.pixels(1.9), Units.pixels(0.6)],
          color: [70, 46, 32]
        },
        %{
          center: [0.0, Units.pixels(5.2), 0.0],
          size: [Units.pixels(0.66), Units.pixels(1.5), Units.pixels(0.9)],
          color: [112, 120, 132]
        },
        %{
          center: [0.0, Units.pixels(5.2), Units.pixels(0.65)],
          size: [Units.pixels(0.6), Units.pixels(0.9), Units.pixels(0.5)],
          color: [112, 120, 132]
        },
        %{
          center: [0.0, Units.pixels(6.15), 0.0],
          size: [Units.pixels(0.46), Units.pixels(0.4), Units.pixels(0.56)],
          color: [112, 120, 132]
        },
        %{
          center: [0.0, Units.pixels(5.2), Units.pixels(-0.85)],
          size: [Units.pixels(0.42), Units.pixels(1.5), Units.pixels(1.0)],
          color: [178, 186, 196]
        },
        %{
          center: [0.0, Units.pixels(5.05), Units.pixels(-1.6)],
          size: [Units.pixels(0.34), Units.pixels(2.3), Units.pixels(0.8)],
          color: [178, 186, 196]
        },
        %{
          center: [0.0, Units.pixels(4.9), Units.pixels(-2.15)],
          size: [Units.pixels(0.24), Units.pixels(3.0), Units.pixels(0.5)],
          color: [214, 220, 226]
        }
      ]
    }
  end

  # A long haft with a blade on both sides, for both hands.
  defweapon TwinAxe do
    %{
      style: Styles.TwinAxe,
      second_grip: [0.0, Units.pixels(-1.3), 0.0],
      carried: %{arm: [[67, -26, -45], [9, 0, 0], [19, 46, 67]], raise: 6},
      boxes: [
        %{
          center: [0.0, Units.pixels(-2.5), 0.0],
          size: [Units.pixels(0.62), Units.pixels(0.5), Units.pixels(0.62)],
          color: [112, 120, 132]
        },
        %{
          center: [0.0, Units.pixels(1.6), 0.0],
          size: [Units.pixels(0.44), Units.pixels(8.0), Units.pixels(0.44)],
          color: [104, 72, 46]
        },
        %{
          center: [0.0, Units.pixels(-0.6), 0.0],
          size: [Units.pixels(0.54), Units.pixels(2.8), Units.pixels(0.54)],
          color: [66, 42, 30]
        },
        %{
          center: [0.0, Units.pixels(5.4), 0.0],
          size: [Units.pixels(0.72), Units.pixels(2.0), Units.pixels(0.96)],
          color: [112, 120, 132]
        },
        %{
          center: [0.0, Units.pixels(6.7), 0.0],
          size: [Units.pixels(0.4), Units.pixels(0.8), Units.pixels(0.4)],
          color: [150, 118, 66]
        },
        %{
          center: [0.0, Units.pixels(5.4), Units.pixels(0.95)],
          size: [Units.pixels(0.46), Units.pixels(1.5), Units.pixels(1.0)],
          color: [178, 186, 196]
        },
        %{
          center: [0.0, Units.pixels(5.4), Units.pixels(1.8)],
          size: [Units.pixels(0.36), Units.pixels(2.6), Units.pixels(0.8)],
          color: [178, 186, 196]
        },
        %{
          center: [0.0, Units.pixels(5.4), Units.pixels(2.4)],
          size: [Units.pixels(0.24), Units.pixels(3.6), Units.pixels(0.5)],
          color: [214, 220, 226]
        },
        %{
          center: [0.0, Units.pixels(5.4), Units.pixels(-0.95)],
          size: [Units.pixels(0.46), Units.pixels(1.5), Units.pixels(1.0)],
          color: [178, 186, 196]
        },
        %{
          center: [0.0, Units.pixels(5.4), Units.pixels(-1.8)],
          size: [Units.pixels(0.36), Units.pixels(2.6), Units.pixels(0.8)],
          color: [178, 186, 196]
        },
        %{
          center: [0.0, Units.pixels(5.4), Units.pixels(-2.4)],
          size: [Units.pixels(0.24), Units.pixels(3.6), Units.pixels(0.5)],
          color: [214, 220, 226]
        }
      ]
    }
  end

  # A thick branch with a wrapped grip and a few knots.
  defweapon Club do
    %{
      style: Styles.Club,
      boxes: [
        %{
          center: [0.0, Units.pixels(-1.6), 0.0],
          size: [Units.pixels(0.62), Units.pixels(0.45), Units.pixels(0.62)],
          color: [96, 66, 42]
        },
        %{
          center: [0.0, Units.pixels(-0.1), 0.0],
          size: [Units.pixels(0.46), Units.pixels(2.8), Units.pixels(0.46)],
          color: [74, 52, 38]
        },
        %{
          center: [0.0, Units.pixels(1.9), 0.0],
          size: [Units.pixels(0.6), Units.pixels(1.6), Units.pixels(0.6)],
          color: [122, 86, 54]
        },
        %{
          center: [0.0, Units.pixels(3.4), 0.0],
          size: [Units.pixels(0.95), Units.pixels(1.8), Units.pixels(0.95)],
          color: [122, 86, 54]
        },
        %{
          center: [0.0, Units.pixels(5.0), 0.0],
          size: [Units.pixels(1.3), Units.pixels(1.9), Units.pixels(1.3)],
          color: [122, 86, 54]
        },
        %{
          center: [0.0, Units.pixels(6.1), 0.0],
          size: [Units.pixels(1.0), Units.pixels(0.5), Units.pixels(1.0)],
          color: [96, 66, 42]
        },
        %{
          center: [Units.pixels(0.62), Units.pixels(4.7), Units.pixels(0.1)],
          size: [Units.pixels(0.3), Units.pixels(0.5), Units.pixels(0.5)],
          color: [142, 104, 68]
        },
        %{
          center: [Units.pixels(-0.1), Units.pixels(5.3), Units.pixels(-0.66)],
          size: [Units.pixels(0.5), Units.pixels(0.5), Units.pixels(0.3)],
          color: [142, 104, 68]
        },
        %{
          center: [Units.pixels(-0.6), Units.pixels(4.2), Units.pixels(-0.2)],
          size: [Units.pixels(0.3), Units.pixels(0.45), Units.pixels(0.45)],
          color: [142, 104, 68]
        },
        %{
          center: [Units.pixels(0.15), Units.pixels(3.9), Units.pixels(0.6)],
          size: [Units.pixels(0.45), Units.pixels(0.45), Units.pixels(0.3)],
          color: [142, 104, 68]
        }
      ]
    }
  end

  # A long pole for both hands, with an iron ring at each end.
  defweapon Staff do
    %{
      style: Styles.Staff,
      second_grip: [0.0, Units.pixels(-1.3), 0.0],
      boxes: [
        %{
          center: [0.0, Units.pixels(-5.4), 0.0],
          size: [Units.pixels(0.72), Units.pixels(0.6), Units.pixels(0.72)],
          color: [128, 134, 142]
        },
        %{
          center: [0.0, Units.pixels(-3.8), 0.0],
          size: [Units.pixels(0.52), Units.pixels(2.8), Units.pixels(0.52)],
          color: [150, 112, 70]
        },
        %{
          center: [0.0, Units.pixels(-0.8), 0.0],
          size: [Units.pixels(0.6), Units.pixels(3.4), Units.pixels(0.6)],
          color: [70, 48, 36]
        },
        %{
          center: [0.0, Units.pixels(3.1), 0.0],
          size: [Units.pixels(0.52), Units.pixels(4.4), Units.pixels(0.52)],
          color: [150, 112, 70]
        },
        %{
          center: [0.0, Units.pixels(5.4), 0.0],
          size: [Units.pixels(0.62), Units.pixels(0.3), Units.pixels(0.62)],
          color: [120, 86, 52]
        },
        %{
          center: [0.0, Units.pixels(6.8), 0.0],
          size: [Units.pixels(0.52), Units.pixels(2.8), Units.pixels(0.52)],
          color: [150, 112, 70]
        },
        %{
          center: [0.0, Units.pixels(8.4), 0.0],
          size: [Units.pixels(0.72), Units.pixels(0.6), Units.pixels(0.72)],
          color: [128, 134, 142]
        }
      ]
    }
  end
end
