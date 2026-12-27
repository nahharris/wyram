defmodule Wyram.Entity.Projectile do
  @moduledoc """
  Something to shoot or throw, as plain data. A plugin declares one with `defprojectile`, and a
  `Wyram.Character.Weapon` names the one that it shoots.

  - `boxes`: how it looks, as up to 16 cuboids like those of a weapon. It points up, to positive Y, and its
    middle is at the origin.
  - `spin`: how often it turns over in a second of flight. 0 for one that flies point first.
  - `kind`: the harm it does, `:cut`, `:pierce` or `:blunt`.
  - `gravity`: how fast it falls, in blocks per second squared.
  - `drag`: which part of its speed it loses in the air in a second, roughly.
  - `buoyancy`: how much of its weight water carries. It sinks below 1 and rises above.
  - `bounce`: which part of the speed into a block comes back, from 0 to 0.9.
  - `sticks_from`: how fast it has to meet a block to stick in it, in blocks per second. A slower one bounces
    off, and so does one that comes in at a flat angle.
  - `survives_hit`, `survives_miss`: the chance that it is still whole after it hit a creature, and after it
    met a block instead. 1 is always and 0 never.
  - `clings`: how many seconds it stays stuck in a creature.
  """
  alias Wyram.Character.{Hit, Model, Plain, Strike}

  @max_boxes 16

  defstruct id: nil,
            boxes: [],
            spin: 0.0,
            kind: :pierce,
            gravity: 18.0,
            drag: 0.2,
            buoyancy: 0.5,
            bounce: 0.3,
            sticks_from: 6.0,
            survives_hit: 1.0,
            survives_miss: 1.0,
            clings: 10.0

  @type t :: %__MODULE__{
          id: String.t(),
          boxes: [map()],
          spin: number(),
          kind: Hit.kind(),
          gravity: number(),
          drag: number(),
          buoyancy: number(),
          bounce: number(),
          sticks_from: number(),
          survives_hit: number(),
          survives_miss: number(),
          clings: number()
        }

  @numbers [
    spin: {-20, 20},
    gravity: {0, 100},
    drag: {0, 20},
    buoyancy: {0, 4},
    bounce: {0, 0.9},
    sticks_from: {0, 200},
    survives_hit: {0, 1},
    survives_miss: {0, 1},
    clings: {0, 300}
  ]

  @doc "What a declaration can set."
  def fields, do: [:boxes, :kind | Keyword.keys(@numbers)]

  @doc "Check a projectile. Errors say what is wrong."
  @spec validate(term()) :: :ok | {:error, String.t()}
  def validate(%__MODULE__{id: id, boxes: boxes} = projectile) do
    cond do
      not id?(id) ->
        {:error, "invalid projectile id"}

      not boxes?(boxes) ->
        {:error,
         "a projectile needs 1 to #{@max_boxes} boxes, each with a center, a size and a color"}

      projectile.kind not in Hit.kinds() ->
        {:error, "the kind of a projectile must be one of #{inspect(Hit.kinds())}"}

      true ->
        Enum.find_value(@numbers, :ok, &number_error(projectile, &1))
    end
  end

  def validate(_), do: {:error, "invalid projectile"}

  defp number_error(projectile, {field, {low, high}}) do
    if not Plain.number?(Map.fetch!(projectile, field), low, high),
      do: {:error, "#{field} of a projectile must be a number from #{low} to #{high}"}
  end

  defp id?(id), do: is_binary(id) and byte_size(id) in 1..64 and String.valid?(id)

  defp boxes?(boxes),
    do: is_list(boxes) and length(boxes) in 1..@max_boxes and Enum.all?(boxes, &Model.box?/1)

  @doc """
  How hard a projectile hits when the two close at this speed, as a part of the harm that its shooter gave it.
  `speed` is that of the shot. A slower one hits less hard, in proportion. A faster one gains as a strike does,
  up to double.
  """
  # `verification/lean/Flights.lean` proves this and `survives?/2`.
  @spec force(number(), number()) :: number()
  def force(closing, speed),
    do: min(max(closing / speed, 0.0), 1.0) * Strike.gain(closing - speed)

  @doc "Whether it is still whole. `drawn` is a number from 0 up to but without 1."
  @spec survives?(number(), number()) :: boolean()
  def survives?(drawn, chance), do: drawn < chance
end
