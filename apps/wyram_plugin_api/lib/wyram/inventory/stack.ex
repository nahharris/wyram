defmodule Wyram.Inventory.Stack do
  @moduledoc """
  Equal pieces of one `Wyram.Item`, which share a slot of a `Wyram.Inventory`.

  `data` is what sets these pieces apart from others of the item, such as wear. It has text as keys and
  plain values, because it is saved with the world.
  """
  alias Wyram.Item

  @enforce_keys [:item]
  defstruct item: nil, amount: 1, data: %{}

  @type t :: %__MODULE__{item: Item.t(), amount: pos_integer(), data: %{String.t() => term()}}

  @doc "Whether pieces of both can lie in one slot."
  @spec same?(t(), t()) :: boolean()
  def same?(a, b), do: a.item.id == b.item.id and a.data == b.data

  @doc "The stack with another amount, or nil for none."
  @spec with_amount(t(), non_neg_integer()) :: t() | nil
  def with_amount(_stack, 0), do: nil
  def with_amount(stack, amount) when amount > 0, do: %{stack | amount: amount}
end
