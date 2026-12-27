defmodule Wyram.Weapons do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :weapon
  alias Wyram.{Styles, Units}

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
end
