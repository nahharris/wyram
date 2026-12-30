defmodule Wyram.Inventory do
  @moduledoc """
  What a creature carries: a stack of one item in each of 39 slots, as in Minecraft.

  | Slots | For |
  | --- | --- |
  | 0 to 8 | The hot bar. The selected one is in the hand. |
  | 9 to 35 | The pack |
  | 36 to 38 | The three gadgets that it wears |

  A gadget slot takes only what has the trait `Wyram.Item.Worn`, any other slot takes everything. No slot ever
  holds more than the `stack` of its item. A change that can't be made is `:error`, and nothing has changed
  then. Only `put/3`, `clear/2`, `spend/2` and `give/2` change how many pieces there are.

  A creature has an inventory if its `Wyram.Character.Definition` says `inventory: true`. The engine owns it and
  saves that of the player.
  """
  alias Wyram.Inventory.Stack
  alias Wyram.Item

  @hand 0..8
  @pack 9..35
  @gadgets 36..38
  @last 38

  # Only slots that hold something are in here.
  defstruct slots: %{}

  @type slot :: 0..38
  @type t :: %__MODULE__{slots: %{slot() => Stack.t()}}

  defguardp is_slot(slot) when is_integer(slot) and slot in 0..@last

  @spec new() :: t()
  def new, do: %__MODULE__{}

  @doc "Every slot in order."
  def slots, do: 0..@last

  @doc "The slots of the hot bar."
  def hand, do: @hand

  @doc "The slots of the gadgets that the creature wears."
  def gadgets, do: @gadgets

  @doc "What lies in a slot, or nil."
  @spec at(t(), term()) :: Stack.t() | nil
  def at(%__MODULE__{slots: slots}, slot), do: Map.get(slots, slot)

  @doc "Whether an item may lie in a slot."
  @spec fits?(term(), Item.t()) :: boolean()
  def fits?(slot, item) when is_slot(slot) and slot in @gadgets,
    do: Item.trait(item, Item.Worn) != nil

  def fits?(slot, _item), do: is_slot(slot)

  @doc "Lay a stack into a slot, in place of what is there."
  @spec put(t(), slot(), Stack.t()) :: {:ok, t()} | :error
  def put(inventory, slot, %Stack{item: item, amount: amount} = stack) do
    if amount in 1..item.stack//1 and fits?(slot, item),
      do: {:ok, store(inventory, slot, stack)},
      else: :error
  end

  @doc "Throw away what lies in a slot."
  @spec clear(t(), slot()) :: t()
  def clear(inventory, slot), do: store(inventory, slot, nil)

  @doc "Take one piece out of a slot for good. It comes back as a stack of one."
  @spec spend(t(), slot()) :: {:ok, Stack.t(), t()} | :error
  def spend(inventory, slot) do
    case at(inventory, slot) do
      nil ->
        :error

      stack ->
        rest = Stack.with_amount(stack, stack.amount - 1)
        {:ok, %{stack | amount: 1}, store(inventory, slot, rest)}
    end
  end

  @doc """
  Move the stack of a slot to another one. It joins equal pieces there as far as they fit, and changes places
  with anything else.
  """
  @spec move(t(), slot(), slot()) :: {:ok, t()} | :error
  def move(inventory, from, to) do
    case {at(inventory, from), at(inventory, to)} do
      {nil, _} ->
        :error

      {_, _} when from == to ->
        :error

      {stack, there} ->
        if fits?(to, stack.item) and (there == nil or fits?(from, there.item)),
          do: {:ok, exchange(inventory, {from, stack}, {to, there})},
          else: :error
    end
  end

  @doc "Transfer up to the offered amount without swapping or discarding overflow."
  @spec transfer(t(), slot(), slot(), pos_integer()) :: {:ok, t()} | :error
  def transfer(inventory, from, to, amount) do
    with true <- from != to and is_integer(amount) and amount > 0,
         %Stack{} = source <- at(inventory, from),
         true <- amount <= source.amount and fits?(to, source.item),
         there = at(inventory, to),
         true <- is_nil(there) or Stack.same?(there, source),
         occupied = if(there, do: there.amount, else: 0),
         true <- occupied < source.item.stack do
      moved = min(source.item.stack - occupied, amount)
      dest = %{source | amount: occupied + moved}
      rest = Stack.with_amount(source, source.amount - moved)
      {:ok, inventory |> store(from, rest) |> store(to, dest)}
    else
      _ -> :error
    end
  end

  defp exchange(inventory, {from, stack}, {to, there}) do
    if there && Stack.same?(stack, there) && there.amount < there.item.stack do
      {there, rest} = join(there, stack)
      inventory |> store(to, there) |> store(from, rest)
    else
      inventory |> store(to, stack) |> store(from, there)
    end
  end

  @doc """
  Give a creature pieces. They fill the stacks that have begun first, then the hot bar, then the pack. What
  finds no room is left over. The amount may be larger than a stack.
  """
  @spec give(t(), Stack.t()) :: {t(), left :: Stack.t() | nil}
  def give(inventory, stack) do
    places = Enum.concat(@hand, @pack)
    {begun, others} = Enum.split_with(places, &at(inventory, &1))

    Enum.reduce_while(begun ++ others, {inventory, stack}, fn slot, {inventory, left} ->
      case lay(at(inventory, slot), left) do
        {there, nil} -> {:halt, {store(inventory, slot, there), nil}}
        {there, left} -> {:cont, {store(inventory, slot, there), left}}
      end
    end)
  end

  defp lay(nil, stack) do
    fit = min(stack.amount, stack.item.stack)
    {%{stack | amount: fit}, Stack.with_amount(stack, stack.amount - fit)}
  end

  defp lay(there, stack) do
    if Stack.same?(there, stack), do: join(there, stack), else: {there, stack}
  end

  defp join(there, stack) do
    moved = min(stack.amount, max(there.item.stack - there.amount, 0))
    {%{there | amount: there.amount + moved}, Stack.with_amount(stack, stack.amount - moved)}
  end

  defp store(inventory, slot, nil), do: %{inventory | slots: Map.delete(inventory.slots, slot)}

  defp store(inventory, slot, stack),
    do: %{inventory | slots: Map.put(inventory.slots, slot, stack)}
end
