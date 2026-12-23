defmodule Wyram.Engine.PlayerEditTest do
  use ExUnit.Case, async: true
  alias Wyram.Engine.PlayerEdit

  @water 9
  @stone 1

  defp body(overrides \\ %{}) do
    Map.merge(
      %{
        id: "player",
        x: 0.5,
        y: 65.62,
        z: 0.5,
        feet: [0.5, 64.0, 0.5],
        velocity: [0.0, 0.0, 0.0],
        radius: 0.28,
        height: 1.8
      },
      overrides
    )
  end

  defp check(position, id, current \\ 0, characters \\ [body()]),
    do: PlayerEdit.check(position, id, current, characters, [@water])

  test "blocks can be placed and broken within reach" do
    assert :ok = check({3, 64, 0}, @stone)
    assert :ok = check({3, 64, 0}, 0, @stone)
  end

  test "edits beyond reach are rejected in every direction" do
    for position <- [{500, 64, 0}, {-9, 65, 0}, {0, 75, 0}, {0, 55, 0}, {0, 65, 9}] do
      assert {:error, :out_of_reach} = check(position, 0, @stone)
      assert {:error, :out_of_reach} = check(position, @stone)
    end
  end

  test "a solid block cannot be placed inside a body" do
    assert {:error, :occupied_by_character} = check({0, 64, 0}, @stone)
    assert {:error, :occupied_by_character} = check({0, 65, 0}, @stone)
  end

  test "touching cells around a body stay placeable" do
    for position <- [{0, 63, 0}, {0, 66, 0}, {1, 64, 0}, {-1, 64, 0}] do
      assert :ok = check(position, @stone)
    end
  end

  test "a body moving into the cell on the next tick blocks placement" do
    falling = body(%{feet: [0.5, 65.1, 0.5], velocity: [0.0, -10.0, 0.0]})
    assert {:error, :occupied_by_character} = check({0, 64, 0}, @stone, 0, [falling])
    rising = body(%{feet: [0.5, 65.1, 0.5], velocity: [0.0, 5.0, 0.0]})
    assert :ok = check({0, 64, 0}, @stone, 0, [rising])
  end

  test "other characters are protected too" do
    companion = body(%{id: "companion", feet: [3.5, 64.0, 0.5]})
    assert {:error, :occupied_by_character} = check({3, 64, 0}, @stone, 0, [body(), companion])
  end

  test "noncolliding blocks may share a cell with a body" do
    assert :ok = check({0, 64, 0}, @water)
  end

  test "placement replaces air or liquid but never a solid block" do
    assert :ok = check({3, 64, 0}, @stone, @water)
    assert {:error, :occupied} = check({3, 64, 0}, @stone, 2)
  end

  test "breaking air is rejected and a missing player cannot edit" do
    assert {:error, :empty} = check({3, 64, 0}, 0, 0)
    assert {:error, :no_player} = check({3, 64, 0}, 0, @stone, [body(%{id: "companion"})])
  end
end
