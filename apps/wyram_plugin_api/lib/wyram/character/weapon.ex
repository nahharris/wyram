defmodule Wyram.Character.Weapon do
  @moduledoc """
  Something to fight with, as plain data.

  - `style`: the `Wyram.Character.Style` of whoever holds it.
  - `boxes`: how it looks, as up to 16 cuboids like those of a `Wyram.Character.Model`, in the units of the
    model that holds it. The hand is at the origin. The weapon points up, to positive Y, and its edge looks
    ahead, to negative Z.
  - `second_grip`: where the other hand holds a two-handed weapon, as a place in the same units. That arm
    follows the weapon by itself, so a pose turns only the main one. It lets go for a rope, and for an
    action that isn't a strike, such as climbing. nil for a weapon of one hand.

  - `projectile`: the `Wyram.Entity.Projectile` that it shoots or that it is when thrown, or nil.

  Every weapon of a game is in the inventory. A creature other than the player holds the `weapon` of its
  `Wyram.Character.Definition`.
  """
  alias Wyram.Character.{Model, Style}
  alias Wyram.Entity.Projectile

  @max_boxes 16

  defstruct id: nil, style: nil, boxes: [], second_grip: nil, projectile: nil

  @type t :: %__MODULE__{
          id: String.t(),
          style: Style.t(),
          boxes: [map()],
          second_grip: [number()] | nil,
          projectile: Projectile.t() | nil
        }

  @doc "Check a weapon. Errors say what is wrong."
  @spec validate(term()) :: :ok | {:error, String.t()}
  def validate(%__MODULE__{id: id, style: style, boxes: boxes, second_grip: grip} = weapon) do
    cond do
      not id?(id) ->
        {:error, "invalid weapon id"}

      not boxes?(boxes) ->
        {:error,
         "a weapon needs 1 to #{@max_boxes} boxes, each with a center, a size and a color"}

      not (is_nil(grip) or Model.place?(grip)) ->
        {:error, "the second grip of a weapon is a place of three numbers from -8 to 8, or nil"}

      true ->
        with :ok <- shoots(weapon.projectile), do: Style.validate(style)
    end
  end

  def validate(_), do: {:error, "invalid weapon"}

  defp shoots(nil), do: :ok
  defp shoots(projectile), do: Projectile.validate(projectile)

  defp id?(id), do: is_binary(id) and byte_size(id) in 1..64 and String.valid?(id)

  defp boxes?(boxes),
    do: is_list(boxes) and length(boxes) in 1..@max_boxes and Enum.all?(boxes, &Model.box?/1)
end
