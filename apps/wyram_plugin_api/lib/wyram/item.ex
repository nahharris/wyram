defmodule Wyram.Item do
  @moduledoc """
  A kind of thing that a creature can carry, as plain data.

  - `name`: what players read, a `Wyram.Name`. Without one it is made of the ID.
  - `look`: its picture in the inventory, a `Wyram.Block.Icon`. Without one it looks like what its traits
    name.
  - `stack`: how many pieces fit in one slot, from 1 to 128. By default 128, or 1 for a weapon or a gadget.
  - `traits`: what it can do. Any item can have any of them, each once.

  | Trait | Says |
  | --- | --- |
  | `Wyram.Item.Places` | Which block it becomes |
  | `Wyram.Item.Strikes` | Which weapon it is in the hand |
  | `Wyram.Item.Worn` | Which gadget it is in a gadget slot |

  An item can't both place and strike, because the right button would do two things at once.

  Every block, weapon and gadget is an item without a declaration of its own. An item that a plugin declares
  under the same name takes the place of that one.
  """
  alias Wyram.Block.Icon
  alias Wyram.Item.{Places, Strikes, Worn}
  alias Wyram.Name

  # In the order of the inventory. A trait names one declaration, in the field that is called like its kind.
  @traits [{Strikes, :strikes, :weapon}, {Worn, :worn, :gadget}, {Places, :places, :block}]
  @kinds Enum.map(@traits, &elem(&1, 2))
  @largest_stack 128

  defstruct id: nil, name: nil, look: nil, stack: @largest_stack, traits: []

  @type trait :: Places.t() | Strikes.t() | Worn.t()
  @type t :: %__MODULE__{
          id: String.t(),
          name: String.t() | nil,
          look: binary() | nil,
          stack: 1..128,
          traits: [trait()]
        }
  @typedoc "A declaration that an item can name."
  @type target :: {:block | :weapon | :gadget, String.t()}

  @doc "Check an item. Errors say what is wrong."
  @spec validate(term()) :: :ok | {:error, String.t()}
  def validate(%__MODULE__{name: name} = item) do
    if problem = Name.problem(name), do: {:error, problem}, else: described(item)
  end

  def validate(_), do: {:error, "invalid item"}

  defp described(%{id: id, look: look, stack: stack, traits: traits}) do
    cond do
      not id?(id) ->
        {:error, "invalid item id"}

      not (is_integer(stack) and stack in 1..@largest_stack) ->
        {:error, "the stack of an item is a whole number from 1 to #{@largest_stack}"}

      not (is_list(traits) and Enum.all?(traits, &trait?/1)) ->
        {:error, "the traits of an item are a list of #{names()}"}

      not (is_nil(look) or Icon.valid_packed?(look)) ->
        {:error, "the look of an item is a Wyram.Block.Icon"}

      true ->
        combined(Enum.map(traits, & &1.__struct__), look)
    end
  end

  defp combined(modules, look) do
    cond do
      modules != Enum.uniq(modules) ->
        {:error, "an item has each trait only once"}

      Places in modules and Strikes in modules ->
        {:error, "an item can't both place and strike, because both use the right button"}

      modules == [] and is_nil(look) ->
        {:error, "an item without a trait that shows something needs a look"}

      true ->
        :ok
    end
  end

  @doc "What the traits of an item name."
  @spec targets(t()) :: [target()]
  def targets(%__MODULE__{traits: traits}) do
    for %module{} = trait <- traits do
      kind = target_kind(module)
      {kind, Map.fetch!(trait, kind)}
    end
  end

  @doc "The trait of this kind that an item has, or nil."
  @spec trait(t(), module()) :: trait() | nil
  def trait(%__MODULE__{traits: traits}, module), do: Enum.find(traits, &is_struct(&1, module))

  @doc false
  # The kind of declaration that a trait names, or nil if the module is no trait.
  def target_kind(module), do: Enum.find_value(@traits, &(elem(&1, 0) == module and elem(&1, 2)))

  @doc false
  def names, do: Enum.map_join(@traits, ", ", &inspect(elem(&1, 0)))

  @doc false
  def default_stack(traits) do
    if Enum.any?(traits, &(is_struct(&1, Strikes) or is_struct(&1, Worn))),
      do: 1,
      else: @largest_stack
  end

  @doc """
  Every item, in the order of the inventory: the declared ones, and one for each block, weapon and gadget
  whose name no declared one has.

  An error comes with the name that is wrong.
  """
  @spec complete([t()], [target()]) :: {:ok, [t()]} | {:error, {String.t(), String.t()}}
  def complete(declared, targets) do
    own = Map.new(declared, &{&1.id, &1})
    named = Enum.group_by(targets, &elem(&1, 1), &elem(&1, 0))

    case Enum.find_value(named, fn {id, kinds} -> clash(own[id], id, kinds) end) do
      nil ->
        others = for {id, [kind]} <- named, not is_map_key(own, id), do: default(kind, id)
        {:ok, Enum.sort_by(declared ++ others, &{rank(&1), &1.id})}

      message ->
        {:error, message}
    end
  end

  # Otherwise a declared item would silently take a block or a weapon out of the inventory.
  defp clash(%__MODULE__{} = item, id, kinds) do
    if missing = Enum.find(kinds, &({&1, id} not in targets(item))) do
      {id, "#{id} is also a #{missing}, so the item needs the trait that names it, or another id"}
    end
  end

  defp clash(nil, _id, [_kind]), do: nil

  defp clash(nil, id, kinds),
    do: {id, "#{id} is a #{Enum.join(kinds, " and a ")}, which would be two items of one name"}

  defp default(kind, id) do
    {module, _, ^kind} = List.keyfind!(@traits, kind, 2)
    traits = [struct!(module, [{kind, id}])]
    %__MODULE__{id: id, stack: default_stack(traits), traits: traits}
  end

  defp rank(item) do
    kinds = item |> targets() |> Enum.map(&elem(&1, 0))
    Enum.find_index(@kinds, &(&1 in kinds)) || length(@kinds)
  end

  @doc false
  # What the client gets: for each trait the number of what it names, or nil. `numbers` has them for each kind.
  def to_wire(item, numbers) do
    named = Map.new(targets(item))

    @traits
    |> Map.new(fn {_, name, kind} ->
      {name, named[kind] && Map.fetch!(numbers[kind], named[kind])}
    end)
    |> Map.merge(%{
      id: item.id,
      name: item.name || Name.from_id(item.id),
      stack: item.stack,
      look: item.look && Base.encode64(item.look)
    })
  end

  defp trait?(%module{} = trait) do
    kind = target_kind(module)

    kind != nil and Enum.sort(Map.keys(trait)) == Enum.sort([:__struct__, kind]) and
      id?(Map.get(trait, kind))
  end

  defp trait?(_), do: false

  defp id?(id), do: is_binary(id) and byte_size(id) in 1..256 and String.valid?(id)
end
