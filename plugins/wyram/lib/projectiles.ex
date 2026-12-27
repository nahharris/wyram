defmodule Wyram.Projectiles do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :projectile
  alias Wyram.Units

  # The knife of `Wyram.Weapons.ThrowingKnife` around its middle. It turns over in flight and never breaks.
  defprojectile ThrowingKnife do
    %{
      boxes: [
        %{
          center: [0.0, Units.pixels(-1.4), 0.0],
          size: [Units.pixels(0.36), Units.pixels(1.7), Units.pixels(0.5)],
          color: [84, 54, 36]
        },
        %{
          center: [0.0, Units.pixels(-2.4), 0.0],
          size: [Units.pixels(0.4), Units.pixels(0.3), Units.pixels(0.6)],
          color: [138, 148, 160]
        },
        %{
          center: [0.0, Units.pixels(0.4), 0.0],
          size: [Units.pixels(0.28), Units.pixels(1.9), Units.pixels(1.0)],
          color: [186, 194, 202]
        },
        %{
          center: [0.0, Units.pixels(1.75), 0.0],
          size: [Units.pixels(0.24), Units.pixels(0.8), Units.pixels(0.7)],
          color: [196, 204, 211]
        },
        %{
          center: [0.0, Units.pixels(2.35), 0.0],
          size: [Units.pixels(0.2), Units.pixels(0.4), Units.pixels(0.36)],
          color: [204, 210, 216]
        }
      ],
      kind: :pierce,
      spin: 3.0,
      gravity: 18.0,
      drag: 0.2
    }
  end

  # Flies point first, straighter than a knife. One in four breaks.
  defprojectile Arrow do
    %{
      boxes: [
        %{
          center: [0.0, 0.0, 0.0],
          size: [Units.pixels(0.2), Units.pixels(5.4), Units.pixels(0.2)],
          color: [150, 112, 72]
        },
        %{
          center: [0.0, Units.pixels(2.9), 0.0],
          size: [Units.pixels(0.3), Units.pixels(0.6), Units.pixels(0.3)],
          color: [186, 194, 202]
        },
        %{
          center: [0.0, Units.pixels(3.25), 0.0],
          size: [Units.pixels(0.16), Units.pixels(0.3), Units.pixels(0.16)],
          color: [186, 194, 202]
        },
        %{
          center: [0.0, Units.pixels(-2.2), 0.0],
          size: [Units.pixels(0.08), Units.pixels(1.1), Units.pixels(0.7)],
          color: [168, 58, 48]
        },
        %{
          center: [0.0, Units.pixels(-2.2), 0.0],
          size: [Units.pixels(0.7), Units.pixels(1.1), Units.pixels(0.08)],
          color: [222, 214, 196]
        },
        %{
          center: [0.0, Units.pixels(-2.85), 0.0],
          size: [Units.pixels(0.26), Units.pixels(0.3), Units.pixels(0.26)],
          color: [84, 54, 36]
        }
      ],
      kind: :pierce,
      gravity: 14.0,
      drag: 0.1,
      survives_hit: 0.75,
      survives_miss: 0.75
    }
  end

  # Short and heavy, and the fastest one. One in four breaks.
  defprojectile Bolt do
    %{
      boxes: [
        %{
          center: [0.0, 0.0, 0.0],
          size: [Units.pixels(0.24), Units.pixels(3.2), Units.pixels(0.24)],
          color: [150, 112, 72]
        },
        %{
          center: [0.0, Units.pixels(1.75), 0.0],
          size: [Units.pixels(0.34), Units.pixels(0.5), Units.pixels(0.34)],
          color: [138, 148, 160]
        },
        %{
          center: [0.0, Units.pixels(2.1), 0.0],
          size: [Units.pixels(0.2), Units.pixels(0.3), Units.pixels(0.2)],
          color: [186, 194, 202]
        },
        %{
          center: [0.0, Units.pixels(-1.1), 0.0],
          size: [Units.pixels(0.7), Units.pixels(0.9), Units.pixels(0.08)],
          color: [84, 54, 36]
        },
        %{
          center: [0.0, Units.pixels(-1.7), 0.0],
          size: [Units.pixels(0.28), Units.pixels(0.2), Units.pixels(0.28)],
          color: [84, 54, 36]
        }
      ],
      kind: :pierce,
      gravity: 14.0,
      drag: 0.1,
      survives_hit: 0.75,
      survives_miss: 0.75
    }
  end
end
