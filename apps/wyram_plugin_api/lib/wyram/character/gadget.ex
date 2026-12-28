defmodule Wyram.Character.Gadget do
  @moduledoc """
  Something worn in one of the three gadget slots of a creature, as plain data.

  - `abilities`: what the creature can do while it wears it, 1 to 4 abilities. They find the key of their
    slot in the `gadget` fields of `Wyram.Character.Input`, whichever slot that is.
  - `poses`: what those abilities show, by the names that they use, like the poses of a creature.
  - `boxes`: how it looks, as up to 16 cuboids like those of a `Wyram.Character.Weapon`. The client makes its
    picture for the inventory and the bar from them.
  - `place`: `:arm` for something strapped to the arm without the weapon, such as a shield, or nil when nobody
    sees it on a body. For the arm the boxes have their origin at the middle of the lower arm, X out of its
    outer side and Y towards the elbow.

  Every gadget of a game is in the inventory. Nobody wears one at the start.
  """
  alias Wyram.Ability
  alias Wyram.Character.{Model, Style}

  @max_boxes 16
  @max_abilities 4

  defstruct id: nil, abilities: [], poses: %{}, boxes: [], place: nil

  @type t :: %__MODULE__{
          id: String.t(),
          abilities: [Ability.settings()],
          poses: %{String.t() => String.t()},
          boxes: [map()],
          place: :arm | nil
        }

  @doc "Check a gadget. Errors say what is wrong."
  @spec validate(term()) :: :ok | {:error, String.t()}
  def validate(%__MODULE__{id: id, abilities: abilities, poses: poses, boxes: boxes} = gadget) do
    cond do
      not (is_binary(id) and byte_size(id) in 1..64 and String.valid?(id)) ->
        {:error, "invalid gadget id"}

      not some?(abilities, @max_abilities) ->
        {:error, "a gadget needs a list of 1 to #{@max_abilities} abilities"}

      not boxes?(boxes) ->
        {:error,
         "a gadget needs 1 to #{@max_boxes} boxes, each with a center, a size and a color"}

      not Style.poses?(poses) ->
        {:error, "poses must be at most 64 names of poses"}

      gadget.place not in [nil, :arm] ->
        {:error, "the place of a gadget is :arm or nil"}

      true ->
        Style.validate_abilities(abilities)
    end
  end

  def validate(_), do: {:error, "invalid gadget"}

  defp boxes?(boxes), do: some?(boxes, @max_boxes) and Enum.all?(boxes, &Model.box?/1)
  defp some?(list, most), do: is_list(list) and length(list) in 1..most

  @doc "Whether a creature with these abilities could wear it."
  @spec validate_worn(t(), [Ability.settings()]) :: :ok | {:error, String.t()}
  def validate_worn(%__MODULE__{abilities: abilities}, own) do
    abilities
    |> Enum.reduce(own, &put_in_order(&1, &2, fn ability -> ability.__struct__ end))
    |> Style.validate_abilities()
  end

  @doc false
  # An ability of a gadget runs as early as those that must run before it allow, and behind gestures.
  # `module` tells which one an element of the list is.
  def put_in_order(ability, abilities, module) do
    place = abilities |> Enum.map(module) |> Ability.place(module.(ability))
    List.insert_at(abilities, place, ability)
  end

  @doc false
  # What the client draws of it.
  def to_wire(gadget), do: Map.take(gadget, [:id, :boxes, :place])
end
