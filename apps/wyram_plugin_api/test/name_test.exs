defmodule Wyram.NameTest do
  use ExUnit.Case, async: true
  alias Wyram.{Item, Name}

  test "a name is made of the ID without its plugin" do
    assert Name.from_id("wyram:open_sea") == "Open Sea"
    assert Name.from_id("other:deep__McLeod_moss") == "Deep McLeod Moss"
    assert Name.from_id("stone") == "Stone"
  end

  test "a name is a line of text that a slot can show" do
    for name <- [nil, "Bird's Nest Fern", "Éclair", String.duplicate("a", 48)],
        do: assert(Name.problem(name) == nil)

    for name <- ["", " Fern", "Two\nlines", <<255>>, 5, String.duplicate("a", 49)],
        do: assert(Name.problem(name) =~ "1 to 48")
  end

  test "an item tells its own name, and one without any that of its ID" do
    item = %Item{id: "forest:nest_fern", look: nil}
    assert Item.to_wire(item, %{}).name == "Nest Fern"
    assert Item.to_wire(%{item | name: "Bird's Nest"}, %{}).name == "Bird's Nest"
  end
end
