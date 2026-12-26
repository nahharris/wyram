defmodule Wyram.GiantTreesTest do
  use ExUnit.Case

  setup do
    [hollow] = Enum.filter(Wyram.GiantTrees.woodland(), &(&1.salt == 511))
    [living] = Enum.filter(Wyram.GiantTrees.woodland(), &(&1.salt == 512))
    %{tree: hollow, living: living}
  end

  test("the last cut clears all possible wood", %{tree: tree}, do: HollowForms.shaft(tree))
  test("both routes cross the shell", %{tree: tree}, do: HollowForms.gates(tree))
  test("only the fourth form has one surviving arm", %{tree: tree}, do: HollowForms.arms(tree))
  test("each hollow form is one species", %{tree: tree}, do: HollowForms.species(tree))
  test("each living form is one species", %{living: tree}, do: HollowForms.living(tree))
end
