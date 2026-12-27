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
end
