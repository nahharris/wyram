defmodule Wyram.Gadgets do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :gadget
  alias Wyram.{Poses, Units}

  # Three iron claws around a shaft, with a coil of rope below.
  defgadget GrapplingHook do
    iron = [124, 132, 142]
    tip = [176, 184, 192]
    rope = [176, 140, 88]

    %{
      abilities: [%Wyram.Ability.Hook{}],
      poses: %{shoot: Poses.Shoot, swing: Poses.Swing, reel: Poses.Reel},
      boxes:
        for {{x, y, z}, {width, height, depth}, color} <- [
              # The shaft and its ring.
              {{0.0, 1.0, 0.0}, {0.7, 5.0, 0.7}, iron},
              {{0.0, -1.7, 0.0}, {1.3, 0.6, 1.3}, tip},
              # The claws leave the top of the shaft and bend down to their points.
              {{1.2, 3.4, 0.0}, {2.4, 0.7, 0.7}, iron},
              {{-1.2, 3.4, 0.0}, {2.4, 0.7, 0.7}, iron},
              {{0.0, 3.4, 1.2}, {0.7, 0.7, 2.4}, iron},
              {{2.4, 2.4, 0.0}, {0.6, 2.0, 0.6}, tip},
              {{-2.4, 2.4, 0.0}, {0.6, 2.0, 0.6}, tip},
              {{0.0, 2.4, 2.4}, {0.6, 2.0, 0.6}, tip},
              # The coil.
              {{0.0, -2.6, 0.0}, {3.2, 0.7, 2.6}, rope},
              {{0.0, -3.4, 0.0}, {3.8, 0.7, 3.0}, rope},
              {{0.0, -4.2, 0.0}, {3.2, 0.7, 2.6}, rope}
            ] do
          %{
            center: [Units.pixels(x), Units.pixels(y), Units.pixels(z)],
            size: [Units.pixels(width), Units.pixels(height), Units.pixels(depth)],
            color: color
          }
        end
    }
  end
end
