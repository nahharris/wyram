defmodule Wyram.Character.Weapon do
  @moduledoc """
  Something to fight with, as plain data.

  - `style`: the `Wyram.Character.Style` of whoever holds it.
  - `boxes`: how it looks, as up to 16 cuboids like those of a `Wyram.Character.Model`, in the units of the
    model that holds it. The hand is at the origin. The weapon points up, to positive Y, and its edge looks
    ahead, to negative Z.

  Every weapon of a game is in the inventory. A creature other than the player holds the `weapon` of its
  `Wyram.Character.Definition`.
  """
  alias Wyram.Character.{Model, Style}

  @max_boxes 16

  defstruct id: nil, style: nil, boxes: []

  @type t :: %__MODULE__{id: String.t(), style: Style.t(), boxes: [map()]}

  @doc "Check a weapon. Errors say what is wrong."
  @spec validate(term()) :: :ok | {:error, String.t()}
  def validate(%__MODULE__{id: id, style: style, boxes: boxes}) do
    cond do
      not (is_binary(id) and byte_size(id) in 1..64 and String.valid?(id)) ->
        {:error, "invalid weapon id"}

      not (is_list(boxes) and length(boxes) in 1..@max_boxes and Enum.all?(boxes, &Model.box?/1)) ->
        {:error,
         "a weapon needs 1 to #{@max_boxes} boxes, each with a center, a size and a color"}

      true ->
        Style.validate(style)
    end
  end

  def validate(_), do: {:error, "invalid weapon"}
end
