defmodule Wyram.InventoryTest do
  use ExUnit.Case, async: true
  alias Wyram.{Inventory, Item}
  alias Wyram.Inventory.Stack

  @stone %Item{id: "t:stone", stack: 128, traits: [%Item.Places{block: "t:stone"}]}
  @egg %Item{id: "t:egg", stack: 16, look: "egg"}
  @cape %Item{id: "t:cape", stack: 1, traits: [%Item.Worn{gadget: "t:cape"}]}

  defp stack(item, amount, data \\ %{}), do: %Stack{item: item, amount: amount, data: data}

  defp filled(slots) do
    Enum.reduce(slots, Inventory.new(), fn {slot, stack}, inventory ->
      {:ok, inventory} = Inventory.put(inventory, slot, stack)
      inventory
    end)
  end

  test "a slot takes at most a stack, and a gadget slot only what can be worn" do
    empty = Inventory.new()
    assert {:ok, _} = Inventory.put(empty, 0, stack(@egg, 16))
    assert :error = Inventory.put(empty, 0, stack(@egg, 17))
    assert :error = Inventory.put(empty, 0, stack(@egg, 0))

    for slot <- [-1, 39, nil, 1.0],
        do: assert(:error = Inventory.put(empty, slot, stack(@egg, 1)))

    assert {:ok, worn} = Inventory.put(empty, 36, stack(@cape, 1))
    assert :error = Inventory.put(empty, 36, stack(@egg, 1))

    # Nothing else comes in by changing places either.
    {:ok, both} = Inventory.put(worn, 3, stack(@egg, 1))
    assert :error = Inventory.move(both, 3, 36)
    assert :error = Inventory.move(both, 36, 3)
    assert {:ok, _} = Inventory.move(both, 36, 4)
  end

  test "partial transfers preserve data, reject bad amounts and keep overflow at the source" do
    source = stack(@egg, 5, %{"wear" => 2})
    inv = filled(%{0 => source, 1 => stack(@egg, 15, source.data), 2 => stack(@egg, 3)})
    for n <- [-1, 0, 6, 1.0], do: assert(:error = Inventory.transfer(inv, 0, 3, n))
    for to <- [0, 2, 36, 40], do: assert(:error = Inventory.transfer(inv, 0, to, 3))
    assert {:ok, split} = Inventory.transfer(inv, 0, 9, 3)
    assert Inventory.at(split, 9) == %{source | amount: 3}
    assert Inventory.at(split, 0) == %{source | amount: 2}
    assert {:ok, merged} = Inventory.transfer(split, 9, 1, 3)
    assert Inventory.at(merged, 1) == %{source | amount: 16}
    assert Inventory.at(merged, 9) == %{source | amount: 2}
    assert :error = Inventory.transfer(merged, 9, 1, 1)
  end

  test "a moved stack joins equal pieces and changes places with others" do
    inventory = filled(%{0 => stack(@egg, 10), 1 => stack(@egg, 9), 2 => stack(@stone, 5)})
    assert {:ok, joined} = Inventory.move(inventory, 0, 1)
    assert %{amount: 3} = Inventory.at(joined, 0)
    assert %{amount: 16} = Inventory.at(joined, 1)
    assert {:ok, swapped} = Inventory.move(inventory, 0, 2)
    assert %{item: @stone} = Inventory.at(swapped, 0)
    assert %{item: @egg, amount: 10} = Inventory.at(swapped, 2)
    # Pieces with other data are no equal ones.
    worn = filled(%{0 => stack(@egg, 1, %{"wear" => 1}), 1 => stack(@egg, 1)})
    assert {:ok, swapped} = Inventory.move(worn, 0, 1)
    assert %{data: %{"wear" => 1}} = Inventory.at(swapped, 1)

    for {from, to} <- [{5, 0}, {0, 0}, {0, 39}, {-1, 0}, {nil, 0}],
        do: assert(:error = Inventory.move(inventory, from, to))
  end

  test "pieces fill begun stacks, then the hot bar, then the pack, and the rest stays" do
    begun = filled(%{20 => stack(@egg, 10), 0 => stack(@stone, 1)})
    assert {inventory, nil} = Inventory.give(begun, stack(@egg, 30))
    assert %{amount: 16} = Inventory.at(inventory, 20)
    assert %{amount: 16} = Inventory.at(inventory, 1)
    assert %{amount: 8} = Inventory.at(inventory, 2)
    full = filled(for slot <- 0..35, do: {slot, stack(@egg, 16)})
    assert {^full, %{amount: 3}} = Inventory.give(full, stack(@egg, 3))
    # Nobody puts on what is only given.
    assert {^full, %{amount: 1}} = Inventory.give(full, stack(@cape, 1))
  end

  test "the last piece leaves an empty slot" do
    inventory = filled(%{4 => stack(@egg, 2, %{"a" => 1})})
    assert {:ok, %{amount: 1, data: %{"a" => 1}}, inventory} = Inventory.spend(inventory, 4)
    assert {:ok, %{amount: 1}, inventory} = Inventory.spend(inventory, 4)
    assert Inventory.at(inventory, 4) == nil
    assert :error = Inventory.spend(inventory, 4)
  end

  test "whatever is moved, spent and given, no piece appears or gets lost" do
    :rand.seed(:exsss, {3, 8, 9})
    items = [@stone, @egg, @cape]

    count = fn inventory, item ->
      stacks = Enum.map(Inventory.slots(), &Inventory.at(inventory, &1))
      for(%{item: ^item, amount: amount} <- stacks, do: amount) |> Enum.sum()
    end

    start = {Inventory.new(), Map.new(items, &{&1.id, 0})}

    Enum.reduce(1..20_000, start, fn _, {inventory, known} ->
      item = Enum.random(items)

      next =
        case :rand.uniform(10) do
          1 ->
            amount = :rand.uniform(200)
            {inventory, left} = Inventory.give(inventory, stack(item, amount))
            got = amount - if(left, do: left.amount, else: 0)
            {inventory, Map.update!(known, item.id, &(&1 + got))}

          pick when pick in 2..4 ->
            case Inventory.spend(inventory, :rand.uniform(39) - 1) do
              {:ok, one, inventory} -> {inventory, Map.update!(known, one.item.id, &(&1 - 1))}
              :error -> {inventory, known}
            end

          _ ->
            case Inventory.move(inventory, :rand.uniform(41) - 2, :rand.uniform(41) - 2) do
              {:ok, inventory} -> {inventory, known}
              :error -> {inventory, known}
            end
        end

      {inventory, known} = next
      for item <- items, do: assert(count.(inventory, item) == known[item.id])

      for slot <- Inventory.slots(),
          %{item: item, amount: amount} <- [Inventory.at(inventory, slot)] do
        assert amount in 1..item.stack
        assert Inventory.fits?(slot, item)
      end

      next
    end)
  end
end
