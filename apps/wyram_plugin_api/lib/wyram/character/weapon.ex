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
  - `carried`: how a two-handed weapon is held between two attacks, or nil to hold it upright ahead of the
    chest, as a hammer. `arm` has the angles of the main arm, its lower arm and its hand, each
    `[forward, out, turned]` in degrees as in a pose of the right side. `raise` is that of an `own_view` in a
    pose.
  - `string`: the string of a bow, or nil. `ends` are the two places where it is tied, `rest` is its middle at
    rest, and `drawn` its middle at a full draw. Between those the client draws it, with what the weapon shoots
    on it, and the other hand holds its middle while an ability shows `:draw` with `pulls`.
  - `projectile`: the `Wyram.Entity.Projectile` that it shoots or that it is when thrown, or nil.

  Every weapon of a game is in the inventory. A creature other than the player holds the `weapon` of its
  `Wyram.Character.Definition`.
  """
  alias Wyram.Character.{Model, Style}
  alias Wyram.Entity.Projectile

  @max_boxes 16

  defstruct id: nil,
            style: nil,
            boxes: [],
            second_grip: nil,
            carried: nil,
            string: nil,
            projectile: nil

  @type t :: %__MODULE__{
          id: String.t(),
          style: Style.t(),
          boxes: [map()],
          second_grip: [number()] | nil,
          carried: map() | nil,
          string: map() | nil,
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
        with :ok <- carried(weapon.carried),
             :ok <- string(weapon.string),
             :ok <- shoots(weapon.projectile),
             do: Style.validate(style)
    end
  end

  def validate(_), do: {:error, "invalid weapon"}

  defp carried(nil), do: :ok

  defp carried(%{arm: [_, _, _] = arm, raise: raise} = carried) when map_size(carried) == 2 do
    angles = Enum.flat_map(arm, &if(match?([_, _, _], &1), do: &1, else: [nil]))
    fits = Enum.all?(angles, &(is_number(&1) and abs(&1) <= 360))
    if fits and is_number(raise) and abs(raise) <= 32, do: :ok, else: carried(:wrong)
  end

  defp carried(_),
    do:
      {:error,
       "a weapon is carried with three angles for each of the arm, the lower arm and the hand, and a raise"}

  defp string(nil), do: :ok

  defp string(%{ends: [a, b], rest: rest, drawn: drawn, color: [_, _, _] = color} = string)
       when map_size(string) == 4 do
    if Enum.all?([a, b, rest, drawn], &Model.place?/1) and
         Enum.all?(color, &(is_integer(&1) and &1 in 0..255)),
       do: :ok,
       else: string(:wrong)
  end

  defp string(_),
    do: {:error, "the string of a weapon needs two ends, a rest and a drawn place, and a color"}

  @doc "Whether a weapon needs both hands, for a second grip or for its string."
  @spec both_hands?(t() | nil) :: boolean()
  def both_hands?(nil), do: false
  def both_hands?(weapon), do: weapon.second_grip != nil or weapon.string != nil

  @doc false
  # What the client draws of it.
  def to_wire(weapon) do
    weapon
    |> Map.take([:id, :boxes, :second_grip, :carried, :string])
    |> Map.put(:projectile, weapon.projectile && weapon.projectile.id)
  end

  defp shoots(nil), do: :ok
  defp shoots(projectile), do: Projectile.validate(projectile)

  defp id?(id), do: is_binary(id) and byte_size(id) in 1..64 and String.valid?(id)

  defp boxes?(boxes),
    do: is_list(boxes) and length(boxes) in 1..@max_boxes and Enum.all?(boxes, &Model.box?/1)
end
