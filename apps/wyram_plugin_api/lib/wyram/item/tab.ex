defmodule Wyram.Item.Tab do
  @moduledoc """
  A tab of the item picker in Creative.

  - `title`: its name, up to 24 characters.
  - `items`: which items it has, in this order. A `*` in a name stands for anything, so `"*_log"` is every log.
    A name without a plugin, such as `"stone"`, is of the plugin that declares the tab.
  - `shows`: the item whose look is on the tab. Without one it is the first of its items.
  - `order`: tabs with a smaller number come first. By default 0.

  An item can be in several tabs. One that is in none goes to a tab for its traits: Combat, Gadgets, Blocks or
  Other. So every item can be found, whether its plugin has tabs or not.
  """
  alias Wyram.Item
  alias Wyram.Item.{Places, Strikes, Worn}

  @longest_title 24
  # The tabs for what no plugin has sorted. An item goes to the first that fits it.
  @rest [{"Combat", Strikes}, {"Gadgets", Worn}, {"Blocks", Places}, {"Other", nil}]

  defstruct id: nil, title: nil, items: [], shows: nil, order: 0

  @type t :: %__MODULE__{
          id: String.t(),
          title: String.t(),
          items: [String.t()],
          shows: String.t() | nil,
          order: integer()
        }
  @typedoc "A tab as a client gets it, with items as their places in the list of all."
  @type filled :: %{title: String.t(), shows: non_neg_integer(), items: [non_neg_integer()]}

  @doc "Check a tab. Errors say what is wrong."
  @spec validate(term()) :: :ok | {:error, String.t()}
  def validate(%__MODULE__{items: items, shows: shows, order: order} = tab) do
    cond do
      not title?(tab.title) ->
        {:error, "a tab needs a title of up to #{@longest_title} characters"}

      not (is_list(items) and items != [] and Enum.all?(items, &name?/1)) ->
        {:error, "the items of a tab are a list of names"}

      not (is_nil(shows) or name?(shows)) ->
        {:error, "a tab shows the item with this name"}

      not is_integer(order) ->
        {:error, "the order of a tab is a whole number"}

      true ->
        :ok
    end
  end

  def validate(_), do: {:error, "invalid tab"}

  defp title?(title), do: name?(title) and String.length(title) <= @longest_title
  defp name?(name), do: is_binary(name) and String.valid?(name) and byte_size(name) in 1..256

  @doc "Sort all items into the tabs of all plugins. Every item is in at least one, and no tab is empty."
  @spec fill([t()], [Item.t()]) :: [filled()]
  def fill(tabs, items) do
    numbered = Enum.with_index(items)

    declared =
      for tab <- Enum.sort_by(tabs, &{&1.order, &1.id}),
          numbers = tab.items |> Enum.flat_map(&matches(&1, numbered)) |> Enum.uniq(),
          numbers != [] do
        shown = tab.shows && List.first(matches(tab.shows, numbered))
        %{title: tab.title, shows: shown || hd(numbers), items: numbers}
      end

    sorted = declared |> Enum.flat_map(& &1.items) |> MapSet.new()

    rest =
      numbered
      |> Enum.reject(fn {_, number} -> number in sorted end)
      |> Enum.group_by(fn {item, _} -> rest_of(item) end, &elem(&1, 1))

    declared ++
      for({title, _} <- @rest, [first | _] = all <- [rest[title]]) do
        %{title: title, shows: first, items: all}
      end
  end

  defp rest_of(item) do
    {title, _} = Enum.find(@rest, fn {_, trait} -> is_nil(trait) or Item.trait(item, trait) end)
    title
  end

  defp matches(pattern, numbered) do
    parts = pattern |> String.split("*") |> Enum.map_join(".*", &Regex.escape/1)
    pattern = Regex.compile!("\\A#{parts}\\z", "s")
    for {item, number} <- numbered, item.id =~ pattern, do: number
  end
end
