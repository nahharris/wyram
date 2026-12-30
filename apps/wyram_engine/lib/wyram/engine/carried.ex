defmodule Wyram.Engine.Carried do
  @moduledoc """
  What a player carries, together with the pieces that are on their way into the world.

  The player and each region are saved in files of their own, and the game can stop between any two saves. So a
  placed piece isn't just gone from the inventory. It is `pending` under a number, the receipt:

  1. The player is saved without the piece and with the receipt.
  2. The region places the block, and saves it together with the highest receipt that it has seen.
  3. Once that save is on the disk, the player forgets the receipt.

  After a stop `settle/4` compares both sides. A region that knows the receipt has the block. For one that
  doesn't, the piece comes back. Receipts only grow, and a region gets them in order. Each payment also names the
  one before it that is still pending there. A region that lost that one refuses, because its new receipt would
  otherwise stand for both.

  Pieces that find no room, or whose plugin is missing now, are `owed`. They are saved, and come back at a
  start of the game that has room and the plugin.
  """
  alias Wyram.Inventory
  alias Wyram.Inventory.Stack

  @typep region :: {integer(), integer()}
  # An item can be missing, so pieces outside of the inventory only have its ID.
  @typep pieces :: {id :: String.t(), amount :: pos_integer(), data :: map()}
  @type t :: %__MODULE__{
          inventory: Inventory.t(),
          last: non_neg_integer(),
          pending: [{receipt :: pos_integer(), region(), pieces()}],
          owed: [pieces()]
        }
  @type items :: %{String.t() => Wyram.Item.t()}

  defstruct inventory: %Inventory{}, last: 0, pending: [], owed: []

  @doc """
  Spend one piece of a slot on a block in a region. `now` is a clock in milliseconds. It keeps the receipts above
  those of an older save of this player, whose numbers its regions can still have. The answer has the receipt and
  the last one that is pending for this region, or 0.
  """
  @spec pay(t(), Inventory.slot(), region(), integer()) ::
          {:ok, {pos_integer(), non_neg_integer()}, t()} | :error
  def pay(carried, slot, region, now) do
    with {:ok, piece, inventory} <- Inventory.spend(carried.inventory, slot) do
      receipt = max(carried.last + 1, now)
      before = for({number, ^region, _} <- carried.pending, do: number) |> Enum.max(fn -> 0 end)
      pending = [{receipt, region, pieces(piece)} | carried.pending]
      {:ok, {receipt, before}, %{carried | inventory: inventory, last: receipt, pending: pending}}
    end
  end

  @doc "A region has saved every block up to this receipt."
  @spec saved(t(), region(), non_neg_integer()) :: t()
  def saved(carried, region, receipt) do
    done? = fn {number, at, _} -> at == region and number <= receipt end
    %{carried | pending: Enum.reject(carried.pending, done?)}
  end

  @doc """
  Give back what a region lost when it or the game stopped. `known` is the highest receipt that it knows now, on
  the disk or not.
  """
  @spec settle(t(), region(), non_neg_integer(), items()) :: t()
  def settle(carried, region, known, items) do
    {lost, pending} =
      Enum.split_with(carried.pending, fn {number, at, _} -> at == region and number > known end)

    lost = Enum.map(lost, &elem(&1, 2))
    give_owed(%{carried | pending: pending, owed: carried.owed ++ lost}, items)
  end

  @doc "The regions that have not saved all of their blocks yet."
  @spec regions(t()) :: [region()]
  def regions(carried), do: carried.pending |> Enum.map(&elem(&1, 1)) |> Enum.uniq()

  defp give_owed(carried, items) do
    {inventory, owed} =
      Enum.reduce(carried.owed, {carried.inventory, []}, fn {id, amount, data} = pieces,
                                                            {all, owed} ->
        with %{^id => item} <- items,
             {all, left} <- Inventory.give(all, %Stack{item: item, amount: amount, data: data}) do
          {all, if(left, do: [pieces(left) | owed], else: owed)}
        else
          _ -> {all, [pieces | owed]}
        end
      end)

    %{carried | inventory: inventory, owed: Enum.reverse(owed)}
  end

  defp pieces(%Stack{item: %{id: id}, amount: amount, data: data}), do: {id, amount, data}

  @doc "Plain data for `load/2`, which JSON can hold."
  @spec dump(t()) :: map()
  def dump(%__MODULE__{} = carried) do
    slots =
      for slot <- Inventory.slots(), stack = Inventory.at(carried.inventory, slot) do
        [slot | stack |> pieces() |> Tuple.to_list()]
      end

    pending =
      for {receipt, {x, z}, pieces} <- carried.pending,
          do: [receipt, x, z | Tuple.to_list(pieces)]

    %{
      "slots" => slots,
      "last" => carried.last,
      "pending" => pending,
      "owed" => Enum.map(carried.owed, &Tuple.to_list/1)
    }
  end

  @doc "What `dump/1` saved, with the items that exist now. Nil is a player that never carried anything."
  @spec load(map() | nil, items()) :: t()
  def load(nil, _items), do: %__MODULE__{}

  def load(%{"slots" => slots, "last" => last, "pending" => pending, "owed" => owed}, items) do
    carried = %__MODULE__{
      last: last,
      pending:
        for([receipt, x, z | pieces] <- pending, do: {receipt, {x, z}, List.to_tuple(pieces)}),
      owed: Enum.map(owed, &List.to_tuple/1)
    }

    slots
    |> Enum.reduce(carried, fn [slot, id, amount, data], carried ->
      # A stack that has become smaller, or an item that can't be worn anymore, finds another place.
      with %{^id => item} <- items,
           stack = %Stack{item: item, amount: amount, data: data},
           {:ok, inventory} <- Inventory.put(carried.inventory, slot, stack) do
        %{carried | inventory: inventory}
      else
        _ -> %{carried | owed: carried.owed ++ [{id, amount, data}]}
      end
    end)
    |> give_owed(items)
  end

  @doc "Whether this is something that `load/2` can read."
  @spec valid?(term()) :: boolean()
  def valid?(%{"slots" => slots, "last" => last, "pending" => pending, "owed" => owed})
      when is_list(slots) and is_integer(last) and is_list(pending) and is_list(owed),
      do:
        Enum.all?(slots, &row?(&1, 1)) and Enum.all?(pending, &row?(&1, 3)) and
          Enum.all?(owed, &row?(&1, 0))

  def valid?(_), do: false

  # So many numbers, and then the pieces.
  defp row?([number | row], numbers) when numbers > 0,
    do: is_integer(number) and row?(row, numbers - 1)

  defp row?([id, amount, data], 0),
    do: is_binary(id) and is_integer(amount) and amount > 0 and is_map(data)

  defp row?(_, _), do: false
end
