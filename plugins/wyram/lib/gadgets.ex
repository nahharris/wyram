defmodule Wyram.Gadgets do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :gadget
  alias Wyram.{Poses, Units}

  # Four iron claws around a shaft that hangs from a rope.
  defgadget GrapplingHook do
    %{
      abilities: [%Wyram.Ability.Hook{}],
      poses: %{shoot: Poses.Shoot, swing: Poses.Swing, reel: Poses.Reel},
      boxes: [
        # The shaft and its ring.
        %{
          center: [0.0, Units.pixels(1.2), 0.0],
          size: [Units.pixels(1.2), Units.pixels(5.6), Units.pixels(1.2)],
          color: [124, 132, 142]
        },
        %{
          center: [0.0, Units.pixels(-1.4), 0.0],
          size: [Units.pixels(1.4), Units.pixels(0.6), Units.pixels(1.4)],
          color: [176, 184, 192]
        },
        # Four claws leave its top and bend back to their points.
        %{
          center: [Units.pixels(1.6), Units.pixels(4.0), 0.0],
          size: [Units.pixels(3.2), Units.pixels(1.2), Units.pixels(1.2)],
          color: [124, 132, 142]
        },
        %{
          center: [Units.pixels(-1.6), Units.pixels(4.0), 0.0],
          size: [Units.pixels(3.2), Units.pixels(1.2), Units.pixels(1.2)],
          color: [124, 132, 142]
        },
        %{
          center: [0.0, Units.pixels(4.0), Units.pixels(1.6)],
          size: [Units.pixels(1.2), Units.pixels(1.2), Units.pixels(3.2)],
          color: [124, 132, 142]
        },
        %{
          center: [0.0, Units.pixels(4.0), Units.pixels(-1.6)],
          size: [Units.pixels(1.2), Units.pixels(1.2), Units.pixels(3.2)],
          color: [124, 132, 142]
        },
        %{
          center: [Units.pixels(2.9), Units.pixels(2.9), 0.0],
          size: [Units.pixels(1.2), Units.pixels(2.4), Units.pixels(1.2)],
          color: [176, 184, 192]
        },
        %{
          center: [Units.pixels(-2.9), Units.pixels(2.9), 0.0],
          size: [Units.pixels(1.2), Units.pixels(2.4), Units.pixels(1.2)],
          color: [176, 184, 192]
        },
        %{
          center: [0.0, Units.pixels(2.9), Units.pixels(2.9)],
          size: [Units.pixels(1.2), Units.pixels(2.4), Units.pixels(1.2)],
          color: [176, 184, 192]
        },
        %{
          center: [0.0, Units.pixels(2.9), Units.pixels(-2.9)],
          size: [Units.pixels(1.2), Units.pixels(2.4), Units.pixels(1.2)],
          color: [176, 184, 192]
        },
        # The end of the rope.
        %{
          center: [0.0, Units.pixels(-2.2), 0.0],
          size: [Units.pixels(2.0), Units.pixels(1.2), Units.pixels(2.0)],
          color: [176, 140, 88]
        },
        %{
          center: [0.0, Units.pixels(-3.2), 0.0],
          size: [Units.pixels(1.2), Units.pixels(1.2), Units.pixels(1.2)],
          color: [176, 140, 88]
        }
      ]
    }
  end
end
