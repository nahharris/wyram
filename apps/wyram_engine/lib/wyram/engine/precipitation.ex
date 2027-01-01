defmodule Wyram.Engine.Precipitation do
  @moduledoc "Water from cloud base down to first contact. All amounts use the same water equivalent."

  def fall(source, humidity, depth, {top, middle, bottom}, energy) do
    loss = min(source, max(0.0, 0.66 - humidity) * max(depth, 0) / 245)
    landed = source - loss
    phase = phase(source, landed, top, middle, bottom, energy)

    frozen =
      case phase do
        :wet_snow -> 0.55
        p when p in [:snow, :ice_pellets, :hail] -> 1.0
        _ -> 0.0
      end

    %{
      phase: phase,
      source: source,
      evaporated: loss,
      liquid: landed * (1 - frozen),
      frozen: landed * frozen
    }
  end

  defp phase(source, _, _, _, _, _) when source <= 0, do: :none
  defp phase(_, landed, _, _, _, _) when landed <= 0, do: :virga
  defp phase(_, landed, _, _, _, energy) when energy > 0.83 and landed > 0.53, do: :hail
  defp phase(_, _, _, mid, air, _) when mid > 0 and air < -3, do: :ice_pellets
  defp phase(_, _, _, mid, air, _) when mid > 0 and air <= 0, do: :freezing_rain
  defp phase(_, _, top, _, air, _) when top < 0 and air < -0.6, do: :snow
  defp phase(_, _, top, _, air, _) when top < 0 and air < 1.6, do: :wet_snow
  defp phase(_, landed, _, _, _, _) when landed < 0.19, do: :drizzle
  defp phase(_, landed, _, _, _, _) when landed > 0.69, do: :downpour
  defp phase(_, _, _, _, _, _), do: :rain

  @doc "Partition the fall once. Drip and thaw are transfers within storage."
  def contact(fall, intercepted, fog, dew, surface) when intercepted >= 0 and intercepted <= 1 do
    caught = intercepted * (fall.liquid + fall.frozen)
    snow = if surface <= 0, do: fall.frozen * (1 - intercepted), else: 0.0

    glaze =
      if surface <= 0 and fall.phase == :freezing_rain,
        do: fall.liquid * (1 - intercepted),
        else: 0.0

    %{
      rain: max(0.0, (fall.liquid + fall.frozen) * (1 - intercepted) - snow - glaze),
      snow: snow,
      glaze: glaze,
      intercepted: caught,
      fog: fog,
      dew: dew,
      evaporated: fall.evaporated,
      delivered: fall.liquid + fall.frozen + fog + dew
    }
  end
end
