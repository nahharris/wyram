defmodule Wyram.Engine.HydrologyTest do
  use ExUnit.Case, async: true
  alias Wyram.Engine.Hydrology

  test "one water handle has different optical ranges in clear and silty country" do
    [_, _, _, clear] = Hydrology.optics("wyram:karst", %{})
    [_, _, _, murky] = Hydrology.optics("wyram:karst", %{marsh: true})
    assert murky < clear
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
