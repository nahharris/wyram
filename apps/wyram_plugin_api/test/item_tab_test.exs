defmodule Wyram.Item.TabTest do
  use ExUnit.Case, async: true
  alias Wyram.Item
  alias Wyram.Item.{Places, Strikes, Tab, Worn}

  defp item(id, traits \\ []), do: %Item{id: id, traits: traits}

  defp items do
    [
      item("a:axe", [%Strikes{weapon: "a:axe"}]),
      item("a:cape", [%Worn{gadget: "a:cape"}]),
      item("a:elm_log", [%Places{block: "a:elm_log"}]),
      item("a:log", [%Places{block: "a:log"}]),
      item("a:oak_log", [%Places{block: "a:oak_log"}]),
      item("b:oak_log", [%Places{block: "b:oak_log"}]),
      item("b:coin")
    ]
  end

  defp tab(id, names, more \\ []),
    do: struct!(%Tab{id: id, title: String.capitalize(id), items: names}, more)

  test "a tab has its items in the order of its names, each once" do
    wood = tab("wood", ["a:oak_log", "a:*_log", "*log"])
    assert [%{title: "Wood", shows: 4, items: [4, 2, 3, 5]} | _] = Tab.fill([wood], items())
    # A dot is only a dot.
    assert Tab.fill([tab("wood", ["a.log"])], items()) == Tab.fill([], items())
  end

  test "what no tab has goes to one for its traits" do
    assert Tab.fill([], items()) == [
             %{title: "Combat", shows: 0, items: [0]},
             %{title: "Gadgets", shows: 1, items: [1]},
             %{title: "Blocks", shows: 2, items: [2, 3, 4, 5]},
             %{title: "Other", shows: 6, items: [6]}
           ]

    lantern = item("a:lantern", [%Places{block: "a:lantern"}, %Worn{gadget: "a:lantern"}])
    assert [%{title: "Gadgets"}] = Tab.fill([], [lantern])
    assert Tab.fill([tab("all", ["*"])], items()) |> length() == 1
    assert Tab.fill([tab("all", ["*"])], []) == []
  end

  test "whatever the tabs name, every item is in one and none is empty" do
    names = ["a:axe", "a:*", "*log", "*", "b:coin", "c:nothing"]

    for first <- names, second <- names, third <- names do
      tabs = [tab("x", [first, second]), tab("y", [third], shows: second)]
      filled = Tab.fill(tabs, items())
      shown = Enum.flat_map(filled, & &1.items)
      assert Enum.sort(Enum.uniq(shown)) == Enum.to_list(0..6)
      assert Enum.all?(filled, &(&1.items != [] and &1.shows in 0..6))
      assert Enum.all?(filled, &(Enum.uniq(&1.items) == &1.items))
    end
  end

  test "tabs come in their order and show what they say" do
    tabs = [
      tab("z", ["a:axe"]),
      tab("late", ["a:axe"], order: 2),
      tab("early", ["a:*"], order: -1, shows: "a:cape"),
      tab("a", ["a:axe"], shows: "a:missing")
    ]

    assert [%{title: "Early", shows: 1}, %{title: "A", shows: 0}, %{title: "Z"}, %{title: "Late"}] =
             tabs |> Tab.fill(items()) |> Enum.take(4)
  end

  test "mistakes say what is wrong" do
    good = tab("t:wood", ["t:log"])
    assert Tab.validate(good) == :ok

    for {change, message} <- [
          {%{title: nil}, "title"},
          {%{title: ""}, "title"},
          {%{title: String.duplicate("a", 25)}, "24"},
          {%{items: []}, "items"},
          {%{items: ["t:log", :log]}, "items"},
          {%{shows: 5}, "shows"},
          {%{order: 1.5}, "order"}
        ] do
      assert {:error, text} = Tab.validate(Map.merge(good, change))
      assert text =~ message
    end
  end
end
