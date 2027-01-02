defmodule Wyram.Engine.HydrologyTest do
  use ExUnit.Case, async: true
  alias Wyram.Engine.Hydrology

  test "one water handle has different optical ranges in clear and silty country" do
    [_, _, _, clear] = Hydrology.optics("wyram:karst", %{})
    [_, _, _, murky] = Hydrology.optics("wyram:karst", %{marsh: true})
    assert murky < clear
  end

  test "a dry aquifer, salt pan, river mouth and open sea retain distinct habitat data" do
    site = %{
      height: 41,
      climate: [0.5, 0.1],
      drainage: %{influence: 0.0, marsh: false, level: nil, aquifer: 34}
    }

    assert %{salinity: :fresh, groundwater_depth: 7, moisture: 0.75} =
             Hydrology.habitat(site, "wyram:red_desert")

    for {attrs, expected} <- [
          {%{closed: true, lake: true}, :hypersaline},
          {%{estuary: true}, :brackish},
          {%{ocean: true}, :marine}
        ] do
      water = Map.merge(site.drainage, Map.put(attrs, :level, 42))

      assert %{salinity: ^expected, moisture: 1.0} =
               Hydrology.habitat(%{site | drainage: water}, "wyram:salt_basins")
    end
  end

  test "only sustained active cold bears weight and thaw has a warning interval" do
    assert {:forming, {:forming, 0, 0}} = Hydrology.ice(:water, -5, nil, 0)

    frozen =
      Enum.reduce(1..4, {:forming, 0, 0}, fn i, state ->
        assert {:forming, next} = Hydrology.ice(:forming, -5, state, i * 28)
        next
      end)

    assert {:forming, {:forming, 0, 400}} = Hydrology.ice(:forming, -5, frozen, 400)
    assert {:clear, nil} = Hydrology.ice(:forming, 1, frozen, 140)
    assert {:solid, nil} = Hydrology.ice(:forming, -5, frozen, 140)
    assert {:cracked, warning} = Hydrology.ice(:solid, 3, nil, 141)
    assert {:cracked, late} = Hydrology.ice(:cracked, 3, warning, 169)
    assert {:solid, nil} = Hydrology.ice(:cracked, -2, late, 170)
    assert {:clear, nil} = Hydrology.ice(:cracked, 3, late, 171)
  end
end
